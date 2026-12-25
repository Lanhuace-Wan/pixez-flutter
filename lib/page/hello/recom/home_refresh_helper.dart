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

typedef HomeFeedFetcher = FutureOr<dynamic> Function();

/// Dispatches the independent home screen feed requests in parallel and awaits
/// their completion.
///
/// Errors thrown by any individual fetcher are isolated so a failing endpoint
/// cannot prevent sibling feeds from starting or completing.
Future<void> refreshHomeFeeds({
  required HomeFeedFetcher fetchSpotlight,
  required HomeFeedFetcher fetchRecommend,
  required HomeFeedFetcher fetchRecomUsers,
  void Function(Object error, StackTrace stackTrace)? onError,
}) async {
  await Future.wait<void>([
    _runFeedFetch(fetchSpotlight, onError),
    _runFeedFetch(fetchRecommend, onError),
    _runFeedFetch(fetchRecomUsers, onError),
  ]);
}

Future<void> _runFeedFetch(
  HomeFeedFetcher fetcher,
  void Function(Object error, StackTrace stackTrace)? onError,
) async {
  try {
    await fetcher();
  } catch (error, stackTrace) {
    onError?.call(error, stackTrace);
  }
}
