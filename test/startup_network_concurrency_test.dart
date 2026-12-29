import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/network/account_client.dart';
import 'package:pixez/network/android_device_info_cache.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/oauth_client.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this._onFetch);

  final Future<ResponseBody> Function(RequestOptions options) _onFetch;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => _onFetch(options);
}

AndroidDeviceInfo _fakeAndroidDeviceInfo({
  String release = '14',
  String model = 'Pixel 8',
}) {
  return AndroidDeviceInfo.fromMap({
    'version': {
      'baseOS': '',
      'codename': 'REL',
      'incremental': '123456',
      'previewSdkInt': 0,
      'release': release,
      'sdkInt': 34,
      'securityPatch': '2026-01-01',
    },
    'board': 'shiba',
    'bootloader': 'slider',
    'brand': 'google',
    'device': 'shiba',
    'display': 'AP1A.240305.019',
    'fingerprint': 'google/shiba/shiba:14/AP1A/123456:user/release-keys',
    'hardware': 'shiba',
    'host': 'abfarm',
    'id': 'AP1A',
    'manufacturer': 'Google',
    'model': model,
    'product': 'shiba',
    'name': 'shiba',
    'supported32BitAbis': <String>[],
    'supported64BitAbis': <String>['arm64-v8a'],
    'supportedAbis': <String>['arm64-v8a'],
    'tags': 'release-keys',
    'time': 0,
    'type': 'user',
    'isPhysicalDevice': true,
    'freeDiskSize': 1024,
    'totalDiskSize': 2048,
    'systemFeatures': <String>[],
    'isLowRamDevice': false,
    'physicalRamSize': 8192,
    'availableRamSize': 4096,
  });
}

ResponseBody _dnsJsonResponse(List<Map<String, dynamic>> answers) {
  return ResponseBody.fromString(
    jsonEncode({'Answer': answers}),
    200,
    headers: {
      Headers.contentTypeHeader: ['application/dns-json'],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AndroidDeviceInfoCache.resetForTest();
    OAuthClient.createHttpClientAdapterForTest = null;
    ApiClient.createHttpClientAdapterForTest = null;
    AccountClient.createHttpClientAdapterForTest = null;
    Hoster.resetForTest();
  });

  group('UserSetting._applyNetworkClients concurrency and gating', () {
    test(
      'launches image cache, OAuth, and API client setup concurrently',
      () async {
        final setting = UserSetting();
        final started = <String>{};
        final allStarted = Completer<void>();
        final release = Completer<void>();

        Future<void> task(String name) async {
          started.add(name);
          if (started.length == 3 && !allStarted.isCompleted) {
            allStarted.complete();
          }
          await release.future;
        }

        setting.debugGeneratePixivCache = () => task('cache');
        setting.debugCreateOAuthDioClient = () => task('oauth');
        setting.debugCreateApiDioClient = () => task('api');

        final applyFuture = setting.applyNetworkClientsForTest();

        // Fails immediately via timeout if tasks are awaited sequentially.
        await allStarted.future.timeout(const Duration(seconds: 1));
        expect(started, {'cache', 'oauth', 'api'});

        release.complete();
        await applyFuture;
      },
    );

    test(
      'respects echOnly, force, oauthNetworkMode, and networkMode',
      () async {
        final setting = UserSetting();
        final called = <String>[];

        setting
          ..debugGeneratePixivCache = () async {
            called.add('cache');
          }
          ..debugCreateOAuthDioClient = () async {
            called.add('oauth');
          }
          ..debugCreateApiDioClient = () async {
            called.add('api');
          };

        // echOnly with only OAuth in ECH mode
        setting.oauthNetworkMode = NetworkMode.ech;
        setting.networkMode = NetworkMode.compat;
        called.clear();
        await setting.applyNetworkClientsForTest(echOnly: true);
        expect(called, ['oauth']);

        // echOnly with only API in ECH mode
        setting.oauthNetworkMode = NetworkMode.standard;
        setting.networkMode = NetworkMode.ech;
        called.clear();
        await setting.applyNetworkClientsForTest(echOnly: true);
        expect(called, ['api']);

        // echOnly with neither in ECH mode
        setting.oauthNetworkMode = NetworkMode.compat;
        setting.networkMode = NetworkMode.compat;
        called.clear();
        await setting.applyNetworkClientsForTest(echOnly: true);
        expect(called, isEmpty);

        // echOnly with force: true rebuilds OAuth and API, still skips cache
        called.clear();
        await setting.applyNetworkClientsForTest(echOnly: true, force: true);
        expect(called, unorderedEquals(['oauth', 'api']));

        // default flags rebuild all three
        called.clear();
        await setting.applyNetworkClientsForTest();
        expect(called, unorderedEquals(['cache', 'oauth', 'api']));
      },
    );

    test('benchmark: wall-clock time drops from T_cache + T_oauth + T_api to max(...)', () async {
      const cacheDelay = Duration(milliseconds: 80);
      const oauthDelay = Duration(milliseconds: 90);
      const apiDelay = Duration(milliseconds: 100);

      final sequentialWatch = Stopwatch()..start();
      await Future<void>.delayed(cacheDelay);
      await Future<void>.delayed(oauthDelay);
      await Future<void>.delayed(apiDelay);
      sequentialWatch.stop();

      final setting = UserSetting();
      setting.debugGeneratePixivCache = () => Future<void>.delayed(cacheDelay);
      setting.debugCreateOAuthDioClient = () =>
          Future<void>.delayed(oauthDelay);
      setting.debugCreateApiDioClient = () => Future<void>.delayed(apiDelay);

      final parallelWatch = Stopwatch()..start();
      await setting.applyNetworkClientsForTest();
      parallelWatch.stop();

      expect(sequentialWatch.elapsedMilliseconds, greaterThanOrEqualTo(250));
      expect(parallelWatch.elapsedMilliseconds, lessThan(200));
      expect(
        parallelWatch.elapsedMilliseconds,
        lessThan((sequentialWatch.elapsedMilliseconds * 0.7).round()),
      );
    });
  });

  group('AndroidDeviceInfoCache and client header setup', () {
    test('OAuthClient, ApiClient, and AccountClient share one androidInfo lookup and set identical headers', () async {
      var androidInfoCalls = 0;
      final deviceInfo = _fakeAndroidDeviceInfo(
        release: '14',
        model: 'Pixel 8',
      );
      AndroidDeviceInfoCache.isAndroid = () => true;
      AndroidDeviceInfoCache.loadAndroidInfo = () async {
        androidInfoCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return deviceInfo;
      };

      final dummyAdapter = _FakeHttpClientAdapter(
        (_) async => ResponseBody.fromString('ok', 200),
      );
      OAuthClient.createHttpClientAdapterForTest = (_) async => dummyAdapter;
      ApiClient.createHttpClientAdapterForTest = (_) async => dummyAdapter;
      AccountClient.createHttpClientAdapterForTest = (_) async => dummyAdapter;

      final oauth = OAuthClient();
      final api = ApiClient();
      final account = AccountClient();

      await Future.wait([
        oauth.createDioClient(),
        api.createDioClient(),
        account.createDioClient(),
      ]);

      // Subsequent sequential rebuilds must still reuse the cached future.
      await oauth.createDioClient();
      await api.createDioClient();

      expect(androidInfoCalls, 1);

      const expectedUserAgent = 'PixivAndroidApp/5.0.166 (Android 14; Pixel 8)';
      const expectedOsVersion = 'Android 14';

      for (final dio in [
        oauth.httpClient,
        api.httpClient,
        account.httpClient,
      ]) {
        expect(dio.options.headers['User-Agent'], expectedUserAgent);
        expect(dio.options.headers['App-OS-Version'], expectedOsVersion);
      }
    });

    test('runs RhttpCompatibleClient creation and androidInfo lookup concurrently inside createDioClient', () async {
      final adapterStarted = Completer<void>();
      final deviceInfoStarted = Completer<void>();
      final releaseBoth = Completer<void>();

      AndroidDeviceInfoCache.isAndroid = () => true;
      AndroidDeviceInfoCache.loadAndroidInfo = () async {
        if (!deviceInfoStarted.isCompleted) {
          deviceInfoStarted.complete();
        }
        await releaseBoth.future;
        return _fakeAndroidDeviceInfo(release: '15', model: 'Pixel 9');
      };

      OAuthClient.createHttpClientAdapterForTest = (_) async {
        if (!adapterStarted.isCompleted) {
          adapterStarted.complete();
        }
        await releaseBoth.future;
        return _FakeHttpClientAdapter(
          (_) async => ResponseBody.fromString('ok', 200),
        );
      };

      final oauth = OAuthClient();
      final createFuture = oauth.createDioClient();

      // Both must have started before either completes.
      await Future.wait([adapterStarted.future, deviceInfoStarted.future])
          .timeout(const Duration(seconds: 1));

      releaseBoth.complete();
      await createFuture;

      expect(
        oauth.httpClient.options.headers['User-Agent'],
        'PixivAndroidApp/5.0.166 (Android 15; Pixel 9)',
      );
    });

    test('clears cached androidInfo future on error, preserves fallback headers, and retries later', () async {
      var attempts = 0;
      AndroidDeviceInfoCache.isAndroid = () => true;
      AndroidDeviceInfoCache.loadAndroidInfo = () async {
        attempts++;
        if (attempts == 1) {
          throw Exception('platform channel failure');
        }
        return _fakeAndroidDeviceInfo(release: '13', model: 'Pixel 7');
      };

      final dummyAdapter = _FakeHttpClientAdapter(
        (_) async => ResponseBody.fromString('ok', 200),
      );
      OAuthClient.createHttpClientAdapterForTest = (_) async => dummyAdapter;
      ApiClient.createHttpClientAdapterForTest = (_) async => dummyAdapter;

      final oauth = OAuthClient();
      final api = ApiClient();

      // First call fails silently and keeps fallback headers.
      await oauth.createDioClient();
      expect(attempts, 1);
      expect(
        oauth.httpClient.options.headers['User-Agent'],
        'PixivAndroidApp/5.0.155 (Android 6.0; Pixel C)',
      );
      expect(oauth.httpClient.options.headers['App-OS-Version'], 'Android 6.0');

      // Next call retries because the failed future was cleared.
      await api.createDioClient();
      expect(attempts, 2);
      expect(
        api.httpClient.options.headers['User-Agent'],
        'PixivAndroidApp/5.0.166 (Android 13; Pixel 7)',
      );
      expect(api.httpClient.options.headers['App-OS-Version'], 'Android 13');
    });

    test('skips androidInfo lookup on non-Android platforms', () async {
      var calls = 0;
      AndroidDeviceInfoCache.isAndroid = () => false;
      AndroidDeviceInfoCache.loadAndroidInfo = () async {
        calls++;
        return _fakeAndroidDeviceInfo();
      };

      final dummyAdapter = _FakeHttpClientAdapter(
        (_) async => ResponseBody.fromString('ok', 200),
      );
      ApiClient.createHttpClientAdapterForTest = (_) async => dummyAdapter;

      final api = ApiClient();
      await api.createDioClient();

      expect(calls, 0);
      expect(
        api.httpClient.options.headers['User-Agent'],
        'PixivAndroidApp/5.0.155 (Android 10.0; Pixel C)',
      );
      expect(api.httpClient.options.headers['App-OS-Version'], 'Android 10.0');
    });
  });

  group('Hoster DoH client reuse and concurrent queries', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await Prefer.init();
      await Prefer.remove('h_hoster_i.pximg.net');
      await Prefer.remove('h_hoster_s.pximg.net');
      Hoster.resetForTest();
    });

    test('dnsQueryAll and dnsQueryFetcher allocate one client and query both hosts concurrently', () async {
      var adapterCreates = 0;
      final requestedHosts = <String>[];
      final bothInFlight = Completer<void>();
      final releaseQueries = Completer<void>();

      late final HttpClientAdapter sharedAdapter;
      sharedAdapter = _FakeHttpClientAdapter((options) async {
        final name = options.queryParameters['name'] as String;
        requestedHosts.add(name);
        if (requestedHosts.length == 2 && !bothInFlight.isCompleted) {
          bothInFlight.complete();
        }
        await releaseQueries.future;
        final ip = name == 'i.pximg.net'
            ? '210.140.131.145'
            : '210.140.131.146';
        return _dnsJsonResponse([
          {'name': name, 'type': 1, 'TTL': 60, 'data': '1.2.3.4'},
          {'name': name, 'type': 1, 'TTL': 300, 'data': ip},
        ]);
      });

      Hoster.createAdapterForTest = () async {
        adapterCreates++;
        return sharedAdapter;
      };

      final queryAllFuture = Hoster.dnsQueryAll();

      // Fails if dnsQueryAll queries i.pximg.net and s.pximg.net sequentially.
      await bothInFlight.future.timeout(const Duration(seconds: 1));
      expect(requestedHosts, unorderedEquals(['i.pximg.net', 's.pximg.net']));

      releaseQueries.complete();
      await queryAllFuture;

      expect(adapterCreates, 1);
      expect(Hoster.httpClient.httpClientAdapter, same(sharedAdapter));
      expect(Hoster.iPximgNet(), '210.140.131.145');
      expect(Hoster.sPximgNet(), '210.140.131.146');
      expect(Prefer.getString('h_hoster_i.pximg.net'), '210.140.131.145');
      expect(Prefer.getString('h_hoster_s.pximg.net'), '210.140.131.146');

      // dnsQueryFetcher reuses the exact same DoH client without recreating it.
      await Hoster.dnsQueryFetcher();
      expect(adapterCreates, 1);
      expect(Hoster.httpClient.httpClientAdapter, same(sharedAdapter));
    });

    test('isolates per-host failures so the other host still updates _map and Prefer', () async {
      Hoster.createAdapterForTest = () async {
        return _FakeHttpClientAdapter((options) async {
          final name = options.queryParameters['name'] as String;
          if (name == 'i.pximg.net') {
            throw DioException(
              requestOptions: options,
              error: 'simulated DoH timeout',
            );
          }
          return _dnsJsonResponse([
            {'name': name, 'type': 1, 'TTL': 120, 'data': '210.140.131.199'},
          ]);
        });
      };

      await Hoster.dnsQueryAll();

      // i.pximg.net falls back to default constant map; s.pximg.net is updated.
      expect(Hoster.iPximgNet(), '210.140.139.133');
      expect(Hoster.sPximgNet(), '210.140.131.199');
      expect(Prefer.getString('h_hoster_i.pximg.net'), isNull);
      expect(Prefer.getString('h_hoster_s.pximg.net'), '210.140.131.199');
    });

    test('clears cached DoH client future on creation error so later queries recover', () async {
      var createAttempts = 0;
      Hoster.createAdapterForTest = () async {
        createAttempts++;
        if (createAttempts == 1) {
          throw StateError('failed to initialize rhttp client');
        }
        return _FakeHttpClientAdapter((options) async {
          final name = options.queryParameters['name'] as String;
          return _dnsJsonResponse([
            {'name': name, 'type': 1, 'TTL': 200, 'data': '210.140.131.201'},
          ]);
        });
      };

      // First call fails client creation without throwing out of dnsQueryAll.
      await Hoster.dnsQueryAll();
      expect(createAttempts, 1);
      expect(Hoster.iPximgNet(), '210.140.139.133');

      // Second call retries client creation and succeeds.
      await Hoster.dnsQueryAll();
      expect(createAttempts, 2);
      expect(Hoster.iPximgNet(), '210.140.131.201');
      expect(Hoster.sPximgNet(), '210.140.131.201');
    });

    test('benchmark: DoH wall-clock time drops from 2 * (T_client + T_rtt) to T_client + T_rtt', () async {
      const clientDelay = Duration(milliseconds: 80);
      const rttDelay = Duration(milliseconds: 80);

      final sequentialWatch = Stopwatch()..start();
      for (var i = 0; i < 2; i++) {
        await Future<void>.delayed(clientDelay);
        await Future<void>.delayed(rttDelay);
      }
      sequentialWatch.stop();

      var adapterCreates = 0;
      Hoster.createAdapterForTest = () async {
        adapterCreates++;
        await Future<void>.delayed(clientDelay);
        return _FakeHttpClientAdapter((options) async {
          final name = options.queryParameters['name'] as String;
          await Future<void>.delayed(rttDelay);
          return _dnsJsonResponse([
            {'name': name, 'type': 1, 'TTL': 100, 'data': '210.140.131.150'},
          ]);
        });
      };

      final parallelWatch = Stopwatch()..start();
      await Hoster.dnsQueryAll();
      parallelWatch.stop();

      expect(adapterCreates, 1);
      expect(sequentialWatch.elapsedMilliseconds, greaterThanOrEqualTo(300));
      expect(parallelWatch.elapsedMilliseconds, lessThan(250));
      expect(
        parallelWatch.elapsedMilliseconds,
        lessThan((sequentialWatch.elapsedMilliseconds * 0.75).round()),
      );
    });
  });
}
