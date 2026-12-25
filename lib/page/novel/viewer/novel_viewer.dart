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

import 'package:bot_toast/bot_toast.dart';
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
  TextStyle? _textStyle;

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (context) {
        final clampedFontSize = clampNovelFontsize(userSetting.novelFontsize);
        _textStyle = Theme.of(context).textTheme.bodyLarge!
            .copyWith(fontSize: clampedFontSize, height: _bodyLineHeight);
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
          body: const Center(child: CircularProgressIndicator()),
        );
      },
    );
  }

  Scaffold _buildErrorContent(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Container(
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Center(
                  child: Text(
                    ':(',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                _novelStore.fetch();
              },
              child: Text(I18n.of(context).retry),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text('${_novelStore.errorMessage}'),
            ),
          ],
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
          return Container(height: 10 + MediaQuery.of(context).padding.bottom);
        } else {
          return _buildSpanText(context, index - 1, _novelStore.spans);
        }
      },
      itemCount: 4 + _novelStore.spans.length,
    );
  }

  Widget _wrapReadingColumn(Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxReadingWidth),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }

  AppBar _buildAppbar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AppBar(
      scrolledUnderElevation: 3.0,
      leading: IconButton(
        tooltip: I18n.of(context).back,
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
        IconButton(
          tooltip: I18n.of(context).history,
          onPressed: () {
            if (_novelStore.positionBooked) {
              _novelStore.deleteBookPosition();
            } else {
              final offset = _controller != null && _controller!.hasClients
                  ? _controller!.offset
                  : _localOffset;
              _novelStore.bookPosition(offset);
            }
          },
          icon: const Icon(Icons.history),
          color: _novelStore.positionBooked
              ? colorScheme.primary
              : colorScheme.onSurfaceVariant,
        ),
        Builder(
          builder: (context) {
            return IconButton(
              tooltip: I18n.of(context).more,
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
    return _wrapReadingColumn(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0),
        child: SelectionArea(
          onSelectionChanged: (value) {
            _selectedText = value?.plainText ?? "";
          },
          contextMenuBuilder: (context, editableTextState) {
            return _buildSelectionMenu(editableTextState, context);
          },
          child: Text.rich(
            novelSpansGenerator.novelSpansDatatoInlineSpan(
              context,
              spanDatas[index],
            ),
            style: _textStyle,
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToLastDescent: true,
            ),
          ),
        ),
      ),
    );
  }

  void _openSeriesChapter(PrevNovel series) {
    Navigator.of(context, rootNavigator: true).pushReplacement(
      MaterialPageRoute(
        builder: (BuildContext context) => NovelViewerPage(
          id: series.id,
          novelStore: NovelStore(series.id, null),
        ),
      ),
    );
  }

  Widget _buildSeriesNavigationCard(BuildContext context) {
    final seriesNavigation = _novelStore.novelTextResponse?.seriesNavigation;
    final hasSeries =
        seriesNavigation != null || _novelStore.novel?.series.id != null;
    if (!hasSeries) {
      return const SizedBox.shrink();
    }
    final prevNovel = seriesNavigation?.prevNovel;
    final nextNovel = seriesNavigation?.nextNovel;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final noMoreLabel = I18n.of(context).no_more;

    return _wrapReadingColumn(
      Padding(
        padding: const EdgeInsets.only(top: 24.0, bottom: 8.0),
        child: Card.outlined(
          margin: EdgeInsets.zero,
          color: colorScheme.surfaceContainerLow,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.chevron_left),
                title: Text(
                  I18n.of(context).pre,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                subtitle: Text(
                  prevNovel != null
                      ? (prevNovel.title ?? prevNovel.contentOrder)
                      : noMoreLabel,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                enabled: prevNovel != null && prevNovel.viewable,
                onTap: prevNovel != null && prevNovel.viewable
                    ? () => _openSeriesChapter(prevNovel)
                    : null,
              ),
              Divider(height: 1, color: colorScheme.outlineVariant),
              ListTile(
                trailing: const Icon(Icons.chevron_right),
                title: Text(
                  I18n.of(context).next,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                subtitle: Text(
                  nextNovel != null
                      ? (nextNovel.title ?? nextNovel.contentOrder)
                      : noMoreLabel,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                enabled: nextNovel != null && nextNovel.viewable,
                onTap: nextNovel != null && nextNovel.viewable
                    ? () => _openSeriesChapter(nextNovel)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommentButton(BuildContext context) {
    return _wrapReadingColumn(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 16.0),
        child: Center(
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
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return _wrapReadingColumn(
      Padding(
        padding: const EdgeInsets.only(top: 16.0, bottom: 8.0),
        child: Column(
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
                onTap: () {
                  Leader.push(
                    context,
                    NovelSeriesPage(_novelStore.novel!.series.id!),
                  );
                },
                child: Text(
                  "Series:${_novelStore.novel!.series.title}",
                  style: Theme.of(context).textTheme.titleSmall,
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
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: SelectionArea(
                    onSelectionChanged: (value) {
                      _selectedText = value?.plainText ?? "";
                    },
                    contextMenuBuilder: (context, editableTextState) {
                      return _buildSelectionMenu(editableTextState, context);
                    },
                    child: SelectableHtml(
                      data: _novelStore.novel?.caption ?? "",
                    ),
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
                  CommentPage(
                    id: _novelStore.id,
                    type: CommentArtWorkType.NOVEL,
                  ),
                );
              },
              child: Text(
                '${I18n.of(context).view_comment}(${_novelStore.novel?.totalComments ?? 0})',
              ),
            ),
          ],
        ),
      ),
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
    double currentFontSize = clampNovelFontsize(
      _textStyle?.fontSize ?? userSetting.novelFontsize,
    );
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setB) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 12.0,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        const Icon(Icons.text_fields),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 44,
                          child: Text('${currentFontSize.round()}px'),
                        ),
                        Expanded(
                          child: Slider(
                            value: currentFontSize,
                            min: kMinNovelFontsize,
                            max: kMaxNovelFontsize,
                            divisions: 20,
                            label: '${currentFontSize.round()}px',
                            onChanged: (v) {
                              final clamped = clampNovelFontsize(v);
                              setB(() {
                                currentFontSize = clamped;
                                _textStyle = _textStyle!.copyWith(
                                  fontSize: clamped,
                                );
                              });
                              userSetting.setNovelFontsizeWithoutSave(clamped);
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
    await userSetting.setNovelFontsize(currentFontSize);
  }

  Future _longPressTag(BuildContext context, Tag f) async {
    switch (await showDialog(
      context: context,
      builder: (BuildContext context) {
        return SimpleDialog(
          title: Text(f.name),
          children: <Widget>[
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context, 0);
              },
              child: Text(I18n.of(context).ban),
            ),
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context, 2);
              },
              child: Text(I18n.of(context).copy),
            ),
          ],
        );
      },
    )) {
      case 0:
        {
          await muteStore.insertBanTag(
            BanTagPersist(name: f.name, translateName: f.translatedName ?? ""),
          );
          Navigator.of(context).pop();
        }
        break;
      case 2:
        {
          await Clipboard.setData(ClipboardData(text: f.name));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: Duration(seconds: 1),
              content: Text(I18n.of(context).copied_to_clipboard),
            ),
          );
        }
    }
  }

  Widget buildRow(BuildContext context, Tag f) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSecondaryContainer,
    );
    return GestureDetector(
      onLongPress: () async {
        _longPressTag(context, f);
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
    final charCount =
        _novelStore.novelTextResponse?.text.length ?? novel.textLength;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        runSpacing: 0,
        children: [
          Text(I18n.of(context).total_bookmark),
          Text(
            "${novel.totalBookmarks}",
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Text(I18n.of(context).total_view),
          ),
          Text(
            "${novel.totalView}",
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Text(I18n.of(context).text),
          ),
          Text(
            "$charCount",
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        ],
      ),
    );
  }

  Future _showMessage(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.0)),
      ),
      builder: (context) {
        return SafeArea(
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
                      Navigator.of(context).push(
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
                child: Text(I18n.of(context).pre),
              ),
              buildListTile(
                _novelStore.novelTextResponse!.seriesNavigation?.prevNovel,
              ),
              Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(I18n.of(context).next),
              ),
              buildListTile(
                _novelStore.novelTextResponse!.seriesNavigation?.nextNovel,
              ),
              if (Platform.isAndroid)
                ListTile(
                  title: Text(I18n.of(context).export),
                  leading: Icon(Icons.folder_zip),
                  onTap: () {
                    _export();
                  },
                ),
              ListTile(
                title: Text(I18n.of(context).setting),
                leading: Icon(Icons.settings),
                onTap: () {
                  Navigator.of(context).pop();
                  _showSettings(context);
                },
              ),
              Builder(
                builder: (context) {
                  return ListTile(
                    title: Text(I18n.of(context).share),
                    leading: Icon(Icons.share),
                    onTap: () {
                      Navigator.of(context).pop();
                      final box = context.findRenderObject() as RenderBox?;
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

  Widget buildListTile(PrevNovel? series) {
    if (series == null) {
      return ListTile(enabled: false, title: Text(I18n.of(context).no_more));
    }
    return ListTile(
      title: Text(
        series.title ?? series.contentOrder,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      enabled: series.viewable,
      onTap: series.viewable ? () => _openSeriesChapter(series) : null,
    );
  }

  void _export() async {
    if (_novelStore.novelTextResponse == null) return;
    if (Platform.isAndroid) {
      // final path = await getExternalStorageDirectory();
      // if (path == null) return;
      // final dirPath = Path.join(path.path, "novel_export");
      // final dir = Directory(dirPath);
      // if (!dir.existsSync()) {
      //   dir.createSync(recursive: true);
      // }
      // final allPath = Path.join(dirPath, "All");
      // final allDir = Directory(allPath);
      // if (!allDir.existsSync()) {
      //   allDir.createSync(recursive: true);
      // }
      // final novelDirPath =
      //     Path.join(dirPath, _novelStore.novel!.title.trim().toLegal());
      // final novelDir = Directory(novelDirPath);
      // if (!novelDir.existsSync()) {
      //   novelDir.createSync(recursive: true);
      // }
      // final fileInAllPath = Path.join(
      //     allPath, "${_novelStore.novel!.title.trim().toLegal()}.txt");
      // final filePath = Path.join(novelDirPath, "${_novelStore.novel!.id}.txt");
      // final resultFile = File(filePath);
      // final data = _novelStore.novelTextResponse!.text;
      // resultFile.writeAsStringSync(data);
      // File(fileInAllPath).writeAsStringSync(data);
      // BotToast.showText(text: "export ${filePath}");
      final data = _novelStore.novelTextResponse!.text;
      final uri = await SAFPlugin.createFile(
        "${_novelStore.novel!.title.trim().toLegal()}.txt",
        "application/txt",
      );
      await SAFPlugin.writeUri(uri!, utf8.encode(data));
      BotToast.showText(text: "export success");
    } else if (Platform.isIOS) {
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
      final filePath = Path.join(novelDirPath, "${_novelStore.novel!.id}.txt");
      final resultFile = File(filePath);
      final data = _novelStore.novelTextResponse!.text;
      resultFile.writeAsStringSync(data);
      File(fileInAllPath).writeAsStringSync(data);
      LPrinter.d("path: $filePath");
      BotToast.showText(text: "export ${filePath}");
    }
  }
}
