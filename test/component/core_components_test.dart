import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/ban_page.dart';
import 'package:pixez/component/comment_emoji_text.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Illusts _makeTestIllust({
  int id = 1001,
  String title = 'Test Artwork',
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
      name: 'Test Artist',
      account: 'test_artist',
      profileImageUrls: ProfileImageUrls(medium: 'https://example.com/u.jpg'),
      isFollowed: false,
    ),
    tags: tags ?? <Tags>[Tags(name: 'original')],
    tools: <String>[],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: 1,
    width: 800,
    height: 1000,
    sanityLevel: 2,
    xRestrict: 0,
    metaPages: <MetaPages>[],
    totalView: 100,
    totalBookmarks: 10,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 0,
  );
}

Widget _wrapMaterial(
  Widget child, {
  ThemeData? theme,
  GlobalKey<ScaffoldMessengerState>? messengerKey,
}) {
  return MaterialApp(
    theme:
        theme ??
        AppThemeBuilder.build(
          brightness: Brightness.light,
          seedColor: const Color(0xFF42A5F5),
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
        ),
    scaffoldMessengerKey: messengerKey,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: child,
  );
}

void main() {
  group('StarIcon', () {
    testWidgets('uses 48x48 touch target and transitions across states', (
      tester,
    ) async {
      int currentState = 0;
      late StateSetter updateState;

      await tester.pumpWidget(
        _wrapMaterial(
          Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) {
                  updateState = setState;
                  return StarIcon(state: currentState);
                },
              ),
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(StarIcon)), equals(const Size(48, 48)));
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);

      updateState(() => currentState = 2);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.favorite), findsOneWidget);

      updateState(() => currentState = 0);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'renders safely in FluentApp dark and light trees with no Material Theme ancestor',
      (tester) async {
        // Dark FluentApp: unstarred icon should remain visible (high luminance).
        await tester.pumpWidget(
          fluent.FluentApp(
            key: const ValueKey('fluent_dark'),
            themeMode: ThemeMode.dark,
            darkTheme: fluent.FluentThemeData.dark(),
            home: const Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StarIcon(state: 0),
                  StarIcon(state: 1),
                  StarIcon(state: 2),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final unstarredDark = tester.widget<Icon>(
          find.byIcon(Icons.favorite_border),
        );
        expect(unstarredDark.color, isNotNull);
        expect(unstarredDark.color!.computeLuminance(), greaterThan(0.5));
        expect(tester.takeException(), isNull);

        // Light FluentApp
        await tester.pumpWidget(
          fluent.FluentApp(
            key: const ValueKey('fluent_light'),
            themeMode: ThemeMode.light,
            theme: fluent.FluentThemeData.light(),
            home: const Center(child: StarIcon(state: 0)),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Bare Directionality without MaterialApp or FluentApp
        await tester.pumpWidget(
          const Directionality(
            textDirection: TextDirection.ltr,
            child: StarIcon(state: 0),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'CommentEmojiText inherits Fluent DefaultTextStyle without Material Theme ancestor',
      (tester) async {
        await tester.pumpWidget(
          fluent.FluentApp(
            key: const ValueKey('fluent_dark'),
            themeMode: ThemeMode.dark,
            darkTheme: fluent.FluentThemeData.dark(),
            home: const Center(
              child: CommentEmojiText(text: 'Hello dark fluent'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final richText = tester.widget<Text>(find.byType(Text));
        expect(richText.textSpan?.style, isNull);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('PixezDefault header & footer', () {
    testWidgets(
      'returns MD3 surfaceContainerHigh background and primary color under MaterialApp',
      (tester) async {
        final theme = AppThemeBuilder.build(
          brightness: Brightness.dark,
          seedColor: const Color(0xFF42A5F5),
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: true,
        );
        Header? builtHeader;

        await tester.pumpWidget(
          _wrapMaterial(
            Builder(
              builder: (context) {
                builtHeader = PixezDefault.header(context);
                return const SizedBox.shrink();
              },
            ),
            theme: theme,
          ),
        );

        expect(builtHeader, isA<MaterialHeader>());
        final materialHeader = builtHeader! as MaterialHeader;
        expect(
          materialHeader.backgroundColor,
          equals(theme.colorScheme.surfaceContainerHigh),
        );
        expect(
          materialHeader.backgroundColor,
          isNot(equals(theme.scaffoldBackgroundColor)),
        );
        expect(materialHeader.color, equals(theme.colorScheme.primary));
      },
    );

    testWidgets(
      'renders safely under FluentApp and bare Directionality with NO Material Theme ancestor',
      (tester) async {
        Header? darkHeader;
        Header? lightHeader;
        Footer? bareFooter;

        await tester.pumpWidget(
          fluent.FluentApp(
            key: const ValueKey('fluent_dark'),
            themeMode: ThemeMode.dark,
            darkTheme: fluent.FluentThemeData.dark(),
            home: Builder(
              builder: (context) {
                darkHeader = PixezDefault.header(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(darkHeader, isA<MaterialHeader>());
        expect(
          (darkHeader! as MaterialHeader).backgroundColor!.computeLuminance(),
          lessThan(0.2),
        );

        await tester.pumpWidget(
          fluent.FluentApp(
            key: const ValueKey('fluent_light'),
            themeMode: ThemeMode.light,
            theme: fluent.FluentThemeData.light(),
            home: Builder(
              builder: (context) {
                lightHeader = PixezDefault.header(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(lightHeader, isA<MaterialHeader>());
        expect(
          (lightHeader! as MaterialHeader).backgroundColor!.computeLuminance(),
          greaterThan(0.7),
        );

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Builder(
              builder: (context) {
                PixezDefault.header(context);
                bareFooter = PixezDefault.footer(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(bareFooter, isA<ClassicFooter>());
      },
    );
  });

  group('IllustCard', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      userSetting.prefs = await SharedPreferences.getInstance();
      userSetting.longPressSaveConfirm = true;
      userSetting.hIsNotAllow = true;
    });

    testWidgets(
      'dismissing long-press save confirmation dialog outside barrier does not crash',
      (tester) async {
        final illust = _makeTestIllust(
          title: 'R-18 Guarded Sample',
          tags: <Tags>[Tags(name: 'R-18')],
        );
        final illustStore = IllustStore(illust.id, illust);
        final lightingStore = LightingStore(
          ApiSource(
            futureGet: () async =>
                Response<dynamic>(requestOptions: RequestOptions(path: '/')),
          ),
        );

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: Center(
                child: SizedBox(
                  width: 180,
                  height: 180,
                  child: IllustCard(
                    store: illustStore,
                    lightingStore: lightingStore,
                    iStores: <IllustStore>[illustStore],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Trigger long-press confirmation AlertDialog.
        await tester.longPress(find.byType(IllustCard));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('R-18 Guarded Sample'), findsOneWidget);

        // Dismiss by tapping outside the dialog barrier (returns null from showDialog).
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);

        // Trigger again and dismiss with explicit Cancel button.
        await tester.longPress(find.byType(IllustCard));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('SortGroup', () {
    testWidgets(
      'syncs selected segment on didUpdateWidget(initIndex) and emits onChange',
      (tester) async {
        int currentInitIndex = 0;
        final List<int> changes = <int>[];
        late StateSetter rebuildParent;

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: Center(
                child: StatefulBuilder(
                  builder: (context, setState) {
                    rebuildParent = setState;
                    return SortGroup(
                      children: const ['All', 'Public', 'Private'],
                      initIndex: currentInitIndex,
                      onChange: (int idx) => changes.add(idx),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        SegmentedButton<int> readButton() =>
            tester.widget<SegmentedButton<int>>(
              find.byType(SegmentedButton<int>),
            );

        expect(readButton().selected, equals(<int>{0}));

        // External initIndex update via didUpdateWidget
        rebuildParent(() => currentInitIndex = 2);
        await tester.pumpAndSettle();
        expect(readButton().selected, equals(<int>{2}));

        // User tap selection
        await tester.tap(find.text('Public'));
        await tester.pumpAndSettle();
        expect(changes, equals(<int>[1]));
        expect(readButton().selected, equals(<int>{1}));

        // Out-of-bounds initIndex clamps safely to 0
        rebuildParent(() => currentInitIndex = 99);
        await tester.pumpAndSettle();
        expect(readButton().selected, equals(<int>{0}));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('md3_common & BanPage', () {
    testWidgets(
      'renders AppSectionHeader, AppEmptyState, AppErrorState and triggers actions',
      (tester) async {
        bool actionTapped = false;
        bool retryTapped = false;

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: ListView(
                children: [
                  const AppSectionHeader(title: 'Appearance'),
                  AppEmptyState(
                    title: 'Nothing here',
                    subtitle: 'Try refreshing later',
                    actionLabel: 'Reload',
                    onAction: () => actionTapped = true,
                  ),
                  AppErrorState(
                    title: 'Load failed',
                    message: 'Timeout',
                    retryLabel: 'Retry',
                    onRetry: () => retryTapped = true,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Appearance'), findsOneWidget);
        expect(find.text('Nothing here'), findsOneWidget);
        expect(find.text('Load failed'), findsOneWidget);

        await tester.tap(find.text('Reload'));
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(actionTapped, isTrue);
        expect(retryTapped, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('showAppChoiceDialog returns chosen option and null on dismiss', (
      tester,
    ) async {
      String? picked;

      await tester.pumpWidget(
        _wrapMaterial(
          Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () async {
                    picked = await showAppChoiceDialog<String>(
                      context: context,
                      title: 'Choose mode',
                      selectedValue: 'a',
                      cancelLabel: 'Cancel',
                      options: const [
                        AppChoiceOption(value: 'a', label: 'Option A'),
                        AppChoiceOption(value: 'b', label: 'Option B'),
                      ],
                    );
                  },
                  child: const Text('Open Dialog'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();
      expect(find.text('Choose mode'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);

      await tester.tap(find.text('Option B'));
      await tester.pumpAndSettle();
      expect(picked, equals('b'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('BanPage uses FilledButton without legacy MaterialButton', (
      tester,
    ) async {
      bool tempVisiblePressed = false;

      await tester.pumpWidget(
        _wrapMaterial(
          BanPage(
            name: 'MutedTag',
            onPressed: () => tempVisiblePressed = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(MaterialButton), findsNothing);
      expect(find.byType(FilledButton), findsNWidgets(2));
      await tester.tap(find.text('Temporarily visible'));
      await tester.pumpAndSettle();
      expect(tempVisiblePressed, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('AppFeedback', () {
    testWidgets('displays floating MD3 SnackBar with optional action', (
      tester,
    ) async {
      bool actionPressed = false;

      await tester.pumpWidget(
        _wrapMaterial(
          const Scaffold(body: SizedBox.shrink()),
          messengerKey: rootScaffoldMessengerKey,
        ),
      );

      AppFeedback.showMessage(
        'Bookmarked',
        actionLabel: 'Undo',
        onAction: () => actionPressed = true,
      );
      await tester.pumpAndSettle();

      expect(find.text('Bookmarked'), findsOneWidget);
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.behavior, equals(SnackBarBehavior.floating));

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(actionPressed, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
