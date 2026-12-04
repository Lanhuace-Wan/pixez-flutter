import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/board_info.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:url_launcher/url_launcher.dart';

class BoardPage extends StatefulWidget {
  final List<BoardInfo> boardList;
  const BoardPage({super.key, required this.boardList});

  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  late List<BoardInfo> _boardList = widget.boardList;

  @override
  void initState() {
    super.initState();
    fetchBoard();
  }

  Future<void> fetchBoard() async {
    try {
      if (_boardList.isNotEmpty) {
        return;
      }
      if (BoardInfo.boardDataLoaded) {
        setState(() {
          _boardList = BoardInfo.boardList;
        });
        return;
      }
      final list = await BoardInfo.load();
      BoardInfo.boardList = list;
      BoardInfo.boardDataLoaded = true;
      if (mounted) {
        setState(() {
          _boardList = list;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.bulletin_board)),
      body: RefreshIndicator(
        onRefresh: () async {
          await fetchBoard();
        },
        backgroundColor: colorScheme.surfaceContainerHigh,
        child: _boardList.isEmpty
            ? ListView(
                children: [
                  SizedBox(height: tokens.spacingXl * 2),
                  AppEmptyState(
                    icon: Icons.campaign_outlined,
                    title: l10n.bulletin_board,
                    subtitle: l10n.no_more_data,
                  ),
                ],
              )
            : ListView.separated(
                padding: EdgeInsets.all(tokens.spacingLg),
                itemCount: _boardList.length,
                separatorBuilder: (_, __) => SizedBox(height: tokens.spacingMd),
                itemBuilder: (context, index) {
                  final board = _boardList[index];
                  return Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: EdgeInsets.all(tokens.spacingLg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(board.title, style: theme.textTheme.titleLarge),
                          SizedBox(height: tokens.spacingSm),
                          HtmlWidget(
                            board.content,
                            onTapUrl: (url) {
                              return launchUrl(Uri.parse(url));
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
