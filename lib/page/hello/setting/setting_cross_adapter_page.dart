import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class SettingCrossAdpaterPage extends StatefulWidget {
  final bool h;
  const SettingCrossAdpaterPage({Key? key, required this.h}) : super(key: key);

  @override
  State<SettingCrossAdpaterPage> createState() =>
      _SettingCrossAdpaterPageState();
}

class _SettingCrossAdpaterPageState extends State<SettingCrossAdpaterPage> {
  static const double _minWidth = 50.0;
  static const double _maxWidth = 2160.0;
  var _sliderValue = 100.0;

  @override
  void initState() {
    super.initState();
    _sliderValue = _buildSliderValue();
  }

  @override
  void dispose() {
    _persistSliderValue(_sliderValue);
    super.dispose();
  }

  void _persistSliderValue(double value) {
    final width = value.round().clamp(_minWidth.toInt(), _maxWidth.toInt());
    if (widget.h) {
      userSetting.persisitHCrossAdapterWidth(width);
      userSetting.setHCrossAdapterWidth(width);
    } else {
      userSetting.persisitCrossAdapterWidth(width);
      userSetting.setCrossAdapterWidth(width);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).cross_adapter),
      ),
      body: Builder(builder: (context) {
        final screenWidth = MediaQuery.of(context).size.width;
        final columnCount = max((screenWidth / _sliderValue), 1.0).toInt();
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Slider(
                value: _sliderValue,
                min: _minWidth,
                max: _maxWidth,
                divisions: (_maxWidth - _minWidth).toInt(),
                label: '${_sliderValue.round()} dp',
                onChanged: (value) {
                  setState(() {
                    _sliderValue = value.clamp(_minWidth, _maxWidth).toDouble();
                  });
                },
                onChangeEnd: (value) async {
                  _persistSliderValue(value);
                },
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  I18n.of(context).cross_adapter_summary(
                    _sliderValue.round(),
                    screenWidth.round(),
                    columnCount,
                  ),
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            SliverWaterfallFlow(
              gridDelegate: _buildGridDelegate(_sliderValue),
              delegate: SliverChildBuilderDelegate((context, index) {
                return AspectRatio(
                  aspectRatio: 1.0,
                  child: Container(
                    margin: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        index.toString(),
                        style: textTheme.titleMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                );
              }, childCount: 100),
            )
          ],
        );
      }),
    );
  }

  double _buildSliderValue() {
    final currentValue = (!widget.h
            ? userSetting.crossAdapterWidth
            : userSetting.hCrossAdapterWidth)
        .toDouble();
    return currentValue.clamp(_minWidth, _maxWidth).toDouble();
  }

  _buildGridDelegate(double value) {
    final count = max((MediaQuery.of(context).size.width / value), 1.0).toInt();
    return SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
      crossAxisCount: count,
    );
  }
}
