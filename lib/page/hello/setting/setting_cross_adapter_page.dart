import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:pixez/main.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class SettingCrossAdpaterPage extends StatefulWidget {
  final bool h;
  const SettingCrossAdpaterPage({super.key, required this.h});

  @override
  State<SettingCrossAdpaterPage> createState() =>
      _SettingCrossAdpaterPageState();
}

class _SettingCrossAdpaterPageState extends State<SettingCrossAdpaterPage> {
  var _sliderValue = 100.0;
  @override
  void initState() {
    super.initState();
    _initMethod();
  }

  void _initMethod() {
    final currentValue = _buildSliderValue();
    setState(() {
      _sliderValue = currentValue;
    });
  }

  @override
  void dispose() {
    _disposeMethod();
    super.dispose();
  }

  void _disposeMethod() {
    final value = _sliderValue;
    if (widget.h) {
      userSetting.persisitHCrossAdapterWidth(value.toInt());
      userSetting.setHCrossAdapterWidth(value.toInt());
    } else {
      userSetting.persisitCrossAdapterWidth(value.toInt());
      userSetting.setCrossAdapterWidth(value.toInt());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final mediaPadding = MediaQuery.paddingOf(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cross Adapter'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double paneWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : (MediaQuery.maybeSizeOf(context)?.width ?? 360.0);
          final double contentWidth = (paneWidth - mediaPadding.horizontal)
              .clamp(120.0, double.infinity);
          final int count = AppFoldableSpec.waterfallCrossAxisCount(
            contentWidth,
            adapt: true,
            adaptWidth: _sliderValue.toInt(),
          );
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: AppReadableContainer(
                  maxWidth: 720.0,
                  padding: EdgeInsets.fromLTRB(
                    tokens.spacingLg + mediaPadding.left,
                    tokens.spacingMd,
                    tokens.spacingLg + mediaPadding.right,
                    tokens.spacingMd,
                  ),
                  child: Card(
                    margin: EdgeInsets.zero,
                    color: colorScheme.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(tokens.radiusLg),
                      side: userSetting.isEInkMode
                          ? BorderSide(
                              color: colorScheme.outlineVariant,
                              width: 1,
                            )
                          : BorderSide.none,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(tokens.spacingLg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${_sliderValue.toInt()} dp',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: tokens.spacingMd,
                                  vertical: tokens.spacingXs,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.secondaryContainer,
                                  borderRadius: BorderRadius.circular(
                                    tokens.radiusFull,
                                  ),
                                ),
                                child: Text(
                                  '${contentWidth.toStringAsFixed(0)} dp  •  $count cols',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: colorScheme.onSecondaryContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: tokens.spacingSm),
                          Slider(
                            value: _sliderValue.clamp(50.0, 2160.0),
                            min: 50,
                            max: 2160,
                            onChanged: (value) {
                              setState(() {
                                _sliderValue = value;
                              });
                            },
                            onChangeEnd: (value) async {},
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  tokens.spacingSm + mediaPadding.left,
                  0,
                  tokens.spacingSm + mediaPadding.right,
                  tokens.spacingLg + mediaPadding.bottom,
                ),
                sliver: SliverWaterfallFlow(
                  gridDelegate:
                      SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                        crossAxisCount: count,
                      ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    return AspectRatio(
                      aspectRatio: 1.0,
                      child: Card(
                        margin: EdgeInsets.all(tokens.spacingXs),
                        color: colorScheme.surfaceContainerLow,
                        child: Center(
                          child: Text(
                            '${index + 1}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    );
                  }, childCount: 24),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  double _buildSliderValue() {
    final currentValue = (!widget.h
            ? userSetting.crossAdapterWidth
            : userSetting.hCrossAdapterWidth)
        .toDouble();
    var nowAdaptWidth = max(currentValue, 50.0);
    nowAdaptWidth = min(nowAdaptWidth, 2160.0);
    return nowAdaptWidth;
  }
}
