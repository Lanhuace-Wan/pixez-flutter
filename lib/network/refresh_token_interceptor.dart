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
 *
 */

import 'dart:async';
import 'package:dio/dio.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/models/error_message.dart';

typedef RefreshAuthTokenCallback = Future<Response<dynamic>> Function({
  required String refreshToken,
  required String deviceToken,
});

class RefreshTokenInterceptor extends Interceptor {
  static const String authorizationHeader = 'Authorization';
  static const String connectionClosedRetryExtraKey =
      '_pixez_connection_closed_retry_count';
  static const int maxConnectionClosedRetries = 2;
  static const int refreshCooldownMs = 200000;
  static const String _connectionClosedErrorMessage =
      'Connection closed before full header was received';

  final Dio _httpClient;
  final Dio _retryDio;
  final Future<String?> Function()? _tokenLoader;
  final AccountPersist? Function() _currentAccountProvider;
  final int Function() _accountIndexProvider;
  AccountProvider? _accountProvider;
  final RefreshAuthTokenCallback? _refreshAuthToken;
  final Future<void> Function(AccountPersist account)? _persistAccount;
  final int Function() _nowMillis;

  int lastRefreshTime = 0;
  Future<String?>? _refreshFuture;
  Future<String?>? _tokenLoadFuture;

  RefreshTokenInterceptor(
    Dio httpClient, {
    Future<String?> Function()? tokenLoader,
    AccountPersist? Function()? currentAccountProvider,
    int Function()? accountIndexProvider,
    AccountProvider? accountProvider,
    RefreshAuthTokenCallback? refreshAuthToken,
    Future<void> Function(AccountPersist account)? persistAccount,
    int Function()? nowMillis,
  })  : _httpClient = httpClient,
        _retryDio = Dio(httpClient.options)
          ..httpClientAdapter = httpClient.httpClientAdapter,
        _tokenLoader = tokenLoader,
        _currentAccountProvider = currentAccountProvider ?? (() => null),
        _accountIndexProvider = accountIndexProvider ?? (() => 0),
        _accountProvider = accountProvider,
        _refreshAuthToken = refreshAuthToken,
        _persistAccount = persistAccount,
        _nowMillis = nowMillis ?? (() => DateTime.now().millisecondsSinceEpoch);

  Future<String?> getToken() async {
    if (_tokenLoader != null) {
      return _tokenLoader();
    }
    final token = _currentAccountProvider()?.accessToken; //可能读的时候没有错的快，导致now为null
    if (token != null) {
      return "Bearer $token";
    }
    final inFlight = _tokenLoadFuture;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _loadFallbackToken();
    _tokenLoadFuture = future;
    try {
      return await future;
    } finally {
      if (identical(_tokenLoadFuture, future)) {
        _tokenLoadFuture = null;
      }
    }
  }

  Future<String?> _loadFallbackToken() async {
    final accountProvider = _accountProvider ??= AccountProvider();
    await accountProvider.open();
    final all = await accountProvider.getAllAccount();
    if (all.isEmpty) return null;
    final idx = _accountIndexProvider();
    final safeIndex = (idx >= 0 && idx < all.length) ? idx : 0;
    return "Bearer ${all[safeIndex].accessToken}";
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!options.path.contains('v1/walkthrough/illusts')) {
      options.headers[authorizationHeader] = await getToken();
      if (options.headers[authorizationHeader] == null) {
        return handler.reject(DioException(requestOptions: options));
      }
    }
    return handler.next(options);
  }

  int bti(bool bool) {
    if (bool) {
      return 1;
    } else {
      return 0;
    }
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    return handler.next(response);
  }

  void _syncRetryClient() {
    _retryDio.options = _httpClient.options;
    _retryDio.httpClientAdapter = _httpClient.httpClientAdapter;
  }

  Future<Response<dynamic>> _retryRequest(
    RequestOptions options, {
    String? authorization,
  }) {
    _syncRetryClient();
    final retryHeaders = Map<String, dynamic>.from(options.headers)
      ..addAll(_httpClient.options.headers);
    if (authorization != null) {
      retryHeaders[authorizationHeader] = authorization;
    }
    if (options.contentType != null) {
      retryHeaders.removeWhere(
        (key, _) => key.toLowerCase() == Headers.contentTypeHeader,
      );
    }
    return _retryDio.request<dynamic>(
      options.path,
      data: options.data,
      queryParameters: options.queryParameters,
      cancelToken: options.cancelToken,
      onSendProgress: options.onSendProgress,
      onReceiveProgress: options.onReceiveProgress,
      options: Options(
        method: options.method,
        headers: retryHeaders,
        contentType: options.contentType,
        responseType: options.responseType,
        extra: Map<String, dynamic>.from(options.extra),
        followRedirects: options.followRedirects,
        maxRedirects: options.maxRedirects,
        validateStatus: options.validateStatus,
        receiveDataWhenStatusError: options.receiveDataWhenStatusError,
        sendTimeout: options.sendTimeout,
        receiveTimeout: options.receiveTimeout,
        listFormat: options.listFormat,
        preserveHeaderCase: options.preserveHeaderCase,
      ),
    );
  }

  Future<String?> _refreshTokenSingleFlight(
    AccountPersist accountPersist,
  ) async {
    final existing = _refreshFuture;
    if (existing != null) {
      return existing;
    }
    final future = _performRefreshToken(accountPersist);
    _refreshFuture = future;
    try {
      return await future;
    } finally {
      if (identical(_refreshFuture, future)) {
        _refreshFuture = null;
      }
    }
  }

  Future<String?> _performRefreshToken(AccountPersist accountPersist) async {
    print("lock start ========================");
    final refreshAuthToken = _refreshAuthToken;
    if (refreshAuthToken == null) {
      throw StateError('refreshAuthToken callback is not configured');
    }
    Response response1 = await refreshAuthToken(
      refreshToken: accountPersist.refreshToken,
      deviceToken: accountPersist.deviceToken,
    );
    AccountResponse accountResponse = Account.fromJson(response1.data).response;
    final user = accountResponse.user;
    final persistAccount = _persistAccount;
    if (persistAccount != null) {
      await persistAccount(
        AccountPersist(
          userId: user.id,
          userImage: user.profileImageUrls.px170x170,
          accessToken: accountResponse.accessToken,
          refreshToken: accountResponse.refreshToken,
          deviceToken: "",
          passWord: "no more",
          name: user.name,
          account: user.account,
          mailAddress: user.mailAddress,
          isPremium: bti(user.isPremium),
          xRestrict: user.xRestrict,
          isMailAuthorized: bti(user.isMailAuthorized),
          id: accountPersist.id,
        ),
      );
    }
    lastRefreshTime = _nowMillis();
    print("unlock ========================");
    return "Bearer ${accountResponse.accessToken}";
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response != null && err.response!.statusCode == 400) {
      ErrorMessage errorMessage;
      try {
        final data = err.response!.data;
        if (data is! Map<String, dynamic>) {
          lastRefreshTime = 0;
          return handler.reject(err);
        }
        errorMessage = ErrorMessage.fromJson(data);
      } catch (e) {
        print(e);
        lastRefreshTime = 0;
        return handler.reject(err);
      }

      final message = errorMessage.error.message;
      if (message == null ||
          message.contains("Limit") ||
          !message.contains("OAuth")) {
        lastRefreshTime = 0;
        print("unlock ========================");
        return handler.reject(err);
      }

      String? newToken;
      final inFlight = _refreshFuture;
      if (inFlight != null) {
        try {
          newToken = await inFlight;
        } catch (e) {
          print(e);
          lastRefreshTime = 0;
          print("unlock ========================");
          return handler.reject(err);
        }
      } else if ((_nowMillis() - lastRefreshTime) > refreshCooldownMs) {
        final accountPersist = _currentAccountProvider();
        if (accountPersist == null) {
          lastRefreshTime = 0;
          print("unlock ========================");
          return handler.reject(err);
        }
        try {
          newToken = await _refreshTokenSingleFlight(accountPersist);
        } catch (e) {
          print(e);
          lastRefreshTime = 0;
          print("unlock ========================");
          return handler.reject(err);
        }
      } else {
        newToken = await getToken();
      }

      if (newToken == null) {
        return handler.reject(err);
      }

      final option = err.requestOptions;
      print("unlock retry ========================");
      option.headers[authorizationHeader] = newToken;
      try {
        final response = await _retryRequest(option, authorization: newToken);
        return handler.resolve(response);
      } on DioException catch (retryErr) {
        return handler.reject(retryErr);
      } catch (e) {
        return handler.reject(DioException(requestOptions: option, error: e));
      }
    }

    if (err.message?.contains(_connectionClosedErrorMessage) == true) {
      final options = err.requestOptions;
      int retryCount =
          (options.extra[connectionClosedRetryExtraKey] as int?) ?? 0;
      DioException lastError = err;
      while (retryCount < maxConnectionClosedRetries) {
        print('retry $retryCount =========================');
        retryCount++;
        options.extra[connectionClosedRetryExtraKey] = retryCount;
        try {
          final response = await _retryRequest(options);
          return handler.resolve(response);
        } on DioException catch (retryErr) {
          lastError = retryErr;
          if (retryErr.message?.contains(_connectionClosedErrorMessage) !=
              true) {
            return handler.reject(retryErr);
          }
        } catch (e) {
          return handler.reject(
            DioException(requestOptions: options, error: e),
          );
        }
      }
      return handler.reject(lastError);
    }

    return handler.reject(err);
  }
}
