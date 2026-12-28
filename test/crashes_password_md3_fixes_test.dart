import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/account_client.dart';
import 'package:pixez/network/oauth_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/account/edit/account_edit_page.dart';
import 'package:pixez/page/account/edit/account_edit_store.dart';
import 'package:pixez/page/account/select/account_select_page.dart';
import 'package:pixez/page/login/login_page.dart';
import 'package:pixez/page/login/token_page.dart';
import 'package:pixez/page/theme/theme_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Widget _wrapWithApp(
  Widget home, {
  Brightness brightness = Brightness.light,
}) {
  return MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: brightness,
      ),
    ),
    home: home,
  );
}

AccountPersist _makeAccount({
  int? id,
  required String userId,
  required String name,
  required String account,
  required String mailAddress,
  String accessToken = 'token_1',
  String passWord = 'secret',
  int isMailAuthorized = 0,
}) {
  return AccountPersist(
    id: id,
    userId: userId,
    userImage: '',
    accessToken: accessToken,
    refreshToken: 'refresh_$userId',
    deviceToken: '',
    passWord: passWord,
    name: name,
    account: account,
    mailAddress: mailAddress,
    isPremium: 0,
    xRestrict: 0,
    isMailAuthorized: isMailAuthorized,
  );
}

class _CapturingHttpAdapter implements HttpClientAdapter {
  RequestOptions? lastRequest;
  Future<ResponseBody> Function(RequestOptions options)? handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    if (handler != null) {
      return handler!(options);
    }
    return ResponseBody.fromString(
      '{}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _FakeAccountEditStore extends AccountEditStore {
  Completer<bool>? pendingCompleter;
  bool nextResult = true;
  String? nextError;
  String? lastEmail;
  dynamic lastNewPassword;
  dynamic lastOldPassword;
  int fetchCount = 0;

  @override
  Future<bool> fetch(
    String newMailAddress,
    newPassword,
    oldPassword,
    newUserAccount,
  ) async {
    fetchCount++;
    lastEmail = newMailAddress;
    lastNewPassword = newPassword;
    lastOldPassword = oldPassword;
    final bool ok = pendingCompleter != null
        ? await pendingCompleter!.future
        : nextResult;
    if (!ok) {
      errorString = nextError ?? 'Invalid password';
    }
    return ok;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
          return Directory.systemTemp.path;
        });
    PixivCacheManager.initialize(Dio());
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    accountStore.now = null;
    accountStore.accounts.clear();
  });

  group('ColorPickPage & ThemePage', () {
    testWidgets(
      'handles Cancel and scrim dismiss without TypeError, validates hex inline, and applies valid 6-digit hex',
      (WidgetTester tester) async {
        Color? poppedColor;
        await tester.pumpWidget(
          _wrapWithApp(
            Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    poppedColor = await Navigator.of(context).push<Color>(
                      MaterialPageRoute(
                        builder: (_) => ColorPickPage(
                          initialColor: const Color(0xFF123456),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open Picker'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open Picker'));
        await tester.pumpAndSettle();

        // AppBar tooltips are present.
        final editButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.edit),
        );
        expect(editButton.tooltip, 'Hex color');
        final saveButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.save),
        );
        expect(saveButton.tooltip, 'Save');

        // Open hex dialog.
        await tester.tap(find.byIcon(Icons.edit));
        await tester.pumpAndSettle();

        // Dialog uses default MD3 shape (no 8dp override) and localized title.
        final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
        expect(dialog.shape, isNull);
        expect(find.text('Hex color'), findsOneWidget);

        // Prefilled with 6-character hex without '#'.
        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.controller?.text, '123456');

        // Cancel is placed before Apply.
        final cancelRect = tester.getRect(find.widgetWithText(TextButton, 'Cancel'));
        final applyRect = tester.getRect(find.widgetWithText(FilledButton, 'Apply'));
        expect(cancelRect.left, lessThan(applyRect.left));

        // Cancel closes without throwing TypeError.
        await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);

        // Open again and dismiss via scrim tap without throwing TypeError.
        await tester.tap(find.byIcon(Icons.edit));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);

        // Open again, test inline validation on invalid hex, then submit valid hex.
        await tester.tap(find.byIcon(Icons.edit));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'zzzzzz');
        await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
        await tester.pumpAndSettle();
        expect(find.text('Enter a 6-digit hex color code'), findsOneWidget);
        expect(find.byType(AlertDialog), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'ab12cd');
        await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);

        // Save returns the updated color.
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle();
        expect(poppedColor, const Color(0xFFAB12CD));
      },
    );

    testWidgets(
      'marks selected preset swatch and aligns ThemePage cards to 16dp horizontal margin',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithApp(ColorPickPage(initialColor: ColorPickPage.skinList[1])),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.check), findsOneWidget);

        // Verify ThemePage card horizontal margins match SegmentedButton's 16dp.
        userSetting.useDynamicColor = false;
        await tester.pumpWidget(_wrapWithApp(ThemePage()));
        await tester.pumpAndSettle();

        final cards = tester.widgetList<Card>(find.byType(Card)).toList();
        expect(cards.length, greaterThanOrEqualTo(3));
        for (final card in cards) {
          expect(
            card.margin,
            const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
          );
        }
      },
    );
  });

  group('AccountClient.accountEdit', () {
    test(
      'uses accountStore.now accessToken and caller-supplied currentPassword instead of allAccount[0]',
      () async {
        final adapter = _CapturingHttpAdapter();
        final dio = Dio(BaseOptions(baseUrl: 'https://accounts.pixiv.net'));
        dio.httpClientAdapter = adapter;

        accountStore.now = _makeAccount(
          id: 2,
          userId: '2002',
          name: 'Second User',
          account: 'second',
          mailAddress: 'second@example.com',
          accessToken: 'active_second_token',
          passWord: 'no more',
          isMailAuthorized: 1,
        );

        final client = AccountClient(httpClient: dio);
        await client.accountEdit(
          newMailAddress: 'updated@example.com',
          currentPassword: 'user_typed_password',
          newPassword: 'new_secure_password',
        );

        expect(adapter.lastRequest, isNotNull);
        expect(
          adapter.lastRequest!.headers[OAuthClient.AUTHORIZATION],
          'Bearer active_second_token',
        );
        final data = adapter.lastRequest!.data as Map<String, dynamic>;
        expect(data['current_password'], 'user_typed_password');
        expect(data['new_mail_address'], 'updated@example.com');
        expect(data['new_password'], 'new_secure_password');
      },
    );
  });

  group('AccountEditPage', () {
    testWidgets(
      'prompts OAuth user for current password, validates email inline, shows loading state, and pairs error/onError on snackbar',
      (WidgetTester tester) async {
        accountStore.now = _makeAccount(
          id: 1,
          userId: '1001',
          name: 'OAuth User',
          account: 'oauth_user',
          mailAddress: 'oauth@example.com',
          passWord: 'no more',
          isMailAuthorized: 1,
        );
        final store = _FakeAccountEditStore();

        await tester.pumpWidget(
          _wrapWithApp(AccountEditPage(accountEditStore: store)),
        );
        await tester.pumpAndSettle();

        // Save button tooltip and localized Email label.
        final saveButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.save),
        );
        expect(saveButton.tooltip, 'Save');
        expect(find.text('Email'), findsAtLeastNWidgets(1));

        // 16dp spacing between Account and Email fields.
        final fields = find.byType(TextFormField);
        final accountRect = tester.getRect(fields.at(0));
        final emailRect = tester.getRect(fields.at(1));
        expect(emailRect.top - accountRect.bottom, greaterThanOrEqualTo(16.0));

        // Invalid email shows inline errorText.
        await tester.enterText(fields.at(1), 'invalid-email');
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle();
        expect(find.text('Please enter a valid email address'), findsOneWidget);
        expect(store.fetchCount, 0);

        // Valid email on OAuth account prompts for current password instead of silent return.
        await tester.enterText(fields.at(1), 'new@example.com');
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Current password'), findsAtLeastNWidgets(1));

        // Enter password and pause request to verify loading/disabled state.
        store.pendingCompleter = Completer<bool>();
        store.nextError = 'Wrong current password';
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextFormField),
          ),
          'my_current_pass',
        );
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, 'Save'),
          ),
        );
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(store.lastOldPassword, 'my_current_pass');

        // Complete with failure and verify error SnackBar pairs error + onError.
        store.pendingCompleter!.complete(false);
        await tester.pumpAndSettle();

        final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
        final context = tester.element(find.byType(AccountEditPage));
        final colorScheme = Theme.of(context).colorScheme;
        expect(snackBar.backgroundColor, colorScheme.error);
        final snackText = snackBar.content as Text;
        expect(snackText.style?.color, colorScheme.onError);
      },
    );

    testWidgets(
      'ChangePasswordDialog uses Update verb, spaces fields by 16dp, validates inline, and shows loading state',
      (WidgetTester tester) async {
        accountStore.now = _makeAccount(
          id: 1,
          userId: '1001',
          name: 'User',
          account: 'user',
          mailAddress: 'user@example.com',
          passWord: '',
          isMailAuthorized: 1,
        );
        final store = _FakeAccountEditStore();

        await tester.pumpWidget(
          _wrapWithApp(AccountEditPage(accountEditStore: store)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Change password'));
        await tester.pumpAndSettle();

        // Specific verb 'Update' instead of generic 'OK'.
        expect(find.widgetWithText(FilledButton, 'Update'), findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'OK'), findsNothing);

        // 16dp spacing between password fields.
        final dialogFields = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        );
        final oldRect = tester.getRect(dialogFields.at(0));
        final newRect = tester.getRect(dialogFields.at(1));
        expect(newRect.top - oldRect.bottom, greaterThanOrEqualTo(16.0));

        // Empty submit shows inline errors.
        await tester.tap(find.widgetWithText(FilledButton, 'Update'));
        await tester.pumpAndSettle();
        expect(find.text('Please enter your password'), findsNWidgets(2));

        // Valid submit shows loading indicator and disables submit button.
        store.pendingCompleter = Completer<bool>();
        await tester.enterText(dialogFields.at(0), 'old_pass');
        await tester.enterText(dialogFields.at(1), 'new_pass');
        await tester.tap(find.widgetWithText(FilledButton, 'Update'));
        await tester.pump();

        final submitBtn = tester.widget<FilledButton>(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(FilledButton),
          ),
        );
        expect(submitBtn.onPressed, isNull);
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );

        store.pendingCompleter!.complete(false);
        await tester.pumpAndSettle();
      },
    );
  });

  group('AccountSelectPage', () {
    test('maskAccountEmail masks emails and safely handles missing @', () {
      expect(maskAccountEmail('alice@example.com'), '*****@example.com');
      expect(maskAccountEmail('no-at-sign'), '**********');
      expect(maskAccountEmail('@domain.com'), '***********');
      expect(maskAccountEmail(''), '');
    });

    testWidgets(
      'renders AppEmptyView when no accounts exist and has Add tooltip',
      (WidgetTester tester) async {
        await tester.runAsync(() async {
          final provider = AccountProvider();
          await provider.open();
          await provider.deleteAll();
        });

        await tester.pumpWidget(_wrapWithApp(AccountSelectPage()));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        await tester.pump();

        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('No saved accounts'), findsOneWidget);

        final addButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.add),
        );
        expect(addButton.tooltip, 'Add');
      },
    );

    testWidgets(
      'masks emails, tints active check icon with primary, and requires confirmation before deleting',
      (WidgetTester tester) async {
        await tester.runAsync(() async {
          final provider = AccountProvider();
          await provider.open();
          await provider.deleteAll();
          await provider.insert(
            _makeAccount(
              userId: '101',
              name: 'Active User',
              account: 'active_u',
              mailAddress: 'alice@example.com',
            ),
          );
          await provider.insert(
            _makeAccount(
              userId: '102',
              name: 'Second User',
              account: 'second_u',
              mailAddress: 'not-an-email',
            ),
          );
          await Prefer.setInt('account_select_num', 0);
        });

        await tester.pumpWidget(_wrapWithApp(AccountSelectPage()));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await tester.pump();

        // Emails are masked by default, never plaintext.
        expect(find.text('alice@example.com'), findsNothing);
        expect(find.text('*****@example.com'), findsOneWidget);
        expect(find.text('not-an-email'), findsNothing);
        expect(find.text('************'), findsOneWidget);

        // Active check icon is tinted with colorScheme.primary.
        final context = tester.element(find.byType(AccountSelectPage));
        final checkIcon = tester.widget<Icon>(find.byIcon(Icons.check));
        expect(checkIcon.color, Theme.of(context).colorScheme.primary);

        // Delete button has tooltip.
        final deleteButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.delete),
        );
        expect(deleteButton.tooltip, 'Delete');

        // Tapping delete opens confirmation dialog; Cancel preserves account.
        await tester.tap(find.byIcon(Icons.delete));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Remove account?'), findsOneWidget);

        await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
        await tester.pumpAndSettle();
        expect(accountStore.accounts.length, 2);

        // Confirming delete removes the account.
        await tester.tap(find.byIcon(Icons.delete));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'Delete'));
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pump();
        expect(accountStore.accounts.length, 1);
        await tester.pump(const Duration(seconds: 11));

        await tester.runAsync(() async {
          final provider = AccountProvider();
          await provider.open();
          await provider.deleteAll();
        });
      },
    );
  });

  group('TokenPage', () {
    testWidgets(
      'validates empty input inline, trims whitespace, disables button while loading, uses colorScheme.error, and removes AutofillHints.username',
      (WidgetTester tester) async {
        final originalAdapter = oAuthClient.httpClient.httpClientAdapter;
        final completer = Completer<ResponseBody>();
        final adapter = _CapturingHttpAdapter()
          ..handler = (_) => completer.future;
        oAuthClient.httpClient.httpClientAdapter = adapter;
        addTearDown(() {
          oAuthClient.httpClient.httpClientAdapter = originalAdapter;
        });

        await tester.pumpWidget(_wrapWithApp(Scaffold(body: TokenPage())));
        await tester.pumpAndSettle();

        // Localized title and hint, no AutofillHints.username.
        expect(find.text('Token'), findsOneWidget);
        final editable = tester.widget<EditableText>(find.byType(EditableText));
        expect(editable.autofillHints, isNot(contains(AutofillHints.username)));

        // Empty submit shows inline errorText.
        await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
        await tester.pumpAndSettle();
        expect(find.text('Please enter a token'), findsOneWidget);
        expect(adapter.lastRequest, isNull);

        // Pasted token with surrounding whitespace is trimmed and shows loading state.
        await tester.enterText(find.byType(TextFormField), '  my_token_123  ');
        await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
        await tester.pump();

        final submitBtn = tester.widget<FilledButton>(
          find.byType(FilledButton),
        );
        expect(submitBtn.onPressed, isNull);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        // Complete with error to verify error text uses colorScheme.error.
        completer.complete(
          ResponseBody.fromString(
            '{"error":"invalid_grant"}',
            400,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          ),
        );
        await tester.pumpAndSettle();

        final reqData = adapter.lastRequest!.data as Map<String, dynamic>;
        expect(reqData['refresh_token'], 'my_token_123');

        final context = tester.element(find.byType(TokenPage));
        final errorColor = Theme.of(context).colorScheme.error;
        final errorTexts = tester
            .widgetList<Text>(find.byType(Text))
            .where((t) => t.style?.color == errorColor)
            .toList();
        expect(errorTexts, isNotEmpty);
      },
    );
  });

  group('LoginPage', () {
    testWidgets(
      'constrains action buttons to 480dp maxWidth, clears AppBar by kToolbarHeight, and shows loading during OAuth launch',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1024, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final launchCompleter = Completer<void>();
        await tester.pumpWidget(
          _wrapWithApp(
            LoginPage(
              webviewUrlGenerator: ({bool create = false}) async =>
                  'https://app-api.pixiv.net/web/v1/login',
              launchHandler: (_) => launchCompleter.future,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Action buttons do not exceed 480dp on wide viewport.
        final loginBtnSize = tester.getSize(
          find.widgetWithText(FilledButton, 'Login'),
        );
        expect(loginBtnSize.width, lessThanOrEqualTo(480.0));

        // Top content clears the AppBar (kToolbarHeight).
        final iconRect = tester.getRect(find.byType(Image));
        expect(iconRect.top, greaterThanOrEqualTo(kToolbarHeight));

        // Tapping Login disables OAuth buttons and shows loading indicator.
        await tester.tap(find.widgetWithText(FilledButton, 'Login'));
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        final loginBtn = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Login'),
        );
        expect(loginBtn.onPressed, isNull);

        launchCompleter.complete();
        await tester.pumpAndSettle();
        expect(find.byType(CircularProgressIndicator), findsNothing);
      },
    );
  });
}
