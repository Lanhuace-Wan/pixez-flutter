import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';

class PixezSearchBar extends StatefulWidget {
  final VoidCallback? onSaucenao;
  const PixezSearchBar({Key? key, this.onSaucenao}) : super(key: key);

  @override
  State<PixezSearchBar> createState() => _PixezSearchBarState();
}

class _PixezSearchBarState extends State<PixezSearchBar> {
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode(canRequestFocus: false);
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _openSearch(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const SearchSuggestionPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Semantics(
        label: I18n.of(context).search,
        container: true,
        child: SearchBar(
          focusNode: _focusNode,
          constraints: const BoxConstraints(minHeight: 56.0, maxHeight: 56.0),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          backgroundColor: WidgetStatePropertyAll(
            colorScheme.surfaceContainerHigh,
          ),
          elevation: const WidgetStatePropertyAll(0),
          hintText: I18n.of(context).search_word_hint,
          hintStyle: WidgetStatePropertyAll(
            theme.textTheme.bodyLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          leading: PixEzIconButton(
            semanticLabel: I18n.of(context).search,
            icon: const Icon(Icons.search),
            onPressed: () => _openSearch(context),
          ),
          trailing: [
            PixEzIconButton(
              semanticLabel: I18n.of(context).search_by_image,
              icon: const Icon(Icons.image_search),
              onPressed: () {
                widget.onSaucenao?.call();
              },
            ),
          ],
          onTap: () => _openSearch(context),
        ),
      ),
    );
  }
}
