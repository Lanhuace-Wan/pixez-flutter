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

import 'dart:async';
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
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/eink_epd_service.dart';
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
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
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
          final MediaQueryData? mq = MediaQuery.maybeOf(context);
          final AppFoldableSpec spec = AppFoldableSpec.resolve(
            Size(
              constraints.maxWidth,
              constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : (mq?.size.height ??
                        AppFoldableSpec.fallback.viewportSize.height),
            ),
            mq?.displayFeatures ?? const [],
            mq?.padding ?? EdgeInsets.zero,
            Directionality.maybeOf(context) ?? TextDirection.ltr,
          );

          final Widget pickerWidget = Padding(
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
              pickerAreaBorderRadius: BorderRadius.circular(tokens.radiusMd),
            ),
          );

          final EdgeInsets safePadding = MediaQuery.paddingOf(context);
          final bool isRtl =
              Directionality.maybeOf(context) == TextDirection.rtl;

          if (spec.preferTwoPane && constraints.maxWidth >= 720.0) {
            return AppAdaptiveTwoPane(
              spec: spec,
              primaryRatio: 0.52,
              allowTabletop: false,
              primary: SingleChildScrollView(
                padding: EdgeInsets.only(
                  left: isRtl ? 0.0 : safePadding.left,
                  right: isRtl ? safePadding.right : 0.0,
                  bottom: safePadding.bottom,
                ),
                child: pickerWidget,
              ),
              secondary: LayoutBuilder(
                builder: (paneContext, paneConstraints) {
                  final int paneColumns = max(
                    3,
                    (paneConstraints.maxWidth / 96).floor(),
                  );
                  return GridView.count(
                    padding: EdgeInsets.fromLTRB(
                      tokens.spacingLg + (isRtl ? safePadding.left : 0.0),
                      tokens.spacingLg,
                      tokens.spacingLg + (isRtl ? 0.0 : safePadding.right),
                      tokens.spacingLg + safePadding.bottom,
                    ),
                    crossAxisCount: paneColumns,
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
                  );
                },
              ),
            );
          }

          final int crossAxisCount = max(
            4,
            (min(
                      max(0.0, constraints.maxWidth - safePadding.horizontal),
                      720.0,
                    ) /
                    96)
                .floor(),
          );
          return AppReadableContainer(
            maxWidth: 720.0,
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.only(
                    left: safePadding.left,
                    right: safePadding.right,
                  ),
                  sliver: SliverToBoxAdapter(child: pickerWidget),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    tokens.spacingLg + safePadding.left,
                    0,
                    tokens.spacingLg + safePadding.right,
                    tokens.spacingXl + safePadding.bottom,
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
            ),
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

        final List<Widget> previewAndModeChildren = <Widget>[
          _ThemePreviewCard(
            colorScheme: colorScheme,
            tokens: tokens,
            variantLabel: AppThemeBuilder.schemeVariantLabel(activeVariant),
            isAmoledActive:
                !userSetting.isEInkMode && isDark && userSetting.isAMOLED,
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
                  onChanged: userSetting.isEInkMode
                      ? null
                      : (v) {
                          HapticUtil.light();
                          userSetting.setIsAMOLED(v);
                        },
                  title: const Text('AMOLED'),
                  subtitle: Text('${I18n.of(context).dark} · #000000'),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  value: userSetting.useDynamicColor,
                  onChanged: userSetting.isEInkMode
                      ? null
                      : (v) async {
                          HapticUtil.light();
                          await userSetting.setUseDynamicColor(v);
                          topStore.setTop("main");
                        },
                  title: Text(I18n.of(context).dynamic_color),
                  subtitle: const Text('Material You / Monet'),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  value: userSetting.isEInkMode,
                  onChanged: (v) async {
                    HapticUtil.light();
                    await userSetting.setIsEInkMode(v);
                  },
                  title: Text(I18n.of(context).eink_color_mode),
                  subtitle: Text(I18n.of(context).eink_color_mode_subtitle),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  value: userSetting.disableAnimations,
                  onChanged: (v) async {
                    HapticUtil.light();
                    await userSetting.setDisableAnimations(v);
                  },
                  title: Text(I18n.of(context).disable_animations_mode),
                  subtitle: Text(
                    I18n.of(context).disable_animations_mode_subtitle,
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  value: userSetting.eInkPagedBrowsing,
                  onChanged: (v) async {
                    HapticUtil.light();
                    await userSetting.setEInkPagedBrowsing(v);
                  },
                  title: Text(I18n.of(context).eink_paged_browsing),
                  subtitle: Text(
                    I18n.of(context).eink_paged_browsing_subtitle,
                  ),
                ),
              ],
            ),
          ),
        ];

        final List<Widget> paletteControlsChildren = <Widget>[
          if (userSetting.isEInkMode) ...[
            _SectionTitle(I18n.of(context).eink_color_mode),
            SizedBox(height: tokens.spacingSm),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: EdgeInsets.all(tokens.spacingLg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      I18n.of(context).eink_color_mode_subtitle,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(height: tokens.spacingMd),
                    Wrap(
                      spacing: tokens.spacingSm,
                      runSpacing: tokens.spacingSm,
                      children: [
                        for (final Color swatch in <Color>[
                          colorScheme.surface,
                          colorScheme.surfaceContainerLow,
                          colorScheme.secondaryContainer,
                          colorScheme.outlineVariant,
                          colorScheme.onSurface,
                        ])
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: swatch,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colorScheme.outline,
                                width: 1.5,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: tokens.spacingLg),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    leading: const Icon(Icons.display_settings_outlined),
                    title: Text(I18n.of(context).eink_full_refresh_interval),
                    subtitle: Text(
                      I18n.of(context).eink_full_refresh_interval_summary,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      tokens.spacingLg,
                      0,
                      tokens.spacingLg,
                      tokens.spacingMd,
                    ),
                    child: Wrap(
                      spacing: tokens.spacingSm,
                      runSpacing: tokens.spacingSm,
                      children: [
                        for (final int cadence in const <int>[1, 3, 5, 10, 0])
                          ChoiceChip(
                            label: Text(
                              _eInkRefreshCadenceLabel(context, cadence),
                            ),
                            selected:
                                userSetting.eInkFullRefreshInterval == cadence,
                            onSelected: (bool isSelected) async {
                              if (!isSelected) return;
                              HapticUtil.selectionClick();
                              await userSetting.setEInkFullRefreshInterval(
                                cadence,
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      tokens.spacingLg,
                      0,
                      tokens.spacingLg,
                      tokens.spacingLg,
                    ),
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(I18n.of(context).eink_manual_full_refresh),
                      onPressed: () {
                        HapticUtil.light();
                        unawaited(EinkEpdService.instance.refreshFull());
                      },
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: tokens.spacingXl),
          ] else ...[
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
                        selected:
                            activeVariant ==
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
                          for (final color in AppThemeBuilder.seedColorPresets)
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
        ];

        return Scaffold(
          appBar: AppBar(title: Text(I18n.of(context).theme)),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final MediaQueryData? mq = MediaQuery.maybeOf(context);
              final EdgeInsets safePadding = MediaQuery.paddingOf(context);
              final TextDirection direction =
                  Directionality.maybeOf(context) ?? TextDirection.ltr;
              final bool isRtl = direction == TextDirection.rtl;
              final AppFoldableSpec spec = AppFoldableSpec.resolve(
                Size(
                  constraints.maxWidth,
                  constraints.maxHeight.isFinite
                      ? constraints.maxHeight
                      : (mq?.size.height ??
                            AppFoldableSpec.fallback.viewportSize.height),
                ),
                mq?.displayFeatures ?? const [],
                safePadding,
                direction,
              );

              if (spec.preferTwoPane && constraints.maxWidth >= 720.0) {
                return AppAdaptiveTwoPane(
                  spec: spec,
                  primaryRatio: 0.46,
                  allowTabletop: false,
                  primary: ListView(
                    padding: EdgeInsets.fromLTRB(
                      tokens.spacingLg + (isRtl ? 0.0 : safePadding.left),
                      tokens.spacingMd,
                      tokens.spacingLg + (isRtl ? safePadding.right : 0.0),
                      tokens.spacingMd + safePadding.bottom,
                    ),
                    children: previewAndModeChildren,
                  ),
                  secondary: ListView(
                    padding: EdgeInsets.fromLTRB(
                      tokens.spacingLg + (isRtl ? safePadding.left : 0.0),
                      tokens.spacingMd,
                      tokens.spacingLg + (isRtl ? 0.0 : safePadding.right),
                      tokens.spacingMd + safePadding.bottom,
                    ),
                    children: paletteControlsChildren,
                  ),
                );
              }

              return AppReadableContainer(
                maxWidth: 720.0,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    tokens.spacingLg + safePadding.left,
                    tokens.spacingMd,
                    tokens.spacingLg + safePadding.right,
                    tokens.spacingMd + safePadding.bottom,
                  ),
                  children: <Widget>[
                    ...previewAndModeChildren,
                    SizedBox(height: tokens.spacingLg),
                    ...paletteControlsChildren,
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  String _eInkRefreshCadenceLabel(BuildContext context, int cadence) {
    final l10n = I18n.of(context);
    return switch (cadence) {
      1 => l10n.eink_full_refresh_every_page,
      0 => l10n.eink_full_refresh_manual_only,
      _ => '$cadence',
    };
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
            width: 48,
            height: 48,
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
