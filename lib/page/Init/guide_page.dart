import 'dart:io';

import 'package:animations/animations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/Init/init_page.dart';
import 'package:pixez/page/about/languages.dart';
import 'package:pixez/page/network/network_page.dart';
import 'package:pixez/theme/app_tokens.dart';

class GuidePage extends StatefulWidget {
  const GuidePage({super.key});

  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  late final List<Widget> _pageList;
  int _index = 0;
  bool _isNext = true;

  @override
  void initState() {
    super.initState();
    _pageList = [const InitPage(), const NetworkPage()];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: PageTransitionSwitcher(
                duration: const Duration(milliseconds: 300),
                reverse: !_isNext,
                transitionBuilder:
                    (
                      Widget child,
                      Animation<double> animation,
                      Animation<double> secondaryAnimation,
                    ) {
                      return SharedAxisTransition(
                        animation: animation,
                        secondaryAnimation: secondaryAnimation,
                        transitionType: SharedAxisTransitionType.horizontal,
                        child: child,
                      );
                    },
                child: _pageList[_index],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: tokens.spacingLg,
                vertical: tokens.spacingMd,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  IgnorePointer(
                    ignoring: _index == 0,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 250),
                      opacity: _index == 0 ? 0 : 1,
                      child: TextButton(
                        onPressed: () {
                          final int backValue = _index - 1;
                          if (backValue == 1 || backValue == 0) {
                            setState(() {
                              _index = backValue;
                              _isNext = false;
                            });
                          }
                        },
                        child: Text(l10n.pre),
                      ),
                    ),
                  ),
                  FilledButton(
                    onPressed: () async {
                      final int nextValue = _index + 1;
                      if (nextValue == 1) {
                        await Prefer.setInt(
                          'language_num',
                          userSetting.languageNum,
                        );
                        final languageList = Languages.map(
                          (e) => e.language,
                        ).toList();
                        final safeIndex = userSetting.languageNum.clamp(
                          0,
                          languageList.length - 1,
                        );
                        ApiClient.Accept_Language = languageList[safeIndex];
                        apiClient.httpClient.options.headers[HttpHeaders
                                .acceptLanguageHeader] =
                            ApiClient.Accept_Language;
                        if (mounted) {
                          setState(() {
                            _index = nextValue;
                            _isNext = true;
                          });
                        }
                      } else if (nextValue == 2) {
                        await Prefer.setBool('guide_enable', false);
                        if (mounted) {
                          Leader.pushUntilHome(context);
                        }
                      }
                    },
                    child: Text(l10n.next),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
