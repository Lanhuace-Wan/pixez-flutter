import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixez_network_settings.dart';
import 'package:rhttp/rhttp.dart' as r;

// Self-signed ECDSA P-256 test certificate for localhost / 127.0.0.1.
const _selfSignedCertPem = '''
-----BEGIN CERTIFICATE-----
MIIBnDCCAUGgAwIBAgIUY70I5jcR9GUT54DLFCvt9WhMCykwCgYIKoZIzj0EAwIw
FDESMBAGA1UEAwwJbG9jYWxob3N0MCAXDTI2MTIyNTA5NTA1M1oYDzIxMjYxMjAx
MDk1MDUzWjAUMRIwEAYDVQQDDAlsb2NhbGhvc3QwWTATBgcqhkjOPQIBBggqhkjO
PQMBBwNCAARKNMEcdwootI5OuA6JqK5+rgxWMHILRhWgj+bB08dXxGWunveJeVMy
INNfyW7dKO0h8SX3HBf4AYVEEiQeT2Jwo28wbTAdBgNVHQ4EFgQUUaHtt/i6I0vJ
xrddXxy5lfd6kxUwHwYDVR0jBBgwFoAUUaHtt/i6I0vJxrddXxy5lfd6kxUwDwYD
VR0TAQH/BAUwAwEB/zAaBgNVHREEEzARgglsb2NhbGhvc3SHBH8AAAEwCgYIKoZI
zj0EAwIDSQAwRgIhAI+9KPMY8lcGvyzVLSa9jyACGrbp0LjO0U4jOrn/M4pgAiEA
ilzu2Z+u0TAqsB5xI4UcB3IvIrAE0/veefhHF2G3f4Q=
-----END CERTIFICATE-----
''';

const _selfSignedKeyPem = '''
-----BEGIN PRIVATE KEY-----
MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgGRB9jGPvgP4AdktB
XAFCzh8tmf3a3BqcZ4ujOBdu74ChRANCAARKNMEcdwootI5OuA6JqK5+rgxWMHIL
RhWgj+bB08dXxGWunveJeVMyINNfyW7dKO0h8SX3HBf4AYVEEiQeT2Jw
-----END PRIVATE KEY-----
''';

void main() {
  group('PixezNetworkSettings TLS configuration', () {
    test('compatible enables certificate verification with webpki and preserves sni: false', () {
      final settings = PixezNetworkSettings.compatible();
      final tls = settings.tlsSettings;

      expect(tls, isNotNull);
      expect(tls!.verifyCertificates, isTrue);
      expect(tls.rootCertSource, r.RootCertSource.webpki);
      expect(tls.sni, isFalse);
      expect(settings.dnsSettings, isA<r.DnsSettings>());
    });

    test('forHost always keeps certificate verification enabled across all modes', () {
      const hosts = [
        PixezNetworkSettings.appApiHost,
        PixezNetworkSettings.oauthHost,
        PixezNetworkSettings.accountHost,
      ];

      for (final host in hosts) {
        final compat = PixezNetworkSettings.forHost(host, NetworkMode.compat);
        expect(compat, isNotNull);
        expect(compat!.tlsSettings, isNotNull);
        expect(compat.tlsSettings!.verifyCertificates, isTrue);
        expect(compat.tlsSettings!.rootCertSource, r.RootCertSource.webpki);
        expect(compat.tlsSettings!.sni, isFalse);

        final ech = PixezNetworkSettings.forHost(
          host,
          NetworkMode.ech,
          echLookupUrl: PixezNetworkSettings.defaultEchLookupUrl,
        );
        expect(ech, isNotNull);
        expect(ech!.tlsSettings, isNotNull);
        expect(ech.tlsSettings!.verifyCertificates, isTrue);
        expect(ech.tlsSettings!.rootCertSource, r.RootCertSource.webpki);
        expect(ech.tlsSettings!.sni, isTrue);

        final standard = PixezNetworkSettings.forHost(host, NetworkMode.standard);
        expect(standard?.tlsSettings?.verifyCertificates ?? true, isTrue);

        final standardWithProxy = PixezNetworkSettings.forHost(
          host,
          NetworkMode.standard,
          proxyUrl: 'http://127.0.0.1:7890',
        );
        expect(standardWithProxy, isNotNull);
        expect(standardWithProxy!.tlsSettings?.verifyCertificates ?? true, isTrue);
      }
    });

    test('forImages always keeps certificate verification enabled across all modes', () {
      for (final mode in [NetworkMode.compat, NetworkMode.ech]) {
        final settings = PixezNetworkSettings.forImages(
          PixezNetworkSettings.imageHost,
          mode,
        );
        expect(settings, isNotNull);
        expect(settings!.tlsSettings, isNotNull);
        expect(settings.tlsSettings!.verifyCertificates, isTrue);
        expect(settings.tlsSettings!.rootCertSource, r.RootCertSource.webpki);
        expect(settings.tlsSettings!.sni, isFalse);
      }

      final standard = PixezNetworkSettings.forImages(
        PixezNetworkSettings.imageHost,
        NetworkMode.standard,
      );
      expect(standard?.tlsSettings?.verifyCertificates ?? true, isTrue);

      final customHost = PixezNetworkSettings.forImages(
        'example.com',
        NetworkMode.compat,
      );
      expect(customHost?.tlsSettings?.verifyCertificates ?? true, isTrue);
    });
  });

  group('rhttp TLS handshake verification', () {
    HttpServer? server;

    setUpAll(() async {
      await r.Rhttp.init();

      final securityContext = SecurityContext()
        ..useCertificateChainBytes(utf8.encode(_selfSignedCertPem))
        ..usePrivateKeyBytes(utf8.encode(_selfSignedKeyPem));

      server = await HttpServer.bindSecure(
        InternetAddress.loopbackIPv4,
        0,
        securityContext,
      );
      server!.listen((request) {
        request.response
          ..statusCode = HttpStatus.ok
          ..write('ok');
        request.response.close();
      });
    });

    tearDownAll(() async {
      await server?.close(force: true);
    });

    Future<void> expectUntrustedCertRejected(r.ClientSettings? settings) async {
      final client = await r.RhttpClient.create(settings: settings);
      try {
        await expectLater(
          client.get('https://127.0.0.1:${server!.port}/'),
          throwsA(isA<r.RhttpInvalidCertificateException>()),
        );
      } finally {
        client.dispose();
      }
    }

    test('rejects self-signed certificate with PixezNetworkSettings.compatible', () async {
      await expectUntrustedCertRejected(PixezNetworkSettings.compatible());
    });

    test('rejects self-signed certificate with PixezNetworkSettings.forHost in compat mode', () async {
      await expectUntrustedCertRejected(
        PixezNetworkSettings.forHost(
          PixezNetworkSettings.appApiHost,
          NetworkMode.compat,
        ),
      );
    });

    test('rejects self-signed certificate with PixezNetworkSettings.forImages in compat and ech modes', () async {
      await expectUntrustedCertRejected(
        PixezNetworkSettings.forImages(
          PixezNetworkSettings.imageHost,
          NetworkMode.compat,
        ),
      );
      await expectUntrustedCertRejected(
        PixezNetworkSettings.forImages(
          PixezNetworkSettings.imageHost,
          NetworkMode.ech,
        ),
      );
    });
  });
}
