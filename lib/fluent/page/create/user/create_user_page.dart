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

import 'package:fluent_ui/fluent_ui.dart';
import 'package:pixez/fluent/component/accessible_text_box.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/create_user_response.dart';
import 'package:pixez/network/account_client.dart';
import 'package:url_launcher/url_launcher.dart';

class CreateUserPage extends StatefulWidget {
  @override
  _CreateUserPageState createState() => _CreateUserPageState();
}

class _CreateUserPageState extends State<CreateUserPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _userNameController;
  String? _serverError;

  @override
  void initState() {
    _userNameController = TextEditingController();
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
    _userNameController.dispose();
  }

  Future<void> _submit() async {
    if (_serverError != null) {
      setState(() {
        _serverError = null;
      });
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      announceFluentAccessibleError(
        context,
        I18n.of(context).nickname_required,
      );
      return;
    }
    try {
      final name = _userNameController.text.trim();
      final response = await AccountClient().createProvisionalAccount(name);
      var createUserResponseFromJson2 =
          CreateUserResponse.fromJson(response.data);
      if (!mounted) return;
      Navigator.of(context).pop(createUserResponseFromJson2);
    } catch (e) {
      if (!mounted) return;
      final errorMsg = I18n.of(context).create_account_failed;
      setState(() {
        _serverError = errorMsg;
      });
      announceFluentAccessibleError(context, errorMsg);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldPage(
      header: PageHeader(
        title: Text(I18n.of(context).input_nickname),
      ),
      content: Center(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PixezFluentTextFormBox(
                  label: '${I18n.of(context).nickname} *',
                  maxLines: 1,
                  prefix: const Icon(FluentIcons.user_event),
                  placeholder: I18n.of(context).nickname,
                  autofillHints: const [AutofillHints.nickname],
                  controller: _userNameController,
                  errorText: _serverError,
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return I18n.of(context).nickname_required;
                    }
                    return null;
                  },
                  onChanged: (_) {
                    if (_serverError != null) {
                      setState(() {
                        _serverError = null;
                      });
                    }
                  },
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _submit,
                  child: const Text("Start"),
                ),
                Center(
                  child: Text(I18n.of(context).nickname_can_be_change_anytime),
                ),
                HyperlinkButton(
                  child: Text(
                    I18n.of(context).terms,
                  ),
                  onPressed: () async {
                    final url = 'https://www.pixiv.net/terms/?page=term';
                    try {
                      await launchUrl(Uri.parse(url));
                    } catch (e) {}
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
