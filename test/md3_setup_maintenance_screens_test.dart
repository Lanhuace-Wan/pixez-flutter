import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:device_info_plus_platform_interface/device_info_plus_platform_interface.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/Init/guide_page.dart';
import 'package:pixez/page/Init/init_page.dart';
import 'package:pixez/page/directory/save_mode_choice_page.dart';
import 'package:pixez/page/hello/setting/data_export_page.dart';
import 'package:pixez/page/network/network_page.dart';
import 'package:pixez/page/platform/platform_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _FakeUrlLauncherPlatform extends UrlLauncherPlatform {
  final List<String> launchedUrls = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launchedUrls.add(url);
    return true;
  }

  @override
  Future<bool> launch(
    String url, {
    required bool useSafariVC,
    required bool useWebView,
    required bool enableJavaScript,
    required bool enableDomStorage,
    required bool universalLinksOnly,
    required Map<String, String> headers,
    String? webOnlyWindowName,
  }) async {
    launchedUrls.add(url);
    return true;
  }
}

class _FakePathProviderPlatform extends PathProviderPlatform {
  String tempPath;
  bool shouldThrow = false;

  _FakePathProviderPlatform(this.tempPath);

  @override
  Future<String?> getTemporaryPath() async {
    if (shouldThrow) {
      throw const FileSystemException('temp dir unavailable');
    }
    return tempPath;
  }

  @override
  Future<String?> getApplicationSupportPath() async => tempPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => tempPath;
}

class _FakeDeviceInfoPlatform extends DeviceInfoPlatform {
  final int sdkInt;

  _FakeDeviceInfoPlatform({required this.sdkInt});

  @override
  Future<BaseDeviceInfo> deviceInfo() async => _buildAndroidInfo();

  Future<AndroidDeviceInfo> _buildAndroidInfo() async {
    return AndroidDeviceInfo.fromMap(<String, dynamic>{
      'version': <String, dynamic>{
        'baseOS': '',
        'codename': 'REL',
        'incremental': '1',
        'previewSdkInt': 0,
        'release': '12',
        'sdkInt': sdkInt,
        'securityPatch': '2026-01-01',
      },
      'board': 'test',
      'bootloader': 'test',
      'brand': 'test',
      'device': 'test',
      'display': 'test',
      'fingerprint': 'test',
      'hardware': 'test',
      'host': 'test',
      'id': 'test',
      'manufacturer': 'test',
      'model': 'test',
      'product': 'test',
      'name': 'test',
      'supported32BitAbis': <String>[],
      'supported64BitAbis': <String>[],
      'supportedAbis': <String>[],
      'tags': 'test',
      'time': 0,
      'type': 'user',
      'isPhysicalDevice': true,
      'freeDiskSize': 1024,
      'totalDiskSize': 2048,
      'systemFeatures': <String>[],
      'serialNumber': 'unknown',
      'isLowRamDevice': false,
      'physicalRamSize': 4096,
      'availableRamSize': 2048,
    });
  }
}

Widget _wrapApp(Widget home) {
  return ProviderScope(
    child: MaterialApp(
      scaffoldMessengerKey: Toaster.messengerKey,
      locale: const Locale('en', 'US'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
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

  late Directory tempDir;
  late _FakePathProviderPlatform fakePathProvider;

  setUpAll(() async {
    PackageInfo.setMockInitialValues(
      appName: 'PixEz',
      packageName: 'com.perol.pixez',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = Directory.systemTemp.createTempSync('pixez_md3_setup_test_');
    await databaseFactory.setDatabasesPath(tempDir.path);

    final cacheSub = Directory('${tempDir.path}/cache_sub')
      ..createSync(recursive: true);
    fakePathProvider = _FakePathProviderPlatform(cacheSub.path);
    PathProviderPlatform.instance = fakePathProvider;

    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (!cacheSub.existsSync()) {
            cacheSub.createSync(recursive: true);
          }
          return cacheSub.path;
        });

    PixivCacheManager.initialize(Dio());
  });

  tearDownAll(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    userSetting.prefs = await SharedPreferences.getInstance();
    userSetting.languageNum = 0;
    userSetting.pictureSource = ImageHost;
    userSetting.networkMode = NetworkMode.compat;
    userSetting.singleFolder = false;
    userSetting.overSanityLevelFolder = false;
    userSetting.imagePickerType = 0;
    userSetting.saveMode = 0;
  });

  group('PlatformPage', () {
    testWidgets(
      'renders MD3 AppBar without ListTile, localized labels, TextButton Script, empty display mode sheet, separate Photo Picker help action, and responsive Android 12 hint',
      (tester) async {
        final fakeLauncher = _FakeUrlLauncherPlatform();
        final originalLauncher = UrlLauncherPlatform.instance;
        UrlLauncherPlatform.instance = fakeLauncher;

        final originalDeviceInfo = DeviceInfoPlatform.instance;
        DeviceInfoPlatform.instance = _FakeDeviceInfoPlatform(sdkInt: 33);

        const displayModeChannel = MethodChannel('flutter_display_mode');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(displayModeChannel, (call) async {
              throw PlatformException(code: 'noAPI');
            });

        const codec = StandardMessageCodec();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMessageHandler(
              'dev.flutter.pigeon.pixez_document.DocumentApi.getPath',
              (message) async =>
                  codec.encodeMessage(<Object?>['/storage/emulated/0/Pictures']),
            );

        addTearDown(() {
          UrlLauncherPlatform.instance = originalLauncher;
          DeviceInfoPlatform.instance = originalDeviceInfo;
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(displayModeChannel, null);
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMessageHandler(
                'dev.flutter.pigeon.pixez_document.DocumentApi.getPath',
                null,
              );
        });

        final testInfo = await DeviceInfoPlugin().androidInfo;
        expect(testInfo.version.sdkInt, equals(33));

        await tester.pumpWidget(_wrapApp(PlatformPage()));
        await tester.pump();
        await tester.pump();
        await tester.pumpAndSettle();

        // AppBar title is localized and does not embed a ListTile.
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byType(ListTile),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Platform-specific settings'),
          ),
          findsOneWidget,
        );
        expect(find.text('Android-specific Settings'), findsOneWidget);

        // Script uses TextButton, Sanity single folder is localized.
        expect(find.widgetWithText(TextButton, 'Script'), findsOneWidget);
        expect(find.text('Sanity single folder'), findsOneWidget);
        expect(find.text('Sanity Single Folder'), findsNothing);

        // Enabling Separate folders shows localized SnackBar instead of hardcoded Chinese.
        await tester.tap(find.text('Separate folders'));
        await tester.pumpAndSettle();
        expect(
          find.text('It may cause a long waiting time for saving.'),
          findsOneWidget,
        );
        expect(find.text('可能会造成保存等待时间过长'), findsNothing);

        // Photo picker has a visible tooltipped help IconButton instead of title InkWell.
        final helpFinder = find.byTooltip('Photo picker documentation');
        await tester.scrollUntilVisible(helpFinder, 200);
        await tester.pumpAndSettle();
        expect(helpFinder, findsOneWidget);
        await tester.tap(helpFinder);
        await tester.pumpAndSettle();
        expect(
          fakeLauncher.launchedUrls,
          contains(
            'https://developer.android.com/training/data-storage/shared/photopicker',
          ),
        );

        // Android 12 section header is localized and hint image uses ConstrainedBox(maxWidth: 320).
        final android12Header = find.text('More for Android 12');
        await tester.scrollUntilVisible(android12Header, 200);
        await tester.pumpAndSettle();
        expect(android12Header, findsOneWidget);

        final hintImageFinder = find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  'assets/images/open_by_default_hint.png',
        );
        await tester.scrollUntilVisible(hintImageFinder, 200);
        await tester.pumpAndSettle();
        final constrainedBox = tester.widget<ConstrainedBox>(
          find
              .ancestor(
                of: hintImageFinder,
                matching: find.byType(ConstrainedBox),
              )
              .first,
        );
        expect(constrainedBox.constraints.maxWidth, equals(320));

        // Display mode sheet shows localized empty-state message when modes are empty.
        final displayModeFinder = find.text('Display refresh rate');
        await tester.scrollUntilVisible(
          displayModeFinder,
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(displayModeFinder);
        await tester.pumpAndSettle();

        expect(
          find.text('No display modes available on this device'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'display mode bottom sheet shows selected checkmark and omits header onTap when populated',
      (tester) async {
        final originalDeviceInfo = DeviceInfoPlatform.instance;
        DeviceInfoPlatform.instance = _FakeDeviceInfoPlatform(sdkInt: 30);

        const displayModeChannel = MethodChannel('flutter_display_mode');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(displayModeChannel, (call) async {
              if (call.method == 'getSupportedModes') {
                return <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 1,
                    'width': 1080,
                    'height': 2400,
                    'refreshRate': 60.0,
                  },
                  <String, dynamic>{
                    'id': 2,
                    'width': 1080,
                    'height': 2400,
                    'refreshRate': 120.0,
                  },
                ];
              }
              if (call.method == 'getPreferredMode') {
                return <String, dynamic>{
                  'id': 2,
                  'width': 1080,
                  'height': 2400,
                  'refreshRate': 120.0,
                };
              }
              return null;
            });

        addTearDown(() {
          DeviceInfoPlatform.instance = originalDeviceInfo;
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(displayModeChannel, null);
        });

        await tester.pumpWidget(_wrapApp(PlatformPage()));
        await tester.pumpAndSettle();
        await tester.pump();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Display refresh rate'));
        await tester.pumpAndSettle();

        // Header ListTile has no no-op onTap.
        final headerTile = tester.widget<ListTile>(
          find.widgetWithText(ListTile, 'Select refresh rate (experimental)'),
        );
        expect(headerTile.onTap, isNull);

        // Selected mode displays a trailing checkmark.
        expect(find.byIcon(Icons.check), findsOneWidget);
      },
    );
  });

  group('SaveModeChoicePage', () {
    testWidgets(
      'help button does not pop screen, AppBar icons have tooltips, bottomNavigationBar uses FilledButton, and legacy warning uses errorContainer Card',
      (tester) async {
        final fakeLauncher = _FakeUrlLauncherPlatform();
        final originalLauncher = UrlLauncherPlatform.instance;
        UrlLauncherPlatform.instance = fakeLauncher;
        addTearDown(() {
          UrlLauncherPlatform.instance = originalLauncher;
        });

        await tester.pumpWidget(
          _wrapApp(
            Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () {
                      showPathDialog(context);
                    },
                    child: const Text('Open Save Mode'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Save Mode'));
        await tester.pumpAndSettle();

        expect(find.byType(SaveModeChoicePage), findsOneWidget);

        // No FloatingActionButton; uses bottomNavigationBar with FilledButton.
        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.widgetWithText(FilledButton, 'Start'), findsOneWidget);

        // AppBar icon buttons have localized tooltips.
        final helpBtn = find.byTooltip('Help');
        final closeBtn = find.byTooltip('Close');
        expect(helpBtn, findsOneWidget);
        expect(closeBtn, findsOneWidget);

        // Tapping Help opens documentation without popping SaveModeChoicePage.
        await tester.tap(helpBtn);
        await tester.pumpAndSettle();
        expect(fakeLauncher.launchedUrls, isNotEmpty);
        expect(find.byType(SaveModeChoicePage), findsOneWidget);

        // Switch to Traditional (Legacy) mode and verify error-container warning card.
        await tester.tap(find.text('Traditional'));
        await tester.pumpAndSettle();
        final card = tester.widget<Card>(find.byType(Card));
        final colorScheme = Theme.of(
          tester.element(find.byType(SaveModeChoicePage)),
        ).colorScheme;
        expect(card.color, equals(colorScheme.errorContainer));

        // Switch back to Media and tap Start -> pops cleanly without post-pop animation errors.
        await tester.tap(find.text('Media'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Start'));
        await tester.pumpAndSettle();

        expect(find.byType(SaveModeChoicePage), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('GuidePage, InitPage, and NetworkPage', () {
    testWidgets(
      'GuidePage renders step progress indicator, FilledButton, and no nested Scaffold or AppBar in InitPage or embedded NetworkPage',
      (tester) async {
        await tester.pumpWidget(_wrapApp(GuidePage()));
        await tester.pumpAndSettle();

        expect(find.byType(InitPage), findsOneWidget);
        expect(find.text('Step 1 of 2'), findsOneWidget);
        final progressStep1 = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(progressStep1.value, closeTo(0.5, 0.001));
        expect(find.widgetWithText(FilledButton, 'Next'), findsOneWidget);
        expect(find.byType(ElevatedButton), findsNothing);

        // Only the outer GuidePage Scaffold exists, and no AppBar is nested.
        expect(find.byType(Scaffold), findsOneWidget);
        expect(find.byType(AppBar), findsNothing);

        // Advance to step 2 (embedded NetworkPage).
        await tester.tap(find.widgetWithText(FilledButton, 'Next'));
        await tester.pumpAndSettle();

        expect(find.text('Step 2 of 2'), findsOneWidget);
        final progressStep2 = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(progressStep2.value, closeTo(1.0, 0.001));
        expect(find.widgetWithText(FilledButton, 'Finish'), findsOneWidget);

        // Still only one outer Scaffold and no AppBar.
        expect(find.byType(Scaffold), findsOneWidget);
        expect(find.byType(AppBar), findsNothing);
      },
    );

    testWidgets(
      'Standalone NetworkPage renders titled AppBar without duplicate heading, maxWidth 640 constraint, localized mode messages, and localized host SnackBars',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1024, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrapApp(const NetworkPage(automaticallyImplyLeading: true)),
        );
        await tester.pumpAndSettle();

        // Title appears once in AppBar, not duplicated in body.
        expect(find.text('Network'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Network'),
          ),
          findsOneWidget,
        );

        // Scrollable content is constrained to 640dp max width.
        final constrained = tester.widget<ConstrainedBox>(
          find
              .ancestor(
                of: find.byType(ListView),
                matching: find.byType(ConstrainedBox),
              )
              .first,
        );
        expect(constrained.constraints.maxWidth, equals(640));

        // Mode descriptions are localized (no raw 'bypass sni,doh' / 'ech' / 'standard').
        expect(find.text('bypass sni,doh'), findsNothing);
        expect(
          find.text('Try this when content or images load inconsistently.'),
          findsWidgets,
        );
        expect(find.text('Recommended for most networks.'), findsWidgets);

        // Scroll to image site card.
        final customHostField = find.byType(TextField);
        await tester.scrollUntilVisible(customHostField, 200);
        await tester.pumpAndSettle();

        // Invalid custom host shows localized error SnackBar using colorScheme.error.
        await tester.enterText(customHostField, 'bad host');
        await tester.tap(find.byIcon(Icons.check));
        await tester.pumpAndSettle();

        final colorScheme = Theme.of(
          tester.element(find.byType(NetworkPage)),
        ).colorScheme;
        final invalidSnackBar = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(invalidSnackBar.backgroundColor, equals(colorScheme.error));
        expect(find.text('Invalid host address'), findsOneWidget);
        expect(find.text('illegal'), findsNothing);

        ScaffoldMessenger.of(
          tester.element(find.byType(NetworkPage)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        // Valid custom host shows localized confirmation SnackBar.
        await tester.enterText(customHostField, 'i.pximg.net');
        await tester.tap(find.byIcon(Icons.check));
        await tester.pumpAndSettle();
        expect(find.text('Custom image host applied'), findsOneWidget);

        ScaffoldMessenger.of(
          tester.element(find.byType(NetworkPage)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        // Host reset shows localized confirmation SnackBar.
        await tester.tap(find.byIcon(Icons.refresh_outlined));
        await tester.pumpAndSettle();
        expect(find.text('Image host reset to default'), findsOneWidget);
      },
    );
  });

  group('DataExportPage', () {
    testWidgets(
      'renders cleanly at 320dp width without crowded ListTile.trailing and shows localized SnackBar feedback for export/import failure and cache clear',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(_wrapApp(const DataExportPage()));
        await tester.pumpAndSettle();

        // No layout overflow on 320dp-wide screen.
        expect(tester.takeException(), isNull);

        // Dataset ListTiles do not crowd two TextButtons into ListTile.trailing.
        final searchHistoryTile = tester.widget<ListTile>(
          find.widgetWithText(ListTile, 'Search history'),
        );
        expect(searchHistoryTile.trailing, isNull);
        expect(find.byType(OverflowBar), findsNWidgets(5));

        // Mock SAF channels to return Pigeon error envelopes and verify localized error SnackBars.
        const codec = StandardMessageCodec();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMessageHandler(
              'dev.flutter.pigeon.pixez_saf.SafApi.createFile',
              (message) async =>
                  codec.encodeMessage(<Object?>['ERR', 'write failed', null]),
            );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMessageHandler(
              'dev.flutter.pigeon.pixez_saf.SafApi.openFile',
              (message) async =>
                  codec.encodeMessage(<Object?>['ERR', 'read failed', null]),
            );

        await tester.tap(find.text('Export').at(1));
        await tester.pumpAndSettle();
        expect(find.text('Export failed'), findsOneWidget);

        ScaffoldMessenger.of(
          tester.element(find.byType(DataExportPage)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        // Import failure shows localized error SnackBar.
        await tester.tap(find.text('Import').at(1));
        await tester.pumpAndSettle();
        expect(find.text('Import failed'), findsOneWidget);

        ScaffoldMessenger.of(
          tester.element(find.byType(DataExportPage)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        // Mock SAF channels to succeed and verify localized completion SnackBars.
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMessageHandler(
              'dev.flutter.pigeon.pixez_saf.SafApi.createFile',
              (message) async => codec.encodeMessage(<Object?>['content://ok']),
            );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMessageHandler(
              'dev.flutter.pigeon.pixez_saf.SafApi.writeUri',
              (message) async => codec.encodeMessage(<Object?>[null]),
            );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMessageHandler(
              'dev.flutter.pigeon.pixez_saf.SafApi.openFile',
              (message) async => codec.encodeMessage(<Object?>[
                Uint8List.fromList(utf8.encode('{"bookTags":[]}')),
              ]),
            );
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMessageHandler(
                'dev.flutter.pigeon.pixez_saf.SafApi.createFile',
                null,
              );
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMessageHandler(
                'dev.flutter.pigeon.pixez_saf.SafApi.writeUri',
                null,
              );
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMessageHandler(
                'dev.flutter.pigeon.pixez_saf.SafApi.openFile',
                null,
              );
        });

        await tester.tap(find.text('Export').at(1));
        await tester.pumpAndSettle();
        expect(find.text('Export complete'), findsOneWidget);

        ScaffoldMessenger.of(
          tester.element(find.byType(DataExportPage)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Import').at(1));
        await tester.pumpAndSettle();
        expect(find.text('Import complete'), findsOneWidget);

        ScaffoldMessenger.of(
          tester.element(find.byType(DataExportPage)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        // Clear all cache shows confirmation dialog, awaits cleanGlanceData, and shows localized completion SnackBar.
        final cacheSub = Directory('${tempDir.path}/cache_clear_ok')
          ..createSync(recursive: true);
        fakePathProvider.tempPath = cacheSub.path;
        fakePathProvider.shouldThrow = false;

        final clearCacheFinder = find.text('Clear all cache');
        await tester.scrollUntilVisible(clearCacheFinder, 200);
        await tester.pumpAndSettle();
        await tester.tap(clearCacheFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Clear'));
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(find.text('Cache cleared'), findsOneWidget);

        ScaffoldMessenger.of(
          tester.element(find.byType(DataExportPage)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        // Cache clear failure shows localized error SnackBar.
        fakePathProvider.shouldThrow = true;
        await tester.tap(clearCacheFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Clear'));
        await tester.pumpAndSettle();
        expect(find.text('Failed to clear cache'), findsOneWidget);
        fakePathProvider.shouldThrow = false;
      },
    );
  });
}
