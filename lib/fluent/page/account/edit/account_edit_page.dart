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

import 'package:pixez/er/toaster.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/fluent/component/accessible_text_box.dart';
import 'package:pixez/fluent/page/webview/account_deletion_webview_page.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/account/edit/account_edit_store.dart';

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
      useRootNavigator: false,
      builder: (context) => const _CurrentPasswordDialog(),
    );
  }

  Future<void> _save() async {
    if (_emailError != null) {
      setState(() {
        _emailError = null;
      });
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      announceFluentAccessibleError(context, I18n.of(context).invalid_email);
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
      announceFluentAccessibleError(context, errorMsg);
      displayInfoBar(
        context,
        builder: (context, close) => InfoBar(
          title: const Text('Error'),
          content: Semantics(liveRegion: true, child: Text(errorMsg)),
          severity: InfoBarSeverity.error,
          onClose: close,
        ),
      );
    }
  }

  Future<void> _showChangePasswordDialog() async {
    await showDialog(
      context: context,
      useRootNavigator: false,
      builder: (context) => _ChangePasswordDialog(
        oldPasswordController: _oldPasswordController,
        passwordController: _passwordController,
        email: _emailController.text,
        accountEditStore: _accountEditStore,
      ),
    );
  }

  Future<void> _showAccountDeletionDialog() async {
    showDialog(
      context: context,
      useRootNavigator: false,
      builder: (ctx) {
        return ContentDialog(
          title: Text("${I18n.of(ctx).account_deletion}?"),
          content: Text("${I18n.of(ctx).account_deletion_subtitle}"),
          actions: [
            Button(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(I18n.of(ctx).cancel),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await accountStore.deleteAll();
                await Leader.push(
                  context,
                  AccountDeletionPage(),
                  icon: Icon(FluentIcons.account_management),
                  title: Text(I18n.of(context).account_deletion),
                );
              },
              child: Text(I18n.of(ctx).ok),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final errorColor = Colors.red;
    final showTokenExport =
        accountStore.now != null && accountStore.now!.isMailAuthorized == 1;

    return ScaffoldPage.scrollable(
      header: PageHeader(
        title: Text(I18n.of(context).account_message),
        commandBar: CommandBar(
          mainAxisAlignment: MainAxisAlignment.end,
          primaryItems: [
            CommandBarButton(
              icon: const Icon(FluentIcons.save),
              label: Text(I18n.of(context).save),
              onPressed: _save,
            ),
          ],
        ),
      ),
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: PixezFluentTextFormBox(
                  label: I18n.of(context).account,
                  controller: _accountController,
                  enabled: false,
                  placeholder: I18n.of(context).account,
                  autofillHints: const [AutofillHints.username],
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: PixezFluentTextFormBox(
                  label: I18n.of(context).email,
                  controller: _emailController,
                  placeholder: I18n.of(context).email,
                  keyboardType: TextInputType.emailAddress,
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
              ),
            ],
          ),
        ),
        const Divider(),
        if (showTokenExport)
          ListTile(
            leading: Icon(FluentIcons.password_field),
            title: Text(I18n.of(context).export + " Token"),
            trailing: Icon(FluentIcons.copy),
            onPressed: () async {
              Clipboard.setData(
                ClipboardData(text: accountStore.now!.refreshToken),
              );
              Toaster.showText(
                I18n.of(context).copied_to_clipboard,
                severity: ToastSeverity.success,
              );
            },
          ),
        ListTile(
          leading: Icon(FluentIcons.lock),
          title: Text(I18n.of(context).change_password),
          trailing: Icon(FluentIcons.chevron_right),
          onPressed: _showChangePasswordDialog,
        ),
        const Divider(),
        ListTile(
          leading: Icon(FluentIcons.delete, color: errorColor),
          title: Text(
            I18n.of(context).account_deletion,
            style: TextStyle(color: errorColor),
          ),
          onPressed: _showAccountDeletionDialog,
        ),
      ],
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
      announceFluentAccessibleError(
        context,
        I18n.of(context).password_required,
      );
      return;
    }
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return ContentDialog(
      title: Text(I18n.of(context).current_password),
      content: Form(
        key: _formKey,
        child: PixezFluentPasswordBox(
          autofocus: true,
          controller: _controller,
          label: I18n.of(context).current_password,
          placeholder: I18n.of(context).current_password,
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
        Button(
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
      announceFluentAccessibleError(
        context,
        I18n.of(context).password_required,
      );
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
        announceFluentAccessibleError(context, _serverError!);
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
    return ContentDialog(
      title: Text(I18n.of(context).change_password),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PixezFluentPasswordBox(
              autofocus: true,
              enabled: !_isSubmitting,
              controller: widget.oldPasswordController,
              label: I18n.of(context).current_password,
              placeholder: I18n.of(context).current_password,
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
            const SizedBox(height: 12),
            PixezFluentPasswordBox(
              enabled: !_isSubmitting,
              controller: widget.passwordController,
              label: I18n.of(context).new_password,
              placeholder: I18n.of(context).new_password,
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
        Button(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: Text(I18n.of(context).cancel),
        ),
        FilledButton(
          onPressed: _isSubmitting ? null : _submit,
          child: Text(I18n.of(context).ok),
        ),
      ],
    );
  }
}
