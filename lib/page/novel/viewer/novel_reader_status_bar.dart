/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pixez/utils/eink_epd_service.dart';

/// Crisp minimalist in-app reading status bar shown at the top of the novel
/// reader while the OS status bar is hidden in immersive mode.
///
/// Displays the current chapter/novel title on the left and (when
/// [showDeviceInfo] is true) the local clock (`HH:mm`) plus Android battery
/// icon/percentage on the right.
class NovelReaderTopStatusBar extends StatefulWidget {
  const NovelReaderTopStatusBar({
    super.key,
    required this.title,
    required this.foregroundColor,
    this.showDeviceInfo = true,
    this.height = 22.0,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final Color foregroundColor;
  final bool showDeviceInfo;
  final double height;
  final EdgeInsetsGeometry padding;

  @override
  State<NovelReaderTopStatusBar> createState() =>
      _NovelReaderTopStatusBarState();
}

class _NovelReaderTopStatusBarState extends State<NovelReaderTopStatusBar> {
  static const Duration _refreshInterval = Duration(seconds: 30);

  Timer? _timer;
  late String _timeText;
  ({int level, bool charging})? _batteryInfo;

  @override
  void initState() {
    super.initState();
    _timeText = _formatTime(DateTime.now());
    if (widget.showDeviceInfo) {
      _startDeviceInfoUpdates();
    }
  }

  @override
  void didUpdateWidget(covariant NovelReaderTopStatusBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showDeviceInfo != widget.showDeviceInfo) {
      if (widget.showDeviceInfo) {
        _timeText = _formatTime(DateTime.now());
        _startDeviceInfoUpdates();
      } else {
        _stopDeviceInfoUpdates();
      }
    }
  }

  @override
  void dispose() {
    _stopDeviceInfoUpdates();
    super.dispose();
  }

  void _startDeviceInfoUpdates() {
    _timer?.cancel();
    unawaited(_refreshDeviceInfo());
    _timer = Timer.periodic(_refreshInterval, (_) {
      unawaited(_refreshDeviceInfo());
    });
  }

  void _stopDeviceInfoUpdates() {
    _timer?.cancel();
    _timer = null;
  }

  static String _formatTime(DateTime now) {
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _refreshDeviceInfo() async {
    final nextTime = _formatTime(DateTime.now());
    final nextBattery = await EinkEpdService.instance.getBatteryInfo();
    if (!mounted || !widget.showDeviceInfo) return;

    final timeChanged = nextTime != _timeText;
    final batteryChanged =
        nextBattery?.level != _batteryInfo?.level ||
        nextBattery?.charging != _batteryInfo?.charging;
    if (timeChanged || batteryChanged) {
      setState(() {
        _timeText = nextTime;
        _batteryInfo = nextBattery;
      });
    }
  }

  IconData _batteryIconFor(({int level, bool charging}) info) {
    if (info.charging) {
      return Icons.battery_charging_full;
    }
    if (info.level <= 15) {
      return Icons.battery_alert;
    }
    return Icons.battery_std;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle =
        (theme.textTheme.labelSmall ?? const TextStyle(fontSize: 11)).copyWith(
          color: widget.foregroundColor,
          fontSize: 11,
          height: 1.15,
        );
    final tabularStyle = labelStyle.copyWith(
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    final battery = _batteryInfo;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: SizedBox(
        height: widget.height,
        child: Padding(
          padding: widget.padding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: labelStyle,
                ),
              ),
              if (widget.showDeviceInfo) ...[
                const SizedBox(width: 8),
                Text(_timeText, style: tabularStyle),
                if (battery != null) ...[
                  const SizedBox(width: 6),
                  Icon(
                    _batteryIconFor(battery),
                    size: 13,
                    color: widget.foregroundColor,
                  ),
                  const SizedBox(width: 1),
                  Text('${battery.level}%', style: tabularStyle),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
