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

import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/picker/colorpicker.dart';
import 'package:pixez/component/picker/utils.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';

class ColorPickPage extends StatefulWidget {
  final Color initialColor;

  const ColorPickPage({super.key, required this.initialColor});

  @override
  State<ColorPickPage> createState() => _ColorPickPageState();
}

class _ColorPickPageState extends State<ColorPickPage> {
  late Color pickerColor;

  @override
  void initState() {
    super.initState();
    pickerColor = widget.initialColor;
  }

  Future<void> _openHexDialog() async {
    final Color? result = await showDialog<Color>(
      context: context,
      builder: (dialogContext) => _HexColorDialog(initialColor: pickerColor),
    );
    if (!mounted || result == null) return;
    setState(() {
      pickerColor = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).pick_a_color),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'HEX',
            onPressed: _openHexDialog,
          ),
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: I18n.of(context).save,
            onPressed: () {
              Navigator.of(context).pop(pickerColor);
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final crossAxisCount = max(4, (constraints.maxWidth / 96).floor());
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(tokens.spacingLg),
                  child: ColorPicker(
                    enableAlpha: false,
                    pickerColor: pickerColor,
                    onColorChanged: (Color color) {
                      setState(() {
                        pickerColor = color;
                      });
                    },
                    pickerAreaHeightPercent: 0.75,
                    pickerAreaBorderRadius: BorderRadius.circular(
                      tokens.radiusMd,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  tokens.spacingLg,
                  0,
                  tokens.spacingLg,
                  tokens.spacingXl,
                ),
                sliver: SliverGrid.count(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: tokens.spacingMd,
                  crossAxisSpacing: tokens.spacingMd,
                  children: [
                    for (final preset in AppThemeBuilder.seedColorPresets)
                      _ColorSwatchTile(
                        color: preset,
                        selected: preset.toInt() == pickerColor.toInt(),
                        outlineColor: colorScheme.outlineVariant,
                        onTap: () {
                          HapticUtil.selectionClick();
                          setState(() {
                            pickerColor = preset;
                          });
                        },
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HexColorDialog extends StatefulWidget {
  const _HexColorDialog({required this.initialColor});

  final Color initialColor;

  @override
  State<_HexColorDialog> createState() => _HexColorDialogState();
}

class _HexColorDialogState extends State<_HexColorDialog> {
  late final TextEditingController _controller;
  Color? _previewColor;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _previewColor = widget.initialColor;
    _controller = TextEditingController(
      text: widget.initialColor.toHexString(
        includeHashSign: false,
        enableAlpha: false,
        toUpperCase: true,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color? _parseHex(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.startsWith('#') ? trimmed.substring(1) : trimmed;
    if (normalized.length != 6) return null;
    return colorFromHex(normalized, enableAlpha: false);
  }

  void _onChanged(String value) {
    final parsed = _parseHex(value);
    setState(() {
      _previewColor = parsed;
      _errorText = null;
    });
  }

  void _submit() {
    final parsed = _parseHex(_controller.text);
    if (parsed == null) {
      setState(() {
        _errorText = 'RRGGBB';
      });
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);
    return AlertDialog(
      title: const Text('HEX RGB'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _previewColor ?? colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(tokens.radiusSm),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
              ),
              SizedBox(width: tokens.spacingMd),
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 7,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F#]')),
                  ],
                  decoration: InputDecoration(
                    prefixText: '#',
                    hintText: '42A5F5',
                    counterText: '',
                    errorText: _errorText,
                  ),
                  onChanged: _onChanged,
                  onSubmitted: (_) => _submit(),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(I18n.of(context).cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(I18n.of(context).ok)),
      ],
    );
  }
}

class _ColorSwatchTile extends StatelessWidget {
  const _ColorSwatchTile({
    required this.color,
    required this.selected,
    required this.outlineColor,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final Color outlineColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = useWhiteForeground(color) ? Colors.white : Colors.black;
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.of(context).radiusMd),
        side: BorderSide(
          color: selected ? foreground : outlineColor,
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: selected ? Icon(Icons.check, color: foreground) : null,
        ),
      ),
    );
  }
}

class ThemePage extends StatefulWidget {
  const ThemePage({super.key});

  @override
  State<ThemePage> createState() => _ThemePageState();
}

class _ThemePageState extends State<ThemePage> {
  Future<void> _pickColor() async {
    final Color? result = await Navigator.of(context).push<Color>(
      MaterialPageRoute<Color>(
        builder: (context) => ColorPickPage(initialColor: userSetting.seedColor),
      ),
    );
    if (!mounted || result == null) return;
    await userSetting.setThemeData(result);
    topStore.setTop("main");
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Observer(
      builder: (context) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final textTheme = theme.textTheme;
        final activeVariant = userSetting.schemeVariant;
        final isDark = theme.brightness == Brightness.dark;
        final previewSeed = userSetting.useDynamicColor
            ? colorScheme.primary
            : userSetting.seedColor;

        return Scaffold(
          appBar: AppBar(title: Text(I18n.of(context).theme)),
          body: ListView(
            padding: EdgeInsets.symmetric(
              horizontal: tokens.spacingLg,
              vertical: tokens.spacingMd,
            ),
            children: [
              _ThemePreviewCard(
                colorScheme: colorScheme,
                tokens: tokens,
                variantLabel: AppThemeBuilder.schemeVariantLabel(activeVariant),
                isAmoledActive: isDark && userSetting.isAMOLED,
              ),
              SizedBox(height: tokens.spacingLg),
              _SectionTitle(I18n.of(context).theme_mode),
              SizedBox(height: tokens.spacingSm),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: <ButtonSegment<ThemeMode>>[
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.system,
                      icon: const Icon(Icons.brightness_auto_outlined, size: 18),
                      label: Text(
                        I18n.of(context).system,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.light,
                      icon: const Icon(Icons.light_mode_outlined, size: 18),
                      label: Text(
                        I18n.of(context).light,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.dark,
                      icon: const Icon(Icons.dark_mode_outlined, size: 18),
                      label: Text(
                        I18n.of(context).dark,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  selected: <ThemeMode>{userSetting.themeMode},
                  onSelectionChanged: (Set<ThemeMode> selection) {
                    if (selection.isEmpty) return;
                    HapticUtil.selectionClick();
                    userSetting.setThemeMode(selection.first.index);
                  },
                ),
              ),
              SizedBox(height: tokens.spacingLg),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    SwitchListTile(
                      value: userSetting.isAMOLED,
                      onChanged: (v) {
                        HapticUtil.light();
                        userSetting.setIsAMOLED(v);
                      },
                      title: const Text('AMOLED'),
                      subtitle: Text('${I18n.of(context).dark} · #000000'),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    SwitchListTile(
                      value: userSetting.useDynamicColor,
                      onChanged: (v) async {
                        HapticUtil.light();
                        await userSetting.setUseDynamicColor(v);
                        topStore.setTop("main");
                      },
                      title: Text(I18n.of(context).dynamic_color),
                      subtitle: const Text('Material You / Monet'),
                    ),
                  ],
                ),
              ),
              SizedBox(height: tokens.spacingLg),
              _SectionTitle('${I18n.of(context).theme} · MD3'),
              SizedBox(height: tokens.spacingSm),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: EdgeInsets.all(tokens.spacingMd),
                  child: Wrap(
                    spacing: tokens.spacingSm,
                    runSpacing: tokens.spacingSm,
                    children: [
                      for (
                        int i = 0;
                        i < AppThemeBuilder.supportedSchemeVariants.length;
                        i++
                      )
                        _buildVariantChip(
                          context: context,
                          index: i,
                          variant: AppThemeBuilder.supportedSchemeVariants[i],
                          selected: activeVariant ==
                              AppThemeBuilder.supportedSchemeVariants[i],
                          seedColor: previewSeed,
                          brightness: theme.brightness,
                        ),
                    ],
                  ),
                ),
              ),
              if (!userSetting.useDynamicColor) ...[
                SizedBox(height: tokens.spacingLg),
                _SectionTitle(I18n.of(context).seed_color),
                SizedBox(height: tokens.spacingSm),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.all(tokens.spacingLg),
                        child: Wrap(
                          spacing: tokens.spacingMd,
                          runSpacing: tokens.spacingMd,
                          children: [
                            for (final color
                                in AppThemeBuilder.seedColorPresets)
                              _SeedColorDot(
                                color: color,
                                selected:
                                    color.toInt() ==
                                    userSetting.seedColor.toInt(),
                                outlineColor: colorScheme.outlineVariant,
                                onTap: () async {
                                  HapticUtil.selectionClick();
                                  await userSetting.setThemeData(color);
                                  topStore.setTop("main");
                                },
                              ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        leading: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: userSetting.seedColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colorScheme.outlineVariant,
                            ),
                          ),
                        ),
                        title: Text(I18n.of(context).pick_a_color),
                        subtitle: Text(
                          userSetting.seedColor.toHexString(
                            includeHashSign: true,
                            enableAlpha: false,
                            toUpperCase: true,
                          ),
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _pickColor,
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(height: tokens.spacingXl),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVariantChip({
    required BuildContext context,
    required int index,
    required DynamicSchemeVariant variant,
    required bool selected,
    required Color seedColor,
    required Brightness brightness,
  }) {
    final previewScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
      dynamicSchemeVariant: variant,
    );
    return ChoiceChip(
      showCheckmark: false,
      avatar: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: previewScheme.primary,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? previewScheme.onPrimary
                : previewScheme.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: selected
            ? Icon(Icons.check, size: 10, color: previewScheme.onPrimary)
            : null,
      ),
      label: Text(AppThemeBuilder.schemeVariantLabel(variant)),
      selected: selected,
      onSelected: (bool isSelected) {
        if (!isSelected) return;
        HapticUtil.selectionClick();
        userSetting.setSchemeVariantIndex(index);
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SeedColorDot extends StatelessWidget {
  const _SeedColorDot({
    required this.color,
    required this.selected,
    required this.outlineColor,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final Color outlineColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = useWhiteForeground(color) ? Colors.white : Colors.black;
    return Semantics(
      button: true,
      selected: selected,
      label: color.toHexString(
        includeHashSign: true,
        enableAlpha: false,
        toUpperCase: true,
      ),
      child: Material(
        color: color,
        shape: CircleBorder(
          side: BorderSide(
            color: selected ? foreground : outlineColor,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: selected
                ? Icon(Icons.check, size: 20, color: foreground)
                : null,
          ),
        ),
      ),
    );
  }
}

class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({
    required this.colorScheme,
    required this.tokens,
    required this.variantLabel,
    required this.isAmoledActive,
  });

  final ColorScheme colorScheme;
  final AppTokens tokens;
  final String variantLabel;
  final bool isAmoledActive;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      padding: EdgeInsets.all(tokens.spacingLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isAmoledActive ? '$variantLabel · AMOLED' : variantLabel,
                  style: textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(tokens.radiusFull),
                ),
                child: Text(
                  'MD3',
                  style: textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.spacingMd),
          Row(
            children: [
              Expanded(
                child: _PreviewRolePill(
                  label: 'Primary',
                  background: colorScheme.primary,
                  foreground: colorScheme.onPrimary,
                  radius: tokens.radiusSm,
                ),
              ),
              SizedBox(width: tokens.spacingSm),
              Expanded(
                child: _PreviewRolePill(
                  label: 'Secondary',
                  background: colorScheme.secondaryContainer,
                  foreground: colorScheme.onSecondaryContainer,
                  radius: tokens.radiusSm,
                ),
              ),
              SizedBox(width: tokens.spacingSm),
              Expanded(
                child: _PreviewRolePill(
                  label: 'Tertiary',
                  background: colorScheme.tertiaryContainer,
                  foreground: colorScheme.onTertiaryContainer,
                  radius: tokens.radiusSm,
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.spacingSm),
          Row(
            children: [
              Expanded(
                child: _SurfaceStepBar(
                  color: colorScheme.surface,
                  borderColor: colorScheme.outlineVariant,
                ),
              ),
              SizedBox(width: tokens.spacingXs),
              Expanded(
                child: _SurfaceStepBar(
                  color: colorScheme.surfaceContainerLow,
                  borderColor: colorScheme.outlineVariant,
                ),
              ),
              SizedBox(width: tokens.spacingXs),
              Expanded(
                child: _SurfaceStepBar(
                  color: colorScheme.surfaceContainer,
                  borderColor: colorScheme.outlineVariant,
                ),
              ),
              SizedBox(width: tokens.spacingXs),
              Expanded(
                child: _SurfaceStepBar(
                  color: colorScheme.surfaceContainerHigh,
                  borderColor: colorScheme.outlineVariant,
                ),
              ),
              SizedBox(width: tokens.spacingXs),
              Expanded(
                child: _SurfaceStepBar(
                  color: colorScheme.surfaceContainerHighest,
                  borderColor: colorScheme.outlineVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreviewRolePill extends StatelessWidget {
  const _PreviewRolePill({
    required this.label,
    required this.background,
    required this.foreground,
    required this.radius,
  });

  final String label;
  final Color background;
  final Color foreground;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SurfaceStepBar extends StatelessWidget {
  const _SurfaceStepBar({required this.color, required this.borderColor});

  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 14,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: borderColor, width: 0.75),
      ),
    );
  }
}
