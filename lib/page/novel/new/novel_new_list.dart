

import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_lighting_list.dart';

class NovelNewList extends StatefulWidget {
  const NovelNewList({super.key});

  @override
  State<NovelNewList> createState() => _NovelNewListState();
}

class _NovelNewListState extends State<NovelNewList> {
  String restrict = 'public';
  late FutureGet futureGet;

  @override
  void initState() {
    futureGet = () => apiClient.getNovelFollow(restrict);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Align(
            alignment: Alignment.topCenter,
            child: SortGroup(
              children: [I18n.of(context).public, I18n.of(context).private],
              initIndex: restrict == 'private' ? 1 : 0,
              onChange: (index) {
                setState(() {
                  restrict = index == 0 ? 'public' : 'private';
                  futureGet = () => apiClient.getNovelFollow(restrict);
                });
              },
            ),
          ),
        ),
        Expanded(
          child: NovelLightingList(
            futureGet: futureGet,
          ),
        ),
      ]),
    );
  }
}