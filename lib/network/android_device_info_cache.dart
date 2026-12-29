import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

class AndroidDeviceInfoCache {
  static Future<AndroidDeviceInfo?>? _androidInfoFuture;

  @visibleForTesting
  static bool Function() isAndroid = () => Platform.isAndroid;

  @visibleForTesting
  static Future<AndroidDeviceInfo> Function() loadAndroidInfo = () =>
      DeviceInfoPlugin().androidInfo;

  static Future<AndroidDeviceInfo?> get() {
    if (!isAndroid()) {
      return Future<AndroidDeviceInfo?>.value(null);
    }
    final cached = _androidInfoFuture;
    if (cached != null) {
      return cached;
    }
    late final Future<AndroidDeviceInfo?> inFlight;
    inFlight = _fetch().catchError((Object _) {
      if (identical(_androidInfoFuture, inFlight)) {
        _androidInfoFuture = null;
      }
      return null;
    });
    _androidInfoFuture = inFlight;
    return inFlight;
  }

  static Future<AndroidDeviceInfo?> _fetch() async {
    return await loadAndroidInfo();
  }

  static void applyHeaders(
    Map<String, dynamic> headers,
    AndroidDeviceInfo? androidInfo,
  ) {
    if (androidInfo == null) return;
    headers['User-Agent'] =
        "PixivAndroidApp/5.0.166 (Android ${androidInfo.version.release}; ${androidInfo.model})";
    headers['App-OS-Version'] = "Android ${androidInfo.version.release}";
  }

  @visibleForTesting
  static void resetForTest() {
    _androidInfoFuture = null;
    isAndroid = () => Platform.isAndroid;
    loadAndroidInfo = () => DeviceInfoPlugin().androidInfo;
  }
}
