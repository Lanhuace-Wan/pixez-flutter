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

class GuidePage extends StatefulWidget {
  @override
  _GuidePageState createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  late List<Widget> _pageList;
  int index = 0;
  bool isNext = true;

  @override
  void initState() {
    _pageList = [InitPage(), NetworkPage()];
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final isFirstStep = index == 0;
    final isLastStep = index == _pageList.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    I18n.of(context).onboarding_step_progress(
                      index + 1,
                      _pageList.length,
                    ),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  LinearProgressIndicator(
                    value: (index + 1) / _pageList.length,
                    borderRadius: BorderRadius.circular(4.0),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageTransitionSwitcher(
                duration: const Duration(milliseconds: 300),
                reverse: !isNext,
                transitionBuilder: (
                  Widget child,
                  Animation<double> animation,
                  Animation<double> secondaryAnimation,
                ) {
                  return SharedAxisTransition(
                    child: child,
                    animation: animation,
                    secondaryAnimation: secondaryAnimation,
                    transitionType: SharedAxisTransitionType.horizontal,
                  );
                },
                child: _pageList[index],
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 15.0, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  IgnorePointer(
                    ignoring: isFirstStep,
                    child: ExcludeSemantics(
                      excluding: isFirstStep,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 300),
                        opacity: isFirstStep ? 0 : 1,
                        child: TextButton(
                          onPressed: () {
                            int backValue = index - 1;
                            if (backValue == 1 || backValue == 0) {
                              setState(() {
                                index = backValue;
                                isNext = false;
                              });
                            }
                          },
                          child: Text(I18n.of(context).back),
                        ),
                      ),
                    ),
                  ),
                  FilledButton(
                    onPressed: () async {
                      int nextValue = index + 1;
                      if (nextValue == 1) {
                        await Prefer.setInt(
                            'language_num', userSetting.languageNum);
                        //有可能用户啥都没选
                        final languageList =
                            Languages.map((e) => e.language).toList();
                        ApiClient.Accept_Language =
                            languageList[userSetting.languageNum];
                        apiClient.httpClient.options
                                .headers[HttpHeaders.acceptLanguageHeader] =
                            ApiClient.Accept_Language;
                        setState(() {
                          index = nextValue;
                          isNext = true;
                        });
                      } else if (nextValue == 2) {
                        await Prefer.setBool('guide_enable', false);
                        if (!mounted) return;
                        Leader.pushUntilHome(context);
                      }
                    },
                    child: Text(
                      isLastStep
                          ? I18n.of(context).finish
                          : I18n.of(context).next,
                    ),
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
