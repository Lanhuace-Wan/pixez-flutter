import 'package:material_ui/material_ui.dart';

/// Material Design 3 modal bottom sheet theme shared by light and dark themes.
///
/// Follows https://m3.material.io/components/bottom-sheets/specs:
/// - 28dp top corner radius
/// - Anti-aliased corner clipping
/// - Native 32x4dp drag handle (48dp touch target)
/// - `surfaceContainerLow` tonal fill (provides clear separation over AMOLED black)
/// - 640dp maximum width on tablets and landscape displays
BottomSheetThemeData buildAppBottomSheetTheme(ColorScheme colorScheme) {
  return BottomSheetThemeData(
    showDragHandle: true,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    backgroundColor: colorScheme.surfaceContainerLow,
    constraints: const BoxConstraints(maxWidth: 640),
  );
}
