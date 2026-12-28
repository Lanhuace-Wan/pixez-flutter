import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/zoom/photo_zoom_page.dart';
import 'package:pixez/utils/motion_util.dart';

/// Shared Material Design 3 multi-page save modal bottom sheet used by both
/// vertical (`IllustVerticalPage`) and two-pane (`IllustRowPage`) layouts.
///
/// Inherits `buildAppBottomSheetTheme` (`surfaceContainerLow`, 28dp top corner
/// radius, drag handle, 640dp max width) and unifies `starAfterSave` handling.
Future<void> showIllustMultiChoiceSaveSheet({
  required BuildContext context,
  required Illusts illust,
  required IllustStore illustStore,
  void Function(Illusts illust, List<bool> selected)? onSaveChoice,
}) async {
  final selected = List<bool>.filled(illust.metaPages.length, false);
  final result = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      return _IllustMultiChoiceSaveSheetBody(
        illust: illust,
        illustStore: illustStore,
        selected: selected,
      );
    },
  );
  if (result == 'OK') {
    if (onSaveChoice != null) {
      onSaveChoice(illust, selected);
    } else {
      saveStore.saveChoiceImage(illust, selected);
    }
    if (userSetting.starAfterSave && illustStore.state == 0) {
      final success = await illustStore.star(
        restrict: userSetting.defaultPrivateLike ? 'private' : 'public',
      );
      if (success && userSetting.followAfterStar) {
        await illustStore.followAfterStar();
      }
    }
  }
}

class _IllustMultiChoiceSaveSheetBody extends StatefulWidget {
  final Illusts illust;
  final IllustStore illustStore;
  final List<bool> selected;

  const _IllustMultiChoiceSaveSheetBody({
    required this.illust,
    required this.illustStore,
    required this.selected,
  });

  @override
  State<_IllustMultiChoiceSaveSheetBody> createState() =>
      _IllustMultiChoiceSaveSheetBodyState();
}

class _IllustMultiChoiceSaveSheetBodyState
    extends State<_IllustMultiChoiceSaveSheetBody> {
  bool get _allSelected =>
      widget.selected.isNotEmpty && widget.selected.every((item) => item);

  void _toggleAll(bool? value) {
    final next = value ?? !_allSelected;
    setState(() {
      for (var i = 0; i < widget.selected.length; i++) {
        widget.selected[i] = next;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = I18n.of(context);
    final animDuration = MotionUtil.resolveDuration(
      context,
      const Duration(milliseconds: 150),
    );

    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Text(
                widget.illust.title,
                style: theme.textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: widget.illust.metaPages.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemBuilder: (context, index) {
                  final data = widget.illust.metaPages[index];
                  final isSelected = widget.selected[index];
                  return Material(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          widget.selected[index] = !widget.selected[index];
                        });
                      },
                      onLongPress: () {
                        Leader.push(
                          context,
                          PhotoZoomPage(
                            index: index,
                            illusts: widget.illust,
                            illustStore: widget.illustStore,
                          ),
                        );
                      },
                      child: AnimatedContainer(
                        duration: animDuration,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? colorScheme.primary
                                : colorScheme.outlineVariant,
                            width: isSelected ? 2.5 : 1.0,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              PixivImage(
                                data.imageUrls!.squareMedium,
                                fit: BoxFit.cover,
                                placeWidget: Center(
                                  child: Text(index.toString()),
                                ),
                              ),
                              if (isSelected)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: ColoredBox(
                                      color: colorScheme.primary.withValues(
                                        alpha: 0.18,
                                      ),
                                    ),
                                  ),
                                ),
                              if (isSelected)
                                Positioned(
                                  right: 6,
                                  bottom: 6,
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: colorScheme.primary,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.check,
                                      size: 16,
                                      color: colorScheme.onPrimary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            CheckboxListTile(
              value: _allSelected,
              onChanged: _toggleAll,
              activeColor: colorScheme.primary,
              checkColor: colorScheme.onPrimary,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(l10n.all),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                  ),
                  icon: const Icon(Icons.save_alt),
                  label: Text(l10n.save),
                  onPressed: () {
                    Navigator.of(context).pop('OK');
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
