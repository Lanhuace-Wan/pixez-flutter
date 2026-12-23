/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/fluent_leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/oauth_client.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/hello/setting/save_eval_page.dart';
import 'package:pixez/page/novel/search/novel_result_page.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/series/illust_series_page.dart';
import 'package:pixez/page/soup/soup_page.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/theme/md3_transitions.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher_string.dart';

class Leader {
  /// Optional test override for [Constants.isFluent] so Material routing paths
  /// can be unit-tested deterministically on Windows/Linux hosts.
  @visibleForTesting
  static bool? debugOverrideIsFluent;

  static bool get _isFluent => debugOverrideIsFluent ?? Constants.isFluent;

  /// Effective Fluent UI routing flag (honors [debugOverrideIsFluent] in tests).
  static bool get isFluent => _isFluent;

  static Route<T> buildRoute<T>(Widget widget) {
    if (widget is NovelViewerPage) {
      return Md3SharedAxisPageRoute<T>.novelReveal(
        builder: (context) => widget,
      );
    }
    return Md3SharedAxisPageRoute<T>.sharedAxisX(
      builder: (context) => widget,
    );
  }

  static Future<void> pushUntilHome(BuildContext context) async {
    if (_isFluent) {
      FluentLeader.pushUntilHome(context);
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      buildRoute<void>(const MainShell()),
      (route) => false,
    );
  }

  static popUtilHome(BuildContext context) {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  static Future<bool> pushWithUri(BuildContext context, Uri link) async {
    if (_isFluent) {
      FluentLeader.pushWithUri(context, link);
      return false;
    }
    // https://www.pixiv.net/novel/series/$id
    if (link.path.contains("novel") && link.path.contains("series")) {
      final id = int.tryParse(link.pathSegments.last);
      if (id != null) {
        Leader.push(context, NovelSeriesPage(id));
        return true;
      }
    }
    // https://www.pixiv.net/user/4004637/series/266067
    if (link.path.contains("series") && link.path.contains("user")) {
      final id = int.tryParse(link.pathSegments.last);
      if (id != null) {
        Leader.push(context, IllustSeriesPage(id: id));
        return true;
      }
    }
    if (link.host == "script" && link.scheme == "pixez") {
      Leader.push(
        context,
        SaveEvalPage(
          eval: link.queryParameters["code"] != null
              ? String.fromCharCodes(
                  base64Decode(link.queryParameters["code"]!),
                )
              : null,
        ),
      );
      return true;
    }
    if (link.host == "i.pximg.net") {
      final id = int.tryParse(
        link.pathSegments.last.split(".").first.split("_").first,
      );
      if (id != null) {
        Leader.push(context, IllustLightingPage(id: id));
        return true;
      }
    }
    if (link.host == "pixiv.me") {
      try {
        AppFeedback.showMessage("Pixiv me...", context: context);
        var dio = Dio();
        Response response = await dio.getUri(link);
        if (response.isRedirect == true) {
          Uri source = response.realUri;
          LPrinter.d("here we go pixiv me:" + source.toString());
          if (!context.mounted) return false;
          return await pushWithUri(context, source);
        }
      } catch (e) {
        try {
          launchUrlString(link.toString());
        } catch (e) {}
      }
      return true;
    }
    if (link.host.contains("pixivision.net")) {
      Leader.push(
        context,
        SoupPage(
          url: link.toString().replaceAll("pixez://", "https://"),
          spotlight: null,
        ),
      );
      return true;
    }
    if (link.scheme == "pixiv") {
      if (link.host.contains("account")) {
        try {
          AppFeedback.showMessage("working....", context: context);
          String code = link.queryParameters['code']!;
          LPrinter.d("here we go:" + code);
          Response response = await oAuthClient.code2Token(code);
          AccountResponse accountResponse = Account.fromJson(
            response.data,
          ).response;
          final user = accountResponse.user;
          AccountProvider accountProvider = new AccountProvider();
          await accountProvider.open();
          var accountPersist = AccountPersist(
            userId: user.id,
            userImage: user.profileImageUrls.px170x170,
            accessToken: accountResponse.accessToken,
            refreshToken: accountResponse.refreshToken,
            deviceToken: "",
            passWord: "no more",
            name: user.name,
            account: user.account,
            mailAddress: user.mailAddress,
            isPremium: user.isPremium ? 1 : 0,
            xRestrict: user.xRestrict,
            isMailAuthorized: user.isMailAuthorized ? 1 : 0,
          );
          await accountProvider.insert(accountPersist);
          await accountStore.fetch();
          AppFeedback.showMessage(
            "Login Success",
            context: context.mounted ? context : null,
          );
          if ((Platform.isIOS || Platform.isLinux) && context.mounted) {
            pushUntilHome(context);
          }
        } catch (e) {
          LPrinter.d(e);
          AppFeedback.showError(
            e.toString(),
            context: context.mounted ? context : null,
          );
        }
      } else if (link.host.contains("illusts") ||
          link.host.contains("user") ||
          link.host.contains("novel")) {
        return _parseUriContent(context, link);
      }
    } else if (link.scheme.contains("http")) {
      return _parseUriContent(context, link);
    } else if (link.scheme == "pixez") {
      return _parseUriContent(context, link);
    }
    return false;
  }

  static bool _parseUriContent(BuildContext context, Uri link) {
    if (link.host.contains('illusts')) {
      var idSource = link.pathSegments.last;
      try {
        int id = int.parse(idSource);
        Leader.push(context, IllustLightingPage(id: id), rootNavigator: true);
      } catch (e) {}
      return true;
    } else if (link.host.contains('user')) {
      var idSource = link.pathSegments.last;
      try {
        int id = int.parse(idSource);
        Leader.push(context, UsersPage(id: id), rootNavigator: true);
      } catch (e) {}
      return true;
    } else if (link.host.contains("novel")) {
      try {
        int id = int.parse(link.pathSegments.last);
        Leader.push(context, NovelViewerPage(id: id), rootNavigator: true);
        return true;
      } catch (e) {
        LPrinter.d(e);
      }
    } else if (link.host.contains('pixiv')) {
      if (link.path.contains("artworks")) {
        List<String> paths = link.pathSegments;
        int index = paths.indexOf("artworks");
        if (index != -1) {
          try {
            int id = int.parse(paths[index + 1]);
            Leader.push(
              context,
              IllustLightingPage(id: id),
              rootNavigator: true,
            );
            return true;
          } catch (e) {
            LPrinter.d(e);
          }
        }
      }
      if (link.path.contains("users")) {
        List<String> paths = link.pathSegments;
        int index = paths.indexOf("users");
        if (index != -1 && index + 1 < paths.length) {
          try {
            int id = int.parse(paths[index + 1]);
            final String? initialWorkType = link.path.contains('novels')
                ? 'novel'
                : link.path.contains('manga')
                ? 'manga'
                : null;
            Leader.push(
              context,
              UsersPage(id: id, initialWorkType: initialWorkType),
              rootNavigator: true,
            );
            return true;
          } catch (e) {
            print(e);
          }
        }
      }
      if (link.pathSegments.contains("tags")) {
        final List<String> paths = link.pathSegments;
        final int index = paths.indexOf("tags");
        if (index != -1 && index + 1 < paths.length) {
          final String tag = paths[index + 1];
          if (tag.isNotEmpty) {
            Leader.push(
              context,
              link.path.contains('novels')
                  ? NovelResultPage(word: tag)
                  : ResultPage(word: tag),
              rootNavigator: true,
            );
            return true;
          }
        }
      }
      if (link.queryParameters['illust_id'] != null) {
        try {
          var id = link.queryParameters['illust_id'];
          Leader.push(context, IllustLightingPage(id: int.parse(id!)));
          return true;
        } catch (e) {}
      }
      if (link.queryParameters['id'] != null) {
        if (link.pathSegments.length == 1 &&
            link.pathSegments[0] == "info.php") {
          try {
            AppFeedback.showMessage(
              "info.php not supported yet",
              context: context,
            );
            SharePlus.instance.share(
              ShareParams(
                text: link.toString(),
                sharePositionOrigin: Rect.zero,
              ),
            );
            return true;
          } catch (e) {}
        }
        try {
          var id = link.queryParameters['id'];
          if (!link.path.contains("novel")) {
            Leader.push(
              context,
              UsersPage(id: int.parse(id!)),
              rootNavigator: true,
            );
          } else {
            Leader.push(
              context,
              NovelViewerPage(id: int.parse(id!), novelStore: null),
              rootNavigator: true,
            );
          }
          return true;
        } catch (e) {}
      }
      if (link.pathSegments.length >= 2) {
        String i = link.pathSegments[link.pathSegments.length - 2];
        if (i == "i") {
          try {
            int id = int.parse(link.pathSegments[link.pathSegments.length - 1]);
            Leader.push(context, IllustLightingPage(id: id));
            return true;
          } catch (e) {}
        } else if (i == "u") {
          try {
            int id = int.parse(link.pathSegments[link.pathSegments.length - 1]);
            Leader.push(context, UsersPage(id: id), rootNavigator: true);
            return true;
          } catch (e) {}
        } else if (i == "tags") {
          try {
            String tag = link.pathSegments[link.pathSegments.length - 1];
            Leader.push(
              context,
              link.path.contains('novels')
                  ? NovelResultPage(word: tag)
                  : ResultPage(word: tag),
              rootNavigator: true,
            );
            return true;
          } catch (e) {}
        }
      }
    }
    return false;
  }

  static Future<dynamic> pushWithScaffold(
    context,
    Widget widget, {
    Widget? icon,
    Widget? title,
    bool rootNavigator = false,
  }) {
    if (_isFluent) {
      return FluentLeader.pushWithScaffold(
        context,
        widget,
        icon: icon,
        title: title,
      );
    }
    return Navigator.of(
      context,
      rootNavigator: rootNavigator,
    ).push(buildRoute<dynamic>(Scaffold(body: widget)));
  }

  static Future<dynamic> push(
    context,
    Widget widget, {
    Widget? icon,
    Widget? title,
    bool forceSkipWrap = false,
    bool rootNavigator = false,
  }) {
    if (_isFluent) {
      return FluentLeader.push(
        context,
        widget,
        icon: icon,
        title: title,
        forceSkipWrap: forceSkipWrap,
      );
    }
    return Navigator.of(
      context,
      rootNavigator: rootNavigator,
    ).push(buildRoute<dynamic>(widget));
  }

  /// Pushes [widget] with the MD3 shared-element (arc Hero flight) route.
  ///
  /// The background page stays still under a deepening scrim while any
  /// [Md3SharedElement] / [NullHero] with a matching tag flies along an arc
  /// (including circular avatars via [Md3SharedElement.circle] or half-size
  /// `closedRadius`/`openRadius`).
  /// Falls back to [push] under Fluent, E-Ink, or "no transition animations".
  static Future<dynamic> pushSharedElement(
    BuildContext context,
    Widget widget, {
    bool rootNavigator = false,
    RouteSettings? settings,
  }) {
    if (_isFluent || Md3MotionPolicy.isInstant(context)) {
      return push(context, widget, rootNavigator: rootNavigator);
    }
    return Navigator.of(
      context,
      rootNavigator: rootNavigator,
    ).push(
      Md3SharedElementPageRoute<dynamic>(
        builder: (_) => widget,
        settings: settings,
      ),
    );
  }

  /// Builds an Android 15/16 MD3 `SearchBar -> SearchView` expansion route
  /// (350ms `emphasizedDecelerate` / 250ms `emphasizedAccelerate`, top-anchored
  /// container reveal + subtle scrim, 150ms crossfade in reduced motion,
  /// [Duration.zero] in E-Ink).
  static Route<T> buildSearchViewRoute<T>(
    Widget widget, {
    RouteSettings? settings,
  }) {
    return Md3SearchExpandPageRoute<T>(
      builder: (_) => widget,
      settings: settings,
    );
  }

  /// Pushes [widget] (e.g. `SearchSuggestionPage`) using the MD3
  /// `SearchBar -> SearchView` container-expansion transition.
  static Future<T?> pushSearchView<T>(
    BuildContext context,
    Widget widget, {
    bool rootNavigator = false,
    RouteSettings? settings,
  }) async {
    if (_isFluent) {
      final dynamic result = await FluentLeader.push(context, widget);
      return result as T?;
    }
    return Navigator.of(
      context,
      rootNavigator: rootNavigator,
    ).push<T>(buildSearchViewRoute<T>(widget, settings: settings));
  }
}
