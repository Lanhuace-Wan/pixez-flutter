import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/models/bookmark_detail.dart';
import 'package:pixez/page/picture/tag_for_illust_store.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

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
    final textTheme = Theme.of(context).textTheme;
    final mediaPadding = MediaQuery.paddingOf(context);
    final bool isEInk = userSetting.isEInkMode;

    return Observer(builder: (_) {
      final bool isPublic = _store.restrict == "public";
      final int selectedCount =
          _store.checkList.where((checked) => checked).length;

      return Column(
        children: <Widget>[
          AppBar(
            title: Text(I18n.of(context).bookmark_tag),
            actions: [
              IconButton(
                tooltip: I18n.of(context).all,
                icon: const Icon(Icons.select_all),
                onPressed: () {
                  HapticUtil.selectionClick();
                  _store.checkAll();
                },
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isPublic ? Icons.public : Icons.lock_outline,
                    size: 18,
                    color: isPublic
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isPublic
                        ? I18n.of(context).public
                        : I18n.of(context).private,
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isPublic
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Switch(
                    onChanged: (bool value) {
                      HapticUtil.selectionClick();
                      _store.setRestrict(value);
                    },
                    value: isPublic,
                  ),
                ],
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
                          HapticUtil.light();
                          _store.insert(TagsR(isRegistered: true, name: value));
                        }
                        textEditingController.clear();
                      },
                      decoration: InputDecoration(
                        hintText: I18n.of(context).tag,
                        prefixIcon: const Icon(Icons.new_label_outlined),
                        suffixIcon: Padding(
                          padding: const EdgeInsets.only(right: 6.0),
                          child: IconButton.filledTonal(
                            icon: const Icon(Icons.add),
                            onPressed: () {
                              final value =
                                  textEditingController.value.text.trim();
                              if (value.isNotEmpty) {
                                HapticUtil.light();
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
                  ),
                  if (_store.checkList.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        tokens.spacingLg + mediaPadding.left,
                        0,
                        tokens.spacingLg + mediaPadding.right,
                        tokens.spacingXs,
                      ),
                      child: Row(
                        children: [
                          Text(
                            '${I18n.of(context).tag} ($selectedCount / ${_store.checkList.length})',
                            style: textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  Divider(height: 1, color: colorScheme.outlineVariant),
                  Expanded(
                    child: _store.errorMessage == null
                        ? ListView.separated(
                            padding: EdgeInsets.fromLTRB(
                              tokens.spacingMd + mediaPadding.left,
                              tokens.spacingSm,
                              tokens.spacingMd + mediaPadding.right,
                              tokens.spacingMd,
                            ),
                            itemCount: _store.checkList.length,
                            separatorBuilder: (_, __) =>
                                SizedBox(height: tokens.spacingXs),
                            itemBuilder: (BuildContext context, int index) {
                              final bool checked = _store.checkList[index];
                              return DecoratedBox(
                                decoration: BoxDecoration(
                                  color: checked
                                      ? colorScheme.secondaryContainer
                                            .withValues(
                                              alpha: isEInk ? 1.0 : 0.45,
                                            )
                                      : colorScheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(
                                    tokens.radiusMd,
                                  ),
                                  border: isEInk
                                      ? Border.all(
                                          color: checked
                                              ? colorScheme.outline
                                              : colorScheme.outlineVariant,
                                          width: 1,
                                        )
                                      : null,
                                ),
                                child: CheckboxListTile(
                                  dense: true,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      tokens.radiusMd,
                                    ),
                                  ),
                                  title: Text(
                                    '#${_store.tags[index].name}',
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: checked
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                  value: checked,
                                  onChanged: (bool? value) {
                                    if (value != null) {
                                      HapticUtil.selectionClick();
                                      _store.check(index, value);
                                    }
                                  },
                                ),
                              );
                            },
                          )
                        : AppErrorState(
                            message: _store.errorMessage,
                            retryLabel: I18n.of(context).retry,
                            onRetry: () => _store.fetch(),
                          ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainer,
                      border: Border(
                        top: BorderSide(
                          color: colorScheme.outlineVariant,
                          width: 1,
                        ),
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          tokens.spacingLg,
                          tokens.spacingSm,
                          tokens.spacingLg,
                          tokens.spacingSm,
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: confirm,
                            icon: Icon(
                              isPublic
                                  ? Icons.favorite_rounded
                                  : Icons.lock_rounded,
                              size: 18,
                            ),
                            label: Text(
                              '${isPublic ? I18n.of(context).public : I18n.of(context).private} · ${I18n.of(context).bookmark}',
                            ),
                          ),
                        ),
                      ),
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
