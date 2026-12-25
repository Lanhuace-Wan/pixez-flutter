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
import 'package:pixez/er/pixivision_uri.dart';

void main() {
  group('normalizePixivisionUrl / normalizePixivisionUri', () {
    test('accepts valid https pixivision URLs', () {
      expect(
        normalizePixivisionUrl('https://www.pixivision.net/zh/a/12345'),
        'https://www.pixivision.net/zh/a/12345',
      );
      expect(
        normalizePixivisionUrl('https://pixivision.net/en/a/12345'),
        'https://pixivision.net/en/a/12345',
      );
      expect(
        normalizePixivisionUrl('https://www.pixivision.net:443/zh/a/12345'),
        'https://www.pixivision.net/zh/a/12345',
      );
      expect(
        normalizePixivisionUrl('https://WWW.PIXIVISION.NET/zh/a/12345'),
        'https://www.pixivision.net/zh/a/12345',
      );
      expect(
        normalizePixivisionUrl('https://www.pixivision.net/zh/a/1?tag=@art'),
        'https://www.pixivision.net/zh/a/1?tag=@art',
      );
    });

    test('normalizes pixez scheme to https without mutating query or path', () {
      expect(
        normalizePixivisionUrl('pixez://www.pixivision.net/zh/a/12345'),
        'https://www.pixivision.net/zh/a/12345',
      );
      expect(
        normalizePixivisionUrl('pixez://pixivision.net/ja/a/999?ref=pixez://keep'),
        'https://pixivision.net/ja/a/999?ref=pixez://keep',
      );
      expect(
        normalizePixivisionUrl('pixez://www.pixivision.net:443/zh/a/1'),
        'https://www.pixivision.net/zh/a/1',
      );
    });

    test('rejects spoofed hosts, subdomains, and trailing dots', () {
      expect(
        normalizePixivisionUrl(
          'https://pixivision.net.example.invalid/test-marker',
        ),
        isNull,
      );
      expect(
        normalizePixivisionUrl('https://PIXIVISION.NET.EXAMPLE.INVALID/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('https://evil.pixivision.net/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('https://www.pixivision.net./zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('https://pixivision.net./zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('https://notpixivision.net/zh/a/1'),
        isNull,
      );
    });

    test('rejects non-https/non-pixez schemes', () {
      expect(
        normalizePixivisionUrl('http://www.pixivision.net/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('http://pixivision.net/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('pixiv://www.pixivision.net/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('javascript://www.pixivision.net/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('file://www.pixivision.net/zh/a/1'),
        isNull,
      );
    });

    test('rejects custom ports', () {
      expect(
        normalizePixivisionUrl('https://www.pixivision.net:8080/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('pixez://www.pixivision.net:8080/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('https://www.pixivision.net:80/zh/a/1'),
        isNull,
      );
    });

    test('rejects userinfo in URL', () {
      expect(
        normalizePixivisionUrl('https://user@www.pixivision.net/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('https://user:pass@www.pixivision.net/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('https://@www.pixivision.net/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUrl('pixez://user@www.pixivision.net/zh/a/1'),
        isNull,
      );
    });

    test('rejects empty, whitespace-padded, and malformed URLs', () {
      expect(normalizePixivisionUrl(''), isNull);
      expect(normalizePixivisionUrl('   '), isNull);
      expect(
        normalizePixivisionUrl(' https://www.pixivision.net/zh/a/1 '),
        isNull,
      );
      expect(
        normalizePixivisionUrl('https:www.pixivision.net/zh/a/1'),
        isNull,
      );
      expect(
        normalizePixivisionUri(Uri.parse('/zh/a/1')),
        isNull,
      );
    });
  });
}
