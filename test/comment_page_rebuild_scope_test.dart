import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/comment/comment_page.dart';
import 'package:pixez/page/comment/comment_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

Map<String, dynamic> _commentJson({
  required int id,
  required String? comment,
  int userId = 100,
  String userName = 'Tester',
}) {
  return {
    'id': id,
    'comment': comment,
    'date': '2026-01-01T12:00:00+09:00',
    'user': {
      'id': userId,
      'name': userName,
      'account': 'tester_$userId',
      'profile_image_urls': {
        'medium': 'https://i.pximg.net/user-profile/img/avatar_$userId.png',
      },
    },
    'parent_comment': null,
    'has_replies': false,
    'stamp': null,
  };
}

class _FakeCommentHttpAdapter implements HttpClientAdapter {
  List<Map<String, dynamic>> commentsPayload;
  Completer<void>? postCompleter;
  final List<dynamic> postedBodies = [];
  int fetchCount = 0;

  _FakeCommentHttpAdapter({required this.commentsPayload});

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    if (path.contains('/v3/illust/comments')) {
      fetchCount++;
      return ResponseBody.fromString(
        jsonEncode({
          'total_comments': commentsPayload.length,
          'comments': commentsPayload,
          'next_url': null,
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    if (path.contains('/v1/illust/comment/add')) {
      postedBodies.add(options.data);
      if (postCompleter != null) {
        await postCompleter!.future;
      }
      return ResponseBody.fromString(
        jsonEncode({'comment': {}}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    return ResponseBody.fromString('', 404);
  }
}

class _RebuildTracker {
  final RebuildDirtyWidgetCallback? _previousCallback;
  int commentPageRebuilds = 0;
  int observerRebuilds = 0;
  int listViewRebuilds = 0;
  int sendButtonBuilderRebuilds = 0;

  _RebuildTracker() : _previousCallback = debugOnRebuildDirtyWidget {
    debugOnRebuildDirtyWidget = (Element element, bool builtOnce) {
      final widget = element.widget;
      if (widget is CommentPage) {
        commentPageRebuilds++;
      } else if (widget is Observer) {
        observerRebuilds++;
      } else if (widget is ListView) {
        listViewRebuilds++;
      } else if (widget is ValueListenableBuilder<TextEditingValue>) {
        sendButtonBuilderRebuilds++;
      }
      _previousCallback?.call(element, builtOnce);
    };
  }

  void reset() {
    commentPageRebuilds = 0;
    observerRebuilds = 0;
    listViewRebuilds = 0;
    sendButtonBuilderRebuilds = 0;
  }

  void dispose() {
    debugOnRebuildDirtyWidget = _previousCallback;
  }
}

Widget _wrapMaterialApp(Widget home) {
  return MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
}

Finder _findSendButton() {
  return find.byWidgetPredicate(
    (widget) =>
        widget is PixEzIconButton &&
        widget.semanticLabel == 'Submit',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory cacheDir;
  late Dio originalHttpClient;

  setUpAll(() async {
    cacheDir = await Directory.systemTemp.createTemp('pixez_comment_test_');
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return cacheDir.path;
    });
    PixivCacheManager.initialize(apiClient.httpClient);
    originalHttpClient = apiClient.httpClient;
  });

  tearDown(() {
    apiClient.httpClient = originalHttpClient;
  });

  tearDownAll(() async {
    if (await cacheDir.exists()) {
      await cacheDir.delete(recursive: true);
    }
  });

  group('CommentPage scoped send button rebuilds', () {
    testWidgets(
      'typing repeated keystrokes and clearing text toggles send button without rebuilding Observer or ListView',
      (tester) async {
        final adapter = _FakeCommentHttpAdapter(
          commentsPayload: [
            for (var i = 1; i <= 15; i++)
              _commentJson(
                id: i,
                comment: 'Comment body #$i',
                userId: 100 + i,
                userName: 'User $i',
              ),
          ],
        );
        apiClient.httpClient = Dio(
          BaseOptions(baseUrl: 'https://app-api.pixiv.net'),
        )..httpClientAdapter = adapter;

        final tracker = _RebuildTracker();
        addTearDown(tracker.dispose);

        await tester.pumpWidget(
          _wrapMaterialApp(const CommentPage(id: 42)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(ListView), findsOneWidget);
        expect(find.text('Comment body #1'), findsOneWidget);

        final sendButtonFinder = _findSendButton();
        expect(sendButtonFinder, findsOneWidget);
        expect(
          tester.widget<PixEzIconButton>(sendButtonFinder).onPressed,
          isNull,
        );

        final observerBefore = tester.widget<Observer>(find.byType(Observer));
        final listViewBefore = tester.widget<ListView>(find.byType(ListView));
        tracker.reset();

        const keystrokes = [
          'h',
          'he',
          'hel',
          'hell',
          'hello',
          'hello ',
          'hello p',
          'hello pi',
          'hello pix',
          'hello pixe',
        ];
        for (final text in keystrokes) {
          await tester.enterText(find.byType(TextField), text);
          await tester.pump();
        }

        expect(
          tester.widget<PixEzIconButton>(sendButtonFinder).onPressed,
          isNotNull,
        );
        expect(tracker.commentPageRebuilds, equals(0));
        expect(tracker.observerRebuilds, equals(0));
        expect(tracker.listViewRebuilds, equals(0));
        expect(
          tracker.sendButtonBuilderRebuilds,
          greaterThanOrEqualTo(keystrokes.length),
        );
        expect(
          identical(
            observerBefore,
            tester.widget<Observer>(find.byType(Observer)),
          ),
          isTrue,
        );
        expect(
          identical(
            listViewBefore,
            tester.widget<ListView>(find.byType(ListView)),
          ),
          isTrue,
        );

        // Clearing text disables send button without rebuilding Observer or ListView.
        await tester.enterText(find.byType(TextField), '');
        await tester.pump();

        expect(
          tester.widget<PixEzIconButton>(sendButtonFinder).onPressed,
          isNull,
        );
        expect(tracker.commentPageRebuilds, equals(0));
        expect(tracker.observerRebuilds, equals(0));
        expect(tracker.listViewRebuilds, equals(0));
      },
    );

    testWidgets(
      'whitespace-only input keeps send button disabled without rebuilding comment list',
      (tester) async {
        final adapter = _FakeCommentHttpAdapter(
          commentsPayload: [
            _commentJson(id: 1, comment: 'First comment'),
          ],
        );
        apiClient.httpClient = Dio(
          BaseOptions(baseUrl: 'https://app-api.pixiv.net'),
        )..httpClientAdapter = adapter;

        final tracker = _RebuildTracker();
        addTearDown(tracker.dispose);

        await tester.pumpWidget(
          _wrapMaterialApp(const CommentPage(id: 42)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final sendButtonFinder = _findSendButton();
        tracker.reset();

        await tester.enterText(find.byType(TextField), '   ');
        await tester.pump();
        expect(
          tester.widget<PixEzIconButton>(sendButtonFinder).onPressed,
          isNull,
        );

        await tester.enterText(find.byType(TextField), ' \t\n ');
        await tester.pump();
        expect(
          tester.widget<PixEzIconButton>(sendButtonFinder).onPressed,
          isNull,
        );

        expect(tracker.observerRebuilds, equals(0));
        expect(tracker.listViewRebuilds, equals(0));

        await tester.enterText(find.byType(TextField), '  hi  ');
        await tester.pump();
        expect(
          tester.widget<PixEzIconButton>(sendButtonFinder).onPressed,
          isNotNull,
        );
        expect(tracker.observerRebuilds, equals(0));
        expect(tracker.listViewRebuilds, equals(0));
      },
    );

    testWidgets(
      'inserting emojis with invalid and valid selection updates controller once without rebuilding Observer or ListView',
      (tester) async {
        final adapter = _FakeCommentHttpAdapter(
          commentsPayload: [
            _commentJson(id: 1, comment: 'Emoji test comment'),
          ],
        );
        apiClient.httpClient = Dio(
          BaseOptions(baseUrl: 'https://app-api.pixiv.net'),
        )..httpClientAdapter = adapter;

        final tracker = _RebuildTracker();
        addTearDown(tracker.dispose);

        await tester.pumpWidget(
          _wrapMaterialApp(const CommentPage(id: 42)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Open emoji panel.
        await tester.tap(find.byIcon(Icons.emoji_emotions_outlined));
        await tester.pump();

        final textField = tester.widget<TextField>(find.byType(TextField));
        final controller = textField.controller!;
        var controllerNotifications = 0;
        void onControllerChanged() => controllerNotifications++;
        controller.addListener(onControllerChanged);
        addTearDown(() => controller.removeListener(onControllerChanged));

        final firstEmojiKey = emojisMap.keys.first;
        final firstEmojiFinder = find.descendant(
          of: find.byType(GridView),
          matching: find.byType(InkWell),
        ).first;
        final sendButtonFinder = _findSendButton();

        // Case 1: Invalid TextSelection appends emoji and enables send button.
        controller.value = const TextEditingValue(
          text: '',
          selection: TextSelection.collapsed(offset: -1),
        );
        await tester.pump();
        controllerNotifications = 0;
        tracker.reset();

        await tester.tap(firstEmojiFinder);
        await tester.pump();

        expect(controller.text, equals(firstEmojiKey));
        expect(
          controller.selection,
          equals(TextSelection.collapsed(offset: firstEmojiKey.length)),
        );
        expect(controllerNotifications, equals(1));
        expect(
          tester.widget<PixEzIconButton>(sendButtonFinder).onPressed,
          isNotNull,
        );
        expect(tracker.commentPageRebuilds, equals(0));
        expect(tracker.observerRebuilds, equals(0));
        expect(tracker.listViewRebuilds, equals(0));

        // Case 2: Valid TextSelection inserts emoji at cursor in a single notification.
        controller.value = const TextEditingValue(
          text: 'ab',
          selection: TextSelection.collapsed(offset: 1),
        );
        await tester.pump();
        controllerNotifications = 0;
        tracker.reset();

        await tester.tap(firstEmojiFinder);
        await tester.pump();

        expect(controller.text, equals('a${firstEmojiKey}b'));
        expect(
          controller.selection,
          equals(TextSelection.collapsed(offset: 1 + firstEmojiKey.length)),
        );
        expect(controllerNotifications, equals(1));
        expect(tracker.commentPageRebuilds, equals(0));
        expect(tracker.observerRebuilds, equals(0));
        expect(tracker.listViewRebuilds, equals(0));
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    testWidgets(
      'submitting a comment shows progress indicator, clears input, and disables send button',
      (tester) async {
        final postCompleter = Completer<void>();
        final adapter = _FakeCommentHttpAdapter(
          commentsPayload: [
            _commentJson(id: 1, comment: 'Existing comment'),
          ],
        )..postCompleter = postCompleter;
        apiClient.httpClient = Dio(
          BaseOptions(baseUrl: 'https://app-api.pixiv.net'),
        )..httpClientAdapter = adapter;

        await tester.pumpWidget(
          _wrapMaterialApp(const CommentPage(id: 42)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final sendButtonFinder = _findSendButton();
        await tester.enterText(find.byType(TextField), 'Great artwork!');
        await tester.pump();
        expect(
          tester.widget<PixEzIconButton>(sendButtonFinder).onPressed,
          isNotNull,
        );

        await tester.tap(sendButtonFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 10));

        // While request is in flight, spinner is shown and button is disabled.
        expect(
          find.descendant(
            of: sendButtonFinder,
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<PixEzIconButton>(sendButtonFinder).onPressed,
          isNull,
        );
        expect(adapter.postedBodies, hasLength(1));

        // Complete submission and verify input cleared and send button disabled.
        postCompleter.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final controller =
            tester.widget<TextField>(find.byType(TextField)).controller!;
        expect(controller.text, isEmpty);
        expect(
          find.descendant(
            of: sendButtonFinder,
            matching: find.byType(CircularProgressIndicator),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: sendButtonFinder,
            matching: find.byIcon(Icons.send),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<PixEzIconButton>(sendButtonFinder).onPressed,
          isNull,
        );
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    testWidgets(
      'banned comments stay filtered out and separators render directly for visible filtered comments',
      (tester) async {
        final adapter = _FakeCommentHttpAdapter(
          commentsPayload: [
            _commentJson(id: 1, comment: 'Nice illustration!'),
            _commentJson(id: 2, comment: 'Spam link bb8.news here'),
            _commentJson(id: 3, comment: 'Lovely colors!'),
            _commentJson(id: 4, comment: 'Visit 77k.live today'),
            _commentJson(id: 5, comment: 'Amazing composition!'),
          ],
        );
        apiClient.httpClient = Dio(
          BaseOptions(baseUrl: 'https://app-api.pixiv.net'),
        )..httpClientAdapter = adapter;

        await tester.pumpWidget(
          _wrapMaterialApp(const CommentPage(id: 42)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Nice illustration!'), findsOneWidget);
        expect(find.text('Lovely colors!'), findsOneWidget);
        expect(find.text('Amazing composition!'), findsOneWidget);
        expect(find.textContaining('bb8.news'), findsNothing);
        expect(find.textContaining('77k.live'), findsNothing);

        // 3 visible filtered comments -> 2 dividers, no hidden Visibility placeholders.
        expect(find.byType(Divider), findsNWidgets(2));
        expect(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Visibility),
          ),
          findsNothing,
        );
        await tester.pump(const Duration(milliseconds: 50));
      },
    );
  });
}
