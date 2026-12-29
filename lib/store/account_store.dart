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

import 'package:mobx/mobx.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/models/account.dart';

part 'account_store.g.dart';

class AccountStore = _AccountStoreBase with _$AccountStore;

abstract class _AccountStoreBase with Store {
  AccountProvider accountProvider = new AccountProvider();
  @observable
  AccountPersist? now;
  @observable
  int index = 0;
  @observable
  bool feching = false;

  ObservableList<AccountPersist> accounts = ObservableList();
  Future<void>? _fetchFuture;

  @action
  select(int index) async {
    await Prefer.setInt('account_select_num', index);
    now = accounts[index];
    this.index = index;
  }

  @action
  deleteAll() async {
    await accountProvider.open();
    await accountProvider.deleteAll();
    accounts.clear();
    index = 0;
    now = null;
  }

  int _findAccountIndex(AccountPersist accountPersist) {
    if (accountPersist.id != null) {
      final byId = accounts.indexWhere((a) => a.id == accountPersist.id);
      if (byId != -1) {
        return byId;
      }
    }
    return accounts.indexWhere((a) => a.userId == accountPersist.userId);
  }

  @action
  updateSingle(AccountPersist accountPersist) async {
    await accountProvider.open();
    await accountProvider.update(accountPersist);
    final existingIndex = _findAccountIndex(accountPersist);
    if (existingIndex != -1) {
      accounts[existingIndex] = accountPersist;
      if (now?.id == accountPersist.id ||
          (accountPersist.id == null && now?.userId == accountPersist.userId) ||
          index == existingIndex) {
        now = accountPersist;
      }
    } else {
      await fetch();
    }
  }

  @action
  deleteSingle(int id) async {
    await accountProvider.open();
    await accountProvider.delete(id);
    final existingIndex = accounts.indexWhere((a) => a.id == id);
    if (existingIndex == -1) {
      await fetch();
      return;
    }
    accounts.removeAt(existingIndex);
    if (accounts.isEmpty) {
      index = 0;
      now = null;
      return;
    }
    int nextIndex = index;
    if (existingIndex < nextIndex) {
      nextIndex -= 1;
    }
    if (nextIndex >= accounts.length) {
      nextIndex = accounts.length - 1;
    } else if (nextIndex < 0) {
      nextIndex = 0;
    }
    index = nextIndex;
    now = accounts[nextIndex];
  }

  @action
  Future<void> fetch() async {
    final inFlight = _fetchFuture;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _fetchInternal();
    _fetchFuture = future;
    try {
      await future;
    } finally {
      if (identical(_fetchFuture, future)) {
        _fetchFuture = null;
      }
    }
  }

  Future<void> _fetchInternal() async {
    feching = true;
    try {
      await accountProvider.open();
      List<AccountPersist> list = await accountProvider.getAllAccount();
      accounts.clear();
      accounts.addAll(list);
      await Prefer.init();
      var i = Prefer.getInt('account_select_num');
      if (list.isNotEmpty) {
        final selectedIndex = (i != null && i >= 0 && i < list.length) ? i : 0;
        index = selectedIndex;
        now = list[selectedIndex];
      } else {
        index = 0;
        now = null;
      }
    } catch (e) {
    } finally {
      feching = false;
    }
  }
}
