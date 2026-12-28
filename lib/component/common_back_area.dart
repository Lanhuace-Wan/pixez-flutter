import 'package:material_ui/material_ui.dart';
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
    final tooltip =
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
      message: tooltip,
      triggerMode: TooltipTriggerMode.manual,
      child: GestureDetector(
        onLongPress: () {
          setState(() {
            _isLongPress = true;
          });
          Leader.popUtilHome(context);
        },
        child: widget.filledTonal
            ? IconButton.filledTonal(
                style: buttonStyle,
                icon: icon,
                onPressed: onPressed,
              )
            : IconButton(
                style: buttonStyle,
                icon: icon,
                onPressed: onPressed,
              ),
      ),
    );
  }
}
