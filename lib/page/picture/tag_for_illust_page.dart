import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/bookmark_detail.dart';
import 'package:pixez/page/picture/tag_for_illust_store.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';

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
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final mediaPadding = MediaQuery.paddingOf(context);

    return Observer(builder: (_) {
      return Column(
        children: <Widget>[
          AppBar(
            title: Text(
              (_store.restrict == "public"
                      ? I18n.of(context).public
                      : I18n.of(context).private) +
                  I18n.of(context).bookmark,
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.select_all),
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
              IconButton(
                icon: const Icon(Icons.check),
                onPressed: confirm,
              ),
            ],
          ),
          Expanded(
            child: AppReadableContainer(
              maxWidth: 720,
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      tokens.spacingLg + mediaPadding.left,
                      tokens.spacingSm,
                      tokens.spacingLg + mediaPadding.right,
                      tokens.spacingSm,
                    ),
                    child: TextField(
                      controller: textEditingController,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (raw) {
                        final value = raw.trim();
                        if (value.isNotEmpty) {
                          _store.insert(TagsR(isRegistered: true, name: value));
                        }
                        textEditingController.clear();
                      },
                      decoration: InputDecoration(
                        hintText: I18n.of(context).tag,
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.add),
                          onPressed: () {
                            final value =
                                textEditingController.value.text.trim();
                            if (value.isNotEmpty) {
                              _store.insert(
                                TagsR(isRegistered: true, name: value),
                              );
                            }
                            textEditingController.clear();
                          },
                        ),
                      ),
                    ),
                  ),
                  Divider(height: 1, color: colorScheme.outlineVariant),
                  Expanded(
                    child: _store.errorMessage == null
                        ? ListView.builder(
                            padding: EdgeInsets.fromLTRB(
                              mediaPadding.left,
                              0,
                              mediaPadding.right,
                              mediaPadding.bottom + tokens.spacingSm,
                            ),
                            itemCount: _store.checkList.length,
                            itemBuilder: (BuildContext context, int index) {
                              return CheckboxListTile(
                                title: Text(_store.tags[index].name),
                                value: _store.checkList[index],
                                onChanged: (bool? value) {
                                  if (value != null) {
                                    _store.check(index, value);
                                  }
                                },
                              );
                            },
                          )
                        : AppErrorState(
                            message: _store.errorMessage,
                            onRetry: () => _store.fetch(),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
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
    if (tempTags.isEmpty) tempTags = null;
    Navigator.of(context).pop({"restrict": _store.restrict, "tags": tempTags});
  }
}
