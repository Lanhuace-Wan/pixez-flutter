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

import 'package:pixez/er/toaster.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_page.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/search/component/search_filter_sheet.dart';
import 'package:pixez/page/search/component/search_result_toolbar.dart';
import 'package:pixez/page/search/result_illust_store.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';

export 'package:pixez/page/search/component/search_result_toolbar.dart'
    show SearchDatePreset;

enum UgoiraFilter {
  all,
  onlyUgoira,
  noUgoira,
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

  bool get _hasActiveSheetFilters =>
      searchTarget != search_target[0] ||
      selectSort != "date_desc" ||
      searchAIType != 0 ||
      ugoiraFilter != UgoiraFilter.all;

  @override
  Widget build(BuildContext context) {
    return Container(
      child: Column(
        children: <Widget>[
          SearchResultToolbar(
            query: widget.word,
            onQueryTap: () {
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (context) => SearchSuggestionPage(
                        preword: widget.word,
                      )));
            },
            actions: [
              _buildDateRangeButton(),
              if (accountStore.now?.isPremium == 1) _buildPremiumStar(),
              _buildStar(),
              SearchFilterIconButton(
                isActive: _hasActiveSheetFilters,
                onPressed: () {
                  _buildShowBottomSheet(context);
                },
              ),
            ],
          ),
          Expanded(
              child: !inited
                  ? const AppLoadingView()
                  : LightingList(
                      source: futureGet,
                      scrollController: _scrollController,
                      emptyIcon: Icons.search_off_rounded,
                      emptyTitle: I18n.of(context).state_search_empty_title,
                      emptyMessage: I18n.of(context).state_search_empty_message,
                      emptyActionLabel: _hasActiveFilters
                          ? I18n.of(context).state_clear_search
                          : I18n.of(context).refresh,
                      onEmptyAction: _hasActiveFilters ? _resetFilters : null,
                      filter: (illust) {
                        return switch (ugoiraFilter) {
                          UgoiraFilter.all => true,
                          UgoiraFilter.onlyUgoira => illust.type == 'ugoira',
                          UgoiraFilter.noUgoira => illust.type != 'ugoira',
                        };
                      },
                    ))
        ],
      ),
    );
  }

  Widget _buildDateRangeButton() {
    return SearchDateRangeMenuButton(
      isActive: _dateTimeRange != null,
      onSelected: (preset) {
        if (preset == SearchDatePreset.custom) {
          _buildShowDateRange(context);
          return;
        }
        final now = DateTime.now();
        setState(() {
          _dateTimeRange = switch (preset) {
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
        });
        _changeQueryParams();
      },
    );
  }

  DateTimeRange? _dateTimeRange;

  Future _buildShowDateRange(BuildContext context) async {
    DateTimeRange? dateTimeRange = await showDateRangePicker(
        context: context,
        initialDateRange: _dateTimeRange,
        firstDate: DateTime(2007, 8),
        lastDate: DateTime.now());
    if (dateTimeRange != null) {
      _dateTimeRange = dateTimeRange;
      setState(() {
        _changeQueryParams();
      });
    }
  }

  bool get _hasActiveFilters =>
      _dateTimeRange != null ||
      _starValue != 0 ||
      _bookmarkNumList.isNotEmpty ||
      searchAIType != 0 ||
      ugoiraFilter != UgoiraFilter.all;

  void _resetFilters() {
    setState(() {
      _dateTimeRange = null;
      _starValue = 0;
      selectStarNum = 0;
      _bookmarkNumList = [];
      searchAIType = 0;
      ugoiraFilter = UgoiraFilter.all;
      _changeQueryParams();
    });
  }

  _changeQueryParams() {
    if (_starValue == 0)
      futureGet = ApiForceSource(
          futureGet: (bool e) => apiClient.getSearchIllust(widget.word,
              search_target: searchTarget,
              sort: selectSort,
              start_date: _dateTimeRange?.start,
              end_date: _dateTimeRange?.end,
              bookmark_num: _bookmarkNumList,
              search_ai_type: searchAIType));
    else
      futureGet = ApiForceSource(
          futureGet: (bool e) => apiClient.getSearchIllust(
              '${widget.word} ${_starValue}users入り',
              search_target: searchTarget,
              sort: selectSort,
              start_date: _dateTimeRange?.start,
              end_date: _dateTimeRange?.end,
              bookmark_num: _bookmarkNumList,
              search_ai_type: searchAIType));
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
                futureGet: (bool e) =>
                    apiClient.getPopularPreview(widget.word));
          });
        },
        onApply: () {
          setState(() {
            _changeQueryParams();
          });
        },
        onSateChange: (
            {required bool recordRememberCurrentSelection,
            required int searchAIType,
            required String searchTarget,
            required String selectSort,
            required UgoiraFilter ugoiraFilter}) {
          setState(() {
            this.searchAIType = searchAIType;
            this.searchTarget = searchTarget;
            this.selectSort = selectSort;
            this.ugoiraFilter = ugoiraFilter;
            this.recordRememberCurrentSelection =
                recordRememberCurrentSelection;
          });
          if (recordRememberCurrentSelection) {
            record();
          }
        });
    // showDialog(context: context, builder: (context) => resultIllustSortWidget);
    showModalBottomSheet(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (context) {
          return resultIllustSortWidget;
        });
  }

  int _starValue = 0;

  Widget _buildPremiumStar() {
    return SearchPremiumBookmarkMenuButton(
      currentRange: _bookmarkNumList,
      options: premiumStarNum,
      onSelected: (value) {
        setState(() {
          _bookmarkNumList = value;
          _changeQueryParams();
        });
      },
    );
  }

  Widget _buildStar() {
    return SearchBookmarkThresholdMenuButton(
      currentValue: _starValue,
      options: starNum,
      onSelected: (value) {
        setState(() {
          _starValue = value;
          _changeQueryParams();
        });
      },
    );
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
    final l10n = I18n.of(context);
    final searchTargetOptions = <({String value, String label})>[
      (value: search_target[0], label: l10n.partial_match_for_tag),
      (value: search_target[1], label: l10n.exact_match_for_tag),
      (value: search_target[2], label: l10n.title_and_caption),
    ];
    final selectSortOptions = <({String value, String label})>[
      (value: sort[0], label: l10n.date_desc),
      (value: sort[1], label: l10n.date_asc),
      (value: sort[2], label: l10n.popular_desc),
      if (accountStore.now != null && accountStore.now!.isPremium == 1) ...[
        (value: sort[3], label: l10n.popular_male_desc),
        (value: sort[4], label: l10n.popular_female_desc),
      ],
    ];

    return SearchFilterSheetFrame(
      title: l10n.filter,
      applyLabel: l10n.apply,
      onApply: () {
        widget.onSateChange(
          searchTarget: searchTarget,
          selectSort: selectSort,
          searchAIType: searchAIType,
          ugoiraFilter: ugoiraFilter,
          recordRememberCurrentSelection: recordRememberCurrentSelection,
        );
        widget.onApply();
        Navigator.of(context).pop();
      },
      children: <Widget>[
        SearchFilterSectionHeader(title: l10n.search_target),
        SearchFilterRadioGroup<String>(
          groupValue: searchTarget,
          options: searchTargetOptions,
          onChanged: (value) {
            setState(() {
              searchTarget = value;
            });
          },
        ),
        SearchFilterSectionHeader(title: l10n.sort_order),
        SearchFilterRadioGroup<String>(
          groupValue: selectSort,
          options: selectSortOptions,
          onChanged: (value) {
            if (accountStore.now != null && value == sort[2]) {
              if (accountStore.now!.isPremium == 0) {
                Toaster.showText(l10n.not_premium);
                widget.onPremium();
                Navigator.of(context).pop();
                return;
              }
            }
            setState(() {
              selectSort = value;
            });
          },
        ),
        SearchFilterSectionHeader(title: l10n.ugoira),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<UgoiraFilter>(
              segments: [
                ButtonSegment<UgoiraFilter>(
                  value: UgoiraFilter.all,
                  label: Text(
                    l10n.all,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment<UgoiraFilter>(
                  value: UgoiraFilter.onlyUgoira,
                  label: Text(
                    l10n.ugoira_only,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment<UgoiraFilter>(
                  value: UgoiraFilter.noUgoira,
                  label: Text(
                    l10n.ugoira_none,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selected: {ugoiraFilter},
              onSelectionChanged: (selection) {
                setState(() {
                  ugoiraFilter = selection.first;
                });
              },
            ),
          ),
        ),
        SwitchListTile(
          value: searchAIType != 1,
          onChanged: (v) {
            setState(() {
              searchAIType = !v ? 1 : 0;
            });
          },
          title: Text(l10n.ai_generated),
        ),
        SwitchListTile(
          value: recordRememberCurrentSelection,
          onChanged: (v) async {
            await Prefer.setBool(rememberKey, v);
            setState(() {
              recordRememberCurrentSelection = v;
            });
          },
          title: Text(l10n.remember_current_selections),
        ),
      ],
    );
  }
}

