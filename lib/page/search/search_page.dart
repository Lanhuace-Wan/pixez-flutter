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

import 'dart:async';

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart' hide SearchBar;
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/saucenao/sauce_nao_modal.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/search/search_bar.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/page/search/trend_tags_store.dart';
import 'package:pixez/page/webview/saucenao_webview_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({Key? key}) : super(key: key);

  @override
  _SearchPageState createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage>
    with AutomaticKeepAliveClientMixin {
  late TrendTagsStore _trendTagsStore;
  late StreamSubscription<String> _topSubscription;
  bool _tagExpand = false;
  late final String _searchBarHeroTag =
      'illust_search_bar_${identityHashCode(this)}';

  @override
  void initState() {
    _trendTagsStore = TrendTagsStore();
    super.initState();
    tagHistoryStore.fetch();
    _trendTagsStore.fetch();
    _topSubscription = topStore.topStream.listen((event) {
      if (event == "400") {
        _openSearch();
      }
    });
  }

  void _openSearch() {
    if (!mounted) return;
    Leader.pushSearchView(
      context,
      SearchSuggestionPage(searchBarHeroTag: _searchBarHeroTag),
    );
  }

  bool _shellShowsModeSwitcher(BuildContext context) {
    final scoped = MainShellScope.maybeChromeShowsModeSwitcher(context);
    if (scoped != null) return scoped;
    final shell = context.findAncestorWidgetOfExactType<MainShell>();
    if (shell == null) return false;
    if (shell.showCompactTopSwitcher) return true;
    final width = MediaQuery.maybeSizeOf(context)?.width ?? 0.0;
    return windowSizeClassForWidth(width) != AppWindowSizeClass.compact;
  }

  @override
  void dispose() {
    _topSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final showInlineSwitcher = !_shellShowsModeSwitcher(context);

    return LayoutBuilder(
      builder: (context, snapshot) {
        return Observer(
          builder: (_) {
            if (accountStore.now != null) {
              return Column(
                children: [
                  SafeArea(
                    bottom: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showInlineSwitcher)
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: const Center(
                              child: ContentModeSwitcher(
                                layout: ContentModeSwitcherLayout.compact,
                              ),
                            ),
                          ),
                        SearchBar(
                          heroTag: _searchBarHeroTag,
                          onTap: _openSearch,
                          onSaucenao: () {
                            if (userSetting.useSaunceNaoWebview) {
                              Leader.push(context, SauncenaoWebview());
                            } else {
                              SauceNaoModal.show(context);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: _buildContent(context, snapshot)),
                ],
              );
            }
            return Column(
              children: <Widget>[
                AppBar(
                  automaticallyImplyLeading: false,
                  scrolledUnderElevation: showInlineSwitcher ? null : 0,
                  surfaceTintColor:
                      showInlineSwitcher ? null : Colors.transparent,
                  title: showInlineSwitcher
                      ? const ContentModeSwitcher(
                          layout: ContentModeSwitcherLayout.compact,
                        )
                      : Text(I18n.of(context).search),
                  actions: <Widget>[
                    IconButton(
                      icon: const Icon(Icons.search),
                      onPressed: _openSearch,
                    ),
                  ],
                ),
                Expanded(
                  child: AppEmptyState(
                    icon: Icons.search_outlined,
                    title: I18n.of(context).search,
                    actionLabel: I18n.of(context).search,
                    onAction: _openSearch,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmClearHistory(BuildContext context) {
    HapticUtil.heavy();
    showDialog<void>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(I18n.of(dialogContext).clean_history),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(I18n.of(dialogContext).cancel),
            ),
            FilledButton.tonal(
              onPressed: () {
                tagHistoryStore.deleteAll();
                Navigator.of(dialogContext).pop();
              },
              child: Text(I18n.of(dialogContext).ok),
            ),
          ],
        );
      },
    );
  }

  Widget _buildContent(BuildContext context, BoxConstraints snapshot) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final rowCount = AppFoldableSpec.waterfallCrossAxisCount(
      snapshot.maxWidth,
      adapt: true,
      adaptWidth: 180,
      minColumns: 3,
      maxColumns: 6,
    );

    return RefreshIndicator(
      onRefresh: () {
        return _trendTagsStore.fetch();
      },
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Observer(
              builder: (context) {
                final targetTags = tagHistoryStore.tags
                    .where((element) => element.type == null || element.type == 0)
                    .toList();
                if (targetTags.isEmpty) {
                  return const SizedBox.shrink();
                }
                final bool hasMore = targetTags.length > 12;
                final visibleTags =
                    (hasMore && !_tagExpand) ? targetTags.sublist(0, 12) : targetTags;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppSectionHeader(
                      title: I18n.of(context).history,
                      trailing: TextButton.icon(
                        onPressed: () => _confirmClearHistory(context),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: Text(I18n.of(context).clear_search_tag_history),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: tokens.spacingLg,
                      ),
                      child: Wrap(
                        spacing: tokens.spacingSm,
                        runSpacing: tokens.spacingXs,
                        children: [
                          for (final f in visibleTags)
                            buildHistoryChip(f, context),
                          if (hasMore)
                            ActionChip(
                              avatar: Icon(
                                _tagExpand
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                                size: 18,
                              ),
                              label: Text(
                                _tagExpand
                                    ? I18n.of(context).cancel
                                    : I18n.of(context).more,
                              ),
                              shape: const StadiumBorder(),
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                HapticUtil.selectionClick();
                                setState(() {
                                  _tagExpand = !_tagExpand;
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: AppSectionHeader(
              title: I18n.of(context).recommand_tag,
            ),
          ),
          if (_trendTagsStore.isLoading &&
              _trendTagsStore.visibleTrendTags.isEmpty)
            const SliverToBoxAdapter(
              child: SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else if (_trendTagsStore.errorMessage != null &&
              _trendTagsStore.visibleTrendTags.isEmpty)
            SliverToBoxAdapter(
              child: AppErrorState(
                message: _trendTagsStore.errorMessage,
                onRetry: () => _trendTagsStore.fetch(),
              ),
            )
          else if (_trendTagsStore.visibleTrendTags.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: tokens.spacingMd,
                vertical: tokens.spacingXs,
              ),
              sliver: SliverGrid(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final tags = _trendTagsStore.visibleTrendTags;
                  final item = tags[index];
                  final isEInk = userSetting.isEInkMode;
                  return Card(
                    elevation: 0,
                    color: colorScheme.surfaceContainerLow,
                    clipBehavior: Clip.antiAlias,
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(tokens.radiusMd),
                      side: isEInk
                          ? BorderSide(color: colorScheme.outline, width: 1)
                          : BorderSide.none,
                    ),
                    child: InkWell(
                      onTap: () {
                        HapticUtil.selectionClick();
                        Leader.push(
                          context,
                          ResultPage(
                            word: item.tag,
                            translatedName: item.translatedName ?? '',
                          ),
                          rootNavigator: true,
                        );
                      },
                      onLongPress: () {
                        HapticUtil.heavy();
                        Leader.push(
                          context,
                          IllustLightingPage(id: item.illust.id),
                          rootNavigator: true,
                        );
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          PixivImage(
                            item.illust.imageUrls.squareMedium,
                            fit: BoxFit.cover,
                          ),
                          if (!isEInk)
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    stops: const [0.0, 0.42, 1.0],
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.16),
                                      Colors.black.withValues(alpha: 0.82),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: double.infinity,
                              color: isEInk ? colorScheme.surface : null,
                              padding: EdgeInsets.fromLTRB(
                                tokens.spacingSm,
                                isEInk ? 4.0 : tokens.spacingSm,
                                tokens.spacingSm,
                                isEInk ? 4.0 : tokens.spacingSm,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    '#${item.tag}',
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelMedium?.copyWith(
                                      color: isEInk
                                          ? colorScheme.onSurface
                                          : Colors.white,
                                      fontWeight: FontWeight.w700,
                                      height: 1.2,
                                    ),
                                  ),
                                  if (item.translatedName != null &&
                                      item.translatedName!.isNotEmpty) ...[
                                    const SizedBox(height: 1),
                                    Text(
                                      item.translatedName!,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: isEInk
                                            ? colorScheme.onSurfaceVariant
                                            : Colors.white.withValues(
                                                alpha: 0.88,
                                              ),
                                        height: 1.15,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }, childCount: _trendTagsStore.visibleTrendTags.length),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: rowCount,
                  mainAxisSpacing: tokens.spacingSm,
                  crossAxisSpacing: tokens.spacingSm,
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: tokens.spacingXl * 2,
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteTag(TagsPersist f, BuildContext context) {
    HapticUtil.heavy();
    showDialog<void>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('${I18n.of(dialogContext).delete}?'),
          content: Text(f.name),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(I18n.of(dialogContext).cancel),
            ),
            FilledButton.tonal(
              onPressed: () {
                tagHistoryStore.delete(f.id!);
                Navigator.of(dialogContext).pop();
              },
              child: Text(I18n.of(dialogContext).ok),
            ),
          ],
        );
      },
    );
  }

  Widget buildHistoryChip(TagsPersist f, BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isEInk = userSetting.isEInkMode;
    return GestureDetector(
      onLongPress: () => _confirmDeleteTag(f, context),
      child: InputChip(
        label: Text(f.name),
        visualDensity: VisualDensity.compact,
        backgroundColor: colorScheme.surfaceContainerLow,
        shape: const StadiumBorder(),
        side: BorderSide(
          color: isEInk
              ? colorScheme.outline
              : colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
        onPressed: () {
          HapticUtil.selectionClick();
          Leader.push(
            context,
            ResultPage(word: f.name, translatedName: f.translatedName),
            rootNavigator: true,
          );
        },
        onDeleted: f.id != null
            ? () {
                HapticUtil.light();
                tagHistoryStore.delete(f.id!);
              }
            : null,
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
