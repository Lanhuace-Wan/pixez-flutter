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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/page/login/login_page.dart';

@visibleForTesting
String maskAccountEmail(String mailAddress) {
  if (mailAddress.isEmpty) return '';
  final atIndex = mailAddress.indexOf('@');
  if (atIndex <= 0) {
    return List.filled(mailAddress.length, '*').join();
  }
  final maskedLocal = List.filled(atIndex, '*').join();
  return '$maskedLocal${mailAddress.substring(atIndex)}';
}

class AccountSelectPage extends StatefulWidget {
  @override
  _AccountSelectPageState createState() => _AccountSelectPageState();
}

class _AccountSelectPageState extends State<AccountSelectPage> {
  @override
  void initState() {
    accountStore.fetch();
    super.initState();
  }

  void _openLogin(BuildContext context) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(builder: (_) => LoginPage()),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AccountPersist accountPersist,
  ) async {
    final confirmed = await showMd3DestructiveConfirmDialog(
      context: context,
      title: I18n.of(context).remove_account_confirm_title,
      content: I18n.of(context).remove_account_confirm_message(
        accountPersist.name,
      ),
      confirmLabel: I18n.of(context).delete,
    );
    if (!confirmed || !mounted || accountPersist.id == null) return;
    await accountStore.deleteSingle(accountPersist.id!);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Observer(builder: (context) {
      return Scaffold(
        body: accountStore.accounts.isEmpty
            ? AppEmptyView(
                icon: Icons.person_outline,
                title: I18n.of(context).no_saved_accounts,
                message: I18n.of(context).no_saved_accounts_message,
                actionLabel: I18n.of(context).login,
                actionIcon: Icons.add,
                onAction: () => _openLogin(context),
              )
            : ListView.builder(
                itemBuilder: (context, index) {
                  AccountPersist accountPersist = accountStore.accounts[index];
                  final maskedEmail = maskAccountEmail(
                    accountPersist.mailAddress,
                  );
                  final isCurrent =
                      accountStore.accounts.indexOf(accountStore.now) == index;
                  return ListTile(
                    leading: PainterAvatar(
                      url: accountPersist.userImage,
                      id: int.parse(accountPersist.userId),
                      size: const Size(40, 40),
                    ),
                    title: Text(accountPersist.name),
                    subtitle: maskedEmail.isNotEmpty ? Text(maskedEmail) : null,
                    trailing: isCurrent
                        ? Icon(Icons.check, color: colorScheme.primary)
                        : PixEzIconButton(
                            icon: const Icon(Icons.delete),
                            semanticLabel: I18n.of(context).delete,
                            onPressed: () => _confirmDelete(
                              context,
                              accountPersist,
                            ),
                          ),
                    onTap: () async {
                      if (!isCurrent) {
                        await accountStore.select(index);
                        setState(() {});
                      }
                    },
                  );
                },
                itemCount: accountStore.accounts.length,
              ),
        appBar: AppBar(
          title: Text(I18n.of(context).account_change),
          actions: <Widget>[
            PixEzIconButton(
              icon: const Icon(Icons.add),
              semanticLabel: I18n.of(context).add,
              onPressed: () => _openLogin(context),
            )
          ],
        ),
      );
    });
  }
}
