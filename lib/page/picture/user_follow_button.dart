import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/accessible_action_trigger.dart';
import 'package:pixez/component/follow_detail_alert.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/utils/haptic_util.dart';

class UserFollowButton extends StatefulWidget {
  final int id;
  final bool followed;
  final Future<void> Function() onPressed;
  final Function(bool follow, String restrict) onConfirm;
  const UserFollowButton(
      {super.key,
      required this.id,
      required this.followed,
      required this.onPressed,
      required this.onConfirm});

  @override
  State<UserFollowButton> createState() => _UserFollowButtonState();
}

class _UserFollowButtonState extends State<UserFollowButton> {
  late bool _followed;
  late Future<void> Function() _onPressed;
  bool _loading = false;
  @override
  void initState() {
    _followed = widget.followed;
    _onPressed = widget.onPressed;
    super.initState();
  }

  @override
  void didUpdateWidget(covariant UserFollowButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _onPressed = widget.onPressed;
    if (_followed != widget.followed) {
      setState(() {
        _followed = widget.followed;
      });
    }
  }

  Future<void> _handlePress() async {
    if (_followed) {
      HapticUtil.light();
    } else {
      HapticUtil.medium();
    }
    setState(() {
      _loading = true;
    });
    try {
      await _onPressed();
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final buttonStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(64, 40)),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16),
      ),
    );

    if (_loading) {
      return OutlinedButton(
        style: buttonStyle,
        onPressed: null,
        child: const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    final Widget followButton = _followed
        ? OutlinedButton(
            style: buttonStyle,
            onPressed: _handlePress,
            onLongPress: _longPressAction,
            child: Text(I18n.of(context).followed),
          )
        : FilledButton.tonal(
            style: buttonStyle,
            onPressed: _handlePress,
            onLongPress: _longPressAction,
            child: Text(I18n.of(context).follow),
          );

    return AccessibleActionTrigger(
      actionLabel: I18n.of(context).quietly_follow,
      onTrigger: _longPressAction,
      enableLongPress: false,
      showActionButton: true,
      actionButtonConstraints: const BoxConstraints(
        minWidth: 40,
        minHeight: 40,
      ),
      actionButtonDensity: VisualDensity.compact,
      actionButtonPadding: EdgeInsets.zero,
      child: followButton,
    );
  }

  _longPressAction() {
    HapticUtil.heavy();
    showDialog(
        context: context,
        builder: (context) {
          return FollowDetailAlert(
            id: widget.id,
            onConfirm: (follow, restrict) {
              widget.onConfirm(follow, restrict);
            },
          );
        });
  }
}
