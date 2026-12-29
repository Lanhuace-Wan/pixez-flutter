import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/oauth_client.dart';

class TokenPage extends StatefulWidget {
  @override
  _TokenPageState createState() => _TokenPageState();
}

class _TokenPageState extends State<TokenPage> {
  String errorMessage = "";
  String? _inputError;
  bool _isSubmitting = false;
  TextEditingController userNameController = TextEditingController();

  @override
  void dispose() {
    userNameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final token = userNameController.text.trim();
    if (token.isEmpty) {
      setState(() {
        _inputError = I18n.of(context).token_required;
      });
      return;
    }
    setState(() {
      _isSubmitting = true;
      _inputError = null;
      errorMessage = "";
    });
    try {
      var response1 = await oAuthClient.postRefreshAuthToken(
        refreshToken: token,
      );
      AccountResponse accountResponse = Account.fromJson(
        response1.data,
      ).response;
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
      setState(() {
        errorMessage = e.toString();
      });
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
      title: Text(I18n.of(context).token),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            maxLines: 1,
            autofocus: true,
            enabled: !_isSubmitting,
            decoration: InputDecoration(
              hintText: I18n.of(context).pixiv_token_hint,
              errorText: _inputError,
            ),
            controller: userNameController,
            onChanged: (_) {
              if (_inputError != null) {
                setState(() {
                  _inputError = null;
                });
              }
            },
            onFieldSubmitted: (_) => _submit(),
          ),
          Visibility(
            visible: errorMessage.isNotEmpty,
            child: _buildErrorMessage(context),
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
              : Text(I18n.of(context).submit),
        ),
      ],
    );
  }

  Widget _buildErrorMessage(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 0),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.2,
        ),
        child: SingleChildScrollView(
          child: Text(
            errorMessage,
            textAlign: TextAlign.start,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ),
    );
  }
}
