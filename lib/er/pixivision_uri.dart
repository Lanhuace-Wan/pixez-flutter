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

const Set<String> _allowedPixivisionHosts = {
  'pixivision.net',
  'www.pixivision.net',
};

/// Validates and normalizes a Pixivision [Uri].
///
/// Only `https` and `pixez` schemes are accepted; `pixez` is normalized to
/// `https` via [Uri.replace]. The host must be exactly `pixivision.net` or
/// `www.pixivision.net` (case-insensitive, no trailing dot), with no userinfo
/// and no custom port (omitted or 443 only).
///
/// Returns the normalized HTTPS [Uri], or `null` if validation fails.
Uri? normalizePixivisionUri(Uri uri) {
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'https' && scheme != 'pixez') {
    return null;
  }

  if (!uri.hasAuthority) {
    return null;
  }

  if (uri.userInfo.isNotEmpty || uri.authority.contains('@')) {
    return null;
  }

  final host = uri.host.toLowerCase();
  if (!_allowedPixivisionHosts.contains(host)) {
    return null;
  }

  if (uri.hasPort && uri.port != 443) {
    return null;
  }

  final normalized = scheme == 'pixez' ? uri.replace(scheme: 'https') : uri;
  return normalized.replace(host: host);
}

/// Parses, validates, and normalizes a Pixivision URL string.
///
/// Returns the normalized HTTPS URL string, or `null` if validation fails.
String? normalizePixivisionUrl(String rawUrl) {
  if (rawUrl.isEmpty || rawUrl.trim() != rawUrl) {
    return null;
  }

  final schemeSep = rawUrl.indexOf('://');
  if (schemeSep == -1) {
    return null;
  }
  final authorityStart = schemeSep + 3;
  final authorityEnd = rawUrl.indexOf(RegExp(r'[/?#]'), authorityStart);
  final rawAuthority = authorityEnd == -1
      ? rawUrl.substring(authorityStart)
      : rawUrl.substring(authorityStart, authorityEnd);
  if (rawAuthority.contains('@')) {
    return null;
  }

  final parsed = Uri.tryParse(rawUrl);
  if (parsed == null) {
    return null;
  }

  return normalizePixivisionUri(parsed)?.toString();
}
