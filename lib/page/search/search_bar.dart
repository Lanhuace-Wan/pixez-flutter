import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';

/// Canonical MD3 Baseline vertical fade-through route transition for opening
/// search and suggestion views, collapsing cleanly under reduced motion.
Route<T> buildSearchTransitionRoute<T>(
  BuildContext context,
  WidgetBuilder builder,
) {
  final bool reducedMotion = AppMotion.isReducedMotion(context);
  return PageRouteBuilder<T>(
    transitionDuration: AppMotion.resolve(context, AppMotion.medium2),
    reverseTransitionDuration: AppMotion.resolve(context, AppMotion.short4),
    pageBuilder: (routeContext, animation, secondaryAnimation) =>
        builder(routeContext),
    transitionsBuilder: (routeContext, animation, secondaryAnimation, child) {
      if (reducedMotion || AppMotion.isReducedMotion(routeContext)) {
        return child;
      }
      return _SearchRouteTransition(animation: animation, child: child);
    },
  );
}

class _SearchRouteTransition extends StatefulWidget {
  const _SearchRouteTransition({
    required this.animation,
    required this.child,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  State<_SearchRouteTransition> createState() => _SearchRouteTransitionState();
}

class _SearchRouteTransitionState extends State<_SearchRouteTransition> {
  late CurvedAnimation _curved;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _initAnimations();
  }

  void _initAnimations() {
    _curved = CurvedAnimation(
      parent: widget.animation,
      curve: AppMotion.emphasizedDecelerate,
      reverseCurve: AppMotion.emphasizedAccelerate,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(_curved);
  }

  @override
  void didUpdateWidget(covariant _SearchRouteTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _curved.dispose();
      _initAnimations();
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curved,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

class SearchBar extends StatelessWidget {
  final VoidCallback? onSaucenao;
  final VoidCallback? onTap;
  final String? hintText;

  const SearchBar({
    Key? key,
    this.onSaucenao,
    this.onTap,
    this.hintText,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tokens = AppTokens.of(context);

    void openSearch() {
      if (onTap != null) {
        onTap!();
        return;
      }
      Navigator.push(
        context,
        buildSearchTransitionRoute(
          context,
          (_) => const SearchSuggestionPage(),
        ),
      );
    }

    return AppReadableContainer(
      maxWidth: 720,
      padding: EdgeInsets.symmetric(
        vertical: tokens.spacingSm,
        horizontal: tokens.spacingLg,
      ),
      child: Material(
        color: colorScheme.surfaceContainerHigh,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: openSearch,
          child: SizedBox(
            height: 52,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(width: tokens.spacingMd),
                Icon(
                  Icons.search,
                  color: colorScheme.onSurfaceVariant,
                ),
                SizedBox(width: tokens.spacingMd),
                Expanded(
                  child: Text(
                    hintText ?? I18n.of(context).search_word_hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (onSaucenao != null)
                  IconButton(
                    icon: Icon(
                      Icons.image_search_outlined,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    tooltip: 'SauceNAO',
                    onPressed: onSaucenao,
                  ),
                SizedBox(width: tokens.spacingXs),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
