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

import 'package:dio/dio.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/network/api_client.dart';
part 'suggestion_store.g.dart';

class SuggestionStore = _SuggestionStoreBase with _$SuggestionStore;

abstract class _SuggestionStoreBase with Store {
  final ApiClient _apiClient;
  CancelToken? _cancelToken;
  int _requestGeneration = 0;

  _SuggestionStoreBase({ApiClient? client}) : _apiClient = client ?? apiClient;

  @observable
  AutoWords? autoWords;

  void cancel({bool clearResults = false}) {
    _requestGeneration++;
    if (_cancelToken != null && !_cancelToken!.isCancelled) {
      _cancelToken!.cancel('Cancelled');
    }
    _cancelToken = null;
    if (clearResults) {
      autoWords = null;
    }
  }

  Future<void> fetch(String query) async {
    cancel();
    final generation = _requestGeneration;
    final cancelToken = CancelToken();
    _cancelToken = cancelToken;
    try {
      final result = await _apiClient.getSearchAutoCompleteKeywords(
        query,
        cancelToken: cancelToken,
      );
      if (generation != _requestGeneration || cancelToken.isCancelled) {
        return;
      }
      autoWords = result;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        return;
      }
    } catch (_) {
    } finally {
      if (identical(_cancelToken, cancelToken)) {
        _cancelToken = null;
      }
    }
  }
}
