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

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/novel_persist.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_container_transform.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/utils/haptic_util.dart';

/// Reusable MD3 Baseline novel history list and empty state without an outer
/// [Scaffold] or [AppBar], designed for embedding inside unified `HistoryPage`
/// tabs as well as standalone [NovelHistory].
///
/// Fluent-safe: guards Material [Theme] ancestor lookup and uses [AppTokens.of]
/// so it renders safely even without a Material [Theme] ancestor.
class NovelHistoryBody extends StatefulWidget {
  const NovelHistoryBody({super.key, this.autoFetch = true});

  /// Fetches persisted history from SQLite on mount. Tests may set this to
  /// `false` when pre-seeding `novelHistoryStore.data` directly.
  final bool autoFetch;

  @override
  State<NovelHistoryBody> createState() => _NovelHistoryBodyState();
}

class _NovelHistoryBodyState extends State<NovelHistoryBody> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    if (widget.autoFetch) {
      _loadHistory();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      await novelHistoryStore.fetch();
    } catch (_) {}
  }

  Future<void> _deleteItem(
    BuildContext context,
    NovelPersist novel, {
    required bool hasMaterial,
  }) async {
    if (!hasMaterial) {
      HapticUtil.selectionClick();
      await novelHistoryStore.delete(novel.novelId);
      return;
    }
    HapticUtil.heavy();
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        final dl10n = AppLocalizations.of(dialogContext);
        return AlertDialog(
          title: Text('${dl10n?.delete ?? l10n?.delete ?? 'Delete'}?'),
          content: Text(
            novel.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          actions: <Widget>[
            TextButton(
              child: Text(dl10n?.cancel ?? 'Cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            FilledButton(
              child: Text(dl10n?.ok ?? 'OK'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await novelHistoryStore.delete(novel.novelId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final candidateTheme = Theme.of(context);
    final theme = candidateTheme.extension<AppTokens>() != null
        ? candidateTheme
        : null;
    final hasMaterial =
        theme != null &&
        Localizations.of<MaterialLocalizations>(
              context,
              MaterialLocalizations,
            ) !=
            null;
    final colorScheme = theme?.colorScheme;
    final textTheme = theme?.textTheme;
    final tokens = AppTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final isDark =
        (theme?.brightness ?? MediaQuery.maybePlatformBrightnessOf(context)) ==
        Brightness.dark;

    final cardColor =
        colorScheme?.surfaceContainerLow ??
        (isDark ? const Color(0xFF1D1B20) : const Color(0xFFF7F2FA));
    final placeholderColor =
        colorScheme?.surfaceContainerHighest ??
        (isDark ? const Color(0xFF36343B) : const Color(0xFFE6E0E9));
    final onSurface =
        colorScheme?.onSurface ??
        (isDark ? const Color(0xFFE6E0E9) : const Color(0xFF1D1B20));
    final onSurfaceVariant =
        colorScheme?.onSurfaceVariant ??
        (isDark ? const Color(0xFFCAC4D0) : const Color(0xFF49454F));
    final authorColor =
        colorScheme?.primary ??
        (isDark ? const Color(0xFFD0BCFF) : const Color(0xFF6750A4));

    return Observer(
      builder: (_) {
        final allItems = novelHistoryStore.data;
        final query = _searchQuery.trim().toLowerCase();
        final items = query.isEmpty
            ? allItems
            : allItems
                  .where(
                    (n) =>
                        n.title.toLowerCase().contains(query) ||
                        n.userName.toLowerCase().contains(query),
                  )
                  .toList(growable: false);

        final Widget content = items.isEmpty
            ? AppEmptyState(
                icon: Icons.menu_book_outlined,
                title: l10n?.novel_history ?? 'Novel history',
                subtitle: query.isNotEmpty
                    ? (l10n?.no_result ?? 'No results')
                    : l10n?.history_record,
              )
            : buildResponsiveNovelListView(
                itemCount: items.length,
                tokens: tokens,
                itemBuilder: (context, index, isGrid) {
                  final NovelPersist novel = items[index];
                  final bool useContainerTransform =
                      hasMaterial && !Leader.isFluent;
                  final bool hasCover = novel.pictureUrl.isNotEmpty;
                  final String coverHeroTag =
                      'novel_history_cover_${novel.novelId}_${index}_${identityHashCode(this)}';
                  final outlineVariant =
                      colorScheme?.outlineVariant ??
                      (isDark
                          ? const Color(0xFF8C8C8C)
                          : const Color(0xFF757575));
                  final showEInkBorder =
                      userSetting.isEInkMode ||
                      (theme?.cardTheme.shape is RoundedRectangleBorder &&
                          (theme!.cardTheme.shape! as RoundedRectangleBorder)
                                  .side !=
                              BorderSide.none);

                  Widget buildHistoryCard(
                    BuildContext cardCtx,
                    VoidCallback onCardTap,
                  ) {
                    final bool hideStaticCover =
                        Md3ContainerTransformScope.isFadingClosedCopyOf(
                          cardCtx,
                        );
                    return Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      color: cardColor,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusMd),
                        side: showEInkBorder
                            ? BorderSide(color: outlineVariant, width: 1)
                            : BorderSide.none,
                      ),
                      child: InkWell(
                        onTap: onCardTap,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: tokens.spacingMd,
                            vertical: tokens.spacingSm + 2,
                          ),
                          child: Row(
                            children: [
                              if (hasCover) ...[
                                Visibility(
                                  visible: !hideStaticCover,
                                  maintainSize: true,
                                  maintainAnimation: true,
                                  maintainState: true,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      tokens.radiusSm,
                                    ),
                                    child: ColoredBox(
                                      color: placeholderColor,
                                      child: SizedBox(
                                        width: 48,
                                        height: 66,
                                        child: Md3SharedElement(
                                          tag: useContainerTransform
                                              ? coverHeroTag
                                              : null,
                                          closedRadius: tokens.radiusSm,
                                          openRadius: tokens.radiusMd,
                                          child: PixivImage(
                                            novel.pictureUrl,
                                            width: 48,
                                            height: 66,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: tokens.spacingMd),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      novel.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          (textTheme?.titleMedium ??
                                                  const TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w500,
                                                  ))
                                              .copyWith(
                                                color: onSurface,
                                                height: 1.25,
                                              ),
                                    ),
                                    SizedBox(height: tokens.spacingXs),
                                    GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: novel.userId > 0
                                          ? () {
                                              HapticUtil.selectionClick();
                                              Leader.push(
                                                context,
                                                UsersPage(
                                                  id: novel.userId,
                                                  initialWorkType: 'novel',
                                                ),
                                                icon: const Icon(
                                                  Icons.person_outline,
                                                ),
                                                title: Text(novel.userName),
                                              );
                                            }
                                          : null,
                                      child: Text(
                                        novel.userName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            (textTheme?.bodySmall ??
                                                    const TextStyle(
                                                      fontSize: 12,
                                                    ))
                                                .copyWith(
                                                  color: novel.userId > 0
                                                      ? authorColor
                                                      : onSurfaceVariant,
                                                  fontWeight: novel.userId > 0
                                                      ? FontWeight.w500
                                                      : null,
                                                ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(width: tokens.spacingXs),
                              IconButton(
                                tooltip: l10n?.delete ?? 'Delete',
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: onSurfaceVariant,
                                ),
                                onPressed: () => _deleteItem(
                                  context,
                                  novel,
                                  hasMaterial: hasMaterial,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  final EdgeInsets itemPadding = isGrid
                      ? EdgeInsets.zero
                      : EdgeInsets.symmetric(
                          horizontal: tokens.spacingMd,
                          vertical: tokens.spacingXs,
                        );

                  if (!useContainerTransform) {
                    return Padding(
                      padding: itemPadding,
                      child: buildHistoryCard(context, () {
                        HapticUtil.selectionClick();
                        Leader.push(
                          context,
                          NovelViewerPage(
                            id: novel.novelId,
                            initialTitle: novel.title,
                          ),
                          icon: const Icon(Icons.menu_book_outlined),
                          title: Text(novel.title),
                        );
                      }),
                    );
                  }

                  return Padding(
                    padding: itemPadding,
                    child: Md3OpenContainer(
                      closedRadius: tokens.radiusMd,
                      closedColor: cardColor,
                      openColor: NovelReaderPalette.resolve(
                        context,
                        NovelReaderPrefs.loadSurfacePreset(),
                      ).background,
                      closedBuilder: (closedCtx, open) =>
                          buildHistoryCard(closedCtx, () {
                            HapticUtil.selectionClick();
                            open();
                          }),
                      openBuilder: (_) => NovelViewerPage(
                        id: novel.novelId,
                        initialTitle: novel.title,
                        coverHeroTag: hasCover ? coverHeroTag : null,
                      ),
                    ),
                  );
                },
              );

        if (!hasMaterial) {
          return content;
        }

        return Column(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme?.surface,
                border: Border(
                  bottom: BorderSide(
                    color: (colorScheme?.outlineVariant ?? const Color(0xFF757575))
                        .withValues(alpha: userSetting.isEInkMode ? 1.0 : 0.45),
                  ),
                ),
              ),
              child: AppReadableContainer(
                maxWidth: 720,
                padding: EdgeInsets.symmetric(
                  horizontal: tokens.spacingLg,
                  vertical: tokens.spacingSm,
                ),
                child: SizedBox(
                  height: 44,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    style: textTheme?.bodyMedium?.copyWith(color: onSurface),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search, size: 20),
                      hintText: l10n?.search_word_hint ?? 'Search',
                      isDense: true,
                      filled: true,
                      fillColor: colorScheme?.surfaceContainerHigh,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: tokens.spacingMd,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusFull),
                        borderSide: userSetting.isEInkMode
                            ? BorderSide(
                                color: colorScheme?.outline ?? onSurface,
                              )
                            : BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusFull),
                        borderSide: userSetting.isEInkMode
                            ? BorderSide(
                                color: colorScheme?.outline ?? onSurface,
                              )
                            : BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusFull),
                        borderSide: userSetting.isEInkMode
                            ? BorderSide(
                                color: colorScheme?.primary ?? authorColor,
                                width: 1.5,
                              )
                            : BorderSide.none,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 18),
                              tooltip: l10n?.clear ?? 'Clear',
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(child: content),
          ],
        );
      },
    );
  }
}

/// Standalone novel history screen retained for `lib/fluent/` and direct routes.
class NovelHistory extends StatefulWidget {
  const NovelHistory({super.key});

  @override
  State<NovelHistory> createState() => _NovelHistoryState();
}

class _NovelHistoryState extends State<NovelHistory> {
  Future<void> _confirmClearAll(BuildContext context) async {
    HapticUtil.selectionClick();
    final l10n = I18n.of(context);
    final result = await showDialog<String>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('${l10n.delete} ${l10n.all}?'),
          actions: <Widget>[
            TextButton(
              child: Text(l10n.cancel),
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
            ),
            FilledButton.tonal(
              child: Text(l10n.ok),
              onPressed: () {
                Navigator.of(dialogContext).pop('OK');
              },
            ),
          ],
        );
      },
    );
    if (result == 'OK') {
      novelHistoryStore.deleteAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    return Observer(
      builder: (_) {
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.history),
            actions: [
              if (novelHistoryStore.data.isNotEmpty)
                IconButton(
                  tooltip: '${l10n.delete} ${l10n.all}',
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: () => _confirmClearAll(context),
                ),
            ],
          ),
          body: const NovelHistoryBody(),
        );
      },
    );
  }
}
