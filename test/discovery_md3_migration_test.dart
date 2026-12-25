import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:pixez/component/follow_detail_alert.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/painer_card.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/user_preview.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/novel/search/novel_search_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/user_follow_button.dart';
import 'package:pixez/page/search/search_bar.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

class _MockHttpClientAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path.contains('follow/detail')) {
      return ResponseBody.fromString(
        jsonEncode({
          'follow_detail': {'is_followed': true, 'restrict': 'private'},
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({'trend_tags': []}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Widget _wrapApp(Widget child, {Brightness brightness = Brightness.light}) {
  return ProviderScope(
    child: MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: brightness,
        ),
      ),
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(body: child),
    ),
  );
}

Illusts _makeIllust({
  int id = 1001,
  String title = 'A Very Long Illustration Title That Should Ellipsize Cleanly',
  String author = 'A Very Long Author Name That Should Also Ellipsize',
  List<Tags>? tags,
}) {
  return Illusts(
    id: id,
    title: title,
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/m.jpg',
      large: 'https://example.com/l.jpg',
    ),
    caption: '',
    restrict: 0,
    user: User(
      id: 42,
      name: author,
      account: 'author_42',
      profileImageUrls: ProfileImageUrls(medium: 'https://example.com/p.jpg'),
      isFollowed: false,
    ),
    tags: tags ?? [Tags(name: 'landscape', translatedName: 'Landscape')],
    tools: [],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: 1,
    width: 800,
    height: 1000,
    sanityLevel: 2,
    xRestrict: 0,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/o.jpg',
    ),
    metaPages: [],
    totalView: 100,
    totalBookmarks: 50,
    totalComments: 0,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
      return Directory.systemTemp.path;
    });
    PixivCacheManager.initialize(
      Dio()..httpClientAdapter = _MockHttpClientAdapter(),
    );
    apiClient.httpClient.interceptors.clear();
    apiClient.httpClient.httpClientAdapter = _MockHttpClientAdapter();
  });

  group('MD3 Discovery Widget Migration Tests', () {
    testWidgets(
      'PixezSearchBar uses native MD3 SearchBar with 56dp height, pill shape, surfaceContainerHigh, and wired icons',
      (WidgetTester tester) async {
        var saucenaoCalled = false;

        await tester.pumpWidget(
          _wrapApp(
            PixezSearchBar(
              onSaucenao: () {
                saucenaoCalled = true;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final searchBarFinder = find.byType(SearchBar);
        expect(searchBarFinder, findsOneWidget);

        final searchBar = tester.widget<SearchBar>(searchBarFinder);
        expect(searchBar.constraints?.minHeight, 56.0);
        expect(searchBar.constraints?.maxHeight, 56.0);
        expect(searchBar.shape?.resolve({}), isA<StadiumBorder>());

        final context = tester.element(searchBarFinder);
        final expectedBg = Theme.of(context).colorScheme.surfaceContainerHigh;
        expect(searchBar.backgroundColor?.resolve({}), expectedBg);

        final barSize = tester.getSize(searchBarFinder);
        expect(barSize.height, 56.0);

        // Verify trailing SauceNAO button works
        await tester.tap(find.byIcon(Icons.image_search));
        await tester.pump();
        expect(saucenaoCalled, isTrue);

        // Verify leading search icon opens SearchSuggestionPage
        await tester.tap(find.byIcon(Icons.search));
        await tester.pumpAndSettle();
        expect(find.byType(SearchSuggestionPage), findsOneWidget);
      },
    );

    testWidgets(
      'SearchSuggestionPage disposes FocusNode cleanly and clear button resets query and ID suggestions',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapApp(const SearchSuggestionPage(preword: '1234')),
        );
        await tester.pumpAndSettle();

        expect(find.text('1234'), findsWidgets);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.controller?.text, isEmpty);
        expect(find.text('Pixivision Id'), findsNothing);

        // Unmount page to verify FocusNode disposes without throwing
        await tester.pumpWidget(_wrapApp(const SizedBox.shrink()));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'NovelSearchPage uses native MD3 SearchBar inside SliverAppBar and detects numeric IDs',
      (WidgetTester tester) async {
        await tester.pumpWidget(_wrapApp(const NovelSearchPage()));
        await tester.pumpAndSettle();

        final searchBarFinder = find.byType(SearchBar);
        expect(searchBarFinder, findsOneWidget);

        final searchBar = tester.widget<SearchBar>(searchBarFinder);
        expect(searchBar.constraints?.minHeight, 56.0);
        expect(searchBar.shape?.resolve({}), isA<StadiumBorder>());

        final context = tester.element(searchBarFinder);
        expect(
          searchBar.backgroundColor?.resolve({}),
          Theme.of(context).colorScheme.surfaceContainerHigh,
        );

        await tester.enterText(searchBarFinder, '98765');
        await tester.pumpAndSettle();
        expect(find.text('Novel Id'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('Novel Id'), findsNothing);
      },
    );

    testWidgets(
      'IllustCard uses default MD3 Card styling and TextOverflow.ellipsis for title and author',
      (WidgetTester tester) async {
        userSetting.hIsNotAllow = false;
        final illust = _makeIllust();
        final store = IllustStore(illust.id, illust);
        final lightingStore = LightingStore(
          ApiForceSource(futureGet: (_) async => Response(requestOptions: RequestOptions())),
        );

        await tester.pumpWidget(
          _wrapApp(
            SizedBox(
              width: 200,
              child: IllustCard(store: store, lightingStore: lightingStore),
            ),
          ),
        );
        await tester.pump();

        final cardFinder = find.byType(Card);
        expect(cardFinder, findsOneWidget);
        final card = tester.widget<Card>(cardFinder);
        expect(card.clipBehavior, Clip.antiAlias);
        // No override to colorScheme.surface — uses default MD3 surfaceContainerLow
        expect(card.color, isNull);
        expect(card.elevation, isNull);
        expect(card.shape, isNull);

        final titleText = tester.widget<Text>(find.text(illust.title));
        expect(titleText.overflow, TextOverflow.ellipsis);
        expect(titleText.maxLines, 1);

        final authorText = tester.widget<Text>(find.text(illust.user.name));
        expect(authorText.overflow, TextOverflow.ellipsis);
        expect(authorText.maxLines, 1);
      },
    );

    testWidgets(
      'IllustCard R-18 placeholder uses default MD3 Card with clipped InkWell inside',
      (WidgetTester tester) async {
        userSetting.hIsNotAllow = true;
        addTearDown(() {
          userSetting.hIsNotAllow = false;
        });

        final r18Illust = _makeIllust(
          tags: [Tags(name: 'R-18', translatedName: 'R-18')],
        );
        final store = IllustStore(r18Illust.id, r18Illust);
        final lightingStore = LightingStore(
          ApiForceSource(futureGet: (_) async => Response(requestOptions: RequestOptions())),
        );

        await tester.pumpWidget(
          _wrapApp(
            SizedBox(
              width: 200,
              child: IllustCard(store: store, lightingStore: lightingStore),
            ),
          ),
        );
        await tester.pump();

        final cardFinder = find.byType(Card);
        expect(cardFinder, findsOneWidget);
        final card = tester.widget<Card>(cardFinder);
        expect(card.clipBehavior, Clip.antiAlias);
        expect(card.elevation, isNull);
        expect(card.shape, isNull);
        expect(
          find.descendant(of: cardFinder, matching: find.byType(InkWell)),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PainterCard clips InkWell inside Card(Clip.antiAlias), adds scrim on novel covers, and expands long artist name',
      (WidgetTester tester) async {
        final userPreview = UserPreviews(
          user: User(
            id: 42,
            name: 'A Very Long Artist Name That Would Previously Overflow The Painter Card Row Layout',
            account: 'long_artist',
            profileImageUrls: ProfileImageUrls(medium: 'https://example.com/p.jpg'),
            isFollowed: false,
          ),
          illusts: [],
          novels: [
            UserPreviewsNovel(
              id: 1,
              title: 'Starlight Chronicles Over The Horizon',
              caption: 'Novel caption',
              imageUrls: ImageUrls(
                squareMedium: 'https://example.com/n1.jpg',
                medium: 'https://example.com/n1.jpg',
                large: 'https://example.com/n1.jpg',
              ),
            ),
          ],
          is_muted: false,
        );

        await tester.pumpWidget(
          _wrapApp(
            SizedBox(
              width: 320,
              child: PainterCard(user: userPreview, isNovel: true),
            ),
          ),
        );
        await tester.pump();

        final cardFinder = find.byType(Card);
        expect(cardFinder, findsOneWidget);
        final card = tester.widget<Card>(cardFinder);
        expect(card.clipBehavior, Clip.antiAlias);

        expect(
          find.descendant(of: cardFinder, matching: find.byType(InkWell)),
          findsWidgets,
        );

        // Verify dark gradient scrim exists behind novel title
        final scrimFinder = find.byWidgetPredicate((widget) {
          if (widget is DecoratedBox && widget.decoration is BoxDecoration) {
            final box = widget.decoration as BoxDecoration;
            return box.gradient is LinearGradient;
          }
          return false;
        });
        expect(scrimFinder, findsOneWidget);

        final nameTextFinder = find.text(userPreview.user.name);
        expect(nameTextFinder, findsOneWidget);
        final nameText = tester.widget<Text>(nameTextFinder);
        expect(nameText.overflow, TextOverflow.ellipsis);
        expect(nameText.maxLines, 1);
        expect(
          find.ancestor(of: nameTextFinder, matching: find.byType(Expanded)),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'FollowDetailAlert renders native MD3 AlertDialog with 28dp corners, surfaceContainerHigh, and actions',
      (WidgetTester tester) async {
        bool? confirmedFollow;
        String? confirmedRestrict;

        await tester.pumpWidget(
          _wrapApp(
            FollowDetailAlert(
              id: 123,
              onConfirm: (follow, restrict) {
                confirmedFollow = follow;
                confirmedRestrict = restrict;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final alertFinder = find.byType(AlertDialog);
        expect(alertFinder, findsOneWidget);

        final alert = tester.widget<AlertDialog>(alertFinder);
        final context = tester.element(alertFinder);
        expect(
          alert.backgroundColor,
          Theme.of(context).colorScheme.surfaceContainerHigh,
        );
        expect(
          alert.shape,
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.0)),
        );

        // Loaded state shows SwitchListTile and standard dialog actions
        expect(find.byType(SwitchListTile), findsOneWidget);
        expect(find.byType(TextButton), findsNWidgets(3));

        // Toggle switch from private to public and tap save
        await tester.tap(find.byType(SwitchListTile));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(TextButton).last);
        await tester.pumpAndSettle();

        expect(confirmedFollow, isTrue);
        expect(confirmedRestrict, 'public');
      },
    );

    testWidgets(
      'UserFollowButton uses FilledButton.tonal and OutlinedButton with >= 48dp touch target',
      (WidgetTester tester) async {
        var pressCount = 0;

        await tester.pumpWidget(
          _wrapApp(
            Center(
              child: UserFollowButton(
                id: 1,
                followed: false,
                onPressed: () async {
                  pressCount++;
                },
                onConfirm: (follow, restrict) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final filledFinder = find.byType(FilledButton);
        expect(filledFinder, findsOneWidget);
        final filledSize = tester.getSize(filledFinder);
        expect(filledSize.height, greaterThanOrEqualTo(48.0));

        await tester.tap(filledFinder);
        await tester.pumpAndSettle();
        expect(pressCount, 1);

        await tester.pumpWidget(
          _wrapApp(
            Center(
              child: UserFollowButton(
                id: 1,
                followed: true,
                onPressed: () async {},
                onConfirm: (follow, restrict) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final outlinedFinder = find.byType(OutlinedButton);
        expect(outlinedFinder, findsOneWidget);
        final outlinedSize = tester.getSize(outlinedFinder);
        expect(outlinedSize.height, greaterThanOrEqualTo(48.0));
      },
    );

    testWidgets(
      'SortGroup renders SegmentedButton without unpaired backgroundColor override and switches selection',
      (WidgetTester tester) async {
        int? selectedIndex;

        for (final brightness in [Brightness.light, Brightness.dark]) {
          await tester.pumpWidget(
            _wrapApp(
              Center(
                child: SortGroup(
                  children: const ['Public', 'Private'],
                  onChange: (idx) {
                    selectedIndex = idx;
                  },
                ),
              ),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();

          final segFinder = find.byType(SegmentedButton<int>);
          expect(segFinder, findsOneWidget);

          final seg = tester.widget<SegmentedButton<int>>(segFinder);
          expect(seg.style, isNull);

          await tester.tap(find.text('Private'));
          await tester.pumpAndSettle();
          expect(selectedIndex, 1);
        }
      },
    );
  });
}
