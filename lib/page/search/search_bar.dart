import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/theme/app_tokens.dart';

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
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const SearchSuggestionPage(),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: tokens.spacingSm,
        horizontal: tokens.spacingLg,
      ),
      child: Material(
        color: colorScheme.surfaceContainerHigh,
        shape: StadiumBorder(
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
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
