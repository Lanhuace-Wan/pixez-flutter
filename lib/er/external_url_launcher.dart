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

import 'package:pixez/er/external_url.dart';
import 'package:url_launcher/url_launcher.dart';

export 'package:pixez/er/external_url.dart';
export 'package:url_launcher/url_launcher.dart' show LaunchMode;

/// Validates [uri] via [validateExternalUri] before calling [launchUrl].
///
/// Returns `false` without invoking `url_launcher` if validation fails.
Future<bool> launchExternalUri(
  Uri uri, {
  LaunchMode mode = LaunchMode.platformDefault,
}) async {
  final validated = validateExternalUri(uri);
  if (validated == null) {
    return false;
  }
  return launchUrl(validated, mode: mode);
}

/// Parses and validates [rawUrl] via [parseExternalUrl] before calling
/// [launchUrl].
///
/// Returns `false` without invoking `url_launcher` if validation fails.
Future<bool> launchExternalUrl(
  String? rawUrl, {
  LaunchMode mode = LaunchMode.platformDefault,
}) async {
  final validated = parseExternalUrl(rawUrl);
  if (validated == null) {
    return false;
  }
  return launchUrl(validated, mode: mode);
}
