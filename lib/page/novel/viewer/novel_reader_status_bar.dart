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

  @visibleForTesting
  static void debugResetForTest() {
    _NovelReaderDeviceStatusHub.instance.reset();
  }

  @override
  State<NovelReaderTopStatusBar> createState() =>
      _NovelReaderTopStatusBarState();
}

typedef _DeviceStatusSnapshot = ({
  String timeText,
  ({int level, bool charging})? batteryInfo,
});

/// Shared singleton hub for the novel reader status bar clock and battery info.
///
/// Uses a reference-counted single periodic timer so prebuilt adjacent pages
/// and two-page spreads never spawn duplicate timers or redundant platform
/// channel calls to `EinkEpdService.getBatteryInfo()`.
class _NovelReaderDeviceStatusHub {
  _NovelReaderDeviceStatusHub._();

  static final _NovelReaderDeviceStatusHub instance =
      _NovelReaderDeviceStatusHub._();

  static const Duration _refreshInterval = Duration(seconds: 30);

  late final ValueNotifier<_DeviceStatusSnapshot> notifier =
      ValueNotifier<_DeviceStatusSnapshot>((
        timeText: _formatTime(DateTime.now()),
        batteryInfo: null,
      ));

  int _refCount = 0;
  int _generation = 0;
  Timer? _timer;

  static String _formatTime(DateTime now) {
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  void attach() {
    _refCount++;
    _syncClockOnly();
    if (_refCount == 1) {
      _generation++;
      unawaited(_refresh());
      _timer = Timer.periodic(_refreshInterval, (_) {
        unawaited(_refresh());
      });
    } else if (notifier.value.batteryInfo == null) {
      unawaited(_refresh());
    }
  }

  void detach() {
    if (_refCount <= 0) return;
    _refCount--;
    if (_refCount == 0) {
      _timer?.cancel();
      _timer = null;
      _generation++;
      notifier.value = (
        timeText: _formatTime(DateTime.now()),
        batteryInfo: null,
      );
    }
  }

  void reset() {
    _timer?.cancel();
    _timer = null;
    _refCount = 0;
    _generation++;
    notifier.value = (
      timeText: _formatTime(DateTime.now()),
      batteryInfo: null,
    );
  }

  void _syncClockOnly() {
    final nextTime = _formatTime(DateTime.now());
    final current = notifier.value;
    if (current.timeText != nextTime) {
      notifier.value = (
        timeText: nextTime,
        batteryInfo: current.batteryInfo,
      );
    }
  }

  Future<void> _refresh() async {
    if (_refCount <= 0) return;
    final int gen = ++_generation;
    final nextTime = _formatTime(DateTime.now());
    final nextBattery = await EinkEpdService.instance.getBatteryInfo();
    if (_refCount <= 0 || gen != _generation) return;
    final current = notifier.value;
    final timeChanged = nextTime != current.timeText;
    final batteryChanged =
        nextBattery?.level != current.batteryInfo?.level ||
        nextBattery?.charging != current.batteryInfo?.charging;
    if (timeChanged || batteryChanged) {
      notifier.value = (timeText: nextTime, batteryInfo: nextBattery);
    }
  }
}

class _NovelReaderTopStatusBarState extends State<NovelReaderTopStatusBar> {
  bool _attachedToHub = false;

  @override
  void initState() {
    super.initState();
    if (widget.showDeviceInfo) {
      _attachHub();
    }
  }

  @override
  void didUpdateWidget(covariant NovelReaderTopStatusBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showDeviceInfo != widget.showDeviceInfo) {
      if (widget.showDeviceInfo) {
        _attachHub();
      } else {
        _detachHub();
      }
    }
  }

  @override
  void dispose() {
    _detachHub();
    super.dispose();
  }

  void _attachHub() {
    if (_attachedToHub) return;
    _attachedToHub = true;
    _NovelReaderDeviceStatusHub.instance.attach();
  }

  void _detachHub() {
    if (!_attachedToHub) return;
    _attachedToHub = false;
    _NovelReaderDeviceStatusHub.instance.detach();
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
              if (widget.showDeviceInfo)
                ValueListenableBuilder<_DeviceStatusSnapshot>(
                  valueListenable: _NovelReaderDeviceStatusHub.instance.notifier,
                  builder: (context, status, _) {
                    final battery = status.batteryInfo;
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(width: 8),
                        Text(status.timeText, style: tabularStyle),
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
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
