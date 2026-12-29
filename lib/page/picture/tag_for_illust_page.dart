import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/models/bookmark_detail.dart';
import 'package:pixez/page/picture/tag_for_illust_store.dart';

class TagForIllustPage extends StatefulWidget {
  final int id;
  final TagForIllustStore? store;

  const TagForIllustPage({Key? key, required this.id, this.store})
      : super(key: key);

  @override
  _TagForIllustPageState createState() => _TagForIllustPageState();
}

class _TagForIllustPageState extends State<TagForIllustPage> {
  late TagForIllustStore _store;
  final TextEditingController textEditingController = TextEditingController();

  @override
  void initState() {
    if (widget.store != null) {
      _store = widget.store!;
    } else {
      _store = TagForIllustStore(widget.id)..fetch();
    }
    super.initState();
  }

  @override
  void dispose() {
    textEditingController.dispose();
    super.dispose();
  }

  void _addTag() {
    final value = textEditingController.value.text.trim();
    if (value.isNotEmpty) {
      _store.insert(TagsR(isRegistered: true, name: value));
    }
    textEditingController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final isModalSheet = ModalRoute.of(context) is ModalBottomSheetRoute;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = I18n.of(context);

    return Observer(builder: (_) {
      final isPublic = _store.restrict == "public";
      final visibilityLabel = isPublic ? l10n.public : l10n.private;
      final content = Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
            child: Row(
              children: [
                if (!isModalSheet) const BackButton(),
                Expanded(
                  child: Text(
                    '$visibilityLabel ${l10n.bookmark}',
                    style: theme.textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                PixEzIconButton(
                  icon: const Icon(Icons.check_box),
                  semanticLabel: l10n.all,
                  onPressed: () {
                    _store.checkAll();
                  },
                ),
                Semantics(
                  label: visibilityLabel,
                  toggled: isPublic,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        visibilityLabel,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Switch(
                        onChanged: (bool value) {
                          _store.setRestrict(value);
                        },
                        value: isPublic,
                      ),
                    ],
                  ),
                ),
                PixEzIconButton(
                  icon: const Icon(Icons.check),
                  semanticLabel: l10n.ok,
                  onPressed: () {
                    confirm();
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: TextField(
              controller: textEditingController,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _addTag(),
              decoration: InputDecoration(
                labelText: l10n.tag,
                hintText: l10n.tag,
                border: const OutlineInputBorder(),
                suffixIcon: PixEzIconButton(
                  icon: const Icon(Icons.add),
                  semanticLabel: l10n.add,
                  onPressed: _addTag,
                ),
              ),
            ),
          ),
          Expanded(
            child: _store.errorMessage == null
                ? ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    itemCount: _store.checkList.length,
                    itemBuilder: (BuildContext context, int index) {
                      return CheckboxListTile(
                        value: _store.checkList[index],
                        onChanged: (bool? value) {
                          if (value != null) {
                            _store.check(index, value);
                          }
                        },
                        activeColor: colorScheme.primary,
                        checkColor: colorScheme.onPrimary,
                        controlAffinity: ListTileControlAffinity.trailing,
                        title: Text(_store.tags[index].name),
                      );
                    },
                  )
                : AppErrorView(
                    rawError: _store.errorMessage,
                    onRetry: () {
                      _store.fetch();
                    },
                  ),
          ),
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
