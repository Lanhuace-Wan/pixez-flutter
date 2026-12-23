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

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/novel_paginator.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/eink_epd_service.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

Future<T?> _showSafeNovelSheet<T>({
  required BuildContext hostContext,
  required WidgetBuilder builder,
  bool isEInk = false,
}) {
  final disableAnimations =
      isEInk ||
      userSetting.isEInkMode ||
      userSetting.disableAnimations ||
      (MediaQuery.maybeDisableAnimationsOf(hostContext) ?? false);
  final navContext = Navigator.of(hostContext).context;
  final navHasMaterialL10n =
      Localizations.of<MaterialLocalizations>(
        navContext,
        MaterialLocalizations,
      ) !=
      null;

  if (navHasMaterialL10n) {
    return showAppModalSheet<T>(
      context: hostContext,
      builder: (sheetContext) => ensureMaterialViewerContext(
        sheetContext,
        Builder(builder: builder),
        hintContext: hostContext,
      ),
    );
  }

  return showGeneralDialog<T>(
    context: hostContext,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.black54,
    transitionDuration: disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 220),
    transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
      if (disableAnimations) {
        return child;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.0, 0.16),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
    pageBuilder: (sheetContext, _, _) => ensureMaterialViewerContext(
      sheetContext,
      Builder(
        builder: (materialContext) {
          final theme = Theme.of(materialContext);
          final colorScheme = theme.colorScheme;
          final tokens = AppTokens.of(materialContext);
          return SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Material(
                  color: colorScheme.surfaceContainerLow,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(tokens.radiusXl),
                    ),
                    side: userSetting.isEInkMode
                        ? BorderSide(color: colorScheme.outline, width: 1)
                        : BorderSide.none,
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Container(
                            width: 32,
                            height: 4,
                            decoration: BoxDecoration(
                              color: colorScheme.onSurfaceVariant.withValues(
                                alpha: 0.4,
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        Flexible(child: builder(materialContext)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
      hintContext: hostContext,
    ),
  );
}

String _sheetPrevLabel(AppLocalizations? l10n) {
  final raw = l10n?.pre;
  if (raw == null || raw.isEmpty || raw == 'Pre') return 'Previous';
  return raw;
}

String _surfacePresetLabel(
  BuildContext context,
  ReaderSurfacePreset preset,
) {
  final l10n = AppLocalizations.of(context);
  return switch (preset) {
    ReaderSurfacePreset.system => l10n?.default_title ?? 'Default',
    ReaderSurfacePreset.sepia => l10n?.novel_reader_surface_sepia ?? 'Sepia',
    ReaderSurfacePreset.sage => l10n?.novel_reader_surface_sage ?? 'Sage',
    ReaderSurfacePreset.softDark => l10n?.dark ?? 'Dark',
    ReaderSurfacePreset.amoled => l10n?.novel_reader_surface_amoled ?? 'AMOLED',
  };
}

Widget _surfacePresetSwatch(
  BuildContext context,
  ReaderSurfacePreset preset,
) {
  final resolved = NovelReaderPalette.resolve(context, preset);
  return Container(
    width: 14,
    height: 14,
    decoration: BoxDecoration(
      color: resolved.background,
      shape: BoxShape.circle,
      border: Border.all(
        color: resolved.foreground.withValues(alpha: 0.45),
        width: 1.0,
      ),
    ),
  );
}

String _fontPresetLabel(BuildContext context, ReaderFontPreset preset) {
  final l10n = AppLocalizations.of(context);
  return switch (preset) {
    ReaderFontPreset.system => l10n?.default_title ?? 'Default',
    ReaderFontPreset.serif => l10n?.novel_reader_font_serif ?? 'Serif',
    ReaderFontPreset.monospace => l10n?.novel_reader_font_mono ?? 'Mono',
  };
}

/// MD3 Baseline reader settings modal bottom sheet.
Future<void> showNovelSettingsSheet({
  required BuildContext hostContext,
  required NovelReaderSettings initialSettings,
  required ValueChanged<NovelReaderSettings> onSettingsChanged,
}) async {
  var current = initialSettings;
  double? previewFontSize;
  double? previewLineHeight;
  Timer? fontSizeDebounce;
  Timer? lineHeightDebounce;

  await _showSafeNovelSheet<void>(
    hostContext: hostContext,
    isEInk: initialSettings.isEInkMode || userSetting.isEInkMode,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final theme = Theme.of(context);
          final colorScheme = theme.colorScheme;
          final textTheme = theme.textTheme;
          final tokens = AppTokens.of(context);
          final l10n = AppLocalizations.of(context);

          void updateSettings(NovelReaderSettings next) {
            setSheetState(() {
              current = next;
            });
            onSettingsChanged(next);
          }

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
                    l10n?.setting ?? 'Settings',
                    style: textTheme.titleMedium,
                  ),
                  SizedBox(height: tokens.spacingMd),
                  Text(
                    l10n?.novel_reader_reading_mode ?? 'Reading Mode',
                    style: textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: tokens.spacingSm),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<NovelReadingMode>(
                      segments: [
                        ButtonSegment<NovelReadingMode>(
                          value: NovelReadingMode.scroll,
                          icon: const Icon(Icons.view_day_outlined),
                          label: Text(l10n?.novel_reader_mode_scroll ?? 'Scroll'),
                        ),
                        ButtonSegment<NovelReadingMode>(
                          value: NovelReadingMode.paged,
                          icon: const Icon(Icons.auto_stories_outlined),
                          label: Text(l10n?.novel_reader_mode_paged ?? 'Paged'),
                        ),
                      ],
                      selected: <NovelReadingMode>{current.readingMode},
                      onSelectionChanged: (selection) {
                        if (selection.isEmpty) return;
                        final mode = selection.first;
                        updateSettings(current.copyWith(readingMode: mode));
                        NovelReaderPrefs.saveReadingMode(mode);
                      },
                    ),
                  ),
                  () {
                    final disableSizeAnimation =
                        current.isEInkMode ||
                        userSetting.isEInkMode ||
                        userSetting.disableAnimations ||
                        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
                    final Widget pagedSection =
                        current.readingMode == NovelReadingMode.paged
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(height: tokens.spacingMd),
                              Text(
                                l10n?.novel_reader_page_turn ?? 'Page Turn',
                                style: textTheme.labelLarge?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              SizedBox(height: tokens.spacingSm),
                              SizedBox(
                                width: double.infinity,
                                child: SegmentedButton<NovelPageTransitionMode>(
                                  segments: [
                                    ButtonSegment<NovelPageTransitionMode>(
                                      value: NovelPageTransitionMode.curl,
                                      label: Text(
                                        l10n?.novel_reader_transition_curl ??
                                            'Curl',
                                      ),
                                    ),
                                    ButtonSegment<NovelPageTransitionMode>(
                                      value: NovelPageTransitionMode.slide,
                                      label: Text(
                                        l10n?.novel_reader_transition_slide ??
                                            'Slide',
                                      ),
                                    ),
                                    ButtonSegment<NovelPageTransitionMode>(
                                      value: NovelPageTransitionMode.eInk,
                                      label: Text(
                                        l10n?.novel_reader_transition_eink ??
                                            'E-Ink',
                                      ),
                                    ),
                                  ],
                                  selected: <NovelPageTransitionMode>{
                                    current.pageTransition,
                                  },
                                  onSelectionChanged: (selection) {
                                    if (selection.isEmpty) return;
                                    final transition = selection.first;
                                    final lastAnimated =
                                        transition ==
                                            NovelPageTransitionMode.eInk
                                        ? current.lastAnimatedTransition
                                        : transition;
                                    updateSettings(
                                      current.copyWith(
                                        pageTransition: transition,
                                        lastAnimatedTransition: lastAnimated,
                                      ),
                                    );
                                    NovelReaderPrefs.savePageTransition(
                                      transition,
                                    );
                                  },
                                ),
                              ),
                              SizedBox(height: tokens.spacingXs),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  l10n?.novel_reader_eink_low_refresh ??
                                      'E-Ink low-refresh',
                                ),
                                subtitle: Text(
                                  l10n?.novel_reader_eink_low_refresh_subtitle ??
                                      'Disable page turn & overlay animations',
                                ),
                                value: current.isEInkMode,
                                onChanged: (enabled) {
                                  final targetTransition = enabled
                                      ? NovelPageTransitionMode.eInk
                                      : NovelReaderPrefs
                                            .loadLastAnimatedTransition();
                                  final lastAnimated = enabled
                                      ? current.lastAnimatedTransition
                                      : targetTransition;
                                  updateSettings(
                                    current.copyWith(
                                      pageTransition: targetTransition,
                                      lastAnimatedTransition: lastAnimated,
                                    ),
                                  );
                                  NovelReaderPrefs.savePageTransition(
                                    targetTransition,
                                  );
                                },
                              ),
                              SizedBox(height: tokens.spacingSm),
                              Text(
                                l10n?.novel_reader_spread_layout ??
                                    'Spread Layout',
                                style: textTheme.labelLarge?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              SizedBox(height: tokens.spacingSm),
                              SizedBox(
                                width: double.infinity,
                                child: SegmentedButton<NovelSpreadLayoutMode>(
                                  segments: [
                                    ButtonSegment<NovelSpreadLayoutMode>(
                                      value: NovelSpreadLayoutMode.auto,
                                      label: Text(
                                        l10n?.novel_reader_spread_auto ??
                                            'Auto',
                                      ),
                                    ),
                                    ButtonSegment<NovelSpreadLayoutMode>(
                                      value: NovelSpreadLayoutMode.single,
                                      label: Text(
                                        l10n?.novel_reader_spread_single ??
                                            'Single',
                                      ),
                                    ),
                                    ButtonSegment<NovelSpreadLayoutMode>(
                                      value: NovelSpreadLayoutMode.spread,
                                      label: Text(
                                        l10n?.novel_reader_spread_two_page ??
                                            'Two-Page',
                                      ),
                                    ),
                                  ],
                                  selected: <NovelSpreadLayoutMode>{
                                    current.spreadLayout,
                                  },
                                  onSelectionChanged: (selection) {
                                    if (selection.isEmpty) return;
                                    final layoutMode = selection.first;
                                    updateSettings(
                                      current.copyWith(
                                        spreadLayout: layoutMode,
                                      ),
                                    );
                                    NovelReaderPrefs.saveSpreadLayout(
                                      layoutMode,
                                    );
                                  },
                                ),
                              ),
                            ],
                          )
                        : const SizedBox(width: double.infinity);
                    if (disableSizeAnimation) {
                      return pagedSection;
                    }
                    return AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: pagedSection,
                    );
                  }(),
                  SizedBox(height: tokens.spacingMd),
                  () {
                    final deferCommit =
                        current.isEInkMode ||
                        userSetting.isEInkMode ||
                        userSetting.disableAnimations;
                    final displayFontSize =
                        (previewFontSize ?? current.fontSize).clamp(12.0, 32.0);
                    return Row(
                      children: [
                        Icon(
                          Icons.format_size,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        SizedBox(width: tokens.spacingSm),
                        Text(
                          '${displayFontSize.round()} pt',
                          style: textTheme.labelLarge,
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          icon: const Icon(Icons.remove, size: 18),
                          onPressed: displayFontSize <= 12.0
                              ? null
                              : () {
                                  final nextVal =
                                      (displayFontSize.roundToDouble() - 1.0)
                                          .clamp(12.0, 32.0);
                                  fontSizeDebounce?.cancel();
                                  previewFontSize = null;
                                  updateSettings(
                                    current.copyWith(fontSize: nextVal),
                                  );
                                  NovelReaderPrefs.saveFontSize(nextVal);
                                },
                        ),
                        Expanded(
                          child: Slider(
                            min: 12.0,
                            max: 32.0,
                            divisions: 20,
                            label: '${displayFontSize.round()}',
                            value: displayFontSize,
                            onChanged: (v) {
                              if (deferCommit) {
                                fontSizeDebounce?.cancel();
                                setSheetState(() {
                                  previewFontSize = v;
                                });
                              } else {
                                setSheetState(() {
                                  previewFontSize = v;
                                });
                                fontSizeDebounce?.cancel();
                                fontSizeDebounce = Timer(
                                  const Duration(milliseconds: 120),
                                  () {
                                    if (!context.mounted) return;
                                    final target = previewFontSize ?? v;
                                    setSheetState(() {
                                      previewFontSize = null;
                                      current = current.copyWith(
                                        fontSize: target,
                                      );
                                    });
                                    onSettingsChanged(current);
                                  },
                                );
                              }
                            },
                            onChangeEnd: (v) {
                              fontSizeDebounce?.cancel();
                              previewFontSize = null;
                              if (current.fontSize != v) {
                                updateSettings(current.copyWith(fontSize: v));
                              } else {
                                setSheetState(() {});
                              }
                              NovelReaderPrefs.saveFontSize(v);
                            },
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          onPressed: displayFontSize >= 32.0
                              ? null
                              : () {
                                  final nextVal =
                                      (displayFontSize.roundToDouble() + 1.0)
                                          .clamp(12.0, 32.0);
                                  fontSizeDebounce?.cancel();
                                  previewFontSize = null;
                                  updateSettings(
                                    current.copyWith(fontSize: nextVal),
                                  );
                                  NovelReaderPrefs.saveFontSize(nextVal);
                                },
                        ),
                      ],
                    );
                  }(),
                  () {
                    final deferCommit =
                        current.isEInkMode ||
                        userSetting.isEInkMode ||
                        userSetting.disableAnimations;
                    final displayLineHeight =
                        (previewLineHeight ?? current.lineHeight).clamp(
                          1.2,
                          2.4,
                        );
                    return Row(
                      children: [
                        Icon(
                          Icons.format_line_spacing,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        SizedBox(width: tokens.spacingSm),
                        Text(
                          '${displayLineHeight.toStringAsFixed(1)}×',
                          style: textTheme.labelLarge,
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          icon: const Icon(Icons.remove, size: 18),
                          onPressed: displayLineHeight <= 1.2 + 0.001
                              ? null
                              : () {
                                  final nextVal =
                                      (((displayLineHeight * 10).round() - 1) /
                                              10.0)
                                          .clamp(1.2, 2.4);
                                  lineHeightDebounce?.cancel();
                                  previewLineHeight = null;
                                  updateSettings(
                                    current.copyWith(lineHeight: nextVal),
                                  );
                                  NovelReaderPrefs.saveLineHeight(nextVal);
                                },
                        ),
                        Expanded(
                          child: Slider(
                            min: 1.2,
                            max: 2.4,
                            divisions: 12,
                            label: displayLineHeight.toStringAsFixed(1),
                            value: displayLineHeight,
                            onChanged: (v) {
                              final rounded = (v * 10).round() / 10.0;
                              if (deferCommit) {
                                lineHeightDebounce?.cancel();
                                setSheetState(() {
                                  previewLineHeight = rounded;
                                });
                              } else {
                                setSheetState(() {
                                  previewLineHeight = rounded;
                                });
                                lineHeightDebounce?.cancel();
                                lineHeightDebounce = Timer(
                                  const Duration(milliseconds: 120),
                                  () {
                                    if (!context.mounted) return;
                                    final target =
                                        previewLineHeight ?? rounded;
                                    setSheetState(() {
                                      previewLineHeight = null;
                                      current = current.copyWith(
                                        lineHeight: target,
                                      );
                                    });
                                    onSettingsChanged(current);
                                  },
                                );
                              }
                            },
                            onChangeEnd: (v) {
                              final rounded = (v * 10).round() / 10.0;
                              lineHeightDebounce?.cancel();
                              previewLineHeight = null;
                              if (current.lineHeight != rounded) {
                                updateSettings(
                                  current.copyWith(lineHeight: rounded),
                                );
                              } else {
                                setSheetState(() {});
                              }
                              NovelReaderPrefs.saveLineHeight(rounded);
                            },
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          onPressed: displayLineHeight >= 2.4 - 0.001
                              ? null
                              : () {
                                  final nextVal =
                                      (((displayLineHeight * 10).round() + 1) /
                                              10.0)
                                          .clamp(1.2, 2.4);
                                  lineHeightDebounce?.cancel();
                                  previewLineHeight = null;
                                  updateSettings(
                                    current.copyWith(lineHeight: nextVal),
                                  );
                                  NovelReaderPrefs.saveLineHeight(nextVal);
                                },
                        ),
                      ],
                    );
                  }(),
                  SizedBox(height: tokens.spacingMd),
                  Text(
                    l10n?.theme ?? 'Theme',
                    style: textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: tokens.spacingSm),
                  Wrap(
                    spacing: tokens.spacingSm,
                    runSpacing: tokens.spacingSm,
                    children: [
                      for (final preset in ReaderSurfacePreset.values)
                        ChoiceChip(
                          showCheckmark: false,
                          avatar: _surfacePresetSwatch(context, preset),
                          label: Text(_surfacePresetLabel(context, preset)),
                          selected: current.surfacePreset == preset,
                          onSelected: (_) {
                            HapticUtil.selectionClick();
                            updateSettings(
                              current.copyWith(surfacePreset: preset),
                            );
                            NovelReaderPrefs.saveSurfacePreset(preset);
                          },
                        ),
                    ],
                  ),
                  SizedBox(height: tokens.spacingMd),
                  Text(
                    l10n?.novel_reader_font ?? 'Font',
                    style: textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: tokens.spacingSm),
                  Wrap(
                    spacing: tokens.spacingSm,
                    runSpacing: tokens.spacingSm,
                    children: [
                      for (final preset in ReaderFontPreset.values)
                        ChoiceChip(
                          label: Text(_fontPresetLabel(context, preset)),
                          selected: current.fontPreset == preset,
                          onSelected: (_) {
                            HapticUtil.selectionClick();
                            updateSettings(
                              current.copyWith(fontPreset: preset),
                            );
                            NovelReaderPrefs.saveFontPreset(preset);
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

  fontSizeDebounce?.cancel();
  lineHeightDebounce?.cancel();

  await NovelReaderPrefs.saveFontSize(current.fontSize);
  await NovelReaderPrefs.saveLineHeight(current.lineHeight);
}

/// MD3 Baseline table-of-contents / chapters modal bottom sheet for Paged mode.
Future<void> showNovelChaptersSheet({
  required BuildContext hostContext,
  required NovelPaginationResult pagination,
  required int currentPageIndex,
  required ValueChanged<int> onSelectPage,
  SeriesNavigation? seriesNavigation,
  ValueChanged<PrevNovel>? onOpenChapter,
  bool isEInk = false,
}) async {
  final totalPages = pagination.pages.length;
  if (totalPages == 0) return;

  final endPageIndex = totalPages - 1;
  int? activeChapterPageIndex;
  if (currentPageIndex > 0 && currentPageIndex < endPageIndex) {
    for (final chapter in pagination.chapters) {
      if (chapter.pageIndex <= currentPageIndex) {
        activeChapterPageIndex = chapter.pageIndex;
      } else {
        break;
      }
    }
  }

  final prevChapter = seriesNavigation?.prevNovel;
  final nextChapter = seriesNavigation?.nextNovel;
  final hasSeriesChapters =
      onOpenChapter != null && (prevChapter != null || nextChapter != null);

  await _showSafeNovelSheet<void>(
    hostContext: hostContext,
    isEInk: isEInk,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final colorScheme = theme.colorScheme;
      final tokens = AppTokens.of(sheetContext);
      final l10n = AppLocalizations.of(sheetContext);
      final maxSheetHeight = MediaQuery.sizeOf(sheetContext).height * 0.65;

      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasSeriesChapters) ...[
                AppSectionHeader(
                  title:
                      '${_sheetPrevLabel(l10n)} / ${l10n?.next ?? 'Next'}',
                ),
                if (prevChapter != null)
                  ListTile(
                    leading: const Icon(Icons.skip_previous_outlined),
                    title: Text(
                      prevChapter.title ?? prevChapter.contentOrder,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(_sheetPrevLabel(l10n)),
                    enabled: prevChapter.viewable,
                    onTap: prevChapter.viewable
                        ? () {
                            Navigator.of(sheetContext).pop();
                            onOpenChapter(prevChapter);
                          }
                        : null,
                  ),
                if (nextChapter != null)
                  ListTile(
                    leading: const Icon(Icons.skip_next_outlined),
                    title: Text(
                      nextChapter.title ?? nextChapter.contentOrder,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(l10n?.next ?? 'Next'),
                    enabled: nextChapter.viewable,
                    onTap: nextChapter.viewable
                        ? () {
                            Navigator.of(sheetContext).pop();
                            onOpenChapter(nextChapter);
                          }
                        : null,
                  ),
                Divider(height: 1, color: colorScheme.outlineVariant),
              ],
              AppSectionHeader(
                title: l10n?.novel_reader_chapters ?? 'Chapters',
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: tokens.spacingSm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusMd),
                      ),
                      leading: const Icon(Icons.menu_book_outlined),
                      title: Text(l10n?.novel_reader_cover ?? 'Cover'),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: currentPageIndex == 0
                              ? colorScheme.primary.withValues(alpha: 0.14)
                              : colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(
                            tokens.radiusFull,
                          ),
                        ),
                        child: Text(
                          '1',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: currentPageIndex == 0
                                ? colorScheme.onSecondaryContainer
                                : colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      selected: currentPageIndex == 0,
                      selectedTileColor: colorScheme.secondaryContainer,
                      selectedColor: colorScheme.onSecondaryContainer,
                      onTap: () {
                        HapticUtil.selectionClick();
                        Navigator.of(sheetContext).pop();
                        onSelectPage(0);
                      },
                    ),
                    for (final chapter in pagination.chapters)
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(tokens.radiusMd),
                        ),
                        leading: Icon(
                          activeChapterPageIndex == chapter.pageIndex
                              ? Icons.bookmark
                              : Icons.bookmark_outline,
                        ),
                        title: Text(
                          chapter.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: activeChapterPageIndex == chapter.pageIndex
                                ? colorScheme.primary.withValues(alpha: 0.14)
                                : colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(
                              tokens.radiusFull,
                            ),
                          ),
                          child: Text(
                            '${chapter.pageIndex + 1}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: activeChapterPageIndex == chapter.pageIndex
                                  ? colorScheme.onSecondaryContainer
                                  : colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        selected: activeChapterPageIndex == chapter.pageIndex,
                        selectedTileColor: colorScheme.secondaryContainer,
                        selectedColor: colorScheme.onSecondaryContainer,
                        onTap: () {
                          HapticUtil.selectionClick();
                          Navigator.of(sheetContext).pop();
                          onSelectPage(chapter.pageIndex);
                        },
                      ),
                    if (endPageIndex > 0)
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(tokens.radiusMd),
                        ),
                        leading: const Icon(Icons.flag_outlined),
                        title: Text(
                          l10n?.novel_reader_end_series_nav ??
                              'End / Series Navigation',
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: currentPageIndex == endPageIndex
                                ? colorScheme.primary.withValues(alpha: 0.14)
                                : colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(
                              tokens.radiusFull,
                            ),
                          ),
                          child: Text(
                            '${endPageIndex + 1}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: currentPageIndex == endPageIndex
                                  ? colorScheme.onSecondaryContainer
                                  : colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        selected: currentPageIndex == endPageIndex,
                        selectedTileColor: colorScheme.secondaryContainer,
                        selectedColor: colorScheme.onSecondaryContainer,
                        onTap: () {
                          HapticUtil.selectionClick();
                          Navigator.of(sheetContext).pop();
                          onSelectPage(endPageIndex);
                        },
                      ),
                  ],
                ),
              ),
              SizedBox(height: tokens.spacingSm),
            ],
          ),
        ),
      );
    },
  );
}

/// MD3 Baseline "More" actions modal bottom sheet.
Future<void> showNovelMoreSheet({
  required BuildContext hostContext,
  required int novelId,
  required Novel novel,
  required SeriesNavigation? seriesNavigation,
  required bool positionBooked,
  int? markerPage,
  required VoidCallback onToggleBookPosition,
  required VoidCallback onOpenSettings,
  required VoidCallback onExport,
  required ValueChanged<PrevNovel> onOpenChapter,
  NovelReadingMode? readingMode,
  VoidCallback? onToggleReadingMode,
  bool isEInk = false,
}) async {
  await _showSafeNovelSheet<void>(
    hostContext: hostContext,
    isEInk: isEInk,
    builder: (sheetContext) {
      final l10n = AppLocalizations.of(sheetContext);
      final colorScheme = Theme.of(sheetContext).colorScheme;
      final tokens = AppTokens.of(sheetContext);

      void openAuthor() {
        Navigator.of(sheetContext).pop();
        Leader.push(
          hostContext,
          NovelUsersPage(id: novel.user.id),
          icon: const Icon(Icons.person_outline),
          title: Text(novel.user.name),
        );
      }

      Widget buildChapterTile(PrevNovel? chapter) {
        if (chapter == null) {
          return ListTile(
            enabled: false,
            title: Text(l10n?.no_more ?? 'no more'),
          );
        }
        return ListTile(
          title: Text(
            chapter.title ?? chapter.contentOrder,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          enabled: chapter.viewable,
          trailing: chapter.viewable ? const Icon(Icons.chevron_right) : null,
          onTap: chapter.viewable
              ? () {
                  Navigator.of(sheetContext).pop();
                  onOpenChapter(chapter);
                }
              : null,
        );
      }

      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Group 1: Novel info + Heart collection + Reading bookmark
            ListTile(
              title: Text(
                novel.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                novel.user.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              leading: PainterAvatar(
                url: novel.user.profileImageUrls.medium,
                id: novel.user.id,
                size: const Size(40, 40),
                onTap: openAuthor,
              ),
              trailing: NovelBookmarkButton(novel: novel, animate: !isEInk),
              onTap: openAuthor,
            ),
            ListTile(
              title: Text(
                positionBooked
                    ? (l10n?.novel_reader_remove_bookmark_position ??
                          'Remove reading bookmark')
                    : (l10n?.novel_reader_bookmark_position ??
                          'Bookmark reading position'),
              ),
              subtitle: (positionBooked && markerPage != null)
                  ? Text(
                      l10n?.novel_marker_page(markerPage) ??
                          'Bookmark · Page $markerPage',
                    )
                  : null,
              leading: Icon(
                positionBooked ? Icons.bookmark : Icons.bookmark_border,
                color: positionBooked ? colorScheme.primary : null,
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onToggleBookPosition();
              },
            ),
            Divider(height: 1, color: colorScheme.outlineVariant),
            // Group 2: Series chapter switching
            AppSectionHeader(title: _sheetPrevLabel(l10n)),
            buildChapterTile(seriesNavigation?.prevNovel),
            AppSectionHeader(title: l10n?.next ?? 'Next'),
            buildChapterTile(seriesNavigation?.nextNovel),
            Divider(height: 1, color: colorScheme.outlineVariant),
            // Group 3: Reading mode & settings
            if (readingMode != null && onToggleReadingMode != null)
              ListTile(
                title: Text(
                  readingMode == NovelReadingMode.paged
                      ? (l10n?.novel_reader_scroll_mode ?? 'Scroll mode')
                      : (l10n?.novel_reader_paged_mode ?? 'Paged mode'),
                ),
                leading: Icon(
                  readingMode == NovelReadingMode.paged
                      ? Icons.view_day_outlined
                      : Icons.auto_stories_outlined,
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  onToggleReadingMode();
                },
              ),
            ListTile(
              title: Text(l10n?.setting ?? 'Settings'),
              leading: const Icon(Icons.text_fields_rounded),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onOpenSettings();
              },
            ),
            if (userSetting.isEInkMode)
              ListTile(
                title: Text(
                  l10n?.eink_manual_full_refresh ??
                      'Full refresh (clear ghosting)',
                ),
                leading: const Icon(Icons.refresh_rounded),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(EinkEpdService.instance.refreshFull());
                },
              ),
            Divider(height: 1, color: colorScheme.outlineVariant),
            // Group 4: Export & Share utilities
            if (Platform.isAndroid || Platform.isIOS)
              ListTile(
                title: Text(l10n?.export ?? 'Export'),
                leading: const Icon(Icons.folder_zip_outlined),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  onExport();
                },
              ),
            Builder(
              builder: (btnContext) {
                return ListTile(
                  title: Text(l10n?.share ?? 'Share'),
                  leading: const Icon(Icons.share_outlined),
                  onTap: () {
                    final box = btnContext.findRenderObject() as RenderBox?;
                    final pos = box != null
                        ? box.localToGlobal(Offset.zero) & box.size
                        : null;
                    Navigator.of(sheetContext).pop();
                    final link = 'https://www.pixiv.net/novel/show.php?id=$novelId';
                    SharePlus.instance.share(
                      ShareParams(text: link, sharePositionOrigin: pos),
                    );
                  },
                );
              },
            ),
            SizedBox(height: tokens.spacingSm),
          ],
        ),
      );
    },
  );
}
