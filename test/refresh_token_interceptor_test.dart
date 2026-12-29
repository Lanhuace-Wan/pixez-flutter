import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/refresh_token_interceptor.dart';

typedef _FetchHandler = Future<ResponseBody> Function(
  RequestOptions options,
  Stream<Uint8List>? requestStream,
  Future<void>? cancelFuture,
);

class _MockHttpClientAdapter implements HttpClientAdapter {
  _MockHttpClientAdapter(this._onFetch);

  final _FetchHandler _onFetch;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return _onFetch(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) {}
}

class _FakeOAuthRefresher {
  _FakeOAuthRefresher({
    required this.onRefresh,
  });

  final Future<Response<dynamic>> Function(
    String refreshToken,
    String deviceToken,
  ) onRefresh;

  int refreshCallCount = 0;

  Future<Response<dynamic>> postRefreshAuthToken({
    required String refreshToken,
    required String deviceToken,
  }) async {
    refreshCallCount++;
    return onRefresh(refreshToken, deviceToken);
  }
}

/// Mirrors the pre-fix QueuedInterceptorsWrapper behavior where `onError`
/// holds the global error queue lock across each retry's network I/O,
/// serializing concurrent post-refresh retries.
class _BaselineQueuedRefreshInterceptor extends QueuedInterceptorsWrapper {
  _BaselineQueuedRefreshInterceptor(
    this._httpClient, {
    required this.onRefresh,
  }) : _retryDio = Dio(_httpClient.options)
          ..httpClientAdapter = _httpClient.httpClientAdapter;

  final Dio _httpClient;
  final Dio _retryDio;
  final Future<String> Function() onRefresh;

  String currentToken = 'expired-token';
  int lastRefreshTime = 0;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers[RefreshTokenInterceptor.authorizationHeader] =
        'Bearer $currentToken';
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode == 400) {
      final now = DateTime.now().millisecondsSinceEpoch;
      if ((now - lastRefreshTime) > 200000) {
        currentToken = await onRefresh();
        lastRefreshTime = DateTime.now().millisecondsSinceEpoch;
      }
      final option = err.requestOptions;
      final retryHeaders = Map<String, dynamic>.from(option.headers);
      retryHeaders[RefreshTokenInterceptor.authorizationHeader] =
          'Bearer $currentToken';
      _retryDio.options = _httpClient.options;
      _retryDio.httpClientAdapter = _httpClient.httpClientAdapter;
      final response = await _retryDio.request<dynamic>(
        option.path,
        data: option.data,
        queryParameters: option.queryParameters,
        cancelToken: option.cancelToken,
        options: Options(
          method: option.method,
          headers: retryHeaders,
          contentType: option.contentType,
        ),
      );
      return handler.resolve(response);
    }
    return handler.reject(err);
  }
}

AccountPersist _makeAccount({
  String accessToken = 'expired-token',
  String refreshToken = 'refresh-token-1',
}) {
  return AccountPersist(
    id: 1,
    userId: '12345',
    userImage: 'https://example.com/170.png',
    accessToken: accessToken,
    refreshToken: refreshToken,
    deviceToken: 'device-token-1',
    passWord: 'no more',
    name: 'Test User',
    account: 'test_user',
    mailAddress: 'test@example.com',
    isPremium: 1,
    xRestrict: 2,
    isMailAuthorized: 1,
  );
}

Response<dynamic> _makeRefreshResponse({
  String accessToken = 'fresh-token',
  String refreshToken = 'refresh-token-2',
}) {
  return Response<dynamic>(
    requestOptions: RequestOptions(path: '/auth/token'),
    statusCode: 200,
    data: {
      'response': {
        'access_token': accessToken,
        'expires_in': 3600,
        'token_type': 'bearer',
        'scope': '',
        'refresh_token': refreshToken,
        'user': {
          'profile_image_urls': {
            'px_16x16': 'https://example.com/16.png',
            'px_50x50': 'https://example.com/50.png',
            'px_170x170': 'https://example.com/170.png',
          },
          'id': '12345',
          'name': 'Test User',
          'account': 'test_user',
          'mail_address': 'test@example.com',
          'is_premium': true,
          'x_restrict': 2,
          'is_mail_authorized': true,
        },
      },
    },
  );
}

ResponseBody _jsonResponse(Map<String, dynamic> body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

ResponseBody _oauthExpiredResponse() {
  return _jsonResponse(
    {
      'error': {
        'user_message': '',
        'message': 'Error occurred at the OAuth process. Please check your Access Token to fix this.',
        'reason': '',
        'user_message_details': {},
      },
    },
    400,
  );
}

void main() {
  group('RefreshTokenInterceptor', () {
    test(
      'failed OAuth retry settles with handler.reject and leaves subsequent requests unblocked',
      () async {
        AccountPersist account = _makeAccount();
        final oauthClient = _FakeOAuthRefresher(
          onRefresh: (_, __) async => _makeRefreshResponse(),
        );

        final dio = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'));
        int failingEndpointCalls = 0;
        dio.httpClientAdapter = _MockHttpClientAdapter((options, _, __) async {
          if (options.path == '/v1/failing') {
            failingEndpointCalls++;
            if (failingEndpointCalls == 1) {
              return _oauthExpiredResponse();
            }
            // Retry also fails with 500
            return _jsonResponse({'error': 'server failure'}, 500);
          }
          return _jsonResponse({'ok': true}, 200);
        });

        final interceptor = RefreshTokenInterceptor(
          dio,
          currentAccountProvider: () => account,
          refreshAuthToken: oauthClient.postRefreshAuthToken,
          persistAccount: (updated) async {
            account = updated;
          },
        );
        dio.interceptors.add(interceptor);

        await expectLater(
          dio.get('/v1/failing').timeout(const Duration(seconds: 2)),
          throwsA(
            isA<DioException>().having(
              (e) => e.response?.statusCode,
              'statusCode',
              500,
            ),
          ),
        );

        expect(failingEndpointCalls, 2);
        expect(oauthClient.refreshCallCount, 1);

        // Subsequent request must not be deadlocked or blocked.
        final subsequent = await dio
            .get('/v1/healthy')
            .timeout(const Duration(seconds: 2));
        expect(subsequent.statusCode, 200);
        expect(subsequent.data['ok'], isTrue);
      },
    );

    test(
      'failed connection-closed retries exhaust up to 2 attempts, reject cleanly, and leave subsequent requests unblocked',
      () async {
        AccountPersist account = _makeAccount(accessToken: 'valid-token');
        final dio = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'));
        int dropCalls = 0;
        dio.httpClientAdapter = _MockHttpClientAdapter((options, _, __) async {
          if (options.path == '/v1/drop') {
            dropCalls++;
            throw DioException.connectionError(
              requestOptions: options,
              reason: 'Connection closed before full header was received',
            );
          }
          return _jsonResponse({'ok': true}, 200);
        });

        dio.interceptors.add(
          RefreshTokenInterceptor(
            dio,
            currentAccountProvider: () => account,
          ),
        );

        await expectLater(
          dio.get('/v1/drop').timeout(const Duration(seconds: 2)),
          throwsA(
            isA<DioException>().having(
              (e) => e.message,
              'message',
              contains('Connection closed before full header was received'),
            ),
          ),
        );

        // 1 initial attempt + 2 retries = 3 total attempts.
        expect(dropCalls, 3);

        // Subsequent request must succeed without deadlocking.
        final subsequent = await dio
            .get('/v1/healthy')
            .timeout(const Duration(seconds: 2));
        expect(subsequent.statusCode, 200);
        expect(subsequent.data['ok'], isTrue);
      },
    );

    test(
      'connection-closed retries track count per request in RequestOptions.extra without corrupting concurrent requests',
      () async {
        AccountPersist account = _makeAccount(accessToken: 'valid-token');
        final dio = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'));
        final attemptsByPath = <String, int>{};

        dio.httpClientAdapter = _MockHttpClientAdapter((options, _, __) async {
          final count = (attemptsByPath[options.path] ?? 0) + 1;
          attemptsByPath[options.path] = count;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          // Succeed on the 2nd retry (3rd total attempt) for each path.
          if (count <= 2) {
            throw DioException.connectionError(
              requestOptions: options,
              reason: 'Connection closed before full header was received',
            );
          }
          return _jsonResponse({'path': options.path, 'attempt': count}, 200);
        });

        dio.interceptors.add(
          RefreshTokenInterceptor(
            dio,
            currentAccountProvider: () => account,
          ),
        );

        // Fire 5 concurrent requests that each drop twice before succeeding.
        final responses = await Future.wait(
          List.generate(5, (i) => dio.get('/v1/search/$i')),
        ).timeout(const Duration(seconds: 3));

        for (var i = 0; i < 5; i++) {
          expect(responses[i].statusCode, 200);
          expect(responses[i].data['attempt'], 3);
          expect(attemptsByPath['/v1/search/$i'], 3);
          expect(
            responses[i]
                .requestOptions
                .extra[RefreshTokenInterceptor.connectionClosedRetryExtraKey],
            2,
          );
        }
      },
    );

    test(
      'N concurrent HTTP 400 OAuth responses invoke postRefreshAuthToken once and execute all N retries concurrently',
      () async {
        const requestCount = 8;
        AccountPersist account = _makeAccount(accessToken: 'expired-token');
        final refreshGate = Completer<void>();

        final oauthClient = _FakeOAuthRefresher(
          onRefresh: (_, __) async {
            await Future<void>.delayed(const Duration(milliseconds: 40));
            return _makeRefreshResponse(accessToken: 'fresh-token');
          },
        );

        final dio = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'));
        int activeRetries = 0;
        int maxConcurrentRetries = 0;
        int initialFailures = 0;

        dio.httpClientAdapter = _MockHttpClientAdapter((options, _, __) async {
          final auth =
              options.headers[RefreshTokenInterceptor.authorizationHeader];
          if (auth == 'Bearer expired-token') {
            initialFailures++;
            if (initialFailures == requestCount && !refreshGate.isCompleted) {
              refreshGate.complete();
            }
            return _oauthExpiredResponse();
          }
          expect(auth, 'Bearer fresh-token');
          activeRetries++;
          if (activeRetries > maxConcurrentRetries) {
            maxConcurrentRetries = activeRetries;
          }
          await Future<void>.delayed(const Duration(milliseconds: 60));
          activeRetries--;
          return _jsonResponse({'path': options.path, 'ok': true}, 200);
        });

        dio.interceptors.add(
          RefreshTokenInterceptor(
            dio,
            currentAccountProvider: () => account,
            refreshAuthToken: oauthClient.postRefreshAuthToken,
            persistAccount: (updated) async {
              account = updated;
            },
          ),
        );

        final responses = await Future.wait(
          List.generate(requestCount, (i) => dio.get('/v1/feed/$i')),
        ).timeout(const Duration(seconds: 3));

        expect(oauthClient.refreshCallCount, 1);
        expect(account.accessToken, 'fresh-token');
        expect(maxConcurrentRetries, greaterThanOrEqualTo(requestCount));
        for (var i = 0; i < requestCount; i++) {
          expect(responses[i].statusCode, 200);
          expect(responses[i].data['ok'], isTrue);
        }
      },
    );

    test(
      'HTTP 400 Limit errors, non-OAuth HTTP 400 errors, and refresh failures reset lastRefreshTime to 0 and reject original DioException',
      () async {
        AccountPersist account = _makeAccount();
        int fakeNow = 1000000;
        bool shouldFailRefresh = false;

        final oauthClient = _FakeOAuthRefresher(
          onRefresh: (_, __) async {
            if (shouldFailRefresh) {
              throw DioException(
                requestOptions: RequestOptions(path: '/auth/token'),
                message: 'refresh failed',
              );
            }
            return _makeRefreshResponse();
          },
        );

        final dio = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'));
        dio.httpClientAdapter = _MockHttpClientAdapter((options, _, __) async {
          if (options.path == '/v1/limit') {
            return _jsonResponse(
              {
                'error': {
                  'user_message': 'Rate limit exceeded',
                  'message': 'Limit reached',
                  'reason': '',
                },
              },
              400,
            );
          }
          if (options.path == '/v1/other-400') {
            return _jsonResponse(
              {
                'error': {
                  'user_message': 'Bad request',
                  'message': 'Invalid parameter',
                  'reason': '',
                },
              },
              400,
            );
          }
          return _oauthExpiredResponse();
        });

        final interceptor = RefreshTokenInterceptor(
          dio,
          currentAccountProvider: () => account,
          refreshAuthToken: oauthClient.postRefreshAuthToken,
          persistAccount: (updated) async {
            account = updated;
          },
          nowMillis: () => fakeNow,
        );
        dio.interceptors.add(interceptor);

        // 1. HTTP 400 "Limit" error resets lastRefreshTime to 0 and rejects original 400.
        interceptor.lastRefreshTime = 500000;
        await expectLater(
          dio.get('/v1/limit'),
          throwsA(
            isA<DioException>()
                .having((e) => e.response?.statusCode, 'statusCode', 400)
                .having(
                  (e) => e.requestOptions.path,
                  'path',
                  '/v1/limit',
                ),
          ),
        );
        expect(interceptor.lastRefreshTime, 0);
        expect(oauthClient.refreshCallCount, 0);

        // 2. Non-OAuth HTTP 400 error resets lastRefreshTime to 0 and rejects original 400.
        interceptor.lastRefreshTime = 500000;
        await expectLater(
          dio.get('/v1/other-400'),
          throwsA(
            isA<DioException>()
                .having((e) => e.response?.statusCode, 'statusCode', 400)
                .having(
                  (e) => e.requestOptions.path,
                  'path',
                  '/v1/other-400',
                ),
          ),
        );
        expect(interceptor.lastRefreshTime, 0);
        expect(oauthClient.refreshCallCount, 0);

        // 3. Refresh failure resets lastRefreshTime to 0 and rejects original 400 DioException.
        shouldFailRefresh = true;
        interceptor.lastRefreshTime = 500000;
        fakeNow = 800000; // > 200000ms past lastRefreshTime
        await expectLater(
          dio.get('/v1/oauth-fail'),
          throwsA(
            isA<DioException>()
                .having((e) => e.response?.statusCode, 'statusCode', 400)
                .having(
                  (e) => e.requestOptions.path,
                  'path',
                  '/v1/oauth-fail',
                ),
          ),
        );
        expect(interceptor.lastRefreshTime, 0);
        expect(oauthClient.refreshCallCount, 1);
      },
    );

    test(
      'preserves walkthrough bypass, 200000ms cooldown, and syncs updated httpClient options and adapter before retry',
      () async {
        AccountPersist account = _makeAccount(accessToken: 'expired-token');
        int fakeNow = 1000000;
        final oauthClient = _FakeOAuthRefresher(
          onRefresh: (_, __) async =>
              _makeRefreshResponse(accessToken: 'fresh-token'),
        );

        final dio = Dio(
          BaseOptions(
            baseUrl: 'https://app-api.pixiv.net',
            headers: {
              'User-Agent': 'PixivAndroidApp/5.0.155 (Android 10.0; Pixel C)',
            },
          ),
        );

        String? walkthroughAuthHeader;
        String? retryUserAgent;
        String? retryContentType;
        bool usedUpdatedAdapter = false;

        late HttpClientAdapter updatedAdapter;
        updatedAdapter = _MockHttpClientAdapter((options, _, __) async {
          usedUpdatedAdapter = true;
          retryUserAgent = options.headers['User-Agent'] as String?;
          retryContentType = options.contentType;
          return _jsonResponse({'synced': true}, 200);
        });

        dio.httpClientAdapter = _MockHttpClientAdapter((options, _, __) async {
          if (options.path.contains('v1/walkthrough/illusts')) {
            walkthroughAuthHeader =
                options.headers[RefreshTokenInterceptor.authorizationHeader]
                    as String?;
            return _jsonResponse({'illusts': []}, 200);
          }
          // Simulate createDioClient updating adapter and Android User-Agent
          // before the retry executes.
          dio.options.headers['User-Agent'] =
              'PixivAndroidApp/5.0.166 (Android 14; Pixel 8)';
          dio.httpClientAdapter = updatedAdapter;
          return _oauthExpiredResponse();
        });

        final interceptor = RefreshTokenInterceptor(
          dio,
          currentAccountProvider: () => account,
          refreshAuthToken: oauthClient.postRefreshAuthToken,
          persistAccount: (updated) async {
            account = updated;
          },
          nowMillis: () => fakeNow,
        );
        dio.interceptors.add(interceptor);

        // Walkthrough bypasses Authorization header lookup.
        final walkthroughRes = await dio.get('/v1/walkthrough/illusts');
        expect(walkthroughRes.statusCode, 200);
        expect(walkthroughAuthHeader, isNull);

        // POST request with formUrlEncodedContentType triggers refresh + synced retry.
        final postRes = await dio.post(
          '/v2/illust/bookmark/add',
          data: {'illust_id': 42, 'restrict': 'public'},
          options: Options(contentType: Headers.formUrlEncodedContentType),
        );
        expect(postRes.statusCode, 200);
        expect(postRes.data['synced'], isTrue);
        expect(usedUpdatedAdapter, isTrue);
        expect(
          retryUserAgent,
          'PixivAndroidApp/5.0.166 (Android 14; Pixel 8)',
        );
        expect(retryContentType, Headers.formUrlEncodedContentType);
        expect(oauthClient.refreshCallCount, 1);
        expect(interceptor.lastRefreshTime, fakeNow);

        // Another 400 OAuth within 200000ms cooldown reuses token without refreshing again.
        fakeNow += 50000;
        int cooldownCalls = 0;
        dio.httpClientAdapter = _MockHttpClientAdapter((options, _, __) async {
          cooldownCalls++;
          if (cooldownCalls == 1) {
            return _oauthExpiredResponse();
          }
          return _jsonResponse({'cooldown_ok': true}, 200);
        });
        final cooldownRes = await dio.get('/v1/cooldown-test');
        expect(cooldownRes.statusCode, 200);
        expect(cooldownRes.data['cooldown_ok'], isTrue);
        expect(oauthClient.refreshCallCount, 1);
      },
    );

    test(
      'benchmark: 10 concurrent failing requests at 100ms retry latency recover in parallel (~100ms) vs serial baseline (~1000ms)',
      () async {
        const concurrency = 10;
        const retryLatency = Duration(milliseconds: 100);
        const refreshLatency = Duration(milliseconds: 20);

        // --- Baseline: QueuedInterceptorsWrapper (serial retries) ---
        final baselineDio = Dio(
          BaseOptions(baseUrl: 'https://app-api.pixiv.net'),
        );
        baselineDio.httpClientAdapter = _MockHttpClientAdapter(
          (options, _, __) async {
            if (options.headers[RefreshTokenInterceptor.authorizationHeader] ==
                'Bearer expired-token') {
              return _oauthExpiredResponse();
            }
            await Future<void>.delayed(retryLatency);
            return _jsonResponse({'ok': true}, 200);
          },
        );
        baselineDio.interceptors.add(
          _BaselineQueuedRefreshInterceptor(
            baselineDio,
            onRefresh: () async {
              await Future<void>.delayed(refreshLatency);
              return 'fresh-token';
            },
          ),
        );

        final baselineSw = Stopwatch()..start();
        final baselineResponses = await Future.wait(
          List.generate(concurrency, (i) => baselineDio.get('/v1/bench/$i')),
        );
        baselineSw.stop();
        for (final res in baselineResponses) {
          expect(res.statusCode, 200);
        }

        // --- Post-fix: RefreshTokenInterceptor (single-flight + parallel retries) ---
        AccountPersist account = _makeAccount(accessToken: 'expired-token');
        final oauthClient = _FakeOAuthRefresher(
          onRefresh: (_, __) async {
            await Future<void>.delayed(refreshLatency);
            return _makeRefreshResponse(accessToken: 'fresh-token');
          },
        );

        final fixedDio = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'));
        fixedDio.httpClientAdapter = _MockHttpClientAdapter(
          (options, _, __) async {
            if (options.headers[RefreshTokenInterceptor.authorizationHeader] ==
                'Bearer expired-token') {
              return _oauthExpiredResponse();
            }
            await Future<void>.delayed(retryLatency);
            return _jsonResponse({'ok': true}, 200);
          },
        );
        fixedDio.interceptors.add(
          RefreshTokenInterceptor(
            fixedDio,
            currentAccountProvider: () => account,
            refreshAuthToken: oauthClient.postRefreshAuthToken,
            persistAccount: (updated) async {
              account = updated;
            },
          ),
        );

        final fixedSw = Stopwatch()..start();
        final fixedResponses = await Future.wait(
          List.generate(concurrency, (i) => fixedDio.get('/v1/bench/$i')),
        );
        fixedSw.stop();
        for (final res in fixedResponses) {
          expect(res.statusCode, 200);
        }

        final baselineMs = baselineSw.elapsedMilliseconds;
        final fixedMs = fixedSw.elapsedMilliseconds;
        final speedup = baselineMs / (fixedMs == 0 ? 1 : fixedMs);
        // ignore: avoid_print
        print(
          'Benchmark (10 concurrent 400 OAuth requests @ 100ms retry latency): '
          'baseline=${baselineMs}ms, post-fix=${fixedMs}ms, '
          'speedup=${speedup.toStringAsFixed(2)}x',
        );

        expect(oauthClient.refreshCallCount, 1);
        expect(baselineMs, greaterThanOrEqualTo(900));
        expect(fixedMs, lessThan(400));
        expect(speedup, greaterThanOrEqualTo(3.0));
      },
    );

    test(
      'concurrent cold-start getToken() calls coalesce into a single AccountProvider load',
      () async {
        const concurrency = 8;
        final provider = _CountingAccountProvider(
          accounts: [
            _makeAccount(accessToken: 'cold-start-token-0'),
            _makeAccount(accessToken: 'cold-start-token-1'),
          ],
          loadDelay: const Duration(milliseconds: 30),
        );
        final dio = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'));
        final interceptor = RefreshTokenInterceptor(
          dio,
          currentAccountProvider: () => null,
          accountIndexProvider: () => 1,
          accountProvider: provider,
        );

        final results = await Future.wait(
          List.generate(concurrency, (_) => interceptor.getToken()),
        );

        expect(results, everyElement('Bearer cold-start-token-1'));
        expect(provider.openCount, 1);
        expect(provider.getAllAccountCount, 1);
      },
    );

    test(
      'getToken() preserves tokenLoader precedence and returns null when no accounts exist',
      () async {
        final emptyProvider = _CountingAccountProvider(accounts: const []);
        final dio = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'));

        final emptyInterceptor = RefreshTokenInterceptor(
          dio,
          currentAccountProvider: () => null,
          accountProvider: emptyProvider,
        );
        expect(await emptyInterceptor.getToken(), isNull);
        expect(emptyProvider.openCount, 1);
        expect(emptyProvider.getAllAccountCount, 1);

        final loaderProvider = _CountingAccountProvider(
          accounts: [_makeAccount(accessToken: 'db-token')],
        );
        final loaderInterceptor = RefreshTokenInterceptor(
          dio,
          tokenLoader: () async => 'Bearer custom-loader-token',
          currentAccountProvider: () => null,
          accountProvider: loaderProvider,
        );
        expect(
          await loaderInterceptor.getToken(),
          'Bearer custom-loader-token',
        );
        expect(loaderProvider.openCount, 0);
        expect(loaderProvider.getAllAccountCount, 0);
      },
    );

    test(
      'benchmark: concurrent cold-start getToken() requests coalesce load and avoid N*M serial keystore reads',
      () async {
        const concurrency = 8;
        const accountCount = 4;
        const keystoreReadDelay = Duration(milliseconds: 20);

        // --- Baseline: each cold-start request opens DB and hydrates M accounts serially ---
        int baselineOpens = 0;
        int baselineTokenReads = 0;
        Future<String?> baselineColdStartGetToken() async {
          baselineOpens++;
          String? token;
          for (var i = 0; i < accountCount; i++) {
            baselineTokenReads++;
            await Future<void>.delayed(keystoreReadDelay);
            if (i == 0) {
              token = 'Bearer cold-token-0';
            }
          }
          return token;
        }

        // Simulate serialized cold-start waterfall across concurrent requests
        // where platform keystore channel processes reads sequentially.
        var serialChain = Future<void>.value();
        Future<String?> baselineQueuedGetToken() async {
          final prev = serialChain;
          final completer = Completer<void>();
          serialChain = completer.future;
          await prev;
          try {
            return await baselineColdStartGetToken();
          } finally {
            completer.complete();
          }
        }

        final baselineSw = Stopwatch()..start();
        final baselineTokens = await Future.wait(
          List.generate(concurrency, (_) => baselineQueuedGetToken()),
        );
        baselineSw.stop();
        expect(baselineTokens, everyElement('Bearer cold-token-0'));

        // --- Post-fix: single-flight getToken() + shared AccountProvider + parallel hydration ---
        int fixedTokenReads = 0;
        final sharedProvider = _CountingAccountProvider(
          accounts: List.generate(
            accountCount,
            (i) => _makeAccount(accessToken: 'cold-token-$i'),
          ),
          onGetAllAccount: (accounts) async {
            await Future.wait(
              accounts.map((account) async {
                fixedTokenReads++;
                await Future<void>.delayed(keystoreReadDelay);
              }),
            );
            return accounts;
          },
        );
        final dio = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'));
        final interceptor = RefreshTokenInterceptor(
          dio,
          currentAccountProvider: () => null,
          accountProvider: sharedProvider,
        );

        final fixedSw = Stopwatch()..start();
        final fixedTokens = await Future.wait(
          List.generate(concurrency, (_) => interceptor.getToken()),
        );
        fixedSw.stop();
        expect(fixedTokens, everyElement('Bearer cold-token-0'));

        final baselineMs = baselineSw.elapsedMilliseconds;
        final fixedMs = fixedSw.elapsedMilliseconds;
        final speedup = baselineMs / (fixedMs == 0 ? 1 : fixedMs);
        // ignore: avoid_print
        print(
          'Benchmark ($concurrency concurrent cold-start getToken(), $accountCount accounts @ 20ms keystore read): '
          'baseline=${baselineMs}ms (opens=$baselineOpens, reads=$baselineTokenReads), '
          'post-fix=${fixedMs}ms (opens=${sharedProvider.openCount}, reads=$fixedTokenReads), '
          'speedup=${speedup.toStringAsFixed(2)}x',
        );

        expect(baselineOpens, concurrency);
        expect(baselineTokenReads, concurrency * accountCount);
        expect(sharedProvider.openCount, 1);
        expect(sharedProvider.getAllAccountCount, 1);
        expect(fixedTokenReads, accountCount);
        expect(fixedMs, lessThan(baselineMs ~/ 2));
      },
    );
  });
}

class _CountingAccountProvider extends AccountProvider {
  _CountingAccountProvider({
    required this.accounts,
    this.loadDelay = Duration.zero,
    this.onGetAllAccount,
  });

  final List<AccountPersist> accounts;
  final Duration loadDelay;
  final Future<List<AccountPersist>> Function(List<AccountPersist> accounts)?
      onGetAllAccount;
  int openCount = 0;
  int getAllAccountCount = 0;

  @override
  Future<void> open() async {
    openCount++;
    if (loadDelay > Duration.zero) {
      await Future<void>.delayed(loadDelay);
    }
  }

  @override
  Future<List<AccountPersist>> getAllAccount() async {
    getAllAccountCount++;
    if (onGetAllAccount != null) {
      return onGetAllAccount!(accounts);
    }
    if (loadDelay > Duration.zero) {
      await Future<void>.delayed(loadDelay);
    }
    return accounts;
  }
}
