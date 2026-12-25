import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/bookmark_detail.dart';
import 'package:pixez/page/picture/tag_for_illust_store.dart';

class TagForIllustPage extends StatefulWidget {
  final int id;

  const TagForIllustPage({Key? key, required this.id}) : super(key: key);

  @override
  _TagForIllustPageState createState() => _TagForIllustPageState();
}

class _TagForIllustPageState extends State<TagForIllustPage> {
  late TagForIllustStore _store;
  final TextEditingController textEditingController = TextEditingController();

  @override
  void initState() {
    _store = TagForIllustStore(widget.id)..fetch();
    super.initState();
  }

  @override
  void dispose() {
    textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isModalSheet = ModalRoute.of(context) is ModalBottomSheetRoute;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Observer(builder: (_) {
      final content = Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
            child: Row(
              children: [
                if (!isModalSheet) const BackButton(),
                Expanded(
                  child: Text(
                    (_store.restrict == "public"
                            ? I18n.of(context).public
                            : I18n.of(context).private) +
                        I18n.of(context).bookmark,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.check_box),
                  onPressed: () {
                    _store.checkAll();
                  },
                ),
                Switch(
                  onChanged: (bool value) {
                    _store.setRestrict(value);
                  },
                  value: _store.restrict == "public",
                ),
                // 确认图标
                IconButton(
                  icon: const Icon(Icons.check),
                  onPressed: () {
                    confirm();
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: textEditingController,
              decoration: InputDecoration(
                suffixIcon: IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () {
                    final value = textEditingController.value.text.trim();
                    if (value.isNotEmpty)
                      _store.insert(TagsR(isRegistered: true, name: value));
                    textEditingController.clear();
                  },
                ),
              ),
            ),
          ),
          Expanded(
            child: _store.errorMessage == null
                ? ListView.builder(
                    padding: const EdgeInsets.all(2.0),
                    itemCount: _store.checkList.length,
                    itemBuilder: (BuildContext context, int index) {
                      return Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                _store.check(index, !_store.checkList[index]);
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Text(_store.tags[index].name),
                              ),
                            ),
                          ),
                          Checkbox(
                            onChanged: (bool? value) {
                              _store.check(index, value!);
                            },
                            activeColor:
                                Theme.of(context).colorScheme.secondary,
                            value: _store.checkList[index],
                          )
                        ],
                      );
                    },
                  )
                : Container(
                    child: Container(
                      child: Column(
                        mainAxisSize: MainAxisSize.max,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          Container(
                            height: 50,
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text(':(',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium),
                          ),
                          TextButton(
                              onPressed: () {
                                _store.fetch();
                              },
                              child: Text(I18n.of(context).retry)),
                          Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Text('${_store.errorMessage}'),
                          )
                        ],
                      ),
                    ),
                  ),
          )
        ],
      );

      return Padding(
        padding: EdgeInsets.only(bottom: viewInsetsBottom),
        child: SafeArea(
          top: !isModalSheet,
          child: isModalSheet
              ? LayoutBuilder(
                  builder: (context, constraints) {
                    final targetHeight = math.min(
                      screenHeight * 0.618,
                      constraints.maxHeight,
                    );
                    return SizedBox(height: targetHeight, child: content);
                  },
                )
              : content,
        ),
      );
    });
  }

  confirm() async {
    final tags = _store.tags;
    List<String>? tempTags = [];
    for (int i = 0; i < tags.length; i++) {
      if (tags[i].isRegistered) {
        tempTags.add(tags[i].name);
      }
    }
    if (tempTags.length == 0) tempTags = null;
    Navigator.of(context).pop({"restrict": _store.restrict, "tags": tempTags});
  }
}
