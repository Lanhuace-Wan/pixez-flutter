import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:dio_compatibility_layer/dio_compatibility_layer.dart';
import 'package:flutter/foundation.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/models/onezero_response.dart';
import 'package:rhttp/rhttp.dart' as r;

class Hoster {
  static Map<String, dynamic> _map = Map();
  static Map<String, dynamic> _constMap = {
    "app-api.pixiv.net": "210.140.139.155",
    "oauth.secure.pixiv.net": "210.140.139.155",
    "i.pximg.net": "210.140.139.133",
    "s.pximg.net": "210.140.139.133",
    "doh": "doh.dns.sb",
  };
  static Map<String, dynamic> hardMap() {
    return _map.isEmpty ? _constMap : _map;
  }

  static final List<String> QUERY_HOST = [
    'i.pximg.net',
    's.pximg.net',
    'app-api.pixiv.net',
    'oauth.secure.pixiv.net',
  ];

  static const List<String> _imageHosts = ['i.pximg.net', 's.pximg.net'];

  static Dio httpClient = Dio(
    BaseOptions(baseUrl: 'https://1dot1dot1dot1.cloudflare-dns.com'),
  );
  static Future<Dio>? _dioClientFuture;

  @visibleForTesting
  static Future<HttpClientAdapter> Function() createAdapterForTest =
      _createDefaultAdapter;

  static Future<HttpClientAdapter> _createDefaultAdapter() async {
    final compatibleClient = await r.RhttpCompatibleClient.create(
      settings: r.ClientSettings(
        dnsSettings: r.DnsSettings.static(
          overrides: {
            "1dot1dot1dot1.cloudflare-dns.com": [
              '104.16.248.249',
              '104.16.249.249',
            ],
          },
        ),
        tlsSettings: r.TlsSettings(verifyCertificates: true, sni: false),
      ),
    );
    return ConversionLayerAdapter(compatibleClient);
  }

  static Future<Dio> createDioClient() {
    final cached = _dioClientFuture;
    if (cached != null) {
      return cached;
    }
    late final Future<Dio> inFlight;
    inFlight = _initDioClient().catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      if (identical(_dioClientFuture, inFlight)) {
        _dioClientFuture = null;
      }
      Error.throwWithStackTrace(error, stackTrace);
    });
    _dioClientFuture = inFlight;
    return inFlight;
  }

  static Future<Dio> _initDioClient() async {
    final adapter = await createAdapterForTest();
    httpClient.httpClientAdapter = adapter;
    return httpClient;
  }

  static Future<void> dnsQueryAll() async {
    await _dnsQueryHosts(_imageHosts);
  }

  static Future<void> dnsQueryFetcher() async {
    await _dnsQueryHosts(_imageHosts);
  }

  static Future<void> _dnsQueryHosts(List<String> hosts) async {
    try {
      await createDioClient();
    } catch (e) {
      LPrinter.d(e);
      return;
    }
    await Future.wait(hosts.map(dnsQuery));
  }

  @visibleForTesting
  static void resetForTest() {
    _dioClientFuture = null;
    _map = Map();
    httpClient = Dio(
      BaseOptions(baseUrl: 'https://1dot1dot1dot1.cloudflare-dns.com'),
    );
    createAdapterForTest = _createDefaultAdapter;
  }

  static Future<void> initMap() async {
    try {
      for (var key in QUERY_HOST) {
        final value = Prefer.getString('h_hoster_$key');
        if (value != null) {
          _map[key] = value;
        }
      }
    } catch (e) {
      LPrinter.d(e);
    }
  }

  static Future<void> dnsQuery(String name) async {
    try {
      await createDioClient();
      Response response = await httpClient.get(
        '/dns-query',
        options: Options(headers: {'accept': 'application/dns-json'}),
        queryParameters: {'name': name},
      );
      OnezeroResponse model = OnezeroResponse.fromJson(
        jsonDecode(response.data),
      );
      final answer = model.answer.toList();
      answer.sort((l, r) => r.ttl.compareTo(l.ttl));
      final host = answer.first.data;
      if (host.contains('.')) {
        final num = host.split('.');
        bool allNum = num.every((element) => int.tryParse(element) != null);
        if (allNum) {
          _map[name] = host;
          await Prefer.setString('h_hoster_$name', host);
        }
      }
      LPrinter.d(host);
    } catch (e) {
      LPrinter.d(e);
    }
  }

  static String iPximgNet() {
    final key = "i.pximg.net";
    final result = _map[key];
    if (result == null) return _constMap[key];
    return result;
  }

  static String sPximgNet() {
    final key = "s.pximg.net";
    final result = _map[key];
    if (result == null) return _constMap[key];
    return result;
  }

  static String doh() {
    final key = "doh";
    final result = _map[key];
    if (result == null) return _constMap[key];
    return result;
  }

  static String oauth() {
    final key = "oauth.secure.pixiv.net";
    final result = _map[key];
    if (result == null) return _constMap[key];
    return result;
  }

  static String api() {
    final key = "app-api.pixiv.net";
    final result = _map[key];
    if (result == null) return _constMap[key];
    return result;
  }

  static Map<String, String> header({String? url}) {
    Map<String, String> map = {
      "referer": "https://app-api.pixiv.net/",
      "User-Agent": "PixivIOSApp/5.8.0",
    };
    return map;
  }
}
