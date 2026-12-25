import 'dart:convert';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/component/md3_progress.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/novel_persist.dart';
import 'package:pixez/models/task_persist.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/comment/comment_page.dart';
import 'package:pixez/page/directory/directory_page.dart';
import 'package:pixez/page/history/history_page.dart';
import 'package:pixez/page/novel/history/novel_history_page.dart';
import 'package:pixez/page/shield/shield_page.dart';
import 'package:pixez/page/task/job_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/save_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TestHttpClientAdapter implements HttpClientAdapter {
  bool failAiSettings = false;
  bool failPostComment = false;
  int postCommentCalls = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    if (path.endsWith('.jpg') || path.endsWith('.png')) {
      final pngBytes = Uint8List.fromList(const <int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
        0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
        0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
        0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
      ]);
      return ResponseBody.fromBytes(
        pngBytes,
        200,
        headers: {
          Headers.contentTypeHeader: ['image/png'],
        },
      );
    }

    if (path.contains('/v1/user/ai-show-settings') && failAiSettings) {
      return ResponseBody.fromString(
        '{"error":"network failure"}',
        500,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    if (path.contains('/v1/illust/comment/add')) {
      postCommentCalls++;
      if (failPostComment) {
        return ResponseBody.fromString(
          '{"error":"post failed"}',
          500,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      return ResponseBody.fromString(
        '{}',
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    if (path.contains('/v3/illust/comments')) {
      return ResponseBody.fromString(
        jsonEncode({
          'total_comments': 1,
          'comments': [
            {
              'id': 701,
              'comment': 'Nice illustration!',
              'date': '2026-01-01T12:00:00+09:00',
              'user': {
                'id': 9001,
                'name': 'AlicePainter',
                'account': 'alice',
                'profile_image_urls': {
                  'medium': 'https://example.com/avatar.jpg',
                },
              },
              'has_replies': false,
            }
          ],
          'next_url': null,
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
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

Widget _buildTestApp({required Widget home}) {
  return ProviderScope(
    child: MaterialApp(
      scaffoldMessengerKey: Toaster.messengerKey,
      locale: const Locale('en', 'US'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: BotToastInit(),
      navigatorObservers: [BotToastNavigatorObserver()],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
      ),
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _TestHttpClientAdapter adapter;
  late Directory tempDbDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDbDir = Directory.systemTemp.createTempSync('pixez_md3_test_');
    await databaseFactory.setDatabasesPath(tempDbDir.path);

    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    // Mock path_provider for PixivCacheManager.
    const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDbDir.path;
    });

    // Mock permission_handler so DirectoryPage does not block on platform channel.
    const permissionChannel =
        MethodChannel('flutter.baseflow.com/permissions/methods');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, (call) async {
      if (call.method == 'requestPermissions') {
        final args = (call.arguments as List<dynamic>).cast<int>();
        return {for (final p in args) p: 1}; // PermissionStatus.granted
      }
      return 1;
    });

    adapter = _TestHttpClientAdapter();
    apiClient.httpClient.interceptors.clear();
    apiClient.httpClient.httpClientAdapter = adapter;
    PixivCacheManager.initialize(Dio()..httpClientAdapter = adapter);
  });

  tearDownAll(() async {
    if (tempDbDir.existsSync()) {
      tempDbDir.deleteSync(recursive: true);
    }
  });

  group('Requirement 1 & 2: Shared MD3 destructive confirmation dialog', () {
    testWidgets(
      'places Cancel on the left and explicit destructive verb styled with colorScheme.error on the right',
      (tester) async {
        bool? dialogResult;
        late Color expectedErrorColor;

        await tester.pumpWidget(
          _buildTestApp(
            home: Builder(
              builder: (context) {
                expectedErrorColor = Theme.of(context).colorScheme.error;
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        dialogResult = await showMd3DestructiveConfirmDialog(
                          context: context,
                          title: 'Delete all?',
                          content: 'This cannot be undone.',
                          confirmLabel: 'Delete',
                        );
                      },
                      child: const Text('Open'),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final alertDialog =
            tester.widget<AlertDialog>(find.byType(AlertDialog));
        expect(alertDialog.actions, hasLength(2));

        final cancelBtn = alertDialog.actions![0] as TextButton;
        final confirmBtn = alertDialog.actions![1] as TextButton;
        expect((cancelBtn.child as Text).data, equals('Cancel'));
        expect((confirmBtn.child as Text).data, equals('Delete'));

        final confirmForeground =
            confirmBtn.style?.foregroundColor?.resolve(<WidgetState>{});
        expect(confirmForeground, equals(expectedErrorColor));

        // Verify left-to-right visual ordering.
        final cancelCenter = tester.getCenter(find.text('Cancel'));
        final deleteCenter = tester.getCenter(find.text('Delete'));
        expect(cancelCenter.dx, lessThan(deleteCenter.dx));

        // Tapping Cancel returns false.
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(dialogResult, isFalse);

        // Re-open and tap Delete -> returns true.
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(dialogResult, isTrue);
      },
    );
  });

  group('Requirement 3: HistoryPage and NovelHistory', () {
    testWidgets(
      'HistoryPage has no FAB, shows History title, toggles search, and confirms Delete All via MD3 dialog',
      (tester) async {
        await tester.pumpWidget(_buildTestApp(home: const HistoryPage()));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pump();

        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.text('History'), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
        expect(find.byTooltip('Delete All'), findsOneWidget);

        // Entering search text shows clear button and clearing resets search.
        await tester.enterText(find.byType(TextField), 'sample');
        await tester.pump();
        expect(find.byTooltip('Cancel'), findsOneWidget);

        await tester.tap(find.byTooltip('Cancel'));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pump();
        expect(find.text('History'), findsOneWidget);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          isEmpty,
        );

        // Delete All opens MD3 confirmation dialog.
        await tester.tap(find.byTooltip('Delete All'));
        await tester.pumpAndSettle();
        expect(find.byType(Md3DestructiveConfirmDialog), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'NovelHistory has no FAB, confirms Delete All in AppBar, and confirms single-item deletion',
      (tester) async {
        await tester.runAsync(() async {
          await novelHistoryStore.novelPersistProvider.open();
          await novelHistoryStore.novelPersistProvider.deleteAll();
          await novelHistoryStore.novelPersistProvider.insert(
            NovelPersist(
              novelId: 901,
              userId: 10,
              title: 'Test Novel Title',
              userName: 'AuthorA',
              pictureUrl: 'https://example.com/n.jpg',
              time: DateTime.now().millisecondsSinceEpoch,
            ),
          );
        });

        await tester.pumpWidget(_buildTestApp(home: NovelHistory()));
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }

        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.text('History'), findsOneWidget);
        expect(find.text('Test Novel Title'), findsOneWidget);
        expect(find.byTooltip('Delete All'), findsOneWidget);

        // Single item delete asks for confirmation first; cancelling preserves item.
        await tester.tap(find.byTooltip('Delete'));
        await tester.pumpAndSettle();
        expect(find.byType(Md3DestructiveConfirmDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Test Novel Title'), findsOneWidget);

        // Confirming deletes the item.
        await tester.tap(find.byTooltip('Delete'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        expect(find.text('Test Novel Title'), findsNothing);
      },
    );
  });

  group('Requirement 4: Safe download progress and JobPage', () {
    test('safeDownloadProgress handles zero, negative, null, NaN, Infinity, and clamps', () {
      expect(safeDownloadProgress(null, 100), isNull);
      expect(safeDownloadProgress(50, null), isNull);
      expect(safeDownloadProgress(0, 0), isNull);
      expect(safeDownloadProgress(10, 0), isNull);
      expect(safeDownloadProgress(10, -5), isNull);
      expect(safeDownloadProgress(double.nan, 100), isNull);
      expect(safeDownloadProgress(50, double.infinity), isNull);
      expect(safeDownloadProgress(50, 100), equals(0.5));
      expect(safeDownloadProgress(150, 100), equals(1.0));
      expect(safeDownloadProgress(-10, 100), equals(0.0));
    });

    testWidgets(
      'JobPage handles zero-max indeterminate progress, 48dp buttons, localized Enqueued, error icon color, ellipsis, and delete confirmation',
      (tester) async {
        fetcher.queue.clear();
        fetcher.urlPool.clear();
        fetcher.jobMaps.clear();

        const urlPending = 'https://example.com/pending.jpg';
        const urlFailed = 'https://example.com/failed.jpg';
        await tester.runAsync(() async {
          final provider = TaskPersistProvider();
          await provider.open();
          final existing = await provider.getAllAccount();
          for (final item in existing) {
            if (item.id != null) {
              await provider.remove(item.id!);
            }
          }
          await provider.insert(TaskPersist(
            userName: 'Artist1',
            title: 'Pending Job With A Very Long Title That Should Ellipsize',
            url: urlPending,
            userId: 1,
            illustId: 101,
            fileName: 'pending.jpg',
            status: 0,
          ));
          await provider.insert(TaskPersist(
            userName: 'Artist2',
            title: 'Failed Job',
            url: urlFailed,
            userId: 2,
            illustId: 102,
            fileName: 'failed.jpg',
            status: 3,
          ));
        });
        fetcher.jobMaps[urlPending] = JobEntity()
          ..min = 0
          ..max = 0
          ..status = 0;

        late Color expectedErrorColor;
        await tester.pumpWidget(
          _buildTestApp(
            home: Builder(
              builder: (context) {
                expectedErrorColor = Theme.of(context).colorScheme.error;
                return JobPage();
              },
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }

        expect(tester.takeException(), isNull);
        // Status 0 is localized ("Enqueued") instead of "seed".
        expect(find.text('Enqueued'), findsOneWidget);
        expect(find.text('seed'), findsNothing);

        // Zero-max download renders indeterminate LinearProgressIndicator (value == null).
        final linearIndicator = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator).first,
        );
        expect(linearIndicator.value, isNull);

        // Failed icon uses colorScheme.error.
        final errorIcon = tester.widget<Icon>(find.byIcon(Icons.error));
        expect(errorIcon.color, equals(expectedErrorColor));

        // Title uses TextOverflow.ellipsis.
        final titleText = tester.widget<Text>(
          find.text('Pending Job With A Very Long Title That Should Ellipsize'),
        );
        expect(titleText.overflow, equals(TextOverflow.ellipsis));

        // Compact mode buttons are 48dp IconButtons with tooltips.
        final retryButtons = find.byTooltip('Retry');
        final deleteButtons = find.byTooltip('Delete');
        expect(retryButtons, findsNWidgets(2));
        expect(deleteButtons, findsNWidgets(2));
        expect(tester.getSize(retryButtons.first).width, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(retryButtons.first).height, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(deleteButtons.first).width, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(deleteButtons.first).height, greaterThanOrEqualTo(48.0));

        // Per-item delete opens confirmation dialog.
        await tester.tap(deleteButtons.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(Md3DestructiveConfirmDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Bulk clear completed tasks opens confirmation dialog.
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Clear completed tasks'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(Md3DestructiveConfirmDialog), findsOneWidget);
        expect(find.text('Clear'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      },
    );
  });

  group('Requirement 5: ShieldPage', () {
    test('isValidBanTagRule validates plain tags and regex syntax', () {
      expect(isValidBanTagRule(''), isFalse);
      expect(isValidBanTagRule('   '), isFalse);
      expect(isValidBanTagRule('spoiler'), isTrue);
      expect(isValidBanTagRule("r'^nsfw.*\$'"), isTrue);
      expect(isValidBanTagRule("r'"), isFalse);
      expect(isValidBanTagRule("r''"), isFalse);
      expect(isValidBanTagRule("r'[unclosed'"), isFalse);
      expect(isValidBanTagRule("r'missing_end_quote"), isFalse);
    });

    testWidgets(
      'ShieldPage uses InputChip, shows entity-specific delete dialogs, validates regex, and surfaces AI settings errors',
      (tester) async {
        adapter.failAiSettings = true;
        await tester.runAsync(() async {
          await muteStore.banTagProvider.open();
          await muteStore.banUserIdProvider.open();
          await muteStore.banIllustIdProvider.open();
          await muteStore.banTagProvider.deleteAll();
          await muteStore.banUserIdProvider.deleteAll();
          await muteStore.banIllustIdProvider.deleteAll();

          await muteStore.insertBanTag(
            BanTagPersist(name: 'MutedTagA', translateName: ''),
          );
          await muteStore.insertBanUserId('555', 'MutedPainterB');
          await muteStore.insertBanIllusts(
            BanIllustIdPersist(illustId: '777', name: 'MutedIllustC'),
          );
        });

        await tester.pumpWidget(_buildTestApp(home: ShieldPage()));
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }

        // All muted items render as InputChip, never ActionChip.
        expect(find.byType(ActionChip), findsNothing);
        expect(find.byType(InputChip), findsNWidgets(3));

        // Deleting a painter names "User" and "MutedPainterB" (not delete_tag).
        final painterChip = find.widgetWithText(InputChip, 'MutedPainterB');
        final painterDeleteIcon = find.descendant(
          of: painterChip,
          matching: find.byTooltip('Delete'),
        );
        await tester.tap(painterDeleteIcon);
        await tester.pumpAndSettle();
        expect(find.byType(Md3DestructiveConfirmDialog), findsOneWidget);
        expect(
          find.text('Remove User "MutedPainterB" from mute list?'),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Deleting an illust names "Illust" and "MutedIllustC".
        final illustChip = find.widgetWithText(InputChip, 'MutedIllustC');
        final illustDeleteIcon = find.descendant(
          of: illustChip,
          matching: find.byTooltip('Delete'),
        );
        await tester.tap(illustDeleteIcon);
        await tester.pumpAndSettle();
        expect(
          find.text('Remove Illust "MutedIllustC" from mute list?'),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Add-tag dialog validates invalid regex and shows localized hint.
        await tester.tap(find.byIcon(Icons.add));
        await tester.pumpAndSettle();
        expect(find.text("Regex example: r'pattern'"), findsOneWidget);

        await tester.enterText(find.byType(TextField), "r'[invalid'");
        await tester.tap(find.text('OK'));
        await tester.pump();
        expect(find.text('Invalid regular expression'), findsOneWidget);

        // Close dialog cleanly (verifies controller disposal).
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // AI settings failure surfaces localized error toast instead of swallowing error.
        await tester.tap(find.text('AI generated works display settings'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Failed'), findsOneWidget);
        // Let BotToast timer clear before test ends.
        await tester.pump(const Duration(seconds: 3));
        adapter.failAiSettings = false;
      },
    );
  });

  group('Requirement 6: CommentPage', () {
    testWidgets(
      'CommentPage removes Icons.book, localizes fallback, clears reply target, disables empty Send, and surfaces post error',
      (tester) async {
        adapter.failPostComment = true;
        adapter.postCommentCalls = 0;

        await tester.pumpWidget(
          _buildTestApp(home: const CommentPage(id: 123456)),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byIcon(Icons.book), findsNothing);
        expect(find.text('Reply to Illust'), findsOneWidget);
        expect(find.byTooltip('Clear reply target'), findsNothing);

        // Send button is disabled when input is empty or whitespace.
        final sendFinder = find.ancestor(
          of: find.byIcon(Icons.send),
          matching: find.byType(IconButton),
        );
        expect(tester.widget<IconButton>(sendFinder).onPressed, isNull);

        await tester.enterText(find.byType(TextField), '   ');
        await tester.pump();
        expect(tester.widget<IconButton>(sendFinder).onPressed, isNull);
        expect(adapter.postCommentCalls, equals(0));

        // Tapping Reply shows clear reply target close button with >=48dp target.
        await tester.tap(find.text('Reply'));
        await tester.pump();
        expect(find.text('Reply to AlicePainter'), findsOneWidget);
        final clearTargetBtn = find.byTooltip('Clear reply target');
        expect(clearTargetBtn, findsOneWidget);
        expect(tester.getSize(clearTargetBtn).width, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(clearTargetBtn).height, greaterThanOrEqualTo(48.0));

        await tester.tap(clearTargetBtn);
        await tester.pump();
        expect(find.text('Reply to Illust'), findsOneWidget);

        // Entering valid text enables Send; post error shows toast and preserves input.
        await tester.enterText(find.byType(TextField), 'Hello world');
        await tester.pump();
        expect(tester.widget<IconButton>(sendFinder).onPressed, isNotNull);

        await tester.tap(sendFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 200));
        expect(adapter.postCommentCalls, equals(1));
        expect(find.byType(SnackBar), findsOneWidget);
        expect(
          find.text('Failed to post comment. Your draft was kept.'),
          findsOneWidget,
        );
        expect(find.text('Hello world'), findsOneWidget);

        await tester.pump(const Duration(seconds: 3));
        adapter.failPostComment = false;
      },
    );
  });

  group('Requirement 7: DirectoryPage', () {
    test('sanitizeFolderName strips reserved path characters', () {
      expect(sanitizeFolderName('../my:bad/folder*name?<>|'), equals('mybadfoldername'));
      expect(sanitizeFolderName('  ///...  '), isEmpty);
      expect(sanitizeFolderName('PixEz Saved'), equals('PixEz Saved'));
    });

    testWidgets(
      'DirectoryPage shows SnackBar at /storage/emulated/0 and creates folders with sanitized folderName',
      (tester) async {
        final testDir = Directory.systemTemp.createTempSync('pixez_dir_test_');
        addTearDown(() {
          if (testDir.existsSync()) {
            testDir.deleteSync(recursive: true);
          }
        });

        await tester.pumpWidget(
          _buildTestApp(home: DirectoryPage(initPath: testDir.path)),
        );
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }

        // Create folder with unsanitized input -> creates sanitized directory name.
        await tester.tap(find.byIcon(Icons.create_new_folder_outlined));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), 'a/b:c*d');
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('OK'),
          ),
        );
        await tester.pumpAndSettle();
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          await tester.pump();
        }

        final expectedFolder = Directory('${testDir.path}/abcd');
        expect(expectedFolder.existsSync(), isTrue);
        expect(find.text(expectedFolder.path), findsOneWidget);

        // Verify /storage/emulated/0 FAB tap shows SnackBar guidance instead of silently ignoring.
        final state = tester.state(find.byType(DirectoryPage)) as dynamic;
        state.directoryStore.setPath('/storage/emulated/0');
        await tester.pump();

        await tester.tap(find.byType(FloatingActionButton));
        await tester.pump();
        expect(
          find.text(
            'Please select a subfolder instead of the root storage directory',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
