import 'package:pixez/er/toaster.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/page/novel/search/novel_search_page.dart';
import 'package:pixez/page/search/component/search_filter_sheet.dart';
import 'package:pixez/page/search/component/search_result_toolbar.dart';
import 'package:pixez/utils/haptic_util.dart';

export 'package:pixez/page/search/component/search_result_toolbar.dart'
    show SearchDatePreset;

class NovelResultList extends StatefulWidget {
  final String word;

  const NovelResultList({Key? key, required this.word}) : super(key: key);

  @override
  _NovelResultListState createState() => _NovelResultListState();
}

class _NovelResultListState extends State<NovelResultList> {
  @override
  void initState() {
    futureGet = ApiForceSource(
        futureGet: (bool e) => apiClient.getSearchNovel(widget.word));
    super.initState();
  }

  bool get _hasActiveSheetFilters =>
      searchTarget != search_target[0] || selectSort != "date_desc";

  @override
  Widget build(BuildContext context) {
    return Container(
      child: Column(
        children: [
          SearchResultToolbar(
            query: widget.word,
            onQueryTap: () {
              Leader.push(
                  context, NovelSearchPage(initialQuery: widget.word));
            },
            actions: [
              _buildDateRangeButton(),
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
            child: NovelLightingList(futureGet: () => futureGet.fetch(false)),
          ),
        ],
      ),
    );
  }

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

  final sort = ["date_desc", "date_asc", "popular_desc"];
  static List<String> search_target = [
    "partial_match_for_tags",
    "exact_match_for_tags",
    "text",
    "keyword"
  ];
  String searchTarget = search_target[0];
  String selectSort = "date_desc";
  int selectStarNum = 0;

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
        firstDate: DateTime.fromMillisecondsSinceEpoch(
            DateTime.now().millisecondsSinceEpoch -
                (24 * 60 * 60 * 365 * 1000 * 8)),
        lastDate: DateTime.now());
    if (dateTimeRange != null) {
      _dateTimeRange = dateTimeRange;
      setState(() {
        _changeQueryParams();
      });
    }
  }

  late ApiForceSource futureGet;
  var _starValue = 0;

  _changeQueryParams() {
    if (_starValue == 0)
      futureGet = ApiForceSource(
          futureGet: (bool e) => apiClient.getSearchNovel(widget.word,
              search_target: searchTarget,
              sort: selectSort,
              start_date: _dateTimeRange?.start,
              end_date: _dateTimeRange?.end));
    else
      futureGet = ApiForceSource(
          futureGet: (bool e) => apiClient.getSearchNovel(
              '${widget.word} ${_starValue}users入り',
              search_target: searchTarget,
              sort: selectSort,
              start_date: _dateTimeRange?.start,
              end_date: _dateTimeRange?.end));
  }

  void _buildShowBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (sheetContext, setS) {
            final l10n = I18n.of(sheetContext);
            return SearchFilterSheetFrame(
              title: l10n.filter,
              applyLabel: l10n.apply,
              onApply: () {
                setState(() {
                  _changeQueryParams();
                });
                Navigator.of(sheetContext).pop();
              },
              children: <Widget>[
                SearchFilterSectionHeader(title: l10n.search_target),
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16.0, vertical: 8.0),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment<int>(
                          value: 0,
                          label: Text(
                            l10n.partial_match_for_tag,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ButtonSegment<int>(
                          value: 1,
                          label: Text(
                            l10n.exact_match_for_tag,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ButtonSegment<int>(
                          value: 2,
                          label: Text(
                            l10n.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ButtonSegment<int>(
                          value: 3,
                          label: Text(
                            l10n.key_word,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      selected: {search_target.indexOf(searchTarget)},
                      onSelectionChanged: (Set<int> selection) {
                        HapticUtil.selectionClick();
                        setS(() {
                          searchTarget = search_target[selection.first];
                        });
                      },
                    ),
                  ),
                ),
                SearchFilterSectionHeader(title: l10n.sort_order),
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16.0, vertical: 8.0),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<int>(
                      segments: [
                        ButtonSegment<int>(
                          value: 0,
                          label: Text(
                            l10n.date_desc,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ButtonSegment<int>(
                          value: 1,
                          label: Text(
                            l10n.date_asc,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ButtonSegment<int>(
                          value: 2,
                          label: Text(
                            l10n.popular_desc,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      selected: {sort.indexOf(selectSort)},
                      onSelectionChanged: (Set<int> selection) {
                        HapticUtil.selectionClick();
                        final index = selection.first;
                        if (accountStore.now != null && index == 2) {
                          if (accountStore.now!.isPremium == 0) {
                            Toaster.showText(l10n.not_premium);
                            Navigator.of(sheetContext).pop();
                            return;
                          }
                        }
                        setS(() {
                          selectSort = sort[index];
                        });
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        );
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
