import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

class CommonBackArea extends StatefulWidget {
  final bool filledTonal;

  const CommonBackArea({super.key, this.filledTonal = false});

  @override
  State<CommonBackArea> createState() => _CommonBackAreaState();
}

class _CommonBackAreaState extends State<CommonBackArea> {
  bool _isLongPress = false;

  @override
  Widget build(BuildContext context) {
    final semanticLabel =
        AppLocalizations.of(context)?.back ??
        MaterialLocalizations.of(context).backButtonTooltip;
    final icon = _isLongPress ? const Icon(Icons.home) : const BackButtonIcon();
    void onPressed() {
      Navigator.pop(context);
    }

    final buttonStyle = IconButton.styleFrom(
      minimumSize: const Size(48, 48),
      tapTargetSize: MaterialTapTargetSize.padded,
    );

    return Tooltip(
      message: semanticLabel,
      triggerMode: TooltipTriggerMode.manual,
      child: GestureDetector(
        onLongPress: () {
          setState(() {
            _isLongPress = true;
          });
          Leader.popUtilHome(context);
        },
        child: widget.filledTonal
            ? PixEzIconButton.filledTonal(
                style: buttonStyle,
                icon: icon,
                semanticLabel: semanticLabel,
                showTooltip: false,
                onPressed: onPressed,
              )
            : PixEzIconButton(
                style: buttonStyle,
                icon: icon,
                semanticLabel: semanticLabel,
                showTooltip: false,
                onPressed: onPressed,
              ),
      ),
    );
  }
}
