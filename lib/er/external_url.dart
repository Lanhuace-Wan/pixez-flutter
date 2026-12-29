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

final RegExp _disallowedUrlChars = RegExp(r'[\x00-\x20\x7F\s]');

const Set<String> _allowedUntrustedPixivHosts = {
  'illusts',
  'user',
  'users',
  'novel',
  'novels',
};

/// Returns `true` if [scheme] is strictly `http` or `https` (case-insensitive).
bool isHttpOrHttpsScheme(String scheme) {
  final lower = scheme.toLowerCase();
  return lower == 'http' || lower == 'https';
}

/// Validates an external [Uri] for safe launching.
///
/// Accepts only `http` and `https` schemes with an authority, a non-empty host,
/// no embedded userinfo (`@`), valid port (if specified), and no whitespace or
/// control characters.
///
/// Returns the validated [Uri], or `null` if validation fails.
Uri? validateExternalUri(Uri uri) {
  if (!isHttpOrHttpsScheme(uri.scheme)) {
    return null;
  }

  if (!uri.hasAuthority || uri.host.isEmpty) {
    return null;
  }

  if (uri.userInfo.isNotEmpty || uri.authority.contains('@')) {
    return null;
  }

  if (uri.hasPort && (uri.port <= 0 || uri.port > 65535)) {
    return null;
  }

  final serialized = uri.toString();
  if (_disallowedUrlChars.hasMatch(serialized) ||
      _disallowedUrlChars.hasMatch(uri.host)) {
    return null;
  }

  return uri;
}

/// Parses and validates a raw external URL string.
///
/// Accepts only `http://` and `https://` URLs with a non-empty host, no
/// embedded userinfo (`@`), and no whitespace or control characters.
///
/// Returns the validated [Uri], or `null` if parsing or validation fails.
Uri? parseExternalUrl(String? rawUrl) {
  if (rawUrl == null || rawUrl.isEmpty) {
    return null;
  }

  if (_disallowedUrlChars.hasMatch(rawUrl)) {
    return null;
  }

  final schemeSep = rawUrl.indexOf('://');
  if (schemeSep <= 0) {
    return null;
  }

  final authorityStart = schemeSep + 3;
  final authorityEnd = rawUrl.indexOf(RegExp(r'[/?#]'), authorityStart);
  final rawAuthority = authorityEnd == -1
      ? rawUrl.substring(authorityStart)
      : rawUrl.substring(authorityStart, authorityEnd);
  if (rawAuthority.isEmpty ||
      rawAuthority.contains('@') ||
      rawAuthority.contains('\\')) {
    return null;
  }

  final parsed = Uri.tryParse(rawUrl);
  if (parsed == null) {
    return null;
  }

  return validateExternalUri(parsed);
}

/// Parses and validates a `pixiv://` content deep link from untrusted HTML.
///
/// Only artwork, user, and novel content hosts (`illusts`, `user`, `users`,
/// `novel`, `novels`) are permitted. Privileged internal routes such as
/// `pixiv://account` and `pixez://script` are rejected.
///
/// Returns the validated [Uri], or `null` if validation fails.
Uri? parseUntrustedPixivContentUrl(String? rawUrl) {
  if (rawUrl == null || rawUrl.isEmpty) {
    return null;
  }

  if (_disallowedUrlChars.hasMatch(rawUrl)) {
    return null;
  }

  final schemeSep = rawUrl.indexOf('://');
  if (schemeSep <= 0) {
    return null;
  }

  final authorityStart = schemeSep + 3;
  final authorityEnd = rawUrl.indexOf(RegExp(r'[/?#]'), authorityStart);
  final rawAuthority = authorityEnd == -1
      ? rawUrl.substring(authorityStart)
      : rawUrl.substring(authorityStart, authorityEnd);
  if (rawAuthority.isEmpty ||
      rawAuthority.contains('@') ||
      rawAuthority.contains('\\')) {
    return null;
  }

  final parsed = Uri.tryParse(rawUrl);
  if (parsed == null) {
    return null;
  }

  if (parsed.scheme.toLowerCase() != 'pixiv') {
    return null;
  }

  if (!parsed.hasAuthority ||
      parsed.userInfo.isNotEmpty ||
      parsed.authority.contains('@')) {
    return null;
  }

  if (!_allowedUntrustedPixivHosts.contains(parsed.host.toLowerCase())) {
    return null;
  }

  return parsed;
}
