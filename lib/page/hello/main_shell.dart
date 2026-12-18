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
 */

import 'dart:async';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/Init/guide_page.dart';
import 'package:pixez/page/hello/new/new_page.dart';
import 'package:pixez/page/hello/ranking/rank_page.dart';
import 'package:pixez/page/hello/recom/recom_spotlight_page.dart';
import 'package:pixez/page/hello/setting/setting_page.dart';
import 'package:pixez/page/login/login_page.dart';
import 'package:pixez/page/novel/new/novel_new_page.dart';
import 'package:pixez/page/novel/rank/novel_rank_page.dart';
import 'package:pixez/page/novel/recom/novel_recom_page.dart';
import 'package:pixez/page/novel/search/novel_search_page.dart';
import 'package:pixez/page/preview/preview_page.dart';
import 'package:pixez/page/saucenao/saucenao_page.dart';
import 'package:pixez/page/search/search_page.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/page/webview/saucenao_webview_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_transitions.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:pixez_deep_link/pixez_deep_link.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Top-level content mode for [MainShell] (Illust vs Novel).
enum ContentMode {
  illust,
  novel;

  /// Numeric code persisted in [UserSetting.contentMode] and mirrored in
  /// [Constants.type] (`0 = illust`, `1 = novel`).
  int get typeCode => this == ContentMode.novel ? 1 : 0;

  static ContentMode fromCode(int code) {
    return code == 1 ? ContentMode.novel : ContentMode.illust;
  }
}

/// Shared controller synchronizing [ContentMode], [Constants.type], and
/// [UserSetting.contentMode].
class ContentModeController extends ValueNotifier<ContentMode> {
  ContentModeController([super.value = ContentMode.illust]);

  /// Switches the active content mode and keeps [Constants.type] and persisted
  /// [UserSetting.contentMode] in sync.
  void setMode(ContentMode mode, {bool persist = true}) {
    final int code = mode.typeCode;
    Constants.type = code;
    if (value != mode) {
      value = mode;
    }
    if (persist) {
      _persistMode(code);
    }
  }

  /// Synchronizes the controller from [userSetting.contentMode] on shell mount.
  void syncFromSettings() {
    final mode = ContentMode.fromCode(userSetting.contentMode);
    Constants.type = mode.typeCode;
    if (value != mode) {
      value = mode;
    }
  }

  Future<void> _persistMode(int code) async {
    try {
      await userSetting.setContentMode(code);
    } catch (_) {
      // Fallback for isolated tests where SharedPreferences has not been
      // initialized on userSetting yet.
      userSetting.contentMode = code;
      Constants.type = code;
    }
  }
}

/// Global shared [ContentModeController] used by [MainShell] and embedded
/// [ContentModeSwitcher] instances.
final ContentModeController contentModeController = ContentModeController();

/// MD3 Window Size Class breakpoints.
enum AppWindowSizeClass { compact, medium, expanded }

/// Resolves the canonical Material Design 3 Window Size Class from [width]:
/// - `< 600dp`: [AppWindowSizeClass.compact]
/// - `600dp .. < 840dp`: [AppWindowSizeClass.medium]
/// - `>= 840dp`: [AppWindowSizeClass.expanded]
AppWindowSizeClass windowSizeClassForWidth(double width) {
  if (width >= 840) return AppWindowSizeClass.expanded;
  if (width >= 600) return AppWindowSizeClass.medium;
  return AppWindowSizeClass.compact;
}

/// Inherited shell layout contract shared by [MainShell] with its child tabs.
///
/// Stably mounted above the tab [IndexedStack] so descendant tabs stay in sync
/// with [MainShell]'s actual [LayoutBuilder] constraints (even in split-screen
/// or multi-window) without ever unmounting on breakpoint or tab transitions.
class MainShellScope extends InheritedWidget {
  const MainShellScope({
    super.key,
    required this.sizeClass,
    required this.foldableSpec,
    required this.chromeShowsModeSwitcher,
    this.contentStartOffset = 0.0,
    required super.child,
  });

  final AppWindowSizeClass sizeClass;
  final AppFoldableSpec foldableSpec;

  /// Whether [MainShell]'s own chrome (either the [NavigationRail] or the
  /// compact top bar) already surfaces [ContentModeSwitcher].
  final bool chromeShowsModeSwitcher;

  /// Horizontal X offset (in logical pixels) of the tab content pane from the
  /// window's physical left edge (e.g. `81.0` for compact rail + 1dp divider,
  /// `221.0` for extended rail + 1dp divider, plus any start safe-area inset in
  /// LTR; `0.0` when the rail is hidden or placed on the right in RTL).
  final double contentStartOffset;

  /// Fluent- and standalone-safe lookup for the enclosing [MainShellScope].
  static MainShellScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MainShellScope>();
  }

  /// Convenience accessor returning whether the enclosing [MainShell] chrome
  /// surfaces [ContentModeSwitcher], or `null` when rendered standalone.
  static bool? maybeChromeShowsModeSwitcher(BuildContext context) {
    return maybeOf(context)?.chromeShowsModeSwitcher;
  }

  @override
  bool updateShouldNotify(MainShellScope oldWidget) {
    return sizeClass != oldWidget.sizeClass ||
        foldableSpec != oldWidget.foldableSpec ||
        chromeShowsModeSwitcher != oldWidget.chromeShowsModeSwitcher ||
        contentStartOffset != oldWidget.contentStartOffset;
  }
}

/// Visual density variant for [ContentModeSwitcher].
enum ContentModeSwitcherLayout {
  /// Compact horizontal segmented control suitable for AppBars and compact
  /// top headers (`< 600dp`).
  compact,

  /// Icon-only segmented control sized to fit inside a collapsed MD3
  /// `NavigationRail` (`600–839dp`).
  iconOnly,

  /// Full-width segmented control for an extended `NavigationRail` (`>= 840dp`).
  expanded,
}

/// Reusable MD3 Baseline [SegmentedButton] for first-class switching between
/// [ContentMode.illust] and [ContentMode.novel].
class ContentModeSwitcher extends StatelessWidget {
  const ContentModeSwitcher({
    super.key,
    this.controller,
    this.layout = ContentModeSwitcherLayout.compact,
    this.onChanged,
  });

  final ContentModeController? controller;
  final ContentModeSwitcherLayout layout;
  final ValueChanged<ContentMode>? onChanged;

  @override
  Widget build(BuildContext context) {
    final effectiveController = controller ?? contentModeController;
    final l10n = I18n.of(context);

    return ValueListenableBuilder<ContentMode>(
      valueListenable: effectiveController,
      builder: (context, mode, _) {
        final bool isIconOnly = layout == ContentModeSwitcherLayout.iconOnly;
        final bool isCompact = layout == ContentModeSwitcherLayout.compact;

        final ButtonStyle? styleOverride = switch (layout) {
          ContentModeSwitcherLayout.iconOnly => const ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.padded,
            padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
              EdgeInsets.symmetric(horizontal: 6),
            ),
            minimumSize: WidgetStatePropertyAll<Size>(Size(32, 36)),
          ),
          ContentModeSwitcherLayout.compact => const ButtonStyle(
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.padded,
            padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
              EdgeInsets.symmetric(horizontal: 12),
            ),
            minimumSize: WidgetStatePropertyAll<Size>(Size(0, 36)),
          ),
          ContentModeSwitcherLayout.expanded => const ButtonStyle(
            visualDensity: VisualDensity.standard,
            padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
              EdgeInsets.symmetric(horizontal: 10),
            ),
          ),
        };

        return SegmentedButton<ContentMode>(
          showSelectedIcon: false,
          style: styleOverride,
          segments: <ButtonSegment<ContentMode>>[
            ButtonSegment<ContentMode>(
              value: ContentMode.illust,
              tooltip: l10n.illust,
              icon: Icon(
                mode == ContentMode.illust
                    ? Icons.brush
                    : Icons.brush_outlined,
                size: isIconOnly || isCompact ? 18 : 20,
              ),
              label: isIconOnly
                  ? null
                  : Text(
                      l10n.illust,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
            ButtonSegment<ContentMode>(
              value: ContentMode.novel,
              tooltip: l10n.novel,
              icon: Icon(
                mode == ContentMode.novel
                    ? Icons.menu_book
                    : Icons.menu_book_outlined,
                size: isIconOnly || isCompact ? 18 : 20,
              ),
              label: isIconOnly
                  ? null
                  : Text(
                      l10n.novel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
          ],
          selected: <ContentMode>{mode},
          onSelectionChanged: (Set<ContentMode> selection) {
            if (selection.isEmpty) return;
            final next = selection.first;
            if (next == mode) return;
            HapticUtil.selectionClick();
            effectiveController.setMode(next);
            onChanged?.call(next);
          },
        );
      },
    );
  }
}

/// Platform behavior delegate isolating Android vs iOS/macOS/OHOS shell rules
/// (auth gating, onboarding keys, deep links, sharing intents, permissions, and
/// double-back-to-exit).
class PlatformShellDelegate {
  const PlatformShellDelegate({
    required this.isAndroid,
    required this.isApple,
    this.enablePlatformChannels = true,
  });

  factory PlatformShellDelegate.currentPlatform() {
    return PlatformShellDelegate(
      isAndroid: Platform.isAndroid,
      isApple: Platform.isIOS || Platform.isMacOS,
      enablePlatformChannels: true,
    );
  }

  /// Deterministic delegate for widget tests (disables native platform plugins).
  const PlatformShellDelegate.test({
    this.isAndroid = false,
    this.isApple = true,
    this.enablePlatformChannels = false,
  });

  final bool isAndroid;
  final bool isApple;
  final bool enablePlatformChannels;

  /// Android requires login before entering the main shell; iOS/macOS allow
  /// guest browsing via [PreviewPage] for App Store compliance.
  bool get requiresAuthGate => isAndroid;

  /// Android double-back-to-exit guard via [PopScope].
  bool get enableDoubleBackToExit => isAndroid;

  /// Android checks `Prefer.getBool('guide_enable') == null`; iOS/macOS check
  /// `Prefer.getInt('language_num') == null`.
  bool get useAndroidOnboardingKey => isAndroid;

  /// Android initializes deep links with [DeepLinkPlugin.getLatestLink];
  /// iOS/macOS use [DeepLinkPlugin.getInitialUri].
  bool get useAndroidDeepLinkApi => isAndroid;

  bool get enableSharingIntent => isAndroid && enablePlatformChannels;

  bool get enableStoragePermissionCheck => isAndroid && enablePlatformChannels;
}

/// Unified adaptive MD3 Baseline shell replacing `AndroidHelloPage`,
/// `HelloPage`, and standalone `NovelRail`.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    this.initialIndex,
    this.initialContentMode,
    this.contentModeController,
    this.platformDelegate,
    this.showCompactTopSwitcher = true,
    this.illustTabBuilders,
    this.novelTabBuilders,
    this.settingsTabBuilder,
    this.unauthenticatedBuilder,
  });

  final int? initialIndex;
  final ContentMode? initialContentMode;
  final ContentModeController? contentModeController;
  final PlatformShellDelegate? platformDelegate;

  /// Whether Compact (`< 600dp`) displays the slim top [ContentModeSwitcher]
  /// bar above Tabs 0–3.
  final bool showCompactTopSwitcher;

  /// Optional test/override builders for the 4 Illust tabs (Home, Rank,
  /// Dynamic/QuickView, Search).
  final List<WidgetBuilder>? illustTabBuilders;

  /// Optional test/override builders for the 4 Novel tabs (Recom, Rank,
  /// Dynamic, Search).
  final List<WidgetBuilder>? novelTabBuilders;

  /// Optional test/override builder for the shared Tab 4 (More / Me / Settings).
  final WidgetBuilder? settingsTabBuilder;

  /// Optional test/override builder for the unauthenticated Android gate.
  final WidgetBuilder? unauthenticatedBuilder;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const int _tabCount = 5;
  static const int _settingsSlot = 8;
  static const int _totalSlots = 9;

  late final PlatformShellDelegate _delegate;
  late final ContentModeController _modeController;
  late int _selectedIndex;

  /// Lazy-initialized page slots:
  /// - 0..3: Illust Home / Rank / Dynamic / Search
  /// - 4..7: Novel Recom / Rank / Dynamic / Search
  /// - 8: Shared SettingPage (Tab 4)
  final List<Widget?> _builtSlots = List<Widget?>.filled(_totalSlots, null);

  StreamSubscription<dynamic>? _saveSubscription;
  StreamSubscription<List<SharedMediaFile>>? _intentDataStreamSubscription;
  StreamSubscription<Uri?>? _deepLinkSubscription;

  DateTime? _lastBackPressedAt;
  Timer? _backPressResetTimer;
  bool _topModeBarPresent = false;

  @override
  void initState() {
    super.initState();
    _delegate =
        widget.platformDelegate ?? PlatformShellDelegate.currentPlatform();
    _modeController = widget.contentModeController ?? contentModeController;

    if (widget.initialContentMode != null) {
      _modeController.setMode(widget.initialContentMode!, persist: false);
    } else {
      _modeController.syncFromSettings();
    }
    _modeController.addListener(_onContentModeChanged);

    final int defaultIndex =
        widget.initialIndex ?? userSetting.materialWelcomePageIndex;
    _selectedIndex = defaultIndex.clamp(0, _tabCount - 1);

    if (_delegate.enablePlatformChannels) {
      fetcher.context = context;
      saveStore.ctx = context;
      _saveSubscription = saveStore.saveStream.listen(
        saveStore.listenBehavior,
      );
      _initPlatformState();
      _initDeepLinks();
      if (_delegate.enableSharingIntent) {
        _initSharingIntent();
      }
    }
  }

  @override
  void dispose() {
    _modeController.removeListener(_onContentModeChanged);
    _saveSubscription?.cancel();
    _intentDataStreamSubscription?.cancel();
    _deepLinkSubscription?.cancel();
    _backPressResetTimer?.cancel();
    super.dispose();
  }

  void _onContentModeChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  int _slotIndexFor(ContentMode mode, int tabIndex) {
    if (tabIndex == 4) return _settingsSlot;
    return mode == ContentMode.novel ? 4 + tabIndex : tabIndex;
  }

  Widget _createSlotWidget(BuildContext context, int slot) {
    if (slot == _settingsSlot) {
      if (widget.settingsTabBuilder != null) {
        return widget.settingsTabBuilder!(context);
      }
      return const SettingPage();
    }

    if (slot < 4) {
      if (widget.illustTabBuilders != null &&
          slot < widget.illustTabBuilders!.length) {
        return widget.illustTabBuilders![slot](context);
      }
      return _createDefaultIllustTab(slot);
    }

    final int novelTabIndex = slot - 4;
    if (widget.novelTabBuilders != null &&
        novelTabIndex < widget.novelTabBuilders!.length) {
      return widget.novelTabBuilders![novelTabIndex](context);
    }
    return _createDefaultNovelTab(novelTabIndex);
  }

  Widget _createDefaultIllustTab(int tabIndex) {
    switch (tabIndex) {
      case 0:
        if (!_delegate.requiresAuthGate) {
          return Observer(
            builder: (context) {
              return accountStore.now != null
                  ? RecomSpolightPage()
                  : PreviewPage();
            },
          );
        }
        return RecomSpolightPage();
      case 1:
        if (!_delegate.requiresAuthGate) {
          return Observer(
            builder: (context) {
              if (accountStore.now != null) {
                return RankPage();
              }
              return Column(
                children: [
                  AppBar(
                    automaticallyImplyLeading: false,
                    title: Text(I18n.of(context).rank),
                  ),
                  Expanded(child: PreviewPage()),
                ],
              );
            },
          );
        }
        return RankPage();
      case 2:
        return const NewPage();
      case 3:
      default:
        return const SearchPage();
    }
  }

  Widget _createDefaultNovelTab(int tabIndex) {
    switch (tabIndex) {
      case 0:
        return NovelRecomPage();
      case 1:
        return NovelRankPage();
      case 2:
        return NovelNewPage();
      case 3:
      default:
        return const NovelSearchPage();
    }
  }

  void _onDestinationSelected(int index) {
    HapticUtil.selectionClick();
    if (_selectedIndex == index) {
      topStore.setTop('${index + 1}00');
      return;
    }
    setState(() {
      _selectedIndex = index;
    });
  }

  void _toggleFullscreen() {
    fullScreenStore.toggle();
  }

  Future<void> _initPlatformState() async {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_delegate.useAndroidOnboardingKey) {
        if (Prefer.getBool('guide_enable') == null) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => GuidePage()),
            (route) => false,
          );
          return;
        }
      } else {
        if (Prefer.getInt('language_num') == null) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (context) => GuidePage()),
          );
          return;
        }
      }
    });

    if (_delegate.enableStoragePermissionCheck) {
      await _initPermission();
    }
  }

  Future<void> _initDeepLinks() async {
    try {
      Uri? initialLink;
      if (_delegate.useAndroidDeepLinkApi) {
        final String? latestLink = await DeepLinkPlugin.getLatestLink();
        initialLink = latestLink != null ? Uri.tryParse(latestLink) : null;
      } else {
        initialLink = await DeepLinkPlugin.getInitialUri();
      }
      if (initialLink != null && mounted) {
        Leader.pushWithUri(context, initialLink);
      }
      if (!mounted) return;
      _deepLinkSubscription = DeepLinkPlugin.uriLinkStream.listen((Uri? link) {
        if (link != null && mounted) {
          Leader.pushWithUri(context, link);
        }
      });
    } catch (e) {
      debugPrint('MainShell deep link init error: $e');
    }
  }

  void _initSharingIntent() {
    _intentDataStreamSubscription = ReceiveSharingIntent.instance
        .getMediaStream()
        .listen(
          _handleSharedMediaFiles,
          onError: (Object err) {
            debugPrint('getIntentDataStream error: $err');
          },
        );
    ReceiveSharingIntent.instance.getInitialMedia().then(
      _handleSharedMediaFiles,
      onError: (Object err) {
        debugPrint('getInitialMedia error: $err');
      },
    );
  }

  void _handleSharedMediaFiles(List<SharedMediaFile> files) {
    if (!mounted) return;
    for (final item in files) {
      if (item.type == SharedMediaType.text) {
        _showSharedLink(item.path);
        continue;
      }
      if (item.type == SharedMediaType.image) {
        if (userSetting.useSaunceNaoWebview) {
          Leader.push(context, SauncenaoWebview(path: item.path));
        } else {
          Leader.push(context, SauceNaoPage(path: item.path));
        }
      }
    }
  }

  void _showSharedLink(String link) {
    if (!mounted) return;
    final int? numId = int.tryParse(link);
    if (numId != null) {
      Leader.push(context, SearchSuggestionPage(preword: link));
      return;
    }
    final Uri? uri = Uri.tryParse(link);
    if (uri == null) return;
    if (uri.scheme == 'pixiv' && uri.host.contains('account')) {
      return;
    }
    AppFeedback.showMessage(
      link,
      context: context,
      actionLabel: I18n.of(context).ok,
      duration: const Duration(seconds: 5),
      onAction: () {
        if (!mounted) return;
        Leader.pushWithUri(context, uri);
      },
    );
  }

  Future<void> _initPermission() async {
    try {
      if (Platform.isAndroid && userSetting.saveMode != 1) {
        final info = await DeviceInfoPlugin().androidInfo;
        if (Constants.isGooglePlay && info.version.sdkInt >= 33) {
          return;
        }
        final Permission permission = info.version.sdkInt >= 33
            ? Permission.photos
            : Permission.storage;
        final status = await permission.status;
        if (!status.isGranted) {
          final result = await permission.request();
          if (!result.isGranted && mounted) {
            _showPermissionDenied();
          }
        }
      }
    } catch (_) {}
  }

  void _showPermissionDenied() {
    if (Prefer.getBool('storage_permission_denied') == true || !mounted) {
      return;
    }
    AppFeedback.showMessage(
      I18n.of(context).storage_permission_denied,
      context: context,
      actionLabel: I18n.of(context).dont_show_again,
      onAction: () {
        Prefer.setBool('storage_permission_denied', true);
      },
    );
  }

  bool get _canPopNow {
    if (!userSetting.isReturnAgainToExit) return true;
    final last = _lastBackPressedAt;
    if (last == null) return false;
    return DateTime.now().difference(last) <= const Duration(seconds: 2);
  }

  void _handlePopInvoked(bool didPop, Object? result) {
    userSetting.setAnimContainer(!userSetting.animContainer);
    if (didPop || !userSetting.isReturnAgainToExit) return;

    final now = DateTime.now();
    if (_lastBackPressedAt == null ||
        now.difference(_lastBackPressedAt!) > const Duration(seconds: 2)) {
      _backPressResetTimer?.cancel();
      setState(() {
        _lastBackPressedAt = now;
      });
      _backPressResetTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _lastBackPressedAt = null;
          });
        }
      });
      AppFeedback.showMessage(
        I18n.of(context).return_again_to_exit,
        context: context,
        duration: const Duration(seconds: 1),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_delegate.requiresAuthGate) {
      return Observer(
        builder: (context) {
          if (accountStore.now != null) {
            return _buildAdaptiveShell(context);
          }
          if (accountStore.feching) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return widget.unauthenticatedBuilder?.call(context) ?? LoginPage();
        },
      );
    }
    return _buildAdaptiveShell(context);
  }

  Widget _buildAdaptiveShell(BuildContext context) {
    final Widget shellBody = LayoutBuilder(
      builder: (context, constraints) {
        final MediaQueryData? mq = MediaQuery.maybeOf(context);
        final Size layoutSize = Size(
          constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : (mq?.size.width ?? AppFoldableSpec.fallback.viewportSize.width),
          constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : (mq?.size.height ??
                    AppFoldableSpec.fallback.viewportSize.height),
        );
        final AppWindowSizeClass sizeClass = windowSizeClassForWidth(
          layoutSize.width,
        );
        final AppFoldableSpec foldableSpec = AppFoldableSpec.resolve(
          layoutSize,
          mq?.displayFeatures ?? const [],
          mq?.padding ?? EdgeInsets.zero,
          Directionality.maybeOf(context) ?? TextDirection.ltr,
        );
        final bool isCompact = sizeClass == AppWindowSizeClass.compact;
        final bool isExtendedRail =
            sizeClass == AppWindowSizeClass.expanded &&
            foldableSpec.allowExtendedRail;
        final bool chromeShowsModeSwitcher =
            !isCompact || widget.showCompactTopSwitcher;

        return Observer(
          builder: (context) {
            final bool isFullscreen = fullScreenStore.fullscreen;
            final bool showRail = !isCompact && !isFullscreen;
            final bool showNavBar = isCompact && !isFullscreen;
            final bool showTopModeBar =
                isCompact &&
                _selectedIndex < 4 &&
                !isFullscreen &&
                widget.showCompactTopSwitcher;
            final bool isRtl =
                Directionality.maybeOf(context) == TextDirection.rtl;
            final EdgeInsets outerPadding =
                MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
            final double outerBottom = outerPadding.bottom;
            final double contentStartOffset = (showRail && !isRtl)
                ? outerPadding.left + (isExtendedRail ? 221.0 : 81.0)
                : 0.0;
            final bool reducedMotion = AppMotion.isReducedMotion(context);
            if (showTopModeBar) {
              _topModeBarPresent = true;
            } else if (reducedMotion) {
              _topModeBarPresent = false;
            }
            final bool removeTopPadding =
                showTopModeBar || _topModeBarPresent;
            final ContentMode mode = _modeController.value;
            final Widget indexedContent = _buildLazyIndexedStack(
              context,
              mode,
            );

            return MainShellScope(
              sizeClass: sizeClass,
              foldableSpec: foldableSpec,
              chromeShowsModeSwitcher: chromeShowsModeSwitcher,
              contentStartOffset: contentStartOffset,
              child: Scaffold(
                // Invariant element ancestry: Observer -> MainShellScope ->
                // Scaffold -> Row -> Expanded -> Column -> Expanded ->
                // MediaQuery.removePadding -> Stack -> IndexedStack
                // NEVER changes depth across breakpoints, tabs, or fullscreen,
                // eliminating live fold/unfold state loss & reparenting crashes.
                body: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _AnimatedChromeReveal(
                      visible: showRail,
                      axis: Axis.horizontal,
                      alignment: AlignmentDirectional.centerStart,
                      builder: (railContext) {
                        final MediaQueryData? railMq =
                            MediaQuery.maybeOf(railContext);
                        final Widget railRow = Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _buildNavigationRail(
                            railContext,
                            extended: isExtendedRail,
                          ),
                        );
                        if (railMq == null) {
                          return railRow;
                        }
                        return MediaQuery(
                          data: railMq.copyWith(
                            padding: railMq.padding.copyWith(
                              bottom: outerBottom,
                            ),
                          ),
                          child: railRow,
                        );
                      },
                    ),
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          _AnimatedChromeReveal(
                            visible: showTopModeBar,
                            axis: Axis.vertical,
                            alignment: Alignment.bottomCenter,
                            onDismissed: () {
                              if (mounted && _topModeBarPresent) {
                                setState(() {
                                  _topModeBarPresent = false;
                                });
                              }
                            },
                            builder: (_) => _CompactModeBar(
                              controller: _modeController,
                              showDivider:
                                  _selectedIndex != 1 && _selectedIndex != 2,
                            ),
                          ),
                          Expanded(
                            child: MediaQuery.removePadding(
                              context: context,
                              removeTop: removeTopPadding,
                              removeBottom: showNavBar,
                              removeLeft: showRail && !isRtl,
                              removeRight: showRail && isRtl,
                              child: Stack(
                                children: <Widget>[
                                  indexedContent,
                                  Positioned(
                                    bottom: outerBottom + 16,
                                    right: outerPadding.right + 16,
                                    child: AnimatedToggleFullscreenFAB(
                                      isFullscreen: isFullscreen,
                                      toggleFullscreen: _toggleFullscreen,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                bottomNavigationBar: _AnimatedChromeReveal(
                  visible: showNavBar,
                  axis: Axis.vertical,
                  alignment: Alignment.topCenter,
                  builder: (barContext) => _buildNavigationBar(barContext),
                ),
              ),
            );
          },
        );
      },
    );

    if (_delegate.enableDoubleBackToExit) {
      return Observer(
        builder: (context) {
          return PopScope(
            canPop: _canPopNow,
            onPopInvokedWithResult: _handlePopInvoked,
            child: shellBody,
          );
        },
      );
    }

    return shellBody;
  }

  Widget _buildLazyIndexedStack(BuildContext context, ContentMode mode) {
    final int activeSlot = _slotIndexFor(mode, _selectedIndex);
    _builtSlots[activeSlot] ??= _createSlotWidget(context, activeSlot);

    return Md3FadeThroughIndexedStack(
      index: activeSlot,
      children: List<Widget>.generate(
        _totalSlots,
        (int i) => _builtSlots[i] ?? const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildNavigationBar(BuildContext context) {
    final l10n = I18n.of(context);
    return NavigationBar(
      selectedIndex: _selectedIndex,
      onDestinationSelected: _onDestinationSelected,
      destinations: <NavigationDestination>[
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home),
          label: l10n.home,
        ),
        NavigationDestination(
          icon: const Icon(Icons.leaderboard_outlined),
          selectedIcon: const Icon(Icons.leaderboard),
          label: l10n.rank,
        ),
        NavigationDestination(
          icon: const Icon(Icons.favorite_outline),
          selectedIcon: const Icon(Icons.favorite),
          label: l10n.quick_view,
        ),
        NavigationDestination(
          icon: const Icon(Icons.search_outlined),
          selectedIcon: const Icon(Icons.search),
          label: l10n.search,
        ),
        NavigationDestination(
          icon: const Icon(Icons.person_outline),
          selectedIcon: const Icon(Icons.person),
          label: l10n.more,
        ),
      ],
    );
  }

  List<Widget> _buildNavigationRail(
    BuildContext context, {
    required bool extended,
  }) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);

    return <Widget>[
      NavigationRail(
        extended: extended,
        minWidth: 80,
        minExtendedWidth: 220,
        // NavigationRail asserts labelType must be none when extended is true,
        // overriding navigationRailTheme.labelType cleanly.
        labelType: extended
            ? NavigationRailLabelType.none
            : NavigationRailLabelType.all,
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onDestinationSelected,
        leading: Padding(
          padding: EdgeInsets.fromLTRB(
            extended ? tokens.spacingMd : tokens.spacingXs,
            tokens.spacingMd,
            extended ? tokens.spacingMd : tokens.spacingXs,
            tokens.spacingLg,
          ),
          child: AnimatedSwitcher(
            duration: AppMotion.resolve(context, AppMotion.short4),
            switchInCurve: AppMotion.emphasizedDecelerate,
            switchOutCurve: AppMotion.emphasizedAccelerate,
            child: extended
                ? SizedBox(
                    key: const ValueKey<String>('rail-mode-expanded'),
                    width: 196,
                    child: ContentModeSwitcher(
                      controller: _modeController,
                      layout: ContentModeSwitcherLayout.expanded,
                    ),
                  )
                : ContentModeSwitcher(
                    key: const ValueKey<String>('rail-mode-icon'),
                    controller: _modeController,
                    layout: ContentModeSwitcherLayout.iconOnly,
                  ),
          ),
        ),
        trailing: Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(
                top: tokens.spacingMd,
                bottom: tokens.spacingMd,
              ),
              child: _buildRailAvatar(context),
            ),
          ),
        ),
        destinations: <NavigationRailDestination>[
          NavigationRailDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: Text(l10n.home),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.leaderboard_outlined),
            selectedIcon: const Icon(Icons.leaderboard),
            label: Text(l10n.rank),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.favorite_outline),
            selectedIcon: const Icon(Icons.favorite),
            label: Text(l10n.quick_view),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.search_outlined),
            selectedIcon: const Icon(Icons.search),
            label: Text(l10n.search),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: Text(l10n.more),
          ),
        ],
      ),
      const VerticalDivider(thickness: 1, width: 1),
    ];
  }

  Widget _buildRailAvatar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Observer(
      builder: (context) {
        final account = accountStore.now;
        if (account == null) {
          return const SizedBox.shrink();
        }
        return Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: colorScheme.primary, width: 2),
          ),
          child: SizedBox(
            width: 40,
            height: 40,
            child: PainterAvatar(
              url: account.userImage,
              id: int.tryParse(account.userId) ?? 0,
            ),
          ),
        );
      },
    );
  }
}

/// Smoothly reveals/collapses shell navigation chrome (`NavigationRail`,
/// `NavigationBar`, `_CompactModeBar`) with MD3 Baseline motion while
/// unmounting inactive chrome once dismissed.
class _AnimatedChromeReveal extends StatefulWidget {
  const _AnimatedChromeReveal({
    required this.visible,
    required this.axis,
    required this.alignment,
    required this.builder,
    this.onDismissed,
  });

  final bool visible;
  final Axis axis;
  final AlignmentGeometry alignment;
  final WidgetBuilder builder;
  final VoidCallback? onDismissed;

  @override
  State<_AnimatedChromeReveal> createState() => _AnimatedChromeRevealState();
}

class _AnimatedChromeRevealState extends State<_AnimatedChromeReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: AppMotion.medium1,
      reverseDuration: AppMotion.short4,
      vsync: this,
      value: widget.visible ? 1.0 : 0.0,
    );
    _controller.addStatusListener(_handleStatusChanged);
    _curved = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.emphasizedDecelerate,
      reverseCurve: AppMotion.emphasizedAccelerate,
    );
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !widget.visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.visible || !_controller.isDismissed) {
          return;
        }
        setState(() {});
        widget.onDismissed?.call();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = AppMotion.resolve(context, AppMotion.medium1);
    _controller.reverseDuration = AppMotion.resolve(context, AppMotion.short4);
    if (!widget.visible &&
        _controller.reverseDuration == Duration.zero &&
        !_controller.isDismissed) {
      _controller.value = 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedChromeReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) {
      if (widget.visible) {
        if (_controller.duration == Duration.zero) {
          _controller.value = 1.0;
        } else {
          _controller.forward();
        }
      } else {
        if (_controller.reverseDuration == Duration.zero ||
            _controller.isDismissed) {
          _controller.value = 0.0;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !widget.visible && _controller.isDismissed) {
              widget.onDismissed?.call();
            }
          });
        } else {
          _controller.reverse();
        }
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool shouldMount = widget.visible || !_controller.isDismissed;
    final Widget? builtChild = shouldMount ? widget.builder(context) : null;
    return AnimatedBuilder(
      animation: _controller,
      child: builtChild,
      builder: (context, cachedChild) {
        if ((!widget.visible && _controller.isDismissed) ||
            cachedChild == null) {
          return const SizedBox.shrink();
        }
        final double factor = _curved.value.clamp(0.0, 1.0);
        return ClipRect(
          child: Align(
            alignment: widget.alignment,
            widthFactor: widget.axis == Axis.horizontal ? factor : null,
            heightFactor: widget.axis == Axis.vertical ? factor : null,
            child: Opacity(
              opacity: factor,
              child: IgnorePointer(
                ignoring: !widget.visible,
                child: cachedChild,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Slim MD3 top bar displaying [ContentModeSwitcher] in Compact (`< 600dp`)
/// mode on Tabs 0–3 without colliding with child pages' secondary [TabBar]s.
class _CompactModeBar extends StatelessWidget {
  const _CompactModeBar({
    required this.controller,
    this.showDivider = true,
  });

  final ContentModeController controller;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);

    return Material(
      color: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: tokens.spacingLg),
              child: Center(
                child: ContentModeSwitcher(
                  controller: controller,
                  layout: ContentModeSwitcherLayout.compact,
                ),
              ),
            ),
            if (showDivider)
              Divider(height: 1, thickness: 1, color: colorScheme.outlineVariant),
          ],
        ),
      ),
    );
  }
}

/// Floating action button that slides in during fullscreen mode to allow
/// exiting fullscreen cleanly on all platforms.
class AnimatedToggleFullscreenFAB extends StatefulWidget {
  const AnimatedToggleFullscreenFAB({
    super.key,
    required this.isFullscreen,
    required this.toggleFullscreen,
  });

  final bool isFullscreen;
  final VoidCallback toggleFullscreen;

  @override
  State<AnimatedToggleFullscreenFAB> createState() =>
      _AnimatedToggleFullscreenFABState();
}

class _AnimatedToggleFullscreenFABState
    extends State<AnimatedToggleFullscreenFAB>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _offsetAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: AppMotion.medium2,
      reverseDuration: AppMotion.short4,
      vsync: this,
      value: widget.isFullscreen ? 1.0 : 0.0,
    );
    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0.0, 2.0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: AppMotion.emphasizedDecelerate,
        reverseCurve: AppMotion.emphasizedAccelerate,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = AppMotion.resolve(context, AppMotion.medium2);
    _controller.reverseDuration = AppMotion.resolve(context, AppMotion.short4);
  }

  @override
  void didUpdateWidget(covariant AnimatedToggleFullscreenFAB oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFullscreen != widget.isFullscreen) {
      if (widget.isFullscreen) {
        if (_controller.duration == Duration.zero) {
          _controller.value = 1.0;
        } else {
          _controller.forward();
        }
      } else {
        if (_controller.reverseDuration == Duration.zero) {
          _controller.value = 0.0;
        } else {
          _controller.reverse();
        }
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        if (!widget.isFullscreen && _controller.isDismissed) {
          return const SizedBox.shrink();
        }
        return SlideTransition(position: _offsetAnimation, child: child);
      },
      child: FloatingActionButton.small(
        heroTag: null,
        onPressed: widget.toggleFullscreen,
        child: const Icon(Icons.close_fullscreen),
      ),
    );
  }
}
