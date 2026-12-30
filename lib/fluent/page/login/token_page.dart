import 'package:fluent_ui/fluent_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/fluent/component/accessible_text_box.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/oauth_client.dart';

class TokenPage extends StatefulWidget {
  @override
  _TokenPageState createState() => _TokenPageState();
}

class _TokenPageState extends State<TokenPage> {
  final _formKey = GlobalKey<FormState>();
  String? _serverError;
  bool _isSubmitting = false;
  TextEditingController userNameController = TextEditingController();

  @override
  void dispose() {
    userNameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (_serverError != null) {
      setState(() {
        _serverError = null;
      });
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      announceFluentAccessibleError(context, I18n.of(context).token_required);
      return;
    }
    final token = userNameController.text.trim();
    setState(() {
      _isSubmitting = true;
      _serverError = null;
    });
    try {
      var response1 =
          await oAuthClient.postRefreshAuthToken(refreshToken: token);
      AccountResponse accountResponse =
          Account.fromJson(response1.data).response;
      final user = accountResponse.user;
      final accountProvider = accountStore.accountProvider;
      await accountProvider.open();
      await accountProvider.deleteByUserId(user.id);
      var accountPersist = AccountPersist(
        userId: user.id,
        userImage: user.profileImageUrls.px170x170,
        accessToken: accountResponse.accessToken,
        refreshToken: accountResponse.refreshToken,
        deviceToken: "",
        passWord: "no more",
        name: user.name,
        account: user.account,
        mailAddress: user.mailAddress,
        isPremium: user.isPremium ? 1 : 0,
        xRestrict: user.xRestrict,
        isMailAuthorized: user.isMailAuthorized ? 1 : 0,
      );
      await accountProvider.insert(accountPersist);
      await accountStore.fetch();
      if (!mounted) return;
      Leader.pushUntilHome(context);
    } catch (e) {
      if (!mounted) return;
      final message = e.toString();
      setState(() {
        _serverError = message;
      });
      announceFluentAccessibleError(context, message);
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
      constraints: const BoxConstraints(
        maxWidth: 368.0,
        maxHeight: 320.0,
      ),
      title: Text(I18n.of(context).token),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: PixezFluentTextFormBox(
            label: I18n.of(context).pixiv_token_hint,
            maxLines: 1,
            autofocus: true,
            enabled: !_isSubmitting,
            prefix: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Icon(FluentIcons.password_field),
            ),
            placeholder: I18n.of(context).pixiv_token_hint,
            controller: userNameController,
            errorText: _serverError,
            validator: (value) {
              if ((value ?? '').trim().isEmpty) {
                return I18n.of(context).token_required;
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
        ),
      ),
      actions: [
        Button(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: Text(I18n.of(context).cancel),
        ),
        FilledButton(
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: ProgressRing(strokeWidth: 2),
                )
              : Text(I18n.of(context).submit),
        ),
      ],
    );
  }
}
