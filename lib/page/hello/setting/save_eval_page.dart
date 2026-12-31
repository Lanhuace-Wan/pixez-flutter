import 'dart:convert';

import 'package:pixez/er/toaster.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/hello/setting/save_eval_clipboard.dart';

class SaveEvalPage extends StatefulWidget {
  final String? eval;
  const SaveEvalPage({Key? key, this.eval}) : super(key: key);

  @override
  State<SaveEvalPage> createState() => _SaveEvalPageState();
}

class _SaveEvalPageState extends State<SaveEvalPage> {
  late TextEditingController _textEditingController;
  String? _fileName;
  String? _evalError;
  String? _clipboardNotice;
  bool _clipboardNoticeIsError = false;
  Illusts _illusts = Illusts(
      id: 100000,
      title: "title",
      type: "illust",
      imageUrls: ImageUrls(
        squareMedium: "https://c/xxx.jpg",
        medium: "https://c/xxx.png",
        large: "https://c/xxx.jpeg",
      ),
      caption: "caption",
      restrict: 0,
      user: User(
        id: 100000,
        name: "name",
        account: "account",
        profileImageUrls: ProfileImageUrls(
          medium: "https://c/xxxxx.jpg",
        ),
        isFollowed: false,
      ),
      tags: [
        Tags(name: "tag1", translatedName: "tag1Tranlate"),
        Tags(name: "tag2", translatedName: "tag2Tranlate"),
      ],
      tools: ["SAI"],
      createDate: "2020-12-31T00:00:00+09:00",
      pageCount: 1,
      width: 500,
      height: 500,
      sanityLevel: 6,
      xRestrict: 0,
      metaPages: [],
      totalView: 100000,
      totalComments: 1,
      totalBookmarks: 1000,
      isBookmarked: false,
      visible: true,
      isMuted: false,
      illustAIType: 0);

  String _exampleJson = "";

  @override
  void initState() {
    _textEditingController = TextEditingController(
        text: widget.eval ?? userSetting.nameEval ?? default_func_str);
    super.initState();
    _exampleJson = JsonEncoder.withIndent('  ').convert(_illusts.toJson());
  }

  final default_func_str = '''
function eval(illust, index, mime) {
  return illust.id + "_p" + index + "." + mime;
}
''';

  @override
  void dispose() {
    _textEditingController.dispose();
    FocusManager.instance.primaryFocus?.unfocus();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).script),
        actions: [
          PixEzIconButton(
            semanticLabel: I18n.of(context).apply_script_tooltip,
            onPressed: () async {
              final text = _textEditingController.text.trim();
              if (text.isEmpty) {
                setState(() {
                  _evalError = I18n.of(context).script_eval_empty_error;
                });
                return;
              }
              try {
                final string =
                    await saveStore.testEvalName(text, _illusts, 1, "png");
                if (!mounted) return;
                if (string.isEmpty) {
                  setState(() {
                    _fileName = null;
                    _evalError = I18n.of(context).script_eval_empty_error;
                  });
                  return;
                }
                setState(() {
                  _fileName = string;
                  _evalError = null;
                });
                await userSetting.setNameEval(text);
                await userSetting.setFileNameEval(1);
                if (!mounted) return;
                Navigator.of(context).pop();
              } catch (e) {
                if (!mounted) return;
                setState(() {
                  _fileName = null;
                  _evalError = I18n.of(context).script_eval_failed(e.toString());
                });
              }
            },
            icon: const Icon(Icons.check),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 4),
            ListTile(
              dense: true,
              title: Text(I18n.of(context).script_page_hint),
            ),
            ListTile(
              dense: true,
              title: Text(I18n.of(context).example_output_file_name),
              subtitle: Text(_fileName ?? I18n.of(context).undefined),
            ),
            if (_evalError != null)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                child: Material(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8.0),
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.error_outline,
                      color: colorScheme.onErrorContainer,
                    ),
                    title: Text(
                      _evalError!,
                      style: TextStyle(color: colorScheme.onErrorContainer),
                    ),
                  ),
                ),
              ),
            if (_clipboardNotice != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 4.0,
                  ),
                  child: Material(
                    color: _clipboardNoticeIsError
                        ? colorScheme.errorContainer
                        : colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(8.0),
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        _clipboardNoticeIsError
                            ? Icons.error_outline
                            : Icons.info_outline,
                        color: _clipboardNoticeIsError
                            ? colorScheme.onErrorContainer
                            : colorScheme.onSecondaryContainer,
                      ),
                      title: Text(
                        _clipboardNotice!,
                        style: TextStyle(
                          color: _clipboardNoticeIsError
                              ? colorScheme.onErrorContainer
                              : colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            SizedBox(
              height: 150,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: PixezTextFormField(
                  expands: true,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  controller: _textEditingController,
                  labelText: I18n.of(context).script_code_label,
                  hintText: I18n.of(context).script_code_hint,
                  border: const OutlineInputBorder(),
                  onChanged: (_) {
                    if (_evalError != null) {
                      setState(() {
                        _evalError = null;
                      });
                    }
                  },
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.read_more),
              title: Text(I18n.of(context).read_script_from_scheme),
              onTap: () async {
                final value = await Clipboard.getData("text/plain");
                if (!mounted) return;
                final decoded = decodeClipboardScript(value?.text);
                switch (decoded.status) {
                  case ClipboardScriptStatus.ignored:
                    return;
                  case ClipboardScriptStatus.loaded:
                    const notice =
                        "Script loaded from clipboard. Please review it before tapping \"Run and test\".";
                    setState(() {
                      _textEditingController.text = decoded.script!;
                      _clipboardNotice = notice;
                      _clipboardNoticeIsError = false;
                      _evalError = null;
                    });
                    Toaster.showText(notice, severity: ToastSeverity.success);
                    return;
                  case ClipboardScriptStatus.invalid:
                    final errorText =
                        decoded.errorMessage ?? "Invalid script link";
                    setState(() {
                      _clipboardNotice = errorText;
                      _clipboardNoticeIsError = true;
                    });
                    Toaster.showText(errorText, severity: ToastSeverity.error);
                    return;
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.play_arrow),
              title: Text(I18n.of(context).run_and_test),
              onTap: () async {
                final text = _textEditingController.text.trim();
                if (text.isEmpty) {
                  setState(() {
                    _fileName = null;
                    _evalError = I18n.of(context).script_eval_empty_error;
                  });
                  return;
                }
                if (_clipboardNotice != null) {
                  setState(() {
                    _clipboardNotice = null;
                    _clipboardNoticeIsError = false;
                  });
                }
                await run(text);
              },
            ),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: colorScheme.error,
                    side: BorderSide(color: colorScheme.error),
                  ),
                  onPressed: () async {
                    await userSetting.setFileNameEval(0);
                    if (!mounted) return;
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.block),
                  label: Text(I18n.of(context).disable_script_mode),
                ),
              ),
            ),
            ListTile(
              title: Text(I18n.of(context).example_illust_json),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(_exampleJson),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Future<void> run(String text) async {
    try {
      final string = await saveStore.testEvalName(text, _illusts, 1, "png");
      if (!mounted) return;
      if (string.isEmpty) {
        setState(() {
          _fileName = null;
          _evalError = I18n.of(context).script_eval_empty_error;
        });
        return;
      }
      setState(() {
        _fileName = string;
        _evalError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fileName = null;
        _evalError = I18n.of(context).script_eval_failed(e.toString());
      });
    }
  }
}
