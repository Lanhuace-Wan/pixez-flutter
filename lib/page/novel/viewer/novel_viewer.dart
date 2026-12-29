/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */

import 'dart:convert';
import 'dart:io';

import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/er/toaster.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:mobx/mobx.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/selectable_html.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/page/comment/comment_page.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/search/novel_result_page.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez_saf/pixez_saf.dart';
import 'package:pixez_text_processing/pixez_text_processing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path/path.dart' as Path;

class NovelViewerPage extends StatefulWidget {
  final int id;
  final NovelStore? novelStore;

  const NovelViewerPage({Key? key, required this.id, this.novelStore})
    : super(key: key);

  @override
  _NovelViewerPageState createState() => _NovelViewerPageState();
}

class _NovelViewerPageState extends State<NovelViewerPage> {
  ScrollController? _controller;
  late NovelStore _novelStore;
  ReactionDisposer? _offsetDisposer;
  double _localOffset = 0.0;
  bool supportTranslate = false;
  String _selectedText = "";
  NovelSpansGenerator novelSpansGenerator = NovelSpansGenerator();

  Future<void> initMethod() async {
    if (!Platform.isAndroid) return;
    bool results = await SupportorPlugin.processText();
    if (mounted) {
      setState(() {
        supportTranslate = results;
      });
    }
  }

  @override
  void initState() {
    _novelStore = widget.novelStore ?? NovelStore(widget.id, null);
    _offsetDisposer = reaction((_) => _novelStore.bookedOffset, (_) {
      LPrinter.d("jump to ${_novelStore.bookedOffset}");
      _controller?.jumpTo(_novelStore.bookedOffset);
    });
    _novelStore.fetch();
    super.initState();
    initMethod();
  }

  @override
  void dispose() {
    _offsetDisposer?.call();
    if (_novelStore.positionBooked) {
      _novelStore.bookPosition(_localOffset);
    }
    _controller?.dispose();
    super.dispose();
  }

  static const double _maxReadingWidth = 680.0;
  static const double _bodyLineHeight = 1.65;

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (context) {
        if (_novelStore.errorMessage != null) {
          return _buildErrorContent(context);
        }
        if (_novelStore.novelTextResponse != null &&
            _novelStore.novel != null) {
          if (_controller == null) {
            LPrinter.d("init Controller ${_novelStore.bookedOffset}");
            _controller = ScrollController(
              initialScrollOffset: _novelStore.bookedOffset,
            );
            _controller?.addListener(() {
              if (_controller!.hasClients) _localOffset = _controller!.offset;
            });
          }
          return Scaffold(
            appBar: _buildAppbar(context),
            body: _buildBody(context),
          );
        }
        return Scaffold(
          appBar: AppBar(),
          body: const AppLoadingView(),
        );
      },
    );
  }

  Scaffold _buildErrorContent(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: AppErrorView(
          rawError: _novelStore.errorMessage,
          onRetry: () {
            _novelStore.fetch();
          },
        ),
      ),
    );
  }

  Widget _wrapReadingColumn(
    Widget child, {
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 16.0),
  }) {
    return Padding(
      padding: padding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxReadingWidth),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return ListView.builder(
      padding: EdgeInsets.zero,
      controller: _controller,
      itemBuilder: (context, index) {
        if (index == 0) {
          return _buildHeader(context);
        } else if (index == _novelStore.spans.length + 1) {
          return _buildSeriesNavigationCard(context);
        } else if (index == _novelStore.spans.length + 2) {
          return _buildCommentButton(context);
        } else if (index == _novelStore.spans.length + 3) {
          return SizedBox(height: 10 + MediaQuery.of(context).padding.bottom);
        } else {
          return _buildSpanText(context, index - 1, _novelStore.spans);
        }
      },
      itemCount: 4 + _novelStore.spans.length,
    );
  }

  AppBar _buildAppbar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AppBar(
      scrolledUnderElevation: 3.0,
      leading: PixEzIconButton(
        semanticLabel: I18n.of(context).back,
        icon: const Icon(Icons.arrow_back),
        onPressed: () {
          Navigator.of(context).pop();
        },
      ),
      title: Text(
        _novelStore.novel!.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: <Widget>[
        NovelBookmarkButton(novel: _novelStore.novel!),
        PixEzIconButton(
          semanticLabel: _novelStore.positionBooked
              ? I18n.of(context).saved
              : I18n.of(context).history,
          toggled: _novelStore.positionBooked,
          onPressed: () {
            if (_novelStore.positionBooked)
              _novelStore.deleteBookPosition();
            else
              _novelStore.bookPosition(_controller?.offset ?? 0.0);
          },
          icon: const Icon(Icons.history),
          color: _novelStore.positionBooked
              ? colorScheme.primary
              : colorScheme.onSurfaceVariant,
        ),
        Builder(
          builder: (context) {
            return PixEzIconButton(
              semanticLabel: I18n.of(context).more,
              icon: const Icon(Icons.more_vert),
              onPressed: () {
                _showMessage(context);
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildSpanText(
    BuildContext context,
    int index,
    List<NovelSpansData> spanDatas,
  ) {
    final spanData = spanDatas[index];
    final isNormalSpan = spanData.type == NovelSpansType.normal;
    return _wrapReadingColumn(
      SelectionArea(
        onSelectionChanged: (value) {
          _selectedText = value?.plainText ?? "";
        },
        contextMenuBuilder: (context, editableTextState) {
          return _buildSelectionMenu(editableTextState, context);
        },
        child: Observer(
          builder: (context) {
            final textStyle = Theme.of(context).textTheme.bodyLarge!.copyWith(
              fontSize: clampNovelFontsize(userSetting.novelFontsize),
              height: _bodyLineHeight,
            );
            return Text.rich(
              novelSpansGenerator.novelSpansDatatoInlineSpan(context, spanData),
              style: textStyle,
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToLastDescent: true,
              ),
            );
          },
        ),
      ),
      padding: isNormalSpan
          ? const EdgeInsets.symmetric(horizontal: 16.0)
          : const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
    );
  }

  Widget _buildSeriesNavigationCard(BuildContext context) {
    final seriesNav = _novelStore.novelTextResponse?.seriesNavigation;
    if (seriesNav == null && _novelStore.novel?.series.id == null) {
      return const SizedBox.shrink();
    }
    final prevNovel = seriesNav?.prevNovel;
    final nextNovel = seriesNav?.nextNovel;
    return _wrapReadingColumn(
      Card.outlined(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.chevron_left),
              title: Text(I18n.of(context).pre),
              subtitle: Text(
                prevNovel?.title ??
                    prevNovel?.contentOrder ??
                    I18n.of(context).no_more,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              enabled: prevNovel != null && prevNovel.viewable,
              onTap: prevNovel != null && prevNovel.viewable
                  ? () => _openSeriesNovel(prevNovel)
                  : null,
            ),
            const Divider(height: 1),
            ListTile(
              trailing: const Icon(Icons.chevron_right),
              title: Text(I18n.of(context).next),
              subtitle: Text(
                nextNovel?.title ??
                    nextNovel?.contentOrder ??
                    I18n.of(context).no_more,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              enabled: nextNovel != null && nextNovel.viewable,
              onTap: nextNovel != null && nextNovel.viewable
                  ? () => _openSeriesNovel(nextNovel)
                  : null,
            ),
          ],
        ),
      ),
      padding: const EdgeInsets.only(
        left: 16.0,
        right: 16.0,
        top: 24.0,
        bottom: 8.0,
      ),
    );
  }

  Widget _buildCommentButton(BuildContext context) {
    return _wrapReadingColumn(
      Center(
        child: TextButton(
          onPressed: () {
            Leader.push(
              context,
              CommentPage(id: _novelStore.id, type: CommentArtWorkType.NOVEL),
            );
          },
          child: Text(
            '${I18n.of(context).view_comment}(${_novelStore.novel?.totalComments ?? 0})',
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 16.0),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return _wrapReadingColumn(
      Column(
        children: [
          Center(
            child: SizedBox(
              height: 160,
              child: PixivImage(_novelStore.novel!.imageUrls.medium),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 12.0, bottom: 8.0),
            child: Text(
              "${_novelStore.novel!.title}",
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
          ),
          if (_novelStore.novel?.series.id != null)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                Leader.push(
                  context,
                  NovelSeriesPage(_novelStore.novel!.series.id!),
                );
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12.0,
                    vertical: 12.0,
                  ),
                  child: Center(
                    widthFactor: 1.0,
                    child: Text(
                      "${I18n.of(context).series}: ${_novelStore.novel!.series.title}",
                      style: Theme.of(context).textTheme.titleSmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
          //MARK DETAIL NUM,
          _buildNumItem(_novelStore.novel!),
          Text(
            "${_novelStore.novel!.createDate}",
            style: Theme.of(context).textTheme.labelSmall,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                if (_novelStore.novel!.NovelAIType == 2)
                  Text(
                    "${I18n.of(context).ai_generated}",
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  ),
                for (var f in _novelStore.novel!.tags) buildRow(context, f),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: SelectionArea(
                  onSelectionChanged: (value) {
                    _selectedText = value?.plainText ?? "";
                  },
                  contextMenuBuilder: (context, editableTextState) {
                    return _buildSelectionMenu(editableTextState, context);
                  },
                  child: SelectableHtml(data: _novelStore.novel?.caption ?? ""),
                ),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.0),
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Leader.push(
                context,
                CommentPage(id: _novelStore.id, type: CommentArtWorkType.NOVEL),
              );
            },
            child: Text(
              '${I18n.of(context).view_comment}(${_novelStore.novel?.totalComments ?? 0})',
            ),
          ),
        ],
      ),
      padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 16.0),
    );
  }

  AdaptiveTextSelectionToolbar _buildSelectionMenu(
    SelectableRegionState editableTextState,
    BuildContext context,
  ) {
    final List<ContextMenuButtonItem> buttonItems =
        editableTextState.contextMenuButtonItems;
    if (supportTranslate) {
      buttonItems.insert(
        buttonItems.length,
        ContextMenuButtonItem(
          label: I18n.of(context).translate,
          onPressed: () async {
            final selectionText = _selectedText;
            if (Platform.isIOS) {
              final box = context.findRenderObject() as RenderBox?;
              final pos = box != null
                  ? box.localToGlobal(Offset.zero) & box.size
                  : null;
              SharePlus.instance.share(
                ShareParams(text: selectionText, sharePositionOrigin: pos),
              );
              return;
            }
            await SupportorPlugin.start(selectionText);
            ContextMenuController.removeAny();
          },
        ),
      );
    }
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: editableTextState.contextMenuAnchors,
      buttonItems: buttonItems,
    );
  }

  Future<void> _showSettings(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setB) {
            final currentFontSize = clampNovelFontsize(
              userSetting.novelFontsize,
            );
            final roundedSize = currentFontSize.round();
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 16.0,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            I18n.of(context).setting,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setB(() {
                              userSetting.setNovelFontsizeWithoutSave(
                                kDefaultNovelFontsize,
                              );
                            });
                          },
                          child: Text(I18n.of(context).reset_to_default),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        const Icon(Icons.text_fields),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 48,
                          child: Text(
                            '${roundedSize}px',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                        Expanded(
                          child: Slider(
                            value: currentFontSize,
                            min: kMinNovelFontsize,
                            max: kMaxNovelFontsize,
                            divisions: 20,
                            label: '${roundedSize}px',
                            onChanged: (v) {
                              final clamped = clampNovelFontsize(v);
                              setB(() {
                                userSetting.setNovelFontsizeWithoutSave(
                                  clamped,
                                );
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    await userSetting.setNovelFontsize(
      clampNovelFontsize(userSetting.novelFontsize),
    );
  }

  Future<void> _longPressTag(BuildContext context, Tag f) async {
    final action = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        final l10n = I18n.of(dialogContext);
        final colorScheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: Text('#${f.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.copy),
                title: Text(l10n.copy),
                onTap: () => Navigator.of(dialogContext).pop('copy'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.block, color: colorScheme.error),
                title: Text(l10n.ban),
                onTap: () => Navigator.of(dialogContext).pop('ban'),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
          ],
        );
      },
    );
    if (!mounted) return;
    final l10n = I18n.of(this.context);
    if (action == 'ban') {
      final confirmed = await showMd3DestructiveConfirmDialog(
        context: this.context,
        title: l10n.ban,
        content: l10n.mute_tag_confirm(f.name),
        confirmLabel: l10n.ban,
      );
      if (!confirmed || !mounted) return;
      final banTag = BanTagPersist(
        name: f.name,
        translateName: f.translatedName ?? "",
      );
      await muteStore.insertBanTag(banTag);
      if (!mounted) return;
      int? insertedId = banTag.id;
      if (insertedId == null) {
        for (final item in muteStore.banTags.reversed) {
          if (item.name == f.name && item.id != null) {
            insertedId = item.id;
            break;
          }
        }
      }
      final messenger = ScaffoldMessenger.of(this.context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text(l10n.shield_message(f.name)),
          action: insertedId != null
              ? SnackBarAction(
                  label: l10n.undo,
                  onPressed: () {
                    muteStore.deleteBanTag(insertedId!);
                  },
                )
              : null,
        ),
      );
    } else if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: f.name));
      if (!mounted) return;
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 1),
          content: Text(l10n.copied_to_clipboard),
        ),
      );
    }
  }

  Widget buildRow(BuildContext context, Tag f) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSecondaryContainer,
    );
    return GestureDetector(
      onLongPress: () async {
        await _longPressTag(context, f);
      },
      child: ActionChip(
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        backgroundColor: theme.colorScheme.secondaryContainer,
        side: BorderSide.none,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) {
                return NovelResultPage(
                  word: f.name,
                  translatedName: f.translatedName ?? "",
                );
              },
            ),
          );
        },
        label: Text.rich(
          TextSpan(
            text: "#${f.name}",
            children: [
              if (f.translatedName != null && f.translatedName!.isNotEmpty) ...[
                TextSpan(text: " ", style: labelStyle),
                TextSpan(text: "${f.translatedName}", style: labelStyle),
              ],
            ],
            style: labelStyle?.copyWith(color: theme.colorScheme.primary),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _buildNumItem(Novel novel) {
    final textLength =
        _novelStore.novelTextResponse?.text.length ?? novel.textLength;
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final countStyle = labelStyle?.copyWith(
      color: theme.colorScheme.primary,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        runSpacing: 4,
        children: [
          Text(I18n.of(context).total_bookmark, style: labelStyle),
          Text("${novel.totalBookmarks}", style: countStyle),
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Text(I18n.of(context).total_view, style: labelStyle),
          ),
          Text("${novel.totalView}", style: countStyle),
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Text(I18n.of(context).text, style: labelStyle),
          ),
          Text("$textLength", style: countStyle),
        ],
      ),
    );
  }

  Future _showMessage(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final sectionHeaderStyle = theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ListTile(
                subtitle: Text(_novelStore.novel!.user.name, maxLines: 2),
                title: Text(_novelStore.novel!.title, maxLines: 2),
                leading: Container(
                  child: PainterAvatar(
                    url: _novelStore.novel!.user.profileImageUrls.medium,
                    id: _novelStore.novel!.user.id,
                    size: Size(40, 40),
                    onTap: () {
                      Navigator.of(sheetContext).push(
                        MaterialPageRoute(
                          builder: (context) {
                            return NovelUsersPage(
                              id: _novelStore.novel!.user.id,
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  I18n.of(sheetContext).pre,
                  style: sectionHeaderStyle,
                ),
              ),
              buildListTile(
                _novelStore.novelTextResponse!.seriesNavigation?.prevNovel,
                sheetContext: sheetContext,
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  I18n.of(sheetContext).next,
                  style: sectionHeaderStyle,
                ),
              ),
              buildListTile(
                _novelStore.novelTextResponse!.seriesNavigation?.nextNovel,
                sheetContext: sheetContext,
              ),
              if (Platform.isAndroid)
                ListTile(
                  title: Text(I18n.of(sheetContext).export),
                  leading: const Icon(Icons.folder_zip),
                  onTap: () {
                    _export();
                  },
                ),
              ListTile(
                title: Text(I18n.of(sheetContext).setting),
                leading: const Icon(Icons.settings),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _showSettings(this.context);
                },
              ),
              Builder(
                builder: (tileContext) {
                  return ListTile(
                    title: Text(I18n.of(tileContext).share),
                    leading: const Icon(Icons.share),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      final box = tileContext.findRenderObject() as RenderBox?;
                      final pos = box != null
                          ? box.localToGlobal(Offset.zero) & box.size
                          : null;
                      final link =
                          "https://www.pixiv.net/novel/show.php?id=${widget.id}";
                      SharePlus.instance.share(
                        ShareParams(text: link, sharePositionOrigin: pos),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _openSeriesNovel(PrevNovel series) {
    Navigator.of(context, rootNavigator: true).pushReplacement(
      MaterialPageRoute(
        builder: (BuildContext context) => NovelViewerPage(
          id: series.id,
          novelStore: NovelStore(series.id, null),
        ),
      ),
    );
  }

  Widget buildListTile(PrevNovel? series, {BuildContext? sheetContext}) {
    if (series == null) {
      return ListTile(
        enabled: false,
        title: Text(I18n.of(context).no_more),
      );
    }
    return ListTile(
      title: Text(
        series.title ?? series.contentOrder,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      enabled: series.viewable,
      onTap: series.viewable
          ? () {
              if (sheetContext != null) {
                Navigator.of(sheetContext).pop();
              }
              _openSeriesNovel(series);
            }
          : null,
    );
  }

  Future<void> _export() async {
    if (_novelStore.novelTextResponse == null || _novelStore.novel == null) {
      return;
    }
    final l10n = I18n.of(context);
    final successMessage = l10n.data_export_complete;
    final failureMessage = l10n.data_export_failed;
    if (Platform.isAndroid) {
      final data = _novelStore.novelTextResponse!.text;
      await exportNovelTextWithSaf(
        fileName: "${_novelStore.novel!.title.trim().toLegal()}.txt",
        data: data,
        successMessage: successMessage,
        failureMessage: failureMessage,
        showMessage: (message) {
          if (mounted) {
            Toaster.showText(message);
          }
        },
      );
    } else if (Platform.isIOS) {
      try {
        final path = await getApplicationDocumentsDirectory();
        final dirPath = Path.join(path.path, "novel_export");
        final dir = Directory(dirPath);
        if (!dir.existsSync()) {
          dir.createSync(recursive: true);
        }
        final allPath = Path.join(dirPath, "All");
        final allDir = Directory(allPath);
        if (!allDir.existsSync()) {
          allDir.createSync(recursive: true);
        }
        final novelDirPath = Path.join(
          dirPath,
          _novelStore.novel!.title.trim().toLegal(),
        );
        final novelDir = Directory(novelDirPath);
        if (!novelDir.existsSync()) {
          novelDir.createSync(recursive: true);
        }
        final fileInAllPath = Path.join(
          allPath,
          "${_novelStore.novel!.title.trim().toLegal()}.txt",
        );
        final filePath = Path.join(
          novelDirPath,
          "${_novelStore.novel!.id}.txt",
        );
        final resultFile = File(filePath);
        final data = _novelStore.novelTextResponse!.text;
        resultFile.writeAsStringSync(data);
        File(fileInAllPath).writeAsStringSync(data);
        LPrinter.d("path: $filePath");
        if (mounted) {
          Toaster.showText(successMessage);
        }
      } catch (e) {
        LPrinter.d(e);
        if (mounted) {
          Toaster.showText(failureMessage);
        }
      }
    }
  }
}

@visibleForTesting
Future<bool> exportNovelTextWithSaf({
  required String fileName,
  required String data,
  required String successMessage,
  required String failureMessage,
  Future<String?> Function(String name, String type)? createFile,
  Future<void> Function(String uri, Uint8List bytes)? writeUri,
  void Function(String message)? showMessage,
}) async {
  final create = createFile ?? SAFPlugin.createFile;
  final write = writeUri ?? SAFPlugin.writeUri;
  final notify = showMessage ?? Toaster.showText;
  try {
    final uri = await create(fileName, "application/txt");
    if (uri == null || uri.isEmpty) {
      return false;
    }
    await write(uri, Uint8List.fromList(utf8.encode(data)));
    notify(successMessage);
    return true;
  } catch (e) {
    LPrinter.d(e);
    notify(failureMessage);
    return false;
  }
}
