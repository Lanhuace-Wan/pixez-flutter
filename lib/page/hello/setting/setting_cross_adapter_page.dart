import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:pixez/main.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class SettingCrossAdpaterPage extends StatefulWidget {
  final bool h;
  const SettingCrossAdpaterPage({Key? key, required this.h}) : super(key: key);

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

  _initMethod() {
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

  _disposeMethod() {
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cross Adapter'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double paneWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : (MediaQuery.maybeSizeOf(context)?.width ?? 360.0);
          final int count = AppFoldableSpec.waterfallCrossAxisCount(
            paneWidth,
            adapt: true,
            adaptWidth: _sliderValue.toInt(),
          );
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: AppReadableContainer(
                  maxWidth: 720.0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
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
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          'current:${_sliderValue.toInt()} pane width:${paneWidth.toStringAsFixed(0)} count:$count',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverWaterfallFlow(
                gridDelegate: SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                  crossAxisCount: count,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  return AspectRatio(
                    aspectRatio: 1.0,
                    child: Card(
                      margin: const EdgeInsets.all(12),
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      child: Center(
                        child: Text(index.toString()),
                      ),
                    ),
                  );
                }, childCount: 100),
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
