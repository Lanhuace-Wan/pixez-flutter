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
 */

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobx/mobx.dart';
import 'package:path/path.dart' as Path;
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/selectable_html.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/prefer.dart';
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
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez_saf/pixez_saf.dart';
import 'package:pixez_text_processing/pixez_text_processing.dart';
import 'package:share_plus/share_plus.dart';

/// Reading surface preset for [NovelViewerPage].
enum _ReaderSurfacePreset {
  system,
  sepia,
  sage,
  softDark,
  amoled,
}

/// Reading font family preset for [NovelViewerPage].
enum _ReaderFontPreset {
  system,
  serif,
  monospace,
}

class _ReaderColors {
  const _ReaderColors({
    required this.background,
    required this.foreground,
    required this.mutedForeground,
    required this.cardSurface,
    required this.divider,
    required this.accent,
  });

  final Color background;
  final Color foreground;
  final Color mutedForeground;
  final Color cardSurface;
  final Color divider;
  final Color accent;
}

class NovelViewerPage extends StatefulWidget {
  final int id;
  final NovelStore? novelStore;

  const NovelViewerPage({super.key, required this.id, this.novelStore});

  @override
  State<NovelViewerPage> createState() => _NovelViewerPageState();
}

class _NovelViewerPageState extends State<NovelViewerPage> {
  static const String _lineHeightPrefKey = 'novel_reader_line_height_x10';
  static const String _surfacePrefKey = 'novel_reader_surface_preset';
  static const String _fontPrefKey = 'novel_reader_font_preset';

  ScrollController? _controller;
  late NovelStore _novelStore;
  ReactionDisposer? _offsetDisposer;
  double _localOffset = 0.0;
  bool supportTranslate = false;
  String _selectedText = '';
  NovelSpansGenerator novelSpansGenerator = NovelSpansGenerator();

  late double _fontSize;
  late double _lineHeight;
  late _ReaderSurfacePreset _surfacePreset;
  late _ReaderFontPreset _fontPreset;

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
    _fontSize = userSetting.novelFontsize.clamp(12.0, 32.0);
    final savedLineHeight = Prefer.getInt(_lineHeightPrefKey);
    _lineHeight = savedLineHeight != null
        ? (savedLineHeight / 10.0).clamp(1.2, 2.4)
        : 1.7;
    final savedSurface = Prefer.getInt(_surfacePrefKey) ?? 0;
    _surfacePreset = _ReaderSurfacePreset.values[
        savedSurface.clamp(0, _ReaderSurfacePreset.values.length - 1)];
    final savedFont = Prefer.getInt(_fontPrefKey) ?? 0;
    _fontPreset = _ReaderFontPreset
        .values[savedFont.clamp(0, _ReaderFontPreset.values.length - 1)];

    _novelStore = widget.novelStore ?? NovelStore(widget.id, null);
    _offsetDisposer = reaction((_) => _novelStore.bookedOffset, (_) {
      LPrinter.d('jump to ${_novelStore.bookedOffset}');
      if (_controller?.hasClients == true) {
        _controller!.jumpTo(_novelStore.bookedOffset);
      }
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

  String? get _resolvedFontFamily {
    return switch (_fontPreset) {
      _ReaderFontPreset.system => null,
      _ReaderFontPreset.serif => 'serif',
      _ReaderFontPreset.monospace => 'monospace',
    };
  }

  ThemeData? _maybeThemeOf(BuildContext context) {
    return context.findAncestorWidgetOfExactType<Theme>() != null
        ? Theme.of(context)
        : null;
  }

  _ReaderColors _resolveReaderColors(BuildContext context) {
    final theme = _maybeThemeOf(context);
    final colorScheme = theme?.colorScheme;
    final isDark =
        (theme?.brightness ?? MediaQuery.maybePlatformBrightnessOf(context)) ==
        Brightness.dark;
    final accent =
        colorScheme?.primary ??
        (isDark ? const Color(0xFFD0BCFF) : const Color(0xFF6750A4));

    return switch (_surfacePreset) {
      _ReaderSurfacePreset.sepia => _ReaderColors(
        background: const Color(0xFFF5EFE0),
        foreground: const Color(0xFF3B2F23),
        mutedForeground: const Color(0xFF6E5D4F),
        cardSurface: const Color(0xFFEBE2CE),
        divider: const Color(0xFFD8CCB4),
        accent: accent,
      ),
      _ReaderSurfacePreset.sage => _ReaderColors(
        background: const Color(0xFFE8F0E5),
        foreground: const Color(0xFF233325),
        mutedForeground: const Color(0xFF526654),
        cardSurface: const Color(0xFFDCE7D8),
        divider: const Color(0xFFC5D5C0),
        accent: accent,
      ),
      _ReaderSurfacePreset.softDark => _ReaderColors(
        background: const Color(0xFF18191D),
        foreground: const Color(0xFFDDDDE2),
        mutedForeground: const Color(0xFFA0A1AC),
        cardSurface: const Color(0xFF22242A),
        divider: const Color(0xFF343740),
        accent: accent,
      ),
      _ReaderSurfacePreset.amoled => _ReaderColors(
        background: const Color(0xFF000000),
        foreground: const Color(0xFFC8C8CE),
        mutedForeground: const Color(0xFF8E8E96),
        cardSurface: const Color(0xFF121216),
        divider: const Color(0xFF26262C),
        accent: accent,
      ),
      _ReaderSurfacePreset.system => () {
        final surface =
            colorScheme?.surface ??
            (isDark ? const Color(0xFF141218) : const Color(0xFFFEF7FF));
        final isAmoledSurface = isDark && surface.toARGB32() == 0xFF000000;
        final fg = isAmoledSurface
            ? const Color(0xFFD4D4DA)
            : (colorScheme?.onSurface ??
                  (isDark ? const Color(0xFFE6E0E9) : const Color(0xFF1D1B20)));
        final muted =
            colorScheme?.onSurfaceVariant ??
            (isDark ? const Color(0xFFCAC4D0) : const Color(0xFF49454F));
        final card =
            colorScheme?.surfaceContainerLow ??
            (isAmoledSurface
                ? const Color(0xFF101014)
                : (isDark ? const Color(0xFF1D1B20) : const Color(0xFFF7F2FA)));
        final div =
            colorScheme?.outlineVariant ??
            (isDark ? const Color(0xFF49454F) : const Color(0xFFCAC4D0));
        return _ReaderColors(
          background: surface,
          foreground: fg,
          mutedForeground: muted,
          cardSurface: card,
          divider: div,
          accent: accent,
        );
      }(),
    };
  }

  TextStyle _buildReaderTextStyle(BuildContext context, _ReaderColors colors) {
    final base = _maybeThemeOf(context)?.textTheme.bodyLarge ?? const TextStyle();
    return base.copyWith(
      fontSize: _fontSize,
      height: _lineHeight,
      fontFamily: _resolvedFontFamily,
      color: colors.foreground,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (context) {
        final colors = _resolveReaderColors(context);
        final textStyle = _buildReaderTextStyle(context, colors);

        if (_novelStore.errorMessage != null) {
          return _buildErrorContent(context, colors);
        }
        if (_novelStore.novelTextResponse != null &&
            _novelStore.novel != null) {
          if (_controller == null) {
            LPrinter.d('init Controller ${_novelStore.bookedOffset}');
            _controller = ScrollController(
              initialScrollOffset: _novelStore.bookedOffset,
            );
            _controller?.addListener(() {
              if (_controller!.hasClients) _localOffset = _controller!.offset;
            });
          }
          return Scaffold(
            backgroundColor: colors.background,
            appBar: _buildAppbar(context, colors),
            extendBodyBehindAppBar: false,
            body: _buildBody(context, colors, textStyle),
          );
        }
        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            elevation: 0.0,
            backgroundColor: colors.background,
            foregroundColor: colors.foreground,
          ),
          body: const Center(child: CircularProgressIndicator()),
        );
      },
    );
  }

  Scaffold _buildErrorContent(BuildContext context, _ReaderColors colors) {
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        elevation: 0.0,
        backgroundColor: colors.background,
        foregroundColor: colors.foreground,
      ),
      body: SafeArea(
        child: AppErrorState(
          message: _novelStore.errorMessage,
          onRetry: () => _novelStore.fetch(),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    _ReaderColors colors,
    TextStyle textStyle,
  ) {
    final nav = _novelStore.novelTextResponse?.seriesNavigation;
    final hasSeriesNav = nav?.prevNovel != null || nav?.nextNovel != null;

    return ListView.builder(
      padding: EdgeInsets.zero,
      controller: _controller,
      itemCount: 3 + _novelStore.spans.length + (hasSeriesNav ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == 0) {
          return _buildHeader(context, colors);
        }
        final spanEnd = _novelStore.spans.length;
        if (index <= spanEnd) {
          return _buildSpanText(context, index - 1, _novelStore.spans, textStyle);
        }
        final footerIndex = index - spanEnd - 1;
        if (hasSeriesNav && footerIndex == 0) {
          return _buildSeriesNavigationFooter(context, colors, nav!);
        }
        final commentOffset = hasSeriesNav ? 1 : 0;
        if (footerIndex == commentOffset) {
          return _buildCommentButton(context);
        }
        return SizedBox(height: 24 + MediaQuery.of(context).padding.bottom);
      },
    );
  }

  AppBar _buildAppbar(BuildContext context, _ReaderColors colors) {
    final textTheme = _maybeThemeOf(context)?.textTheme;
    return AppBar(
      elevation: 0.0,
      scrolledUnderElevation: 0.0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: colors.background,
      foregroundColor: colors.foreground,
      leading: IconButton(
        icon: Icon(Icons.arrow_back, color: colors.foreground),
        onPressed: () {
          Navigator.of(context).pop();
        },
      ),
      title: Text(
        '${_novelStore.novelTextResponse!.text.length}',
        style: (textTheme?.titleMedium ?? const TextStyle(fontSize: 16))
            .copyWith(color: colors.foreground),
      ),
      actions: <Widget>[
        NovelBookmarkButton(novel: _novelStore.novel!),
        IconButton(
          tooltip: I18n.of(context).setting,
          icon: Icon(Icons.text_fields_rounded, color: colors.foreground),
          onPressed: () => _showSettings(context),
        ),
        IconButton(
          onPressed: () {
            if (_novelStore.positionBooked) {
              _novelStore.deleteBookPosition();
            } else if (_controller?.hasClients == true) {
              _novelStore.bookPosition(_controller!.offset);
            }
          },
          icon: Icon(
            _novelStore.positionBooked
                ? Icons.bookmark_added
                : Icons.history_outlined,
          ),
          color: _novelStore.positionBooked
              ? colors.accent
              : colors.mutedForeground,
        ),
        Builder(
          builder: (context) {
            return IconButton(
              icon: Icon(Icons.more_vert, color: colors.foreground),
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
    TextStyle textStyle,
  ) {
    final tokens = AppTokens.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: tokens.spacingLg),
      child: SelectionArea(
        onSelectionChanged: (value) {
          _selectedText = value?.plainText ?? '';
        },
        contextMenuBuilder: (context, editableTextState) {
          return _buildSelectionMenu(editableTextState, context);
        },
        child: Text.rich(
          novelSpansGenerator.novelSpansDatatoInlineSpan(
            context,
            spanDatas[index],
          ),
          style: textStyle,
          textHeightBehavior: const TextHeightBehavior(
            applyHeightToLastDescent: true,
          ),
        ),
      ),
    );
  }

  Widget _buildSeriesNavigationFooter(
    BuildContext context,
    _ReaderColors colors,
    SeriesNavigation nav,
  ) {
    final tokens = AppTokens.of(context);
    final l10n = I18n.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingXl,
        tokens.spacingLg,
        tokens.spacingSm,
      ),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: colors.cardSurface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (nav.prevNovel != null)
              _buildChapterTile(
                context,
                label: l10n.pre,
                chapter: nav.prevNovel!,
                icon: Icons.arrow_back_outlined,
                colors: colors,
              ),
            if (nav.prevNovel != null && nav.nextNovel != null)
              Divider(height: 1, color: colors.divider),
            if (nav.nextNovel != null)
              _buildChapterTile(
                context,
                label: l10n.next,
                chapter: nav.nextNovel!,
                icon: Icons.arrow_forward_outlined,
                colors: colors,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildChapterTile(
    BuildContext context, {
    required String label,
    required PrevNovel chapter,
    required IconData icon,
    required _ReaderColors colors,
  }) {
    return ListTile(
      leading: Icon(icon, color: colors.accent),
      title: Text(
        chapter.title ?? chapter.contentOrder,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.foreground),
      ),
      subtitle: Text(label, style: TextStyle(color: colors.mutedForeground)),
      enabled: chapter.viewable,
      onTap: chapter.viewable
          ? () {
              Navigator.of(context, rootNavigator: true).pushReplacement(
                MaterialPageRoute(
                  builder: (BuildContext context) => NovelViewerPage(
                    id: chapter.id,
                    novelStore: NovelStore(chapter.id, null),
                  ),
                ),
              );
            }
          : null,
    );
  }

  Widget _buildCommentButton(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: tokens.spacingLg,
        horizontal: tokens.spacingLg,
      ),
      child: Center(
        child: FilledButton.tonalIcon(
          onPressed: () {
            Leader.push(
              context,
              CommentPage(id: _novelStore.id, type: CommentArtWorkType.NOVEL),
            );
          },
          icon: const Icon(Icons.comment_outlined, size: 18),
          label: Text(
            '${I18n.of(context).view_comment} (${_novelStore.novel?.totalComments ?? 0})',
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, _ReaderColors colors) {
    final theme = _maybeThemeOf(context);
    final textTheme = theme?.textTheme;
    final tokens = AppTokens.of(context);
    final novel = _novelStore.novel!;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingMd,
        tokens.spacingLg,
        tokens.spacingLg,
      ),
      child: Column(
        children: [
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(tokens.radiusMd),
              child: SizedBox(
                height: 168,
                child: AspectRatio(
                  aspectRatio: 0.72,
                  child: PixivImage(novel.imageUrls.medium, fit: BoxFit.cover),
                ),
              ),
            ),
          ),
          SizedBox(height: tokens.spacingMd),
          Text(
            novel.title,
            textAlign: TextAlign.center,
            style:
                (textTheme?.titleLarge ??
                        const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ))
                    .copyWith(color: colors.foreground),
          ),
          SizedBox(height: tokens.spacingXs),
          InkWell(
            borderRadius: BorderRadius.circular(tokens.radiusSm),
            onTap: () {
              Leader.push(context, NovelUsersPage(id: novel.user.id));
            },
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: tokens.spacingSm,
                vertical: tokens.spacingXs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PainterAvatar(
                    url: novel.user.profileImageUrls.medium,
                    id: novel.user.id,
                    size: const Size(24, 24),
                    onTap: () {
                      Leader.push(context, NovelUsersPage(id: novel.user.id));
                    },
                  ),
                  SizedBox(width: tokens.spacingSm),
                  Flexible(
                    child: Text(
                      novel.user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (textTheme?.labelLarge ??
                                  const TextStyle(fontSize: 14))
                              .copyWith(color: colors.accent),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (novel.series.id != null) ...[
            SizedBox(height: tokens.spacingXs),
            ActionChip(
              avatar: Icon(
                Icons.auto_stories_outlined,
                size: 16,
                color: colors.accent,
              ),
              label: Text(
                novel.series.title ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onPressed: () {
                Leader.push(context, NovelSeriesPage(novel.series.id!));
              },
            ),
          ],
          SizedBox(height: tokens.spacingSm),
          _buildNumItem(novel, colors),
          SizedBox(height: tokens.spacingXs),
          Text(
            '${novel.createDate}',
            style: (textTheme?.labelSmall ?? const TextStyle(fontSize: 11))
                .copyWith(color: colors.mutedForeground),
          ),
          SizedBox(height: tokens.spacingMd),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              if (novel.NovelAIType == 2)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.aiBadge.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(tokens.radiusSm),
                  ),
                  child: Text(
                    I18n.of(context).ai_generated,
                    style:
                        (textTheme?.labelSmall ??
                                const TextStyle(fontSize: 11))
                            .copyWith(
                              color: tokens.aiBadge,
                              fontWeight: FontWeight.w600,
                            ),
                  ),
                ),
              for (final f in novel.tags) buildRow(context, f, colors),
            ],
          ),
          if (novel.caption.trim().isNotEmpty) ...[
            SizedBox(height: tokens.spacingMd),
            Card(
              elevation: 0,
              margin: EdgeInsets.zero,
              color: colors.cardSurface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.radiusMd),
              ),
              child: Padding(
                padding: EdgeInsets.all(tokens.spacingMd),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: colors.foreground),
                  child: SelectionArea(
                    onSelectionChanged: (value) {
                      _selectedText = value?.plainText ?? '';
                    },
                    contextMenuBuilder: (context, editableTextState) {
                      return _buildSelectionMenu(editableTextState, context);
                    },
                    child: SelectableHtml(data: novel.caption),
                  ),
                ),
              ),
            ),
          ],
          SizedBox(height: tokens.spacingSm),
          TextButton.icon(
            onPressed: () {
              Leader.push(
                context,
                CommentPage(id: _novelStore.id, type: CommentArtWorkType.NOVEL),
              );
            },
            icon: const Icon(Icons.comment_outlined, size: 18),
            label: Text(
              '${I18n.of(context).view_comment} (${novel.totalComments})',
            ),
          ),
          Divider(height: tokens.spacingXl, color: colors.divider),
        ],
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

  String _surfacePresetLabel(BuildContext context, _ReaderSurfacePreset preset) {
    final l10n = I18n.of(context);
    return switch (preset) {
      _ReaderSurfacePreset.system => l10n.default_title,
      _ReaderSurfacePreset.sepia => 'Sepia',
      _ReaderSurfacePreset.sage => 'Sage',
      _ReaderSurfacePreset.softDark => l10n.dark,
      _ReaderSurfacePreset.amoled => 'AMOLED',
    };
  }

  String _fontPresetLabel(BuildContext context, _ReaderFontPreset preset) {
    final l10n = I18n.of(context);
    return switch (preset) {
      _ReaderFontPreset.system => l10n.default_title,
      _ReaderFontPreset.serif => 'Serif',
      _ReaderFontPreset.monospace => 'Mono',
    };
  }

  Future<void> _showSettings(BuildContext context) async {
    await showAppModalSheet<void>(
      context: context,
      builder: (sheetContext) {
        final theme = _maybeThemeOf(sheetContext);
        final colorScheme = theme?.colorScheme;
        final textTheme = theme?.textTheme;
        final tokens = AppTokens.of(sheetContext);
        final l10n = I18n.of(sheetContext);

        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.spacingLg,
                0,
                tokens.spacingLg,
                tokens.spacingLg,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.setting,
                      style: textTheme?.titleMedium,
                    ),
                    SizedBox(height: tokens.spacingMd),
                    // Font size
                    Row(
                      children: [
                        Icon(
                          Icons.format_size,
                          size: 20,
                          color: colorScheme?.onSurfaceVariant,
                        ),
                        SizedBox(width: tokens.spacingSm),
                        Text(
                          '${_fontSize.round()} pt',
                          style: textTheme?.labelLarge,
                        ),
                        Expanded(
                          child: Slider(
                            min: 12.0,
                            max: 32.0,
                            divisions: 20,
                            label: '${_fontSize.round()}',
                            value: _fontSize.clamp(12.0, 32.0),
                            onChanged: (v) {
                              setSheetState(() {
                                _fontSize = v;
                              });
                              setState(() {
                                _fontSize = v;
                              });
                              userSetting.setNovelFontsizeWithoutSave(v);
                            },
                          ),
                        ),
                      ],
                    ),
                    // Line height
                    Row(
                      children: [
                        Icon(
                          Icons.format_line_spacing,
                          size: 20,
                          color: colorScheme?.onSurfaceVariant,
                        ),
                        SizedBox(width: tokens.spacingSm),
                        Text(
                          '${_lineHeight.toStringAsFixed(1)}×',
                          style: textTheme?.labelLarge,
                        ),
                        Expanded(
                          child: Slider(
                            min: 1.2,
                            max: 2.4,
                            divisions: 12,
                            label: _lineHeight.toStringAsFixed(1),
                            value: _lineHeight.clamp(1.2, 2.4),
                            onChanged: (v) {
                              final rounded = (v * 10).round() / 10.0;
                              setSheetState(() {
                                _lineHeight = rounded;
                              });
                              setState(() {
                                _lineHeight = rounded;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: tokens.spacingMd),
                    // Surface / Background theme
                    Text(
                      l10n.theme,
                      style: textTheme?.labelLarge?.copyWith(
                        color: colorScheme?.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(height: tokens.spacingSm),
                    Wrap(
                      spacing: tokens.spacingSm,
                      runSpacing: tokens.spacingSm,
                      children: [
                        for (final preset in _ReaderSurfacePreset.values)
                          ChoiceChip(
                            label: Text(_surfacePresetLabel(context, preset)),
                            selected: _surfacePreset == preset,
                            onSelected: (_) {
                              setSheetState(() {
                                _surfacePreset = preset;
                              });
                              setState(() {
                                _surfacePreset = preset;
                              });
                              Prefer.setInt(_surfacePrefKey, preset.index);
                            },
                          ),
                      ],
                    ),
                    SizedBox(height: tokens.spacingMd),
                    // Font style
                    Text(
                      'Font',
                      style: textTheme?.labelLarge?.copyWith(
                        color: colorScheme?.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(height: tokens.spacingSm),
                    Wrap(
                      spacing: tokens.spacingSm,
                      runSpacing: tokens.spacingSm,
                      children: [
                        for (final preset in _ReaderFontPreset.values)
                          ChoiceChip(
                            label: Text(_fontPresetLabel(context, preset)),
                            selected: _fontPreset == preset,
                            onSelected: (_) {
                              setSheetState(() {
                                _fontPreset = preset;
                              });
                              setState(() {
                                _fontPreset = preset;
                              });
                              Prefer.setInt(_fontPrefKey, preset.index);
                            },
                          ),
                      ],
                    ),
                    SizedBox(height: tokens.spacingSm),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    await userSetting.setNovelFontsize(_fontSize);
    await Prefer.setInt(_lineHeightPrefKey, (_lineHeight * 10).round());
  }

  Future<void> _longPressTag(BuildContext context, Tag f) async {
    final l10n = I18n.of(context);
    final chosen = await showAppChoiceDialog<int>(
      context: context,
      title: f.name,
      cancelLabel: l10n.cancel,
      options: [
        AppChoiceOption<int>(
          value: 0,
          label: l10n.ban,
          icon: Icons.block_outlined,
          isDestructive: true,
        ),
        AppChoiceOption<int>(
          value: 2,
          label: l10n.copy,
          icon: Icons.copy_outlined,
        ),
      ],
    );
    if (!context.mounted) return;
    switch (chosen) {
      case 0:
        await muteStore.insertBanTag(
          BanTagPersist(name: f.name, translateName: f.translatedName ?? ''),
        );
        break;
      case 2:
        await Clipboard.setData(ClipboardData(text: f.name));
        AppFeedback.showMessage(
          l10n.copied_to_clipboard,
          context: context.mounted ? context : null,
          duration: const Duration(seconds: 1),
        );
        break;
    }
  }

  Widget buildRow(BuildContext context, Tag f, _ReaderColors colors) {
    final tokens = AppTokens.of(context);
    final labelStyle =
        (_maybeThemeOf(context)?.textTheme.labelSmall ??
                const TextStyle(fontSize: 12))
            .copyWith(color: colors.accent);

    return GestureDetector(
      onLongPress: () => _longPressTag(context, f),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) {
              return NovelResultPage(
                word: f.name,
                translatedName: f.translatedName ?? '',
              );
            },
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: colors.cardSurface,
          borderRadius: BorderRadius.circular(tokens.radiusSm),
        ),
        child: RichText(
          text: TextSpan(
            text: '#${f.name}',
            style: labelStyle,
            children: [
              if (f.translatedName != null && f.translatedName!.isNotEmpty)
                TextSpan(
                  text: ' ${f.translatedName}',
                  style: labelStyle.copyWith(color: colors.mutedForeground),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNumItem(Novel novel, _ReaderColors colors) {
    final l10n = I18n.of(context);
    final textTheme = _maybeThemeOf(context)?.textTheme;
    final labelStyle =
        (textTheme?.bodySmall ?? const TextStyle(fontSize: 12)).copyWith(
          color: colors.mutedForeground,
        );
    final valueStyle = labelStyle.copyWith(
      color: colors.accent,
      fontWeight: FontWeight.w600,
    );

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${l10n.total_bookmark} ', style: labelStyle),
            Text('${novel.totalBookmarks}', style: valueStyle),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${l10n.total_view} ', style: labelStyle),
            Text('${novel.totalView}', style: valueStyle),
          ],
        ),
      ],
    );
  }

  Future<void> _showMessage(BuildContext context) {
    return showAppModalSheet<void>(
      context: context,
      builder: (sheetContext) {
        final l10n = I18n.of(sheetContext);
        final colorScheme = _maybeThemeOf(sheetContext)?.colorScheme;
        final novel = _novelStore.novel!;
        final nav = _novelStore.novelTextResponse?.seriesNavigation;

        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ListTile(
                title: Text(novel.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text(novel.user.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                leading: PainterAvatar(
                  url: novel.user.profileImageUrls.medium,
                  id: novel.user.id,
                  size: const Size(40, 40),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => NovelUsersPage(id: novel.user.id),
                      ),
                    );
                  },
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => NovelUsersPage(id: novel.user.id),
                    ),
                  );
                },
              ),
              Divider(height: 1, color: colorScheme?.outlineVariant),
              AppSectionHeader(title: l10n.pre),
              buildListTile(nav?.prevNovel),
              AppSectionHeader(title: l10n.next),
              buildListTile(nav?.nextNovel),
              Divider(height: 1, color: colorScheme?.outlineVariant),
              if (Platform.isAndroid || Platform.isIOS)
                ListTile(
                  title: Text(l10n.export),
                  leading: const Icon(Icons.folder_zip_outlined),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _export();
                  },
                ),
              ListTile(
                title: Text(l10n.setting),
                leading: const Icon(Icons.text_fields_rounded),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _showSettings(context);
                },
              ),
              Builder(
                builder: (btnContext) {
                  return ListTile(
                    title: Text(l10n.share),
                    leading: const Icon(Icons.share_outlined),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      final box = btnContext.findRenderObject() as RenderBox?;
                      final pos = box != null
                          ? box.localToGlobal(Offset.zero) & box.size
                          : null;
                      final link =
                          'https://www.pixiv.net/novel/show.php?id=${widget.id}';
                      SharePlus.instance.share(
                        ShareParams(text: link, sharePositionOrigin: pos),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Widget buildListTile(PrevNovel? series) {
    if (series == null) {
      return const ListTile(
        enabled: false,
        title: Text('no more'),
      );
    }
    return ListTile(
      title: Text(
        series.title ?? series.contentOrder,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      enabled: series.viewable,
      trailing: series.viewable ? const Icon(Icons.chevron_right) : null,
      onTap: series.viewable
          ? () {
              Navigator.of(context, rootNavigator: true).pushReplacement(
                MaterialPageRoute(
                  builder: (BuildContext context) => NovelViewerPage(
                    id: series.id,
                    novelStore: NovelStore(series.id, null),
                  ),
                ),
              );
            }
          : null,
    );
  }

  Future<void> _export() async {
    if (_novelStore.novelTextResponse == null || _novelStore.novel == null) {
      return;
    }
    if (Platform.isAndroid) {
      final data = _novelStore.novelTextResponse!.text;
      final uri = await SAFPlugin.createFile(
        '${_novelStore.novel!.title.trim().toLegal()}.txt',
        'application/txt',
      );
      if (uri == null) return;
      await SAFPlugin.writeUri(uri, utf8.encode(data));
      AppFeedback.showMessage(
        'export success',
        context: mounted ? context : null,
      );
    } else if (Platform.isIOS) {
      final path = await getApplicationDocumentsDirectory();
      final dirPath = Path.join(path.path, 'novel_export');
      final dir = Directory(dirPath);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final allPath = Path.join(dirPath, 'All');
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
        '${_novelStore.novel!.title.trim().toLegal()}.txt',
      );
      final filePath = Path.join(novelDirPath, '${_novelStore.novel!.id}.txt');
      final resultFile = File(filePath);
      final data = _novelStore.novelTextResponse!.text;
      resultFile.writeAsStringSync(data);
      File(fileInAllPath).writeAsStringSync(data);
      LPrinter.d('path: $filePath');
      AppFeedback.showMessage(
        'export $filePath',
        context: mounted ? context : null,
      );
    }
  }
}
