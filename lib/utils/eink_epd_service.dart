import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:pixez/main.dart' show userSetting;

/// Safe Dart MethodChannel bridge for Android Onyx Boox EPD hardware refreshes.
///
/// Guarantees zero side effects on non-Android platforms and non-Boox Android
/// LCD/OLED devices by caching hardware capability detection and short-circuiting
/// all refresh calls when unsupported.
class EinkEpdService {
  EinkEpdService._();

  static const String channelName = 'com.perol.pixez/eink_epd';
  static const MethodChannel _defaultChannel = MethodChannel(channelName);

  static final EinkEpdService instance = EinkEpdService._();

  MethodChannel? _channelOverride;
  bool? _forceAndroidPlatform;

  bool _initialized = false;
  Future<bool>? _initFuture;
  bool _isSupported = false;
  String _driverName = 'none';
  int _turnsSinceFullRefresh = 0;

  MethodChannel get _channel => _channelOverride ?? _defaultChannel;

  bool get _isAndroidTarget {
    if (_forceAndroidPlatform != null) {
      return _forceAndroidPlatform!;
    }
    if (_channelOverride != null) {
      return true;
    }
    return !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  }

  bool get isSupported => _isSupported;

  String get driverName => _driverName;

  int get turnsSinceFullRefresh => _turnsSinceFullRefresh;

  Future<bool> ensureInitialized() {
    if (_initialized) {
      return Future<bool>.value(_isSupported);
    }
    final inFlight = _initFuture;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _initializeInternal();
    _initFuture = future;
    return future;
  }

  Future<bool> _initializeInternal() async {
    try {
      if (!_isAndroidTarget) {
        _isSupported = false;
        _driverName = 'none';
        _initialized = true;
        return false;
      }

      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getCapabilities',
      );
      final supported = result?['supported'] == true;
      final driver = result?['driver'] as String?;
      _isSupported = supported;
      _driverName = supported ? (driver ?? 'onyx_qualcomm_epd') : 'none';
      _initialized = true;
      return _isSupported;
    } on MissingPluginException {
      _isSupported = false;
      _driverName = 'none';
      _initialized = true;
      return false;
    } on PlatformException {
      _isSupported = false;
      _driverName = 'none';
      _initialized = true;
      return false;
    } catch (_) {
      _isSupported = false;
      _driverName = 'none';
      _initialized = true;
      return false;
    } finally {
      _initFuture = null;
    }
  }

  Future<void> setEInkActive(bool active) async {
    final supported = await ensureInitialized();
    if (!supported) return;
    if (!active) {
      _turnsSinceFullRefresh = 0;
    }
    try {
      await _channel.invokeMethod<void>('setEInkActive', <String, dynamic>{
        'active': active,
      });
    } on MissingPluginException {
      // No native handler registered on this platform.
    } on PlatformException {
      // Ignore platform channel failures gracefully.
    } catch (_) {}
  }

  Future<void> refreshRegal() => _requestRefresh('regal');

  Future<void> refreshPartial() => _requestRefresh('partial');

  Future<void> refreshFull() {
    _turnsSinceFullRefresh = 0;
    return _requestRefresh('full');
  }

  Future<void> refreshFast() => _requestRefresh('fast');

  Future<void> onPageTurn({
    required bool isTextHeavy,
    int? fullRefreshInterval,
  }) async {
    if (!userSetting.isEInkMode) return;
    final supported = await ensureInitialized();
    if (!supported) return;

    final interval = fullRefreshInterval ?? userSetting.eInkFullRefreshInterval;
    _turnsSinceFullRefresh++;

    final bool shouldFullRefresh =
        interval > 0 && _turnsSinceFullRefresh >= interval;
    if (shouldFullRefresh) {
      _turnsSinceFullRefresh = 0;
    }

    Future<void> dispatch() {
      if (!userSetting.isEInkMode) return Future<void>.value();
      if (shouldFullRefresh) {
        return _requestRefresh('full');
      }
      return isTextHeavy ? refreshRegal() : refreshPartial();
    }

    WidgetsBinding? binding;
    try {
      binding = WidgetsBinding.instance;
    } catch (_) {
      binding = null;
    }

    if (binding == null ||
        (binding.schedulerPhase == SchedulerPhase.idle &&
            !binding.hasScheduledFrame)) {
      await dispatch();
      return;
    }

    binding.addPostFrameCallback((_) {
      unawaited(dispatch());
    });
  }

  void resetTurnCounter() {
    _turnsSinceFullRefresh = 0;
  }

  Future<void> _requestRefresh(String mode, {int? delayMs}) async {
    if (!userSetting.isEInkMode) return;
    final supported = await ensureInitialized();
    if (!supported) return;
    try {
      await _channel.invokeMethod<bool>('refresh', <String, dynamic>{
        'mode': mode,
        if (delayMs != null) 'delayMs': delayMs,
      });
    } on MissingPluginException {
      // No native handler registered on this platform.
    } on PlatformException {
      // Ignore platform channel failures gracefully.
    } catch (_) {}
  }

  @visibleForTesting
  void debugResetForTest({
    MethodChannel? channelOverride,
    bool? forceAndroidPlatform,
  }) {
    _channelOverride = channelOverride;
    _forceAndroidPlatform = forceAndroidPlatform;
    _initialized = false;
    _initFuture = null;
    _isSupported = false;
    _driverName = 'none';
    _turnsSinceFullRefresh = 0;
  }
}
