import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/detail_jump_button.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_detail_overflow_menu.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/user/user_store.dart';

/// Shared overlay top bar for both vertical (`IllustVerticalPage`) and
/// two-pane (`IllustRowPage`) illustration detail layouts.
///
/// Renders a top-down [LinearGradient] scrim modeled on `PhotoZoomPage` behind
/// MD3 `IconButton.filledTonal` controls so navigation and actions remain
/// legible over bright or dark artwork in light, dark, and AMOLED themes.
class IllustDetailTopBar extends StatelessWidget {
  final int illustId;
  final Illusts? illusts;
  final IllustStore illustStore;
  final UserStore? userStore;
  final GlobalKey? detailAnchorKey;
  final ScrollController? scrollController;
  final VoidCallback? onMultiChoiceSave;

  const IllustDetailTopBar({
    super.key,
    required this.illustId,
    required this.illusts,
    required this.illustStore,
    this.userStore,
    this.detailAnchorKey,
    this.scrollController,
    this.onMultiChoiceSave,
  });

  @override
  Widget build(BuildContext context) {
    final scrimColor = Theme.of(context).colorScheme.scrim;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    scrimColor.withValues(alpha: 0.56),
                    scrimColor.withValues(alpha: 0.24),
                    scrimColor.withValues(alpha: 0.0),
                  ],
                  stops: const [0.0, 0.7, 1.0],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const CommonBackArea(filledTonal: true),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (detailAnchorKey != null && scrollController != null)
                      DetailJumpButton(
                        anchorKey: detailAnchorKey!,
                        scrollController: scrollController!,
                        filledTonal: true,
                      ),
                    IllustDetailOverflowMenu(
                      illustId: illustId,
                      illusts: illusts,
                      illustStore: illustStore,
                      userStore: userStore,
                      filledTonal: true,
                      onMultiChoiceSave: onMultiChoiceSave,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
