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

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_page.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/search/result_illust_store.dart';
import 'package:pixez/page/search/search_bar.dart'
    show buildSearchTransitionRoute;
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';

enum UgoiraFilter {
  all,
  onlyUgoira,
  noUgoira,
}

enum SearchDatePreset {
  none,
  day1,
  week1,
  month1,
  month6,
  year1,
  custom,
}

class ResultIllustList extends StatefulWidget {
  final String word;

  const ResultIllustList({Key? key, required this.word}) : super(key: key);

  @override
  _ResultIllustListState createState() => _ResultIllustListState();
}

class _ResultIllustListState extends State<ResultIllustList> {
  late ResultIllustStore resultIllustStore;
  late ApiForceSource futureGet;
  late ScrollController _scrollController;
  late StreamSubscription<String> listen;
  final sort = [
    "date_desc",
    "date_asc",
    "popular_desc",
    "popular_male_desc",
    "popular_female_desc"
  ];
  static List<String> search_target = [
    "partial_match_for_tags",
    "exact_match_for_tags",
    "title_and_caption"
  ];
  String searchTarget = search_target[0];
  String selectSort = "date_desc";
  int searchAIType = 0;
  UgoiraFilter ugoiraFilter = UgoiraFilter.all;
  int selectStarNum = 0;
  List<int> starNum = [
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
  List<List<int>> premiumStarNum = [
    [],
    [10000],
    [50000, 99999],
    [10000, 49999],
    [5000, 9999],
    [1000, 4999],
    [500, 999],
    [300, 499],
    [100, 299],
    [50, 99],
    [30, 49],
    [10, 29],
  ];
  List<int> _bookmarkNumList = [];
  bool recordRememberCurrentSelection = false;
  bool inited = false;

  @override
  void initState() {
    _scrollController = ScrollController();
    checkInit();
    super.initState();
    listen = topStore.topStream.listen((event) {
      if (event == "401" && _scrollController.hasClients) {
        _scrollController.position.jumpTo(0);
      }
    });
  }

  checkInit() async {
    final prefix = 'illust_search_result_';
    final searchAIKey = '${prefix}_search_ai_type';
    final searchTargetKey = '${prefix}_search_target';
    final searchSortKey = '${prefix}_search_sort';
    final ugoiraFilterKey = '${prefix}_ugoira_filter';
    final recordRememberCurrentSelectionKey =
        'illust_search_result_record_remember_current_selection';
    recordRememberCurrentSelection =
        Prefer.getBool(recordRememberCurrentSelectionKey) ?? false;
    if (recordRememberCurrentSelection) {
      if (mounted) {
        setState(() {
          searchTarget = Prefer.getString(searchTargetKey) ?? search_target[0];
          selectSort = Prefer.getString(searchSortKey) ?? "date_desc";
          searchAIType = Prefer.getInt(searchAIKey) ?? 0;
          ugoiraFilter = UgoiraFilter
              .values[Prefer.getInt(ugoiraFilterKey) ?? UgoiraFilter.all.index];
        });
      }
    }
    setState(() {
      _changeQueryParams();
      inited = true;
    });
  }

  record() async {
    final prefix = 'illust_search_result_';
    final searchAIKey = '${prefix}_search_ai_type';
    final searchTargetKey = '${prefix}_search_target';
    final searchSortKey = '${prefix}_search_sort';
    final ugoiraFilterKey = '${prefix}_ugoira_filter';
    await Prefer.setString(searchTargetKey, searchTarget);
    await Prefer.setString(searchSortKey, selectSort);
    await Prefer.setInt(searchAIKey, searchAIType);
    await Prefer.setInt(ugoiraFilterKey, ugoiraFilter.index);
  }

  @override
  void dispose() {
    listen.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  String _getSortLabel(BuildContext context) {
    return switch (selectSort) {
      'date_asc' => I18n.of(context).date_asc,
      'popular_desc' => I18n.of(context).popular_desc,
      'popular_male_desc' => I18n.of(context).popular_male_desc,
      'popular_female_desc' => I18n.of(context).popular_female_desc,
      _ => I18n.of(context).date_desc,
    };
  }

  SearchDatePreset _selectedDatePreset = SearchDatePreset.none;

  String _getPremiumBookmarkLabel(BuildContext context) {
    if (_bookmarkNumList.isEmpty) {
      return I18n.of(context).bookmark;
    }
    final minStr = _bookmarkNumList.elementAtOrNull(1) == null
        ? ">${_bookmarkNumList.elementAtOrNull(0) ?? ''}"
        : "${_bookmarkNumList.elementAtOrNull(0) ?? ''}";
    final maxStr = _bookmarkNumList.elementAtOrNull(1) == null
        ? ""
        : "〜${_bookmarkNumList.elementAtOrNull(1)}";
    return '$minStr$maxStr';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final mediaPadding = MediaQuery.paddingOf(context);

    return Column(
      children: <Widget>[
        AppReadableContainer(
          maxWidth: 720,
          padding: EdgeInsets.fromLTRB(
            tokens.spacingLg + mediaPadding.left,
            tokens.spacingSm,
            tokens.spacingLg + mediaPadding.right,
            tokens.spacingXs,
          ),
          child: Material(
            color: colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.radiusMd),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                Navigator.of(context).push(
                  buildSearchTransitionRoute(
                    context,
                    (_) => SearchSuggestionPage(preword: widget.word),
                  ),
                );
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: tokens.spacingMd,
                    vertical: tokens.spacingSm,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      SizedBox(width: tokens.spacingSm),
                      Expanded(
                        child: Text(
                          widget.word,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium,
                        ),
                      ),
                      Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        AppReadableContainer(
          maxWidth: 720,
          child: SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.fromLTRB(
                tokens.spacingLg + mediaPadding.left,
                0,
                tokens.spacingLg + mediaPadding.right,
                0,
              ),
              children: [
                Padding(
                  padding: EdgeInsets.only(right: tokens.spacingSm),
                  child: FilterChip(
                    avatar: const Icon(Icons.tune, size: 16),
                    label: Text(_getSortLabel(context)),
                    selected: selectSort != 'date_desc' ||
                        searchTarget != search_target[0] ||
                        ugoiraFilter != UgoiraFilter.all,
                    visualDensity: VisualDensity.standard,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => _buildShowBottomSheet(context),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(right: tokens.spacingSm),
                  child: FilterChip(
                    avatar: const Icon(Icons.date_range_outlined, size: 16),
                    label: Text(
                      _dateTimeRange != null
                          ? _getDatePresetLabel(context, _selectedDatePreset)
                          : I18n.of(context).date_preset_none,
                    ),
                    selected: _dateTimeRange != null,
                    visualDensity: VisualDensity.standard,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => _showDatePresetSheet(context),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(right: tokens.spacingSm),
                  child: FilterChip(
                    avatar: const Icon(Icons.bookmark_border, size: 16),
                    label: Text(
                      _starValue > 0
                          ? '${_starValue}users入り'
                          : I18n.of(context).default_title,
                    ),
                    selected: _starValue > 0,
                    visualDensity: VisualDensity.standard,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => _showStarSheet(context),
                  ),
                ),
                if (accountStore.now?.isPremium == 1)
                  Padding(
                    padding: EdgeInsets.only(right: tokens.spacingSm),
                    child: FilterChip(
                      avatar: const Icon(Icons.format_list_numbered, size: 16),
                      label: Text(_getPremiumBookmarkLabel(context)),
                      selected: _bookmarkNumList.isNotEmpty,
                      visualDensity: VisualDensity.standard,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) => _showPremiumStarSheet(context),
                    ),
                  ),
                FilterChip(
                  avatar: const Icon(Icons.auto_awesome_outlined, size: 16),
                  label: Text(I18n.of(context).ai_generated),
                  selected: searchAIType != 1,
                  visualDensity: VisualDensity.standard,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (showAi) {
                    setState(() {
                      searchAIType = showAi ? 0 : 1;
                      _changeQueryParams();
                    });
                    if (recordRememberCurrentSelection) {
                      record();
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: !inited
              ? const SizedBox.shrink()
              : LightingList(
                  source: futureGet,
                  scrollController: _scrollController,
                  filter: (illust) {
                    return switch (ugoiraFilter) {
                      UgoiraFilter.all => true,
                      UgoiraFilter.onlyUgoira => illust.type == 'ugoira',
                      UgoiraFilter.noUgoira => illust.type != 'ugoira',
                    };
                  },
                ),
        ),
      ],
    );
  }

  String _getDatePresetLabel(BuildContext context, SearchDatePreset preset) {
    return switch (preset) {
      SearchDatePreset.none => I18n.of(context).date_preset_none,
      SearchDatePreset.day1 => I18n.of(context).date_preset_1day,
      SearchDatePreset.week1 => I18n.of(context).date_preset_1week,
      SearchDatePreset.month1 => I18n.of(context).date_preset_1month,
      SearchDatePreset.month6 => I18n.of(context).date_preset_6months,
      SearchDatePreset.year1 => I18n.of(context).date_preset_1year,
      SearchDatePreset.custom => I18n.of(context).date_preset_custom,
    };
  }

  Future<void> _showDatePresetSheet(BuildContext context) async {
    final selected = await showAppModalSheet<SearchDatePreset>(
      context: context,
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final preset in SearchDatePreset.values)
                  ListTile(
                    selected: _selectedDatePreset == preset,
                    selectedTileColor: colorScheme.secondaryContainer,
                    selectedColor: colorScheme.onSecondaryContainer,
                    title: Text(_getDatePresetLabel(sheetContext, preset)),
                    trailing: _selectedDatePreset == preset
                        ? const Icon(Icons.check, size: 20)
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(preset),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (selected == null || !mounted) return;
    if (selected == SearchDatePreset.custom) {
      if (!context.mounted) return;
      await _buildShowDateRange(context);
      return;
    }
    final now = DateTime.now();
    setState(() {
      _selectedDatePreset = selected;
      _dateTimeRange = switch (selected) {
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

  DateTimeRange? _dateTimeRange;

  Future _buildShowDateRange(BuildContext context) async {
    DateTimeRange? dateTimeRange = await showDateRangePicker(
      context: context,
      initialDateRange: _dateTimeRange,
      firstDate: DateTime(2007, 8),
      lastDate: DateTime.now(),
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
    );
    if (dateTimeRange != null && mounted) {
      _dateTimeRange = dateTimeRange;
      setState(() {
        _selectedDatePreset = SearchDatePreset.custom;
        _changeQueryParams();
      });
    }
  }

  _changeQueryParams() {
    if (_starValue == 0) {
      futureGet = ApiForceSource(
        futureGet: (bool e) => apiClient.getSearchIllust(
          widget.word,
          search_target: searchTarget,
          sort: selectSort,
          start_date: _dateTimeRange?.start,
          end_date: _dateTimeRange?.end,
          bookmark_num: _bookmarkNumList,
          search_ai_type: searchAIType,
        ),
      );
    } else {
      futureGet = ApiForceSource(
        futureGet: (bool e) => apiClient.getSearchIllust(
          '${widget.word} ${_starValue}users入り',
          search_target: searchTarget,
          sort: selectSort,
          start_date: _dateTimeRange?.start,
          end_date: _dateTimeRange?.end,
          bookmark_num: _bookmarkNumList,
          search_ai_type: searchAIType,
        ),
      );
    }
  }

  void _buildShowBottomSheet(BuildContext context) {
    var resultIllustSortWidget = ResultIllustSortWidget(
      searchAIType: searchAIType,
      selectSort: selectSort,
      searchTarget: searchTarget,
      ugoiraFilter: ugoiraFilter,
      onPremium: () {
        setState(() {
          futureGet = ApiForceSource(
            futureGet: (bool e) => apiClient.getPopularPreview(widget.word),
          );
        });
      },
      onApply: () {
        setState(() {
          _changeQueryParams();
        });
      },
      onSateChange: ({
        required bool recordRememberCurrentSelection,
        required int searchAIType,
        required String searchTarget,
        required String selectSort,
        required UgoiraFilter ugoiraFilter,
      }) {
        setState(() {
          this.searchAIType = searchAIType;
          this.searchTarget = searchTarget;
          this.selectSort = selectSort;
          this.ugoiraFilter = ugoiraFilter;
          this.recordRememberCurrentSelection = recordRememberCurrentSelection;
        });
        if (recordRememberCurrentSelection) {
          record();
        }
      },
    );
    showAppModalSheet<void>(
      context: context,
      builder: (_) => resultIllustSortWidget,
    );
  }

  int _starValue = 0;

  Future<void> _showPremiumStarSheet(BuildContext context) async {
    final selected = await showAppModalSheet<List<int>>(
      context: context,
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final value in premiumStarNum)
                  ListTile(
                    selected: listEquals(_bookmarkNumList, value),
                    selectedTileColor: colorScheme.secondaryContainer,
                    selectedColor: colorScheme.onSecondaryContainer,
                    title: Text(
                      value.isEmpty
                          ? I18n.of(sheetContext).default_title
                          : '${value.elementAtOrNull(1) == null ? ">${value.elementAtOrNull(0) ?? ''}" : "${value.elementAtOrNull(0) ?? ''}〜${value.elementAtOrNull(1)}"}',
                    ),
                    trailing: listEquals(_bookmarkNumList, value)
                        ? const Icon(Icons.check, size: 20)
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(value),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (selected != null && mounted) {
      setState(() {
        _bookmarkNumList = selected;
        _changeQueryParams();
      });
    }
  }

  Future<void> _showStarSheet(BuildContext context) async {
    final selected = await showAppModalSheet<int>(
      context: context,
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final value in starNum)
                  ListTile(
                    selected: _starValue == value,
                    selectedTileColor: colorScheme.secondaryContainer,
                    selectedColor: colorScheme.onSecondaryContainer,
                    title: Text(
                      value > 0
                          ? '$value users入り'
                          : I18n.of(sheetContext).default_title,
                    ),
                    trailing: _starValue == value
                        ? const Icon(Icons.check, size: 20)
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(value),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (selected != null && mounted) {
      setState(() {
        _starValue = selected;
        _changeQueryParams();
      });
    }
  }
}

class ResultIllustSortWidget extends StatefulWidget {
  final int searchAIType;
  final String selectSort;
  final String searchTarget;
  final UgoiraFilter ugoiraFilter;
  final Function onPremium;
  final Function onApply;
  final Function(
      {required String searchTarget,
      required String selectSort,
      required int searchAIType,
      required UgoiraFilter ugoiraFilter,
      required bool recordRememberCurrentSelection}) onSateChange;
  const ResultIllustSortWidget(
      {super.key,
      required this.searchAIType,
      required this.selectSort,
      required this.searchTarget,
      required this.ugoiraFilter,
      required this.onPremium,
      required this.onApply,
      required this.onSateChange});

  @override
  State<ResultIllustSortWidget> createState() => _ResultIllustSortWidgetState();
}

class _ResultIllustSortWidgetState extends State<ResultIllustSortWidget> {
  late int searchAIType = widget.searchAIType;
  late String selectSort = widget.selectSort;
  late String searchTarget = widget.searchTarget;
  late UgoiraFilter ugoiraFilter = widget.ugoiraFilter;
  final sort = [
    "date_desc",
    "date_asc",
    "popular_desc",
    "popular_male_desc",
    "popular_female_desc"
  ];
  static List<String> search_target = [
    "partial_match_for_tags",
    "exact_match_for_tags",
    "title_and_caption"
  ];
  bool recordRememberCurrentSelection = false;
  final rememberKey = 'illust_search_result_record_remember_current_selection';
  @override
  void initState() {
    super.initState();
    initMethod();
  }

  initMethod() async {
    if (mounted) {
      setState(() {
        recordRememberCurrentSelection = Prefer.getBool(rememberKey) ?? false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tokens = AppTokens.of(context);

    final searchTargetMap = {
      0: I18n.of(context).partial_match_for_tag,
      1: I18n.of(context).exact_match_for_tag,
      2: I18n.of(context).title_and_caption,
    };
    final selectSortMap = {
      0: I18n.of(context).date_desc,
      1: I18n.of(context).date_asc,
      2: I18n.of(context).popular_desc,
      if (accountStore.now != null && accountStore.now!.isPremium == 1) ...{
        3: I18n.of(context).popular_male_desc,
        4: I18n.of(context).popular_female_desc,
      }
    };
    final ugoiraFilterMap = {
      UgoiraFilter.all: I18n.of(context).all,
      UgoiraFilter.onlyUgoira: I18n.of(context).ugoira_only,
      UgoiraFilter.noUgoira: I18n.of(context).ugoira_none,
    };
    return SafeArea(
      child: SizedBox(
        width: double.infinity,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: EdgeInsets.symmetric(horizontal: tokens.spacingLg),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        I18n.of(context).filter,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SizedBox(width: tokens.spacingSm),
                    FilledButton(
                      onPressed: () {
                        widget.onSateChange(
                          searchTarget: searchTarget,
                          selectSort: selectSort,
                          searchAIType: searchAIType,
                          ugoiraFilter: ugoiraFilter,
                          recordRememberCurrentSelection:
                              recordRememberCurrentSelection,
                        );
                        widget.onApply();
                        Navigator.of(context).pop();
                      },
                      child: Text(I18n.of(context).apply),
                    ),
                  ],
                ),
              ),
              SizedBox(height: tokens.spacingSm),
              Divider(height: 1, color: colorScheme.outlineVariant),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: tokens.spacingLg,
                  vertical: tokens.spacingSm,
                ),
                child: Wrap(
                  spacing: tokens.spacingSm,
                  runSpacing: tokens.spacingXs,
                  children: [
                    for (final (index, data) in searchTargetMap.entries.indexed)
                      ChoiceChip(
                        label: Text(
                          data.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        selected: search_target.indexOf(searchTarget) == index,
                        onSelected: (_) {
                          setState(() {
                            searchTarget = search_target[index];
                          });
                        },
                      ),
                  ],
                ),
              ),
              Divider(height: 1, color: colorScheme.outlineVariant),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: tokens.spacingLg,
                  vertical: tokens.spacingSm,
                ),
                child: Wrap(
                  spacing: tokens.spacingSm,
                  runSpacing: tokens.spacingXs,
                  children: [
                    for (final (index, data) in selectSortMap.entries.indexed)
                      ChoiceChip(
                        label: Text(
                          data.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        selected: selectSort == sort[index],
                        onSelected: (_) {
                          if (accountStore.now != null && index == 2) {
                            if (accountStore.now!.isPremium == 0) {
                              AppFeedback.showMessage('not premium');
                              widget.onPremium();
                              Navigator.of(context).pop();
                              return;
                            }
                          }
                          setState(() {
                            selectSort = sort[index];
                          });
                        },
                      ),
                  ],
                ),
              ),
              Divider(height: 1, color: colorScheme.outlineVariant),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: tokens.spacingLg,
                  vertical: tokens.spacingSm,
                ),
                child: SegmentedButton<UgoiraFilter>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.standard,
                    tapTargetSize: MaterialTapTargetSize.padded,
                    padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
                      EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                  segments: [
                    for (final entry in ugoiraFilterMap.entries)
                      ButtonSegment<UgoiraFilter>(
                        value: entry.key,
                        label: Text(
                          entry.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  selected: {ugoiraFilter},
                  onSelectionChanged: (selection) {
                    if (selection.isEmpty) return;
                    setState(() {
                      ugoiraFilter = selection.first;
                    });
                  },
                ),
              ),
              SwitchListTile(
                value: searchAIType != 1,
                onChanged: (v) {
                  setState(() {
                    searchAIType = !v ? 1 : 0;
                  });
                },
                title: Text(I18n.of(context).ai_generated),
              ),
              SwitchListTile(
                value: recordRememberCurrentSelection,
                onChanged: (v) async {
                  await Prefer.setBool(rememberKey, v);
                  setState(() {
                    recordRememberCurrentSelection = v;
                  });
                },
                title: Text(I18n.of(context).remember_current_selections),
              ),
              SizedBox(height: tokens.spacingLg),
            ],
          ),
        ),
      ),
    );
  }
}

