/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/er/external_url.dart';

void main() {
  group('isHttpOrHttpsScheme', () {
    test('accepts http and https case-insensitively', () {
      expect(isHttpOrHttpsScheme('http'), isTrue);
      expect(isHttpOrHttpsScheme('https'), isTrue);
      expect(isHttpOrHttpsScheme('HTTP'), isTrue);
      expect(isHttpOrHttpsScheme('HTTPS'), isTrue);
    });

    test('rejects non-http(s) and substring schemes', () {
      expect(isHttpOrHttpsScheme('httpx'), isFalse);
      expect(isHttpOrHttpsScheme('myhttp'), isFalse);
      expect(isHttpOrHttpsScheme('file'), isFalse);
      expect(isHttpOrHttpsScheme('javascript'), isFalse);
      expect(isHttpOrHttpsScheme('pixez'), isFalse);
      expect(isHttpOrHttpsScheme('pixiv'), isFalse);
      expect(isHttpOrHttpsScheme(''), isFalse);
    });
  });

  group('parseExternalUrl / validateExternalUri', () {
    test('accepts valid http and https URLs', () {
      expect(
        parseExternalUrl('https://www.pixiv.net/artworks/12345')?.toString(),
        'https://www.pixiv.net/artworks/12345',
      );
      expect(
        parseExternalUrl('http://pixiv.me/artist')?.toString(),
        'http://pixiv.me/artist',
      );
      expect(
        parseExternalUrl('https://twitter.com/artist')?.toString(),
        'https://twitter.com/artist',
      );
      expect(
        parseExternalUrl('https://x.com/artist')?.toString(),
        'https://x.com/artist',
      );
      expect(
        parseExternalUrl('https://pawoo.net/@artist')?.toString(),
        'https://pawoo.net/@artist',
      );
      expect(
        parseExternalUrl('https://example.com:8443/path?tag=@art#top')
            ?.toString(),
        'https://example.com:8443/path?tag=@art#top',
      );
      expect(
        parseExternalUrl('HTTPS://EXAMPLE.COM/Path')?.toString(),
        'https://example.com/Path',
      );
      expect(
        parseExternalUrl('https://[2001:db8::1]/status')?.toString(),
        'https://[2001:db8::1]/status',
      );
    });

    test('rejects dangerous and non-http(s) schemes', () {
      expect(parseExternalUrl('file:///etc/passwd'), isNull);
      expect(parseExternalUrl('file://pixiv.me/inert-test'), isNull);
      expect(parseExternalUrl('javascript:alert(1)'), isNull);
      expect(parseExternalUrl('javascript://example.com/%0aalert(1)'), isNull);
      expect(
        parseExternalUrl('intent://scan/#Intent;scheme=zxing;end'),
        isNull,
      );
      expect(parseExternalUrl('ms-msdt:/id PCWDiagnostic'), isNull);
      expect(parseExternalUrl('ms-msdt://id/PCWDiagnostic'), isNull);
      expect(parseExternalUrl('pixez://script?code=YWxlcnQoMSk='), isNull);
      expect(parseExternalUrl('pixez://eval?code=YWxlcnQoMSk='), isNull);
      expect(parseExternalUrl('pixiv://account/login?code=abc'), isNull);
      expect(parseExternalUrl('pixiv://illusts/12345'), isNull);
      expect(parseExternalUrl('tel:+1234567890'), isNull);
      expect(parseExternalUrl('mailto:user@example.com'), isNull);
      expect(parseExternalUrl('httpx://example.com/test'), isNull);
    });

    test('rejects empty host and missing authority', () {
      expect(parseExternalUrl('http://'), isNull);
      expect(parseExternalUrl('https://'), isNull);
      expect(parseExternalUrl('https:///path'), isNull);
      expect(parseExternalUrl('https:example.com/path'), isNull);
      expect(parseExternalUrl('/relative/path'), isNull);
      expect(validateExternalUri(Uri.parse('https:///path')), isNull);
      expect(validateExternalUri(Uri.parse('file://pixiv.me/inert-test')), isNull);
    });

    test('rejects embedded userinfo and backslash authority confusion', () {
      expect(parseExternalUrl('https://user@example.com/path'), isNull);
      expect(parseExternalUrl('https://user:pass@example.com/path'), isNull);
      expect(parseExternalUrl('https://@example.com/path'), isNull);
      expect(parseExternalUrl('https://evil.com\\@pixiv.net/path'), isNull);
      expect(parseExternalUrl('https://evil.com\\path'), isNull);
      expect(
        validateExternalUri(Uri.parse('https://user:pass@example.com/path')),
        isNull,
      );
    });

    test('rejects null, empty, whitespace, and control characters', () {
      expect(parseExternalUrl(null), isNull);
      expect(parseExternalUrl(''), isNull);
      expect(parseExternalUrl('   '), isNull);
      expect(parseExternalUrl(' https://example.com '), isNull);
      expect(parseExternalUrl('https://example.com/hello world'), isNull);
      expect(parseExternalUrl('https://example.com/\r\n'), isNull);
      expect(parseExternalUrl('https://example.com/\tpath'), isNull);
      expect(parseExternalUrl('https://example.com/\x00'), isNull);
    });
  });

  group('parseUntrustedPixivContentUrl', () {
    test('accepts legitimate pixiv content deep links', () {
      expect(
        parseUntrustedPixivContentUrl('pixiv://illusts/12345')?.toString(),
        'pixiv://illusts/12345',
      );
      expect(
        parseUntrustedPixivContentUrl('pixiv://users/67890')?.toString(),
        'pixiv://users/67890',
      );
      expect(
        parseUntrustedPixivContentUrl('pixiv://user/67890')?.toString(),
        'pixiv://user/67890',
      );
      expect(
        parseUntrustedPixivContentUrl('pixiv://novels/54321')?.toString(),
        'pixiv://novels/54321',
      );
      expect(
        parseUntrustedPixivContentUrl('pixiv://novel/54321')?.toString(),
        'pixiv://novel/54321',
      );
    });

    test('rejects privileged internal routes and other schemes', () {
      expect(
        parseUntrustedPixivContentUrl('pixiv://account/login?code=abc'),
        isNull,
      );
      expect(
        parseUntrustedPixivContentUrl('pixez://script?code=YWxlcnQoMSk='),
        isNull,
      );
      expect(
        parseUntrustedPixivContentUrl('pixez://eval?code=YWxlcnQoMSk='),
        isNull,
      );
      expect(
        parseUntrustedPixivContentUrl('file://illusts/12345'),
        isNull,
      );
      expect(
        parseUntrustedPixivContentUrl('https://www.pixiv.net/artworks/12345'),
        isNull,
      );
      expect(
        parseUntrustedPixivContentUrl('pixiv://user@illusts/12345'),
        isNull,
      );
      expect(
        parseUntrustedPixivContentUrl('pixiv://illusts/12345 '),
        isNull,
      );
    });
  });
}
