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
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/i18n.dart';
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
      if (accountStore.now!.isMailAuthorized != 1 &&
          accountStore.now!.passWord.isNotEmpty &&
          accountStore.now!.passWord != 'no more') {
        _oldPasswordController.text = accountStore.now!.passWord;
      }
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
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _emailError = I18n.of(context).invalid_email;
      });
      return;
    }
    if (_emailError != null) {
      setState(() {
        _emailError = null;
      });
    }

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
        final colorScheme = Theme.of(context).colorScheme;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${_accountEditStore.errorString}',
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
          IconButton(
            icon: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save),
            tooltip: I18n.of(context).save,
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
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _accountController,
                          enabled: false,
                          decoration: InputDecoration(
                            hintText: I18n.of(context).account,
                            labelText: I18n.of(context).account,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _emailController,
                          enabled: !_isSaving,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            hintText: I18n.of(context).email,
                            labelText: I18n.of(context).email,
                            errorText: _emailError,
                          ),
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
  final TextEditingController _controller = TextEditingController();
  bool _obscureText = true;
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_controller.text.isEmpty) {
      setState(() {
        _errorText = I18n.of(context).password_required;
      });
      return;
    }
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(I18n.of(context).current_password),
      content: TextFormField(
        controller: _controller,
        autofocus: true,
        obscureText: _obscureText,
        decoration: InputDecoration(
          hintText: I18n.of(context).current_password,
          labelText: I18n.of(context).current_password,
          errorText: _errorText,
          suffixIcon: IconButton(
            icon: Icon(
              _obscureText ? Icons.visibility : Icons.visibility_off,
            ),
            onPressed: () {
              setState(() {
                _obscureText = !_obscureText;
              });
            },
          ),
        ),
        onChanged: (_) {
          if (_errorText != null) {
            setState(() {
              _errorText = null;
            });
          }
        },
        onFieldSubmitted: (_) => _submit(),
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
  bool _obscureText = true;
  bool _isSubmitting = false;
  String _errorMessage = "";
  String? _oldPasswordError;
  String? _newPasswordError;

  void _toggle() {
    setState(() {
      _obscureText = !_obscureText;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final oldEmpty = widget.oldPasswordController.text.isEmpty;
    final newEmpty = widget.passwordController.text.isEmpty;
    if (oldEmpty || newEmpty) {
      setState(() {
        _oldPasswordError =
            oldEmpty ? I18n.of(context).password_required : null;
        _newPasswordError =
            newEmpty ? I18n.of(context).password_required : null;
      });
      return;
    }
    setState(() {
      _isSubmitting = true;
      _errorMessage = "";
      _oldPasswordError = null;
      _newPasswordError = null;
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
        if (accountStore.now != null) {
          accountStore.now!.passWord = widget.passwordController.text;
          accountStore.updateSingle(accountStore.now!);
        }
        widget.oldPasswordController.text = widget.passwordController.text;
        widget.passwordController.clear();
        Navigator.of(context).pop();
      } else {
        setState(() {
          _errorMessage = widget.accountEditStore.errorString ?? "";
        });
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
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            autofocus: true,
            enabled: !_isSubmitting,
            obscureText: _obscureText,
            controller: widget.oldPasswordController,
            decoration: InputDecoration(
              hintText: I18n.of(context).current_password,
              labelText: I18n.of(context).current_password,
              errorText: _oldPasswordError,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureText ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: _toggle,
              ),
            ),
            onChanged: (_) {
              if (_oldPasswordError != null) {
                setState(() {
                  _oldPasswordError = null;
                });
              }
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            enabled: !_isSubmitting,
            obscureText: _obscureText,
            controller: widget.passwordController,
            decoration: InputDecoration(
              hintText: I18n.of(context).new_password,
              labelText: I18n.of(context).new_password,
              errorText: _newPasswordError,
            ),
            onChanged: (_) {
              if (_newPasswordError != null) {
                setState(() {
                  _newPasswordError = null;
                });
              }
            },
            onFieldSubmitted: (_) => _submit(),
          ),
          if (_errorMessage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.2,
                ),
                child: SingleChildScrollView(
                  child: Text(
                    _errorMessage,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            ),
        ],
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
