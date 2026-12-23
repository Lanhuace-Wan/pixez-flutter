import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

/// Canonical MD3 SearchBar -> SearchView route transition, delegating to
/// [Leader.buildSearchViewRoute] so E-Ink instant, reduced-motion crossfade,
/// and top-anchored SearchView container reveal stay unified.
Route<T> buildSearchTransitionRoute<T>(
  BuildContext context,
  WidgetBuilder builder,
) {
  return Leader.buildSearchViewRoute<T>(builder(context));
}

class SearchBar extends StatelessWidget {
  final VoidCallback? onSaucenao;
  final VoidCallback? onTap;
  final String? hintText;
  final Object? heroTag;

  const SearchBar({
    Key? key,
    this.onSaucenao,
    this.onTap,
    this.hintText,
    this.heroTag,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tokens = AppTokens.of(context);
    final isEInk = userSetting.isEInkMode;

    void openSearch() {
      HapticUtil.selectionClick();
      if (onTap != null) {
        onTap!();
        return;
      }
      Leader.pushSearchView(
        context,
        const SearchSuggestionPage(),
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
        shape: StadiumBorder(
          side: isEInk
              ? BorderSide(color: colorScheme.outline, width: 1)
              : BorderSide(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.35),
                ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: openSearch,
          child: SizedBox(
            height: 52,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(width: tokens.spacingLg),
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
