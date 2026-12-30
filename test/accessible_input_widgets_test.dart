import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:pixez/fluent/component/fluent_toast_host.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/fluent/component/accessible_text_box.dart';
import 'package:pixez/fluent/component/pixez_icon_button.dart';
import 'package:pixez/fluent/page/account/edit/account_edit_page.dart'
    as fluent_account_edit;
import 'package:pixez/fluent/page/comment/comment_page.dart' as fluent_comment;
import 'package:pixez/fluent/page/create/user/create_user_page.dart'
    as fluent_create_user;
import 'package:pixez/fluent/page/login/token_page.dart' as fluent_token;
import 'package:pixez/fluent/page/network/network_setting_page.dart'
    as fluent_network_setting;
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/account/edit/account_edit_page.dart';
import 'package:pixez/page/comment/comment_page.dart';
import 'package:pixez/page/create/user/create_user_page.dart';
import 'package:pixez/page/login/token_page.dart';
import 'package:pixez/page/network/network_setting_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _StubHttpClientAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path.contains('/comment/add')) {
      return ResponseBody.fromString(
        jsonEncode({
          'error': {'user_message': 'Comment rejected by server'},
        }),
        400,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({'comments': [], 'next_url': null}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

Widget _wrapMaterial(Widget child) {
  return MaterialApp(
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}

Widget _wrapFluent(Widget child) {
  return fluent.FluentApp(
    builder: (context, inner) => FluentToastHost(
      child: inner ?? const SizedBox.shrink(),
    ),
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpClientAdapter originalAdapter;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    await userSetting.init();
    originalAdapter = apiClient.httpClient.httpClientAdapter;
    apiClient.httpClient.httpClientAdapter = _StubHttpClientAdapter();
    accountStore.now = AccountPersist(
      userId: '1001',
      userImage: '',
      accessToken: 'token',
      refreshToken: 'refresh',
      deviceToken: '',
      passWord: '',
      name: 'Tester',
      account: 'tester_account',
      mailAddress: 'tester@example.com',
      isPremium: 0,
      xRestrict: 0,
      isMailAuthorized: 1,
    );
  });

  tearDownAll(() {
    apiClient.httpClient.httpClientAdapter = originalAdapter;
  });

  group('Shared Material wrappers (PixezTextFormField & PixezPasswordField)', () {
    test('PixezTextFormField and PixezPasswordField reject empty labelText', () {
      expect(
        () => PixezTextFormField(labelText: ''),
        throwsAssertionError,
      );
      expect(
        () => PixezPasswordField(labelText: ''),
        throwsAssertionError,
      );
    });

    testWidgets(
      'PixezTextFormField renders persistent label, Form validation error, server errorText, and autofillHints',
      (tester) async {
        final formKey = GlobalKey<FormState>();
        String? serverError;

        await tester.pumpWidget(
          _wrapMaterial(
            StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: Form(
                    key: formKey,
                    child: Column(
                      children: [
                        PixezTextFormField(
                          labelText: 'Email Address',
                          autofillHints: const [AutofillHints.email],
                          errorText: serverError,
                          validator: (value) {
                            if ((value ?? '').trim().isEmpty) {
                              return 'Email is required';
                            }
                            return null;
                          },
                        ),
                        ElevatedButton(
                          onPressed: () {
                            formKey.currentState?.validate();
                          },
                          child: const Text('Validate'),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              serverError = 'Email already taken';
                            });
                          },
                          child: const Text('ServerError'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Email Address'), findsOneWidget);
        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.autofillHints, contains(AutofillHints.email));

        await tester.tap(find.text('Validate'));
        await tester.pumpAndSettle();
        expect(find.text('Email is required'), findsOneWidget);

        await tester.tap(find.text('ServerError'));
        await tester.pumpAndSettle();
        expect(find.text('Email already taken'), findsOneWidget);
      },
    );

    testWidgets(
      'PixezPasswordField obscures text by default and toggles visibility with localized semantics',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrapMaterial(
              const Scaffold(
                body: PixezPasswordField(
                  labelText: 'Password',
                  autofillHints: [AutofillHints.password],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          TextField tf() => tester.widget<TextField>(find.byType(TextField));
          expect(tf().obscureText, isTrue);
          expect(tf().autofillHints, contains(AutofillHints.password));

          final toggleFinder = find.bySemanticsLabel('Show password');
          expect(toggleFinder, findsOneWidget);
          expect(
            tester.getSemantics(toggleFinder).flagsCollection.isToggled,
            Tristate.isFalse,
          );

          await tester.tap(toggleFinder);
          await tester.pumpAndSettle();

          expect(tf().obscureText, isFalse);
          final hideFinder = find.bySemanticsLabel('Hide password');
          expect(hideFinder, findsOneWidget);
          expect(
            tester.getSemantics(hideFinder).flagsCollection.isToggled,
            Tristate.isTrue,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('Shared Fluent wrappers (PixezFluentTextFormBox & PixezFluentPasswordBox)', () {
    test('PixezFluentTextFormBox and PixezFluentPasswordBox reject empty label', () {
      expect(
        () => PixezFluentTextFormBox(label: ''),
        throwsAssertionError,
      );
      expect(
        () => PixezFluentPasswordBox(label: ''),
        throwsAssertionError,
      );
    });

    testWidgets(
      'PixezFluentTextFormBox renders InfoLabel, Form validation error, external errorText, and autofillHints',
      (tester) async {
        final formKey = GlobalKey<FormState>();
        String? serverError;

        await tester.pumpWidget(
          _wrapFluent(
            StatefulBuilder(
              builder: (context, setState) {
                return fluent.ScaffoldPage(
                  content: Form(
                    key: formKey,
                    child: Column(
                      children: [
                        PixezFluentTextFormBox(
                          label: 'Account Name',
                          autofillHints: const [AutofillHints.username],
                          errorText: serverError,
                          validator: (value) {
                            if ((value ?? '').trim().isEmpty) {
                              return 'Account is required';
                            }
                            return null;
                          },
                        ),
                        fluent.Button(
                          onPressed: () {
                            formKey.currentState?.validate();
                          },
                          child: const Text('Validate'),
                        ),
                        fluent.Button(
                          onPressed: () {
                            setState(() {
                              serverError = 'Server rejected account';
                            });
                          },
                          child: const Text('ServerError'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Account Name'), findsOneWidget);
        final editable = tester.widget<EditableText>(find.byType(EditableText));
        expect(editable.autofillHints, contains(AutofillHints.username));

        await tester.tap(find.text('Validate'));
        await tester.pumpAndSettle();
        expect(find.text('Account is required'), findsOneWidget);

        await tester.tap(find.text('ServerError'));
        await tester.pumpAndSettle();
        expect(find.text('Server rejected account'), findsOneWidget);
      },
    );

    testWidgets(
      'PixezFluentPasswordBox obscures text and provides keyboard-accessible localized toggle',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrapFluent(
              const fluent.ScaffoldPage(
                content: PixezFluentPasswordBox(
                  label: 'New Password',
                  autofillHints: [AutofillHints.newPassword],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          EditableText et() =>
              tester.widget<EditableText>(find.byType(EditableText));
          expect(et().obscureText, isTrue);
          expect(et().autofillHints, contains(AutofillHints.newPassword));

          final showFinder = find.bySemanticsLabel('Show password');
          expect(showFinder, findsOneWidget);
          expect(
            tester
                .widget<PixEzFluentIconButton>(
                  find.byType(PixEzFluentIconButton),
                )
                .toggled,
            isFalse,
          );

          await tester.tap(showFinder);
          await tester.pumpAndSettle();

          expect(et().obscureText, isFalse);
          final hideFinder = find.bySemanticsLabel('Hide password');
          expect(hideFinder, findsOneWidget);
          expect(
            tester
                .widget<PixEzFluentIconButton>(
                  find.byType(PixEzFluentIconButton),
                )
                .toggled,
            isTrue,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('Migrated Material & Fluent forms', () {
    testWidgets(
      'Material and Fluent TokenPage omit AutofillHints.username and show inline error on empty submit',
      (tester) async {
        await tester.pumpWidget(_wrapMaterial(TokenPage()));
        await tester.pumpAndSettle();

        final matField = tester.widget<TextField>(find.byType(TextField));
        expect(matField.autofillHints, isNull);
        expect(find.text('Token'), findsWidgets);

        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(TokenPage)),
        )!;
        expect(find.text(l10n.token_required), findsOneWidget);

        await tester.pumpWidget(_wrapFluent(fluent_token.TokenPage()));
        await tester.pumpAndSettle();

        final fluentEditable =
            tester.widget<EditableText>(find.byType(EditableText));
        expect(fluentEditable.autofillHints, isNull);
        expect(find.text('Token'), findsWidgets);

        await tester.tap(find.byType(fluent.FilledButton));
        await tester.pumpAndSettle();
        expect(find.text(l10n.token_required), findsOneWidget);
      },
    );

    testWidgets(
      'Material and Fluent CreateUserPage set AutofillHints.nickname and show inline error on empty submit',
      (tester) async {
        await tester.pumpWidget(_wrapMaterial(CreateUserPage()));
        await tester.pumpAndSettle();

        final l10n = AppLocalizations.of(
          tester.element(find.byType(CreateUserPage)),
        )!;
        final matField = tester.widget<TextField>(find.byType(TextField));
        expect(matField.autofillHints, contains(AutofillHints.nickname));

        await tester.tap(find.byType(ElevatedButton));
        await tester.pumpAndSettle();
        expect(find.text(l10n.nickname_required), findsOneWidget);

        await tester.pumpWidget(_wrapFluent(fluent_create_user.CreateUserPage()));
        await tester.pumpAndSettle();

        final fluentEditable =
            tester.widget<EditableText>(find.byType(EditableText));
        expect(fluentEditable.autofillHints, contains(AutofillHints.nickname));

        await tester.tap(find.byType(fluent.FilledButton));
        await tester.pumpAndSettle();
        expect(find.text(l10n.nickname_required), findsOneWidget);
      },
    );

    testWidgets(
      'Material and Fluent AccountEditPage bind AutofillHints and use accessible password dialogs',
      (tester) async {
        await tester.pumpWidget(_wrapMaterial(AccountEditPage()));
        await tester.pumpAndSettle();

        final l10n = AppLocalizations.of(
          tester.element(find.byType(AccountEditPage)),
        )!;
        final fields =
            tester.widgetList<TextField>(find.byType(TextField)).toList();
        expect(fields.length, 2);
        expect(fields[0].autofillHints, contains(AutofillHints.username));
        expect(fields[1].autofillHints, contains(AutofillHints.email));

        await tester.tap(find.text(l10n.change_password));
        await tester.pumpAndSettle();
        expect(find.byType(PixezPasswordField), findsNWidgets(2));
        expect(find.bySemanticsLabel(l10n.show_password), findsNWidgets(2));

        await tester.pumpWidget(
          _wrapFluent(fluent_account_edit.AccountEditPage()),
        );
        await tester.pumpAndSettle();

        final editables =
            tester.widgetList<EditableText>(find.byType(EditableText)).toList();
        expect(editables.length, 2);
        expect(editables[0].autofillHints, contains(AutofillHints.username));
        expect(editables[1].autofillHints, contains(AutofillHints.email));

        await tester.tap(find.text(l10n.change_password));
        await tester.pumpAndSettle();
        expect(find.byType(PixezFluentPasswordBox), findsNWidgets(2));
        expect(find.bySemanticsLabel(l10n.show_password), findsNWidgets(2));
      },
    );

    testWidgets(
      'Material and Fluent CommentPage surface inline error on empty or failed submit and preserve draft',
      (tester) async {
        await tester.pumpWidget(_wrapMaterial(CommentPage(id: 123456)));
        await tester.pumpAndSettle();

        final l10n = AppLocalizations.of(
          tester.element(find.byType(CommentPage)),
        )!;
        await tester.enterText(find.byType(TextField), 'my draft comment');
        await tester.pump();
        await tester.tap(find.byIcon(Icons.send));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<PixezTextFormField>(find.byType(PixezTextFormField))
              .errorText,
          l10n.state_comment_post_failed,
        );
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          'my draft comment',
        );

        await tester.pumpWidget(
          _wrapFluent(fluent_comment.CommentPage(id: 123456)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(fluent.FluentIcons.reply));
        await tester.pumpAndSettle();
        expect(find.text(l10n.comment_required), findsOneWidget);

        await tester.enterText(find.byType(EditableText), 'my fluent draft');
        await tester.pump();
        await tester.tap(find.byIcon(fluent.FluentIcons.reply));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<PixezFluentTextFormBox>(
                find.byType(PixezFluentTextFormBox),
              )
              .errorText,
          l10n.state_comment_post_failed,
        );
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text,
          'my fluent draft',
        );
      },
    );

    testWidgets(
      'Material and Fluent NetworkSettingPage expose persistent Custom Host label',
      (tester) async {
        await tester.pumpWidget(
          _wrapMaterial(const NetworkSettingPage(autoCheck: false)),
        );
        await tester.pump();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(NetworkSettingPage)),
        )!;
        expect(find.byType(PixezTextFormField), findsOneWidget);
        expect(find.text(l10n.custom_host), findsOneWidget);

        await tester.pumpWidget(
          _wrapFluent(
            const fluent_network_setting.NetworkSettingPage(autoCheck: false),
          ),
        );
        await tester.pump();
        expect(find.byType(PixezFluentTextFormBox), findsOneWidget);
        expect(find.text(l10n.custom_host), findsOneWidget);
      },
    );
  });

  group('Static audit guard', () {
    test(
      'lib/ has zero raw TextField, TextFormField, TextBox, TextFormBox, PasswordBox, or PasswordFormBox usages outside shared wrappers',
      () {
        final allowlist = <String>{
          'lib/component/accessible_text_field.dart',
          'lib/fluent/component/accessible_text_box.dart',
        };
        final rawInputPattern = RegExp(
          r'\b(TextField|TextFormField|TextBox|TextFormBox|PasswordBox|PasswordFormBox)\s*\(',
        );
        final violations = <String>[];

        for (final entity in Directory('lib').listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final normalized = entity.path.replaceAll('\\', '/');
          if (allowlist.contains(normalized)) continue;
          final lines = entity.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            final line = lines[i].trimLeft();
            if (line.startsWith('//')) continue;
            if (rawInputPattern.hasMatch(lines[i])) {
              violations.add('$normalized:${i + 1}: ${lines[i].trim()}');
            }
          }
        }

        expect(
          violations,
          isEmpty,
          reason: 'Found raw text input widgets outside shared wrappers:\n'
              '${violations.join('\n')}',
        );
      },
    );
  });
}
