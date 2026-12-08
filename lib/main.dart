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

import 'package:bot_toast/bot_toast.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/fetcher.dart';
import 'package:pixez/er/illust_cacher.dart';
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
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez_win32/pixez_win32.dart';
import 'package:rhttp/rhttp.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
  late final TransitionBuilder _botToastBuilder;
  final BotToastNavigatorObserver _botToastNavigatorObserver =
      BotToastNavigatorObserver();

  @override
  void initState() {
    _botToastBuilder = BotToastInit();
    if (!Constants.isFluent) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
          statusBarColor: Colors.transparent,
        ),
      );
    }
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
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        return Observer(
          builder: (context) {
            final variant = userSetting.schemeVariant;
            final isEInk = userSetting.isEInkMode;
            final disableAnimations = userSetting.disableAnimations;
            final lightTheme = AppThemeBuilder.build(
              brightness: Brightness.light,
              seedColor: userSetting.seedColor,
              useDynamicColor: userSetting.useDynamicColor,
              dynamicScheme: lightDynamic,
              isAmoled: false,
              variant: variant,
              isEInk: isEInk,
              disableAnimations: disableAnimations,
            );
            final darkTheme = AppThemeBuilder.build(
              brightness: Brightness.dark,
              seedColor: userSetting.seedColor,
              useDynamicColor: userSetting.useDynamicColor,
              dynamicScheme: darkDynamic,
              isAmoled: userSetting.isAMOLED,
              variant: variant,
              isEInk: isEInk,
              disableAnimations: disableAnimations,
            );
            final brightness =
                SchedulerBinding.instance.platformDispatcher.platformBrightness;
            if (userSetting.themeInitState != 1) {
              final initTheme = brightness == Brightness.dark
                  ? darkTheme
                  : lightTheme;
              return Directionality(
                textDirection: TextDirection.ltr,
                child: Theme(
                  data: initTheme,
                  child: ColoredBox(
                    color: initTheme.colorScheme.surface,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                ),
              );
            }
            return MaterialApp(
              scaffoldMessengerKey: rootScaffoldMessengerKey,
              navigatorObservers: [_botToastNavigatorObserver, routeObserver],
              locale: userSetting.locale,
              home: SplashPage(),
              title: 'PixEz',
              scrollBehavior: (isEInk || disableAnimations)
                  ? const _EInkScrollBehavior()
                  : null,
              themeAnimationDuration: disableAnimations
                  ? Duration.zero
                  : kThemeAnimationDuration,
              builder: (context, child) {
                if (Platform.isIOS) child = _buildMaskBuilder(context, child);
                child = _botToastBuilder(context, child);
                I18n.context = context;
                if (disableAnimations) {
                  final mq = MediaQuery.of(context);
                  child = MediaQuery(
                    data: mq.copyWith(disableAnimations: true),
                    child: child,
                  );
                }
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: AppThemeBuilder.systemOverlayStyle(
                    Theme.of(context).colorScheme,
                  ),
                  child: child,
                );
              },
              themeMode: userSetting.themeMode,
              theme: lightTheme,
              darkTheme: darkTheme,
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
    final colorScheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        widget ?? const SizedBox.shrink(),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          child: needShowMask
              ? Container(
                  key: const ValueKey('recent_screen_mask'),
                  color: colorScheme.surface,
                  child: Center(
                    child: Icon(
                      Icons.privacy_tip_outlined,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : const SizedBox.shrink(key: ValueKey('recent_screen_unmask')),
        ),
      ],
    );
  }
}

class _EInkScrollBehavior extends MaterialScrollBehavior {
  const _EInkScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
