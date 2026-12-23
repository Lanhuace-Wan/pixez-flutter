import 'dart:io';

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
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_transitions.dart';

class GuidePage extends StatefulWidget {
  const GuidePage({super.key});

  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  static const int _totalSteps = 2;

  late final List<Widget> _pageList;
  int _index = 0;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _pageList = const <Widget>[InitPage(), NetworkPage()];
  }

  void _handleBack() {
    if (_submitting || _index <= 0) return;
    setState(() {
      _index = _index - 1;
    });
  }

  Future<void> _handleNext() async {
    if (_submitting) return;
    final int nextValue = _index + 1;
    setState(() {
      _submitting = true;
    });
    try {
      if (nextValue == 1) {
        await Prefer.setInt('language_num', userSetting.languageNum);
        final languageList = Languages.map((e) => e.language).toList();
        final safeIndex = userSetting.languageNum.clamp(
          0,
          languageList.length - 1,
        );
        ApiClient.Accept_Language = languageList[safeIndex];
        apiClient.httpClient.options.headers[HttpHeaders.acceptLanguageHeader] =
            ApiClient.Accept_Language;
        if (mounted) {
          setState(() {
            _index = nextValue;
          });
        }
      } else if (nextValue == _totalSteps) {
        await Prefer.setBool('guide_enable', false);
        if (mounted) {
          Leader.pushUntilHome(context);
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  Widget _buildStepIndicator(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final bool isInstant = Md3MotionPolicy.isInstant(context);
    final bool isEInk = userSetting.isEInkMode;
    final Duration dotDuration = isInstant
        ? Duration.zero
        : AppMotion.resolve(context, AppMotion.medium1);

    return AppReadableContainer(
      maxWidth: 560,
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingMd,
        tokens.spacingLg,
        tokens.spacingXs,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(_totalSteps, (int step) {
              final bool isActive = step == _index;
              final bool isCompleted = step < _index;
              final Color fillColor = isActive
                  ? colorScheme.primary
                  : isCompleted
                  ? colorScheme.primary.withValues(alpha: isEInk ? 1.0 : 0.45)
                  : colorScheme.surfaceContainerHighest;
              return Padding(
                padding: EdgeInsets.only(
                  right: step < _totalSteps - 1 ? tokens.spacingSm : 0.0,
                ),
                child: AnimatedContainer(
                  duration: dotDuration,
                  curve: AppMotion.emphasizedDecelerate,
                  width: isActive ? 28.0 : 10.0,
                  height: 6.0,
                  decoration: BoxDecoration(
                    color: fillColor,
                    borderRadius: BorderRadius.circular(tokens.radiusFull),
                    border: isEInk
                        ? Border.all(color: colorScheme.outline, width: 1.0)
                        : null,
                  ),
                ),
              );
            }),
          ),
          Text(
            '${_index + 1} / $_totalSteps',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActionBar(BuildContext context) {
    final l10n = I18n.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final bool isInstant = Md3MotionPolicy.isInstant(context);
    final bool isEInk = userSetting.isEInkMode;
    final bool isFirstStep = _index == 0;
    final bool isLastStep = _index == _totalSteps - 1;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: isEInk
                ? colorScheme.outlineVariant
                : colorScheme.outlineVariant.withValues(alpha: 0.45),
            width: 1.0,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: AppReadableContainer(
          maxWidth: 560,
          padding: EdgeInsets.symmetric(
            horizontal: tokens.spacingLg,
            vertical: tokens.spacingMd,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Semantics(
                hidden: isFirstStep,
                child: IgnorePointer(
                  ignoring: isFirstStep || _submitting,
                  child: AnimatedOpacity(
                    duration: isInstant ? Duration.zero : AppMotion.medium1,
                    curve: AppMotion.standard,
                    opacity: isFirstStep ? 0.0 : 1.0,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        minimumSize: const Size(88.0, 48.0),
                        padding: EdgeInsets.symmetric(
                          horizontal: tokens.spacingLg,
                          vertical: tokens.spacingMd,
                        ),
                      ),
                      onPressed: isFirstStep ? null : _handleBack,
                      icon: const Icon(Icons.arrow_back, size: 18.0),
                      label: Text(l10n.pre),
                    ),
                  ),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  minimumSize: const Size(112.0, 48.0),
                  padding: EdgeInsets.symmetric(
                    horizontal: tokens.spacingXl,
                    vertical: tokens.spacingMd,
                  ),
                ),
                onPressed: _submitting ? null : _handleNext,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      l10n.next,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.onPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: tokens.spacingSm),
                    Icon(
                      isLastStep ? Icons.check : Icons.arrow_forward,
                      size: 18.0,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget stepContent = MediaQuery.removePadding(
      context: context,
      removeTop: true,
      removeBottom: true,
      child: Md3FadeThroughIndexedStack(
        index: _index,
        duration: AppMotion.medium2,
        transitionFor: (int from, int to) => to >= from
            ? Md3IndexedStackTransition.sharedAxisXForward
            : Md3IndexedStackTransition.sharedAxisXBackward,
        children: _pageList,
      ),
    );

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop && _index > 0) {
          _handleBack();
        }
      },
      child: Scaffold(
        body: Column(
          children: <Widget>[
            SafeArea(bottom: false, child: _buildStepIndicator(context)),
            Expanded(child: stepContent),
            _buildBottomActionBar(context),
          ],
        ),
      ),
    );
  }
}
