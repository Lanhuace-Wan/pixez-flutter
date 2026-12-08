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

import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/page/novel/search/novel_search_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';

enum SearchDatePreset {
  none,
  day1,
  week1,
  month1,
  month6,
  year1,
  custom,
}

class NovelResultList extends StatefulWidget {
  final String word;

  const NovelResultList({super.key, required this.word});

  @override
  State<NovelResultList> createState() => _NovelResultListState();
}

class _NovelResultListState extends State<NovelResultList> {
  final List<int> starNum = const [
    0,
    100,
    250,
    500,
    1000,
    5000,
    7500,
    10000,
    20000,
    30000,
    50000,
    100000,
  ];

  final List<String> sort = const ['date_desc', 'date_asc', 'popular_desc'];
  static const List<String> search_target = [
    'partial_match_for_tags',
    'exact_match_for_tags',
    'text',
    'keyword',
  ];

  String searchTarget = search_target[0];
  String selectSort = 'date_desc';
  int selectStarNum = 0;
  SearchDatePreset _selectedDatePreset = SearchDatePreset.none;
  DateTimeRange? _dateTimeRange;
  late ApiForceSource futureGet;
  int _starValue = 0;

  @override
  void initState() {
    futureGet = ApiForceSource(
      futureGet: (bool e) => apiClient.getSearchNovel(widget.word),
    );
    super.initState();
  }

  void _openEditQuery() {
    Leader.push(
      context,
      NovelSearchPage(initialQuery: widget.word),
      icon: const Icon(Icons.search),
      title: Text(widget.word),
    );
  }

  String _getDatePresetLabel(BuildContext context, SearchDatePreset preset) {
    final l10n = I18n.of(context);
    return switch (preset) {
      SearchDatePreset.none => l10n.date_preset_none,
      SearchDatePreset.day1 => l10n.date_preset_1day,
      SearchDatePreset.week1 => l10n.date_preset_1week,
      SearchDatePreset.month1 => l10n.date_preset_1month,
      SearchDatePreset.month6 => l10n.date_preset_6months,
      SearchDatePreset.year1 => l10n.date_preset_1year,
      SearchDatePreset.custom => l10n.date_preset_custom,
    };
  }

  String _getSearchTargetLabel(BuildContext context, String target) {
    final l10n = I18n.of(context);
    return switch (target) {
      'partial_match_for_tags' => l10n.partial_match_for_tag,
      'exact_match_for_tags' => l10n.exact_match_for_tag,
      'text' => l10n.text,
      'keyword' => l10n.key_word,
      _ => target,
    };
  }

  String _getSortLabel(BuildContext context, String value) {
    final l10n = I18n.of(context);
    return switch (value) {
      'date_desc' => l10n.date_desc,
      'date_asc' => l10n.date_asc,
      'popular_desc' => l10n.popular_desc,
      _ => value,
    };
  }

  Future<void> _showDatePresetMenu(BuildContext context) async {
    final chosen = await showAppChoiceDialog<SearchDatePreset>(
      context: context,
      title: I18n.of(context).date_preset_custom,
      selectedValue: _selectedDatePreset,
      cancelLabel: I18n.of(context).cancel,
      options: [
        for (final preset in SearchDatePreset.values)
          AppChoiceOption<SearchDatePreset>(
            value: preset,
            label: _getDatePresetLabel(context, preset),
          ),
      ],
    );
    if (chosen == null || !context.mounted) return;
    if (chosen == SearchDatePreset.custom) {
      await _buildShowDateRange(context);
      return;
    }
    final now = DateTime.now();
    setState(() {
      _selectedDatePreset = chosen;
      _dateTimeRange = switch (chosen) {
        SearchDatePreset.none => null,
        SearchDatePreset.day1 => DateTimeRange(
          start: now.subtract(const Duration(days: 1)),
          end: now,
        ),
        SearchDatePreset.week1 => DateTimeRange(
          start: now.subtract(const Duration(days: 7)),
          end: now,
        ),
        SearchDatePreset.month1 => DateTimeRange(
          start: now.subtract(const Duration(days: 30)),
          end: now,
        ),
        SearchDatePreset.month6 => DateTimeRange(
          start: now.subtract(const Duration(days: 180)),
          end: now,
        ),
        SearchDatePreset.year1 => DateTimeRange(
          start: now.subtract(const Duration(days: 365)),
          end: now,
        ),
        SearchDatePreset.custom => _dateTimeRange,
      };
      _changeQueryParams();
    });
  }

  Future<void> _buildShowDateRange(BuildContext context) async {
    final DateTimeRange? dateTimeRange = await showDateRangePicker(
      context: context,
      initialDateRange: _dateTimeRange,
      firstDate: DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch -
            (24 * 60 * 60 * 365 * 1000 * 8),
      ),
      lastDate: DateTime.now(),
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
    );
    if (dateTimeRange != null && mounted) {
      setState(() {
        _selectedDatePreset = SearchDatePreset.custom;
        _dateTimeRange = dateTimeRange;
        _changeQueryParams();
      });
    }
  }

  Future<void> _showStarMenu(BuildContext context) async {
    final l10n = I18n.of(context);
    final chosen = await showAppChoiceDialog<int>(
      context: context,
      title: l10n.total_bookmark,
      selectedValue: _starValue,
      cancelLabel: l10n.cancel,
      options: [
        for (final value in starNum)
          AppChoiceOption<int>(
            value: value,
            label: value > 0 ? '$value users入り' : l10n.default_title,
          ),
      ],
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _starValue = chosen;
      _changeQueryParams();
    });
  }

  void _changeQueryParams() {
    if (_starValue == 0) {
      futureGet = ApiForceSource(
        futureGet: (bool e) => apiClient.getSearchNovel(
          widget.word,
          search_target: searchTarget,
          sort: selectSort,
          start_date: _dateTimeRange?.start,
          end_date: _dateTimeRange?.end,
        ),
      );
    } else {
      futureGet = ApiForceSource(
        futureGet: (bool e) => apiClient.getSearchNovel(
          '${widget.word} ${_starValue}users入り',
          search_target: searchTarget,
          sort: selectSort,
          start_date: _dateTimeRange?.start,
          end_date: _dateTimeRange?.end,
        ),
      );
    }
  }

  Future<void> _buildShowBottomSheet(BuildContext context) async {
    String tempTarget = searchTarget;
    String tempSort = selectSort;

    await showAppModalSheet<void>(
      context: context,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final tokens = AppTokens.of(sheetContext);
        final l10n = I18n.of(sheetContext);

        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                tokens.spacingLg,
                0,
                tokens.spacingLg,
                tokens.spacingLg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.filter,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      FilledButton(
                        onPressed: () {
                          setState(() {
                            searchTarget = tempTarget;
                            selectSort = tempSort;
                            _changeQueryParams();
                          });
                          Navigator.of(sheetContext).pop();
                        },
                        child: Text(l10n.apply),
                      ),
                    ],
                  ),
                  SizedBox(height: tokens.spacingMd),
                  Text(
                    l10n.tag,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: tokens.spacingSm),
                  Wrap(
                    spacing: tokens.spacingSm,
                    runSpacing: tokens.spacingSm,
                    children: [
                      for (final target in search_target)
                        ChoiceChip(
                          label: Text(_getSearchTargetLabel(context, target)),
                          selected: tempTarget == target,
                          onSelected: (_) {
                            setSheetState(() {
                              tempTarget = target;
                            });
                          },
                        ),
                    ],
                  ),
                  SizedBox(height: tokens.spacingLg),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        for (final item in sort)
                          ButtonSegment<String>(
                            value: item,
                            label: Text(
                              _getSortLabel(context, item),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      selected: <String>{tempSort},
                      onSelectionChanged: (Set<String> selection) {
                        if (selection.isEmpty) return;
                        final next = selection.first;
                        if (accountStore.now != null &&
                            next == 'popular_desc' &&
                            accountStore.now!.isPremium == 0) {
                          AppFeedback.showMessage(
                            l10n.not_premium_hint,
                            context: sheetContext,
                          );
                          Navigator.of(sheetContext).pop();
                          return;
                        }
                        setSheetState(() {
                          tempSort = next;
                        });
                      },
                    ),
                  ),
                  SizedBox(height: tokens.spacingSm),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final l10n = I18n.of(context);
    final safePadding = MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
    final hasCustomFilter =
        searchTarget != search_target.first || selectSort != sort.first;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.only(
            top: tokens.spacingSm,
            bottom: tokens.spacingXs,
          ),
          child: SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.only(
                left: tokens.spacingMd + safePadding.left,
                right: tokens.spacingMd + safePadding.right,
              ),
              children: [
                ActionChip(
                  avatar: const Icon(Icons.edit_outlined, size: 16),
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Text(
                      widget.word,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  onPressed: _openEditQuery,
                ),
                SizedBox(width: tokens.spacingSm),
                FilterChip(
                  avatar: const Icon(Icons.date_range_outlined, size: 16),
                  label: Text(
                    _dateTimeRange != null
                        ? _getDatePresetLabel(context, _selectedDatePreset)
                        : l10n.date_preset_none,
                  ),
                  selected: _dateTimeRange != null,
                  onSelected: (_) => _showDatePresetMenu(context),
                ),
                SizedBox(width: tokens.spacingSm),
                FilterChip(
                  avatar: const Icon(Icons.favorite_border, size: 16),
                  label: Text(
                    _starValue > 0
                        ? '$_starValue users入り'
                        : l10n.total_bookmark,
                  ),
                  selected: _starValue > 0,
                  onSelected: (_) => _showStarMenu(context),
                ),
                SizedBox(width: tokens.spacingSm),
                FilterChip(
                  avatar: const Icon(Icons.tune_outlined, size: 16),
                  label: Text(l10n.filter),
                  selected: hasCustomFilter,
                  onSelected: (_) => _buildShowBottomSheet(context),
                ),
              ],
            ),
          ),
        ),
        Divider(height: 1, color: colorScheme.outlineVariant),
        Expanded(
          child: NovelLightingList(futureGet: () => futureGet.fetch(false)),
        ),
      ],
    );
  }
}
