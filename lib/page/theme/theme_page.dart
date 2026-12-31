/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/component/picker/colorpicker.dart';
import 'package:pixez/component/picker/utils.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/utils/haptic_util.dart';

class ColorPickPage extends StatefulWidget {
  static const List<Color> skinList = <Color>[
    Colors.cyan,
    Colors.pink,
    Colors.green,
    Colors.brown,
    Colors.purple,
    Colors.blue,
    Color(0xFFFB7299),
  ];

  final Color initialColor;

  ColorPickPage({required this.initialColor});

  @override
  _ColorPickPageState createState() => _ColorPickPageState();
}

class _ColorPickPageState extends State<ColorPickPage> {
  late Color pickerColor;
  @override
  void initState() {
    pickerColor = widget.initialColor;
    super.initState();
  }

  String _presetColorName(BuildContext context, int index) {
    final i18n = I18n.of(context);
    switch (index) {
      case 0:
        return i18n.theme_color_cyan;
      case 1:
        return i18n.theme_color_pink;
      case 2:
        return i18n.theme_color_green;
      case 3:
        return i18n.theme_color_brown;
      case 4:
        return i18n.theme_color_purple;
      case 5:
        return i18n.theme_color_blue;
      default:
        return i18n.theme_color_sakura_pink;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).pick_a_color),
        actions: <Widget>[
          PixEzIconButton(
              icon: const Icon(Icons.edit),
              semanticLabel: I18n.of(context).hex_color,
              onPressed: () async {
                final Color? result = await showDialog<Color>(
                  context: context,
                  builder: (context) => _HexColorDialog(
                    initialColor: pickerColor,
                  ),
                );
                if (result != null && mounted) {
                  setState(() {
                    pickerColor = result;
                  });
                }
              }),
          PixEzIconButton(
              icon: const Icon(Icons.save),
              semanticLabel: I18n.of(context).save,
              onPressed: () {
                Navigator.of(context).pop(pickerColor);
              })
        ],
      ),
      body: LayoutBuilder(builder: (context, snapshot) {
        final rowCount = max(3, (snapshot.maxWidth / 200).floor());
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: ColorPicker(
                  enableAlpha: false,
                  pickerColor: pickerColor,
                  onColorChanged: (Color color) {
                    setState(() {
                      pickerColor = color;
                    });
                  },
                  pickerAreaHeightPercent: 0.8,
                ),
              ),
            ),
            SliverGrid.count(
              crossAxisCount: rowCount,
              children: [
                for (var i = 0; i < ColorPickPage.skinList.length; i++)
                  Builder(
                    builder: (context) {
                      final color = ColorPickPage.skinList[i];
                      final colorName = _presetColorName(context, i);
                      final isSelected =
                          (pickerColor.toInt() & 0x00FFFFFF) ==
                          (color.toInt() & 0x00FFFFFF);
                      return Semantics(
                        button: true,
                        selected: isSelected,
                        label: colorName,
                        child: Tooltip(
                          message: colorName,
                          excludeFromSemantics: true,
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                pickerColor = color;
                              });
                            },
                            child: Container(
                              margin: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                color: color,
                                border: isSelected
                                    ? Border.all(
                                        color: colorScheme.outline,
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                              child: isSelected
                                  ? Center(
                                      child: Container(
                                        width: 28,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: colorScheme.surface,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.check,
                                          size: 18,
                                          color: colorScheme.primary,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      );
                    },
                  )
              ],
            )
          ],
        );
      }),
    );
  }
}

class _HexColorDialog extends StatefulWidget {
  final Color initialColor;

  const _HexColorDialog({required this.initialColor});

  @override
  State<_HexColorDialog> createState() => _HexColorDialogState();
}

class _HexColorDialogState extends State<_HexColorDialog> {
  static final RegExp _hexPattern = RegExp(r'^[0-9a-fA-F]{6}$');

  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialColor.toHexString(
        includeHashSign: false,
        enableAlpha: false,
        toUpperCase: false,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = _controller.text.trim();
    final normalized = raw.startsWith('#') ? raw.substring(1) : raw;
    if (!_hexPattern.hasMatch(normalized)) {
      final message = I18n.of(context).invalid_hex_color;
      setState(() {
        _errorText = message;
      });
      announceAccessibleError(context, message);
      return;
    }
    final parsed = colorFromHex(normalized, enableAlpha: false);
    if (parsed == null) {
      final message = I18n.of(context).invalid_hex_color;
      setState(() {
        _errorText = message;
      });
      announceAccessibleError(context, message);
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(I18n.of(context).hex_color),
      content: PixezTextFormField(
        controller: _controller,
        labelText: I18n.of(context).hex_color,
        autofocus: true,
        maxLength: 6,
        prefixText: '#',
        errorText: _errorText,
        autocorrect: false,
        enableSuggestions: false,
        onChanged: (_) {
          if (_errorText != null) {
            setState(() {
              _errorText = null;
            });
          }
        },
        onFieldSubmitted: (_) => _submit(),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(I18n.of(context).cancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(I18n.of(context).apply),
        ),
      ],
    );
  }
}

class ThemePage extends StatefulWidget {
  @override
  _ThemePageState createState() => _ThemePageState();
}

class _ThemePageState extends State<ThemePage> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).theme),
      ),
      body: Observer(builder: (_) {
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 12.0,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: [
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        label: Text(I18n.of(context).system),
                        icon: const Icon(Icons.brightness_auto_outlined),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        label: Text(I18n.of(context).light),
                        icon: const Icon(Icons.light_mode_outlined),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        label: Text(I18n.of(context).dark),
                        icon: const Icon(Icons.dark_mode_outlined),
                      ),
                    ],
                    selected: {userSetting.themeMode},
                    onSelectionChanged: (Set<ThemeMode> selection) {
                      HapticUtil.selectionClick();
                      userSetting.setThemeMode(
                        ThemeMode.values.indexOf(selection.first),
                      );
                    },
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 4.0,
                  ),
                  child: SwitchListTile(
                value: userSetting.isAMOLED,
                onChanged: (v) {
                  HapticUtil.light();
                  userSetting.setIsAMOLED(v);
                },
                title: Text("AMOLED"),
              )),
            ),
            SliverToBoxAdapter(
              child: Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 4.0,
                  ),
                  child: SwitchListTile(
                value: userSetting.useDynamicColor,
                onChanged: (v) async {
                  HapticUtil.light();
                  await userSetting.setUseDynamicColor(v);
                  topStore.setTop("main");
                },
                title: Text(I18n.of(context).dynamic_color),
              )),
            ),
            if (!userSetting.useDynamicColor)
              SliverToBoxAdapter(
                child: Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 4.0,
                  ),
                  child: ListTile(
                    leading: SizedBox(
                      width: 30,
                      height: 30,
                      child: Container(
                        decoration: BoxDecoration(
                            color: userSetting.seedColor,
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    title: Text(I18n.of(context).seed_color),
                    onTap: () {
                      _pickColor();
                    },
                  ),
                ),
              )
          ],
        );
      }),
    );
  }

  _pickColor() async {
    Color? result = await Navigator.of(context).push(MaterialPageRoute(
        builder: (context) =>
            ColorPickPage(initialColor: userSetting.seedColor)));
    if (result != null) {
      await userSetting.setThemeData(result);
      topStore.setTop("main");
    }
  }
}
