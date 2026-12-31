import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_modal_header.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/ban_page.dart';
import 'package:pixez/component/empty_page.dart';
import 'package:pixez/component/fail_face.dart';
import 'package:pixez/component/semantic_heading.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/fluent/component/fluent_error_view.dart';
import 'package:pixez/lighting/lighting_page.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_comment_persist.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/comment/comment_page.dart';
import 'package:pixez/page/history/history_page.dart';
import 'package:pixez/page/history/history_store.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/saucenao/sauce_nao_modal.dart';
import 'package:pixez/page/search/result_illust_list.dart';
import 'package:pixez/page/user/bookmark/bookmark_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ConfigurableHttpClientAdapter implements HttpClientAdapter {
  int commentsStatusCode = 200;
  List<Map<String, dynamic>> commentsPayload = [];
  int postCommentStatusCode = 200;
  int commentsFetchCount = 0;
  int postCommentCalls = 0;
  int searchFetchCount = 0;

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
      commentsFetchCount++;
      if (commentsStatusCode != 200) {
        return ResponseBody.fromString(
          jsonEncode({
            'error': {'message': 'HTTP $commentsStatusCode failure'}
          }),
          commentsStatusCode,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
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
      postCommentCalls++;
      if (postCommentStatusCode != 200) {
        return ResponseBody.fromString(
          jsonEncode({
            'error': {'message': 'Post failed'}
          }),
          postCommentStatusCode,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      return ResponseBody.fromString(
        jsonEncode({'comment': {}}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    if (path.contains('/v1/search/illust')) {
      searchFetchCount++;
      return ResponseBody.fromString(
        jsonEncode({
          'illusts': [],
          'next_url': null,
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    return ResponseBody.fromString(
      jsonEncode({}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _FakeHistoryNotifier extends History {
  int fetchCalls = 0;
  String? lastSearch;

  @override
  HistoryState build() {
    return const HistoryState(data: [], word: '');
  }

  @override
  Future<void> fetch() async {
    fetchCalls++;
    state = const HistoryState(data: [], word: '');
  }

  @override
  Future<void> search(String word) async {
    lastSearch = word;
    state = HistoryState(data: [], word: word);
  }
}

class _TestIllustStore extends IllustStore {
  int fetchCalls = 0;

  _TestIllustStore(super.id, super.illusts);

  @override
  fetch() async {
    fetchCalls++;
  }
}

Illusts _sampleIllust({String caption = ''}) {
  return Illusts(
    id: 12345,
    title: 'Sample Artwork',
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/med.jpg',
      large: 'https://example.com/large.jpg',
    ),
    caption: caption,
    restrict: 0,
    user: User(
      id: 42,
      name: 'Artist',
      account: 'artist',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/avatar.jpg',
      ),
      isFollowed: false,
    ),
    tags: [],
    tools: const [],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: 1,
    width: 800,
    height: 1000,
    sanityLevel: 2,
    xRestrict: 0,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/orig.jpg',
    ),
    metaPages: const [],
    totalView: 100,
    totalBookmarks: 10,
    totalComments: 0,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
  );
}

Widget _buildTestApp({
  required Widget home,
  Brightness brightness = Brightness.light,
}) {
  return MaterialApp(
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _ConfigurableHttpClientAdapter httpAdapter;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('pixez_md3_state_test_');
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDir.path;
    });

    const sqfliteChannel = MethodChannel('com.tekartik.sqflite');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(sqfliteChannel, (call) async {
      if (call.method == 'getDatabasesPath') {
        return tempDir.path;
      }
      return null;
    });

    httpAdapter = _ConfigurableHttpClientAdapter();
    apiClient.httpClient = Dio()..httpClientAdapter = httpAdapter;
    PixivCacheManager.initialize(apiClient.httpClient);
  });

  setUp(() {
    httpAdapter.commentsStatusCode = 200;
    httpAdapter.commentsPayload = [];
    httpAdapter.postCommentStatusCode = 200;
    httpAdapter.commentsFetchCount = 0;
    httpAdapter.postCommentCalls = 0;
    httpAdapter.searchFetchCount = 0;
    muteStore.banComments.clear();
    muteStore.banUserIds.clear();
    muteStore.banillusts.clear();
    muteStore.banTags.clear();
  });

  tearDownAll(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Requirement 1: Shared MD3 state widgets and legacy rewrites', () {
    testWidgets('AppEmptyView renders icon, copy, and tonal/filled action', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _buildTestApp(
          home: Scaffold(
            body: AppEmptyView(
              icon: Icons.inbox_outlined,
              title: 'No items',
              message: 'Try refreshing later.',
              actionLabel: 'Refresh',
              useTonalAction: true,
              onAction: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
      expect(find.text('No items'), findsOneWidget);
      expect(find.text('Try refreshing later.'), findsOneWidget);
      expect(find.byType(FilledButton), findsOneWidget);

      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets(
      'AppErrorView hides raw details until expanded and preserves tagName and 400 hint',
      (tester) async {
        var retried = false;
        await tester.pumpWidget(
          _buildTestApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AppErrorView(
                  rawError: 'DioException [bad response]: HTTP 400 invalid_grant',
                  onRetry: () => retried = true,
                ),
              ),
            ),
          ),
        );

        expect(find.text(':('), findsNothing);
        expect(find.text('QAQ'), findsNothing);
        expect(find.text('Something went wrong'), findsOneWidget);
        expect(
          find.text(
            'Your session may have expired or the request was rejected. Try signing in again.',
          ),
          findsOneWidget,
        );
        expect(find.byType(FilledButton), findsOneWidget);
        expect(find.textContaining(Constants.tagName), findsNothing);

        await tester.tap(find.text('Show details'));
        await tester.pumpAndSettle();

        expect(find.text('Hide details'), findsOneWidget);
        expect(find.textContaining('(${Constants.tagName})'), findsOneWidget);
        expect(find.textContaining('[400]'), findsOneWidget);
        expect(find.textContaining('invalid_grant'), findsOneWidget);

        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        expect(retried, isTrue);
      },
    );

    testWidgets(
      'AppLoadingView uses default primary CircularProgressIndicator without secondary override',
      (tester) async {
        await tester.pumpWidget(
          _buildTestApp(
            home: const Scaffold(
              body: AppLoadingView(message: 'Loading...'),
            ),
          ),
        );

        final indicator = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(indicator.color, isNull);
        expect(find.text('Loading...'), findsOneWidget);
      },
    );

    testWidgets(
      'EmptyPage, FailFace, and BanPage remove ASCII emoticons and legacy MaterialButton',
      (tester) async {
        await tester.pumpWidget(
          _buildTestApp(
            home: const Scaffold(
              body: Column(
                children: [
                  Expanded(child: EmptyPage()),
                  Expanded(child: FailFace()),
                ],
              ),
            ),
          ),
        );

        expect(find.text('[ ]'), findsNothing);
        expect(find.text('Empty'), findsNothing);
        expect(find.text('QAQ'), findsNothing);
        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.byType(AppErrorView), findsOneWidget);

        var tempVisibleTapped = false;
        await tester.pumpWidget(
          _buildTestApp(
            home: BanPage(
              name: 'MutedTag',
              onPressed: () => tempVisibleTapped = true,
            ),
          ),
        );

        expect(find.text('X_X'), findsNothing);
        expect(find.byType(MaterialButton), findsNothing);
        expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
        expect(find.byType(FilledButton), findsOneWidget);
        expect(find.byType(TextButton), findsOneWidget);

        await tester.tap(find.byType(TextButton));
        await tester.pump();
        expect(tempVisibleTapped, isTrue);
      },
    );
  });

  group('Requirement 2 & 4: LightingList empty and error states', () {
    testWidgets(
      'LightingList renders AppEmptyView inside EasyRefresh with working Refresh action',
      (tester) async {
        var fetchCalls = 0;
        final source = ApiForceSource(
          futureGet: (force) async {
            fetchCalls++;
            return Response(
              requestOptions: RequestOptions(path: '/empty'),
              statusCode: 200,
              data: {'illusts': [], 'next_url': null},
            );
          },
        );

        await tester.pumpWidget(
          _buildTestApp(
            home: Scaffold(
              body: LightingList(source: source),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(fetchCalls, 1);
        expect(find.byType(EasyRefresh), findsOneWidget);
        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('Nothing here yet'), findsOneWidget);

        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(fetchCalls, 2);
      },
    );

    testWidgets(
      'LightingList renders AppErrorView with FilledButton retry and collapsible 400 diagnostics',
      (tester) async {
        var fetchCalls = 0;
        final source = ApiForceSource(
          futureGet: (force) async {
            fetchCalls++;
            throw Exception('HTTP 400 invalid token');
          },
        );

        await tester.pumpWidget(
          _buildTestApp(
            home: Scaffold(
              body: LightingList(source: source),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(fetchCalls, 1);
        expect(find.text(':('), findsNothing);
        expect(find.byType(AppErrorView), findsOneWidget);
        expect(find.byType(FilledButton), findsOneWidget);

        await tester.tap(find.text('Show details'));
        await tester.pumpAndSettle();
        expect(find.textContaining('(${Constants.tagName})'), findsOneWidget);
        expect(find.textContaining('[400]'), findsOneWidget);

        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(fetchCalls, 2);
      },
    );
  });

  group('Requirement 3: HistoryPage, BookmarkPage, and ResultIllustList', () {
    testWidgets(
      'HistoryPage renders AppEmptyView for empty history and Clear search action for empty filter',
      (tester) async {
        final fakeNotifier = _FakeHistoryNotifier();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              historyProvider.overrideWith(() => fakeNotifier),
            ],
            child: _buildTestApp(
              home: const HistoryPage(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('No browsing history'), findsOneWidget);
        expect(find.text('Clear search'), findsNothing);

        await tester.enterText(find.byType(TextField), 'nonexistent');
        await tester.pump();
        await tester.pump(HistoryPage.searchDebounceDuration);
        await tester.pump();

        expect(find.text('No matching results'), findsOneWidget);
        expect(find.text('Clear search'), findsOneWidget);

        final fetchesBeforeClear = fakeNotifier.fetchCalls;
        await tester.tap(find.text('Clear search'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(fakeNotifier.fetchCalls, greaterThan(fetchesBeforeClear));
        expect(find.text('No browsing history'), findsOneWidget);
      },
    );

    testWidgets(
      'BookmarkPage renders AppEmptyView with sign-in action when signed out',
      (tester) async {
        accountStore.now = null;

        await tester.pumpWidget(
          _buildTestApp(
            home: const Scaffold(
              body: BookmarkPage(id: 1),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('Sign in to view collections'), findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'Login'), findsOneWidget);
      },
    );

    testWidgets(
      'ResultIllustList renders context-aware AppEmptyView when search returns 0 items',
      (tester) async {
        await tester.pumpWidget(
          _buildTestApp(
            home: const Scaffold(
              body: ResultIllustList(word: 'zero_results_query'),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('No matching results'), findsOneWidget);
        expect(find.byType(EasyRefresh), findsOneWidget);
      },
    );
  });

  group('Requirement 4: IllustLightingPage and IllustDetailContent errors', () {
    testWidgets(
      'IllustLightingPage renders AppErrorView with FilledButton retry instead of ASCII :(',
      (tester) async {
        final store = _TestIllustStore(12345, null);
        store.errorMessage = '404 Not Found';

        await tester.pumpWidget(
          _buildTestApp(
            home: IllustLightingPage(id: 12345, store: store),
          ),
        );
        await tester.pump();

        expect(find.text(':('), findsNothing);
        expect(find.byType(ElevatedButton), findsNothing);
        expect(find.byType(AppErrorView), findsOneWidget);
        expect(
          find.text('This content could not be found or may have been removed.'),
          findsOneWidget,
        );

        final retryButton = find.byType(FilledButton);
        expect(retryButton, findsOneWidget);
        await tester.tap(retryButton);
        await tester.pump();
        expect(store.fetchCalls, greaterThanOrEqualTo(1));
      },
    );

    testWidgets(
      'IllustDetailContent renders compact AppErrorView when caption fetch fails',
      (tester) async {
        final illust = _sampleIllust(caption: '');
        final store = _TestIllustStore(illust.id, illust)
          ..captionFetchError = true;

        await tester.pumpWidget(
          _buildTestApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: IllustDetailContent(
                  illusts: illust,
                  illustStore: store,
                  loadAbout: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(AppErrorView), findsOneWidget);
        expect(find.text("Couldn't load description."), findsOneWidget);
        final retryButton = find.widgetWithText(FilledButton, 'Retry');
        expect(retryButton, findsOneWidget);

        await tester.tap(retryButton);
        await tester.pump();
        expect(store.fetchCalls, 1);
      },
    );
  });

  group('Requirement 5: CommentPage error, empty, muted, and submit feedback', () {
    testWidgets(
      'CommentPage renders AppErrorView with retry button on load failure',
      (tester) async {
        httpAdapter.commentsStatusCode = 500;

        await tester.pumpWidget(
          _buildTestApp(
            home: const CommentPage(id: 12345),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(httpAdapter.commentsFetchCount, 1);
        expect(find.byType(AppErrorView), findsOneWidget);
        expect(find.byType(FilledButton), findsOneWidget);

        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(httpAdapter.commentsFetchCount, 2);
      },
    );

    testWidgets(
      'CommentPage renders AppEmptyView instead of [ ] when there are no comments',
      (tester) async {
        httpAdapter.commentsPayload = [];

        await tester.pumpWidget(
          _buildTestApp(
            home: const CommentPage(id: 12345),
          ),
        );
        await tester.pump();
        await tester.pumpAndSettle();

        expect(find.text('[ ]'), findsNothing);
        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('No comments yet'), findsOneWidget);
      },
    );

    testWidgets(
      'CommentPage renders muted empty state instead of infinite spinner when all comments are muted',
      (tester) async {
        httpAdapter.commentsPayload = [
          {
            'id': 777,
            'comment': 'Muted comment',
            'date': '2026-01-01T12:00:00+09:00',
            'user': {
              'id': 9001,
              'name': 'User',
              'account': 'user',
              'profile_image_urls': {
                'medium': 'https://example.com/avatar.jpg',
              },
            },
            'has_replies': false,
          }
        ];
        muteStore.banComments.add(
          BanCommentPersist(commentId: '777', name: 'Muted comment'),
        );

        await tester.pumpWidget(
          _buildTestApp(
            home: const CommentPage(id: 12345),
          ),
        );
        await tester.pump();
        await tester.pumpAndSettle();

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('All comments are hidden'), findsOneWidget);
      },
    );

    testWidgets(
      'CommentPage shows MD3 SnackBar and preserves input text when comment post fails',
      (tester) async {
        httpAdapter.commentsPayload = [];
        httpAdapter.postCommentStatusCode = 500;

        await tester.pumpWidget(
          _buildTestApp(
            home: const CommentPage(id: 12345),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        const draftText = 'Nice artwork!';
        await tester.enterText(find.byType(TextField), draftText);
        await tester.pump();

        await tester.tap(find.byIcon(Icons.send));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(httpAdapter.postCommentCalls, 1);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(
          find.text('Failed to post comment. Your draft was kept.'),
          findsOneWidget,
        );
        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.controller?.text, equals(draftText));
      },
    );
  });

  group('Accessibility: Semantic headings, modal headers, and FluentErrorView', () {
    Widget buildFluentTestApp({required Widget home}) {
      return fluent.FluentApp(
        locale: const Locale('en', 'US'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: fluent.NavigationView(content: home),
      );
    }

    testWidgets(
      'SemanticHeading exposes isHeader flag in both Material and Fluent trees',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _buildTestApp(
              home: const Scaffold(
                body: SemanticHeading('Spotlight'),
              ),
            ),
          );

          final materialData = tester
              .getSemantics(find.text('Spotlight'))
              .getSemanticsData();
          expect(materialData.flagsCollection.isHeader, isTrue);
          expect(materialData.flagsCollection.isButton, isFalse);

          await tester.pumpWidget(
            buildFluentTestApp(
              home: const SemanticHeading('Recommend for you'),
            ),
          );

          final fluentData = tester
              .getSemantics(find.text('Recommend for you'))
              .getSemanticsData();
          expect(fluentData.flagsCollection.isHeader, isTrue);
          expect(fluentData.flagsCollection.isButton, isFalse);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'AppModalHeader exposes isHeader on title and labeled close/trailing actions',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          var closed = false;
          await tester.pumpWidget(
            _buildTestApp(
              home: Scaffold(
                body: AppModalHeader(
                  title: 'Modal Title',
                  onClose: () => closed = true,
                  showDivider: true,
                ),
              ),
            ),
          );

          final titleData = tester
              .getSemantics(find.text('Modal Title'))
              .getSemanticsData();
          expect(titleData.flagsCollection.isHeader, isTrue);
          expect(titleData.flagsCollection.isButton, isFalse);

          final closeFinder = find.bySemanticsLabel('Close');
          expect(closeFinder, findsOneWidget);
          await tester.tap(closeFinder);
          await tester.pump();
          expect(closed, isTrue);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'AppEmptyView and full AppErrorView expose isHeader while compact AppErrorView does not',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _buildTestApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      const AppEmptyView(
                        title: 'Empty heading',
                        message: 'No items available',
                      ),
                      AppErrorView(
                        rawError: 'SocketException: connection failed',
                        onRetry: () {},
                      ),
                      AppErrorView(
                        compact: true,
                        message: 'Inline banner error',
                        onRetry: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

          final emptyTitleData = tester
              .getSemantics(find.text('Empty heading'))
              .getSemanticsData();
          expect(emptyTitleData.flagsCollection.isHeader, isTrue);

          final errorTitleData = tester
              .getSemantics(find.text('Something went wrong'))
              .getSemanticsData();
          expect(errorTitleData.flagsCollection.isHeader, isTrue);

          final compactData = tester
              .getSemantics(find.text('Inline banner error'))
              .getSemanticsData();
          expect(compactData.flagsCollection.isHeader, isFalse);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'FluentErrorView renders semantic heading, formatted summary, details toggle, and retry in FluentApp',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          var retried = false;
          await tester.pumpWidget(
            buildFluentTestApp(
              home: SingleChildScrollView(
                child: FluentErrorView(
                  rawError: 'DioException: HTTP 400 invalid_grant',
                  onRetry: () => retried = true,
                ),
              ),
            ),
          );

          expect(find.text(':('), findsNothing);
          expect(find.text('Something went wrong'), findsOneWidget);
          expect(
            find.text(
              'Your session may have expired or the request was rejected. Try signing in again.',
            ),
            findsOneWidget,
          );

          final headingData = tester
              .getSemantics(find.text('Something went wrong'))
              .getSemanticsData();
          expect(headingData.flagsCollection.isHeader, isTrue);

          await tester.tap(find.text('Show details'));
          await tester.pumpAndSettle();
          expect(find.text('Hide details'), findsOneWidget);
          expect(find.textContaining('(${Constants.tagName})'), findsOneWidget);
          expect(find.textContaining('[400]'), findsOneWidget);

          await tester.tap(find.byType(fluent.FilledButton));
          await tester.pumpAndSettle();
          expect(retried, isTrue);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'Filter sheet exposes Filter as a heading (not a button) and Apply as an enabled button',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          var applied = false;
          await tester.pumpWidget(
            _buildTestApp(
              home: Scaffold(
                body: ResultIllustSortWidget(
                  searchAIType: 0,
                  selectSort: 'date_desc',
                  searchTarget: 'partial_match_for_tags',
                  ugoiraFilter: UgoiraFilter.all,
                  onPremium: () {},
                  onApply: () => applied = true,
                  onSateChange: ({
                    required String searchTarget,
                    required String selectSort,
                    required int searchAIType,
                    required UgoiraFilter ugoiraFilter,
                    required bool recordRememberCurrentSelection,
                  }) {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final filterData = tester
              .getSemantics(find.text('Filter'))
              .getSemanticsData();
          expect(filterData.flagsCollection.isHeader, isTrue);
          expect(filterData.flagsCollection.isButton, isFalse);

          final applyButton = find.widgetWithText(FilledButton, 'Apply');
          expect(applyButton, findsOneWidget);
          final applyData = tester.getSemantics(applyButton).getSemanticsData();
          expect(applyData.flagsCollection.isButton, isTrue);

          await tester.tap(applyButton);
          await tester.pumpAndSettle();
          expect(applied, isTrue);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'SauceNaoModal exposes SauceNAO as a heading and localized Close label on close button',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _buildTestApp(
              home: const Scaffold(
                body: SauceNaoModal(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final titleData = tester
              .getSemantics(find.text('SauceNAO'))
              .getSemanticsData();
          expect(titleData.flagsCollection.isHeader, isTrue);
          expect(titleData.flagsCollection.isButton, isFalse);

          expect(find.bySemanticsLabel('Close'), findsOneWidget);
        } finally {
          handle.dispose();
        }
      },
    );
  });
}
