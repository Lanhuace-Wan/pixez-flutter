/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */
import 'dart:async';
import 'dart:io';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/fetcher.dart';
import 'package:pixez/er/illust_cacher.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/fluent/fluentui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/novel/history/novel_history_store.dart';
import 'package:pixez/page/splash/splash_page.dart';
import 'package:pixez/page/splash/splash_store.dart';
import 'package:pixez_paths/pixez_paths.dart';
import 'package:pixez/single_instance_plugin.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/book_tag_store.dart';
import 'package:pixez/store/fullscreen_store.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/tag_history_store.dart';
import 'package:pixez/store/top_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez_win32/pixez_win32.dart';
import 'package:rhttp/rhttp.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pixez/utils/app_theme.dart';
import 'package:pixez/utils/motion_util.dart';
import 'package:pixez/utils/system_ui_helper.dart';
import 'package:pixez/utils/tray_manager_helper.dart';

final RouteObserver<ModalRoute<void>> routeObserver =
    RouteObserver<ModalRoute<void>>();
final UserSetting userSetting = UserSetting();
final SaveStore saveStore = SaveStore();
final MuteStore muteStore = MuteStore();
final AccountStore accountStore = AccountStore();
final TagHistoryStore tagHistoryStore = TagHistoryStore();
final NovelHistoryStore novelHistoryStore = NovelHistoryStore();
final TopStore topStore = TopStore();
final BookTagStore bookTagStore = BookTagStore();
final SplashStore splashStore = SplashStore();
final Fetcher fetcher = new Fetcher();
final FullScreenStore fullScreenStore = FullScreenStore();

void configureEasyRefreshDefaults() {
  EasyRefresh.defaultHeaderBuilder = PixezDefault.defaultHeader;
  EasyRefresh.defaultFooterBuilder = PixezDefault.defaultFooter;
}

main(List<String> args) async {
  await Rhttp.init();
  await MmapCache.init();
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows || Platform.isLinux) {
    // sqflite ffi init
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    final dbPath = await getApplicationSupportDirectory();
    await Paths.setApplicationSupportDirectory(dbPath.path);
    if (Platform.isWindows) {
      await Win32.migrationAppData();
    }
    databaseFactory.setDatabasesPath(dbPath.path);

    // 确保只有一个实例正在运行
    // Android 和 iOS 应用本身就是单例程序，无需额外操作
    SingleInstancePlugin.initialize();
  }
  await initFluent(args);
  if (!Constants.isFluent) {
    configureEasyRefreshDefaults();
  }
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    await TrayManagerHelper.instance.init();
  }

  runApp(ProviderScope(child: MyApp(arguments: args)));
}

class MyApp extends StatefulWidget {
  final List<String> arguments;

  const MyApp({super.key, required this.arguments});
  @override
  _MyAppState createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  AppLifecycleState? _appState;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (Platform.isIOS) {
      setState(() {
        _appState = state;
      });
    }
  }

  @override
  void dispose() {
    TrayManagerHelper.instance.dispose();
    saveStore.dispose();
    topStore.dispose();
    fetcher.stop();
    subscription.cancel();
    if (Platform.isIOS) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  late StreamSubscription<String> subscription;

  @override
  void initState() {
    subscription = topStore.topStream.listen((event) {
      if (event == "main") {
        setState(() {});
      }
    });
    userSetting.askInit();
    userSetting.init();
    accountStore.fetch();
    bookTagStore.init();
    muteStore.init();

    super.initState();
    if (!Constants.isFluent) {
      configureEasyRefreshDefaults();
      SystemUiHelper.restoreEdgeToEdge();
    }
    if (Platform.isIOS) WidgetsBinding.instance.addObserver(this);
    Future.delayed(Duration.zero, () {
      SingleInstancePlugin.argsParser(widget.arguments);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Constants.isFluent
        ? buildFluentUI(context)
        : _buildMaterial(context);
  }

  Widget _buildMaterial(BuildContext context) {
    final platformBrightness =
        MediaQuery.maybePlatformBrightnessOf(context) ??
        SchedulerBinding.instance.platformDispatcher.platformBrightness;
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        return Observer(
          builder: (context) {
            ColorScheme lightColorScheme;
            ColorScheme darkColorScheme;
            ColorScheme lightHighContrastColorScheme;
            ColorScheme darkHighContrastColorScheme;
            final Color seed = userSetting.seedColor;
            if (userSetting.useDynamicColor &&
                lightDynamic != null &&
                darkDynamic != null) {
              lightColorScheme = lightDynamic.harmonized();
              darkColorScheme = darkDynamic.harmonized();
              lightHighContrastColorScheme =
                  AppTheme.buildHighContrastColorScheme(
                    seedColor: seed,
                    brightness: Brightness.light,
                    dynamicScheme: lightColorScheme,
                  );
              darkHighContrastColorScheme =
                  AppTheme.buildHighContrastColorScheme(
                    seedColor: seed,
                    brightness: Brightness.dark,
                    dynamicScheme: darkColorScheme,
                  );
            } else {
              lightColorScheme = ColorScheme.fromSeed(seedColor: seed);
              darkColorScheme = ColorScheme.fromSeed(
                seedColor: seed,
                brightness: Brightness.dark,
              );
              lightHighContrastColorScheme =
                  AppTheme.buildHighContrastColorScheme(
                    seedColor: seed,
                    brightness: Brightness.light,
                  );
              darkHighContrastColorScheme =
                  AppTheme.buildHighContrastColorScheme(
                    seedColor: seed,
                    brightness: Brightness.dark,
                  );
            }
            if (userSetting.themeInitState != 1) {
              final loadingColorScheme = platformBrightness == Brightness.dark
                  ? (userSetting.isAMOLED
                        ? AppTheme.adaptAmoledColorScheme(darkColorScheme)
                        : darkColorScheme)
                  : lightColorScheme;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiHelper.edgeToEdgeOverlayStyle(
                  platformBrightness,
                ),
                child: ColoredBox(
                  color: loadingColorScheme.surface,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: loadingColorScheme.primary,
                    ),
                  ),
                ),
              );
            }
            return MaterialApp(
              scaffoldMessengerKey: Toaster.messengerKey,
              navigatorObservers: [routeObserver],
              locale: userSetting.locale,
              home: Builder(
                builder: (context) {
                  return AnnotatedRegion<SystemUiOverlayStyle>(
                    value: SystemUiHelper.edgeToEdgeOverlayStyle(
                      Theme.of(context).brightness,
                    ),
                    child: SplashPage(),
                  );
                },
              ),
              title: 'PixEz',
              builder: (context, child) {
                if (Platform.isIOS) child = _buildMaskBuilder(context, child);
                I18n.context = context;
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiHelper.edgeToEdgeOverlayStyle(
                    Theme.of(context).brightness,
                  ),
                  child: child ?? const SizedBox.shrink(),
                );
              },
              themeMode: userSetting.themeMode,
              theme: AppTheme.buildTheme(colorScheme: lightColorScheme),
              darkTheme: AppTheme.buildTheme(
                colorScheme: darkColorScheme,
                isAMOLED: userSetting.isAMOLED,
              ),
              highContrastTheme: AppTheme.buildTheme(
                colorScheme: lightHighContrastColorScheme,
              ),
              highContrastDarkTheme: AppTheme.buildTheme(
                colorScheme: darkHighContrastColorScheme,
                isAMOLED: userSetting.isAMOLED,
              ),
              localizationsDelegates: [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
            );
          },
        );
      },
    );
  }

  Widget? _buildMaskBuilder(BuildContext context, Widget? widget) {
    if (!userSetting.nsfwMask) return widget;
    final needShowMask = _appState == AppLifecycleState.inactive;
    return Stack(
      children: [
        widget ?? const SizedBox.shrink(),
        AnimatedSwitcher(
          duration: MotionUtil.resolveDuration(
            context,
            const Duration(milliseconds: 500),
          ),
          child: needShowMask
              ? Container(
                  key: const ValueKey('recent_screen_mask'),
                  color: Theme.of(context).colorScheme.surface,
                  child: const Center(child: Icon(Icons.privacy_tip_outlined)),
                )
              : const SizedBox.shrink(key: ValueKey('recent_screen_unmask')),
        ),
      ],
    );
  }
}

TabBarThemeData buildTabBarTheme(ColorScheme colorScheme) =>
    AppTheme.buildTabBarTheme(colorScheme);
