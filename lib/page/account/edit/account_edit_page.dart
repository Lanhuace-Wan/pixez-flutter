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
import 'package:flutter/services.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/account/edit/account_edit_store.dart';
import 'package:pixez/page/webview/account_deletion_webview_page.dart';

class AccountEditPage extends StatefulWidget {
  final AccountEditStore? accountEditStore;

  const AccountEditPage({super.key, this.accountEditStore});

  @override
  _AccountEditPageState createState() => _AccountEditPageState();
}

class _AccountEditPageState extends State<AccountEditPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _passwordController,
      _oldPasswordController,
      _emailController,
      _accountController;
  late final AccountEditStore _accountEditStore;
  bool _isSaving = false;
  String? _emailError;

  @override
  void initState() {
    _accountEditStore = widget.accountEditStore ?? AccountEditStore();
    _passwordController = TextEditingController();
    _emailController = TextEditingController();
    _accountController = TextEditingController();
    _oldPasswordController = TextEditingController();
    if (accountStore.now != null) {
      _accountController.text = accountStore.now!.account;
      _emailController.text = accountStore.now!.mailAddress;
    }

    super.initState();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _oldPasswordController.dispose();
    _emailController.dispose();
    _accountController.dispose();
    super.dispose();
  }

  Future<String?> _promptCurrentPassword() {
    return showDialog<String>(
      context: context,
      builder: (context) => const _CurrentPasswordDialog(),
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_emailError != null) {
      setState(() {
        _emailError = null;
      });
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      announceAccessibleError(context, I18n.of(context).invalid_email);
      return;
    }
    final email = _emailController.text.trim();

    String currentPassword = _oldPasswordController.text;
    final bool hadStoredPassword = currentPassword.isNotEmpty;
    if (!hadStoredPassword) {
      final entered = await _promptCurrentPassword();
      if (entered == null || !mounted) return;
      currentPassword = entered;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      bool success = await _accountEditStore.fetch(
        email,
        null,
        currentPassword,
        null,
      );
      if (!mounted) return;
      if (success) {
        if (!hadStoredPassword) {
          _oldPasswordController.text = currentPassword;
        }
        if (accountStore.now != null) {
          accountStore.now!.mailAddress = email;
          accountStore.updateSingle(accountStore.now!);
        }
      } else {
        final errorMsg = '${_accountEditStore.errorString}';
        setState(() {
          _emailError = errorMsg;
        });
        announceAccessibleError(context, errorMsg);
        final colorScheme = Theme.of(context).colorScheme;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              errorMsg,
              style: TextStyle(color: colorScheme.onError),
            ),
            backgroundColor: colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _showChangePasswordDialog() async {
    await showDialog(
      context: context,
      builder: (context) => _ChangePasswordDialog(
        oldPasswordController: _oldPasswordController,
        passwordController: _passwordController,
        email: _emailController.text.trim(),
        accountEditStore: _accountEditStore,
      ),
    );
  }

  Future<void> _showAccountDeletionDialog() async {
    final confirmed = await showMd3DestructiveConfirmDialog(
      context: context,
      title: "${I18n.of(context).account_deletion}?",
      content: I18n.of(context).account_deletion_subtitle,
      confirmLabel: I18n.of(context).delete,
    );
    if (!confirmed || !mounted) return;
    await accountStore.deleteAll();
    if (!mounted) return;
    await Leader.push(context, AccountDeletionPage());
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final errorColor = Theme.of(context).colorScheme.error;
    final showTokenExport =
        accountStore.now != null && accountStore.now!.isMailAuthorized == 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).account_message),
        actions: <Widget>[
          PixEzIconButton(
            icon: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save),
            semanticLabel: I18n.of(context).save,
            onPressed: _isSaving ? null : _save,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          PixezTextFormField(
                            controller: _accountController,
                            enabled: false,
                            hintText: I18n.of(context).account,
                            labelText: I18n.of(context).account,
                            autofillHints: const [AutofillHints.username],
                          ),
                          const SizedBox(height: 16),
                          PixezTextFormField(
                            controller: _emailController,
                            enabled: !_isSaving,
                            keyboardType: TextInputType.emailAddress,
                            hintText: I18n.of(context).email,
                            labelText: I18n.of(context).email,
                            autofillHints: const [AutofillHints.email],
                            errorText: _emailError,
                            validator: (value) {
                              final email = (value ?? '').trim();
                              if (email.isEmpty || !email.contains('@')) {
                                return I18n.of(context).invalid_email;
                              }
                              return null;
                            },
                            onChanged: (_) {
                              if (_emailError != null) {
                                setState(() {
                                  _emailError = null;
                                });
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (showTokenExport)
              Card(
                margin: const EdgeInsets.fromLTRB(8, 16, 8, 0),
                child: ListTile(
                  leading: const Icon(Icons.vpn_key_outlined),
                  title: Text(I18n.of(context).export + " Token"),
                  trailing: const Icon(Icons.copy),
                  onTap: () async {
                    Clipboard.setData(
                      ClipboardData(text: accountStore.now!.refreshToken),
                    );
                    Toaster.showText(
                      I18n.of(context).copied_to_clipboard,
                    );
                  },
                ),
              ),
            Card(
              margin: const EdgeInsets.fromLTRB(8, 16, 8, 0),
              child: ListTile(
                leading: const Icon(Icons.lock_outline),
                title: Text(I18n.of(context).change_password),
                trailing: const Icon(Icons.chevron_right),
                onTap: _showChangePasswordDialog,
              ),
            ),
            const SizedBox(height: 24),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 8.0),
              child: ListTile(
                leading: Icon(Icons.delete_outline, color: errorColor),
                title: Text(
                  I18n.of(context).account_deletion,
                  style: TextStyle(color: errorColor),
                ),
                onTap: _showAccountDeletionDialog,
              ),
            ),
            Container(height: MediaQuery.of(context).padding.bottom + 20),
          ],
        ),
      ),
    );
  }
}

class _CurrentPasswordDialog extends StatefulWidget {
  const _CurrentPasswordDialog();

  @override
  State<_CurrentPasswordDialog> createState() => _CurrentPasswordDialogState();
}

class _CurrentPasswordDialogState extends State<_CurrentPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      announceAccessibleError(context, I18n.of(context).password_required);
      return;
    }
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(I18n.of(context).current_password),
      content: Form(
        key: _formKey,
        child: PixezPasswordField(
          controller: _controller,
          autofocus: true,
          labelText: I18n.of(context).current_password,
          hintText: I18n.of(context).current_password,
          autofillHints: const [AutofillHints.password],
          validator: (value) {
            if (value == null || value.isEmpty) {
              return I18n.of(context).password_required;
            }
            return null;
          },
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(I18n.of(context).cancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(I18n.of(context).save),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  final TextEditingController oldPasswordController;
  final TextEditingController passwordController;
  final String email;
  final AccountEditStore accountEditStore;

  const _ChangePasswordDialog({
    required this.oldPasswordController,
    required this.passwordController,
    required this.email,
    required this.accountEditStore,
  });

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  bool _isSubmitting = false;
  String? _serverError;

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (_serverError != null) {
      setState(() {
        _serverError = null;
      });
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      announceAccessibleError(context, I18n.of(context).password_required);
      return;
    }
    setState(() {
      _isSubmitting = true;
      _serverError = null;
    });
    try {
      final success = await widget.accountEditStore.fetch(
        widget.email,
        widget.passwordController.text,
        widget.oldPasswordController.text,
        null,
      );
      if (!mounted) return;
      if (success) {
        widget.oldPasswordController.text = widget.passwordController.text;
        widget.passwordController.clear();
        Navigator.of(context).pop();
      } else {
        final message = widget.accountEditStore.errorString ?? '';
        setState(() {
          _serverError = message.isNotEmpty ? message : I18n.of(context).failed;
        });
        announceAccessibleError(context, _serverError!);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(I18n.of(context).change_password),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PixezPasswordField(
              autofocus: true,
              enabled: !_isSubmitting,
              controller: widget.oldPasswordController,
              labelText: I18n.of(context).current_password,
              hintText: I18n.of(context).current_password,
              autofillHints: const [AutofillHints.password],
              errorText: _serverError,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return I18n.of(context).password_required;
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
            ),
            const SizedBox(height: 16),
            PixezPasswordField(
              enabled: !_isSubmitting,
              controller: widget.passwordController,
              labelText: I18n.of(context).new_password,
              hintText: I18n.of(context).new_password,
              autofillHints: const [AutofillHints.newPassword],
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return I18n.of(context).password_required;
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
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: Text(I18n.of(context).cancel),
        ),
        FilledButton(
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(I18n.of(context).update),
        ),
      ],
    );
  }
}
