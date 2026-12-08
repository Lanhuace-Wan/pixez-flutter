import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/follow_detail_alert.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class UserFollowButton extends StatefulWidget {
  final int id;
  final bool followed;
  final Future<Null> Function() onPressed;
  final Function(bool follow, String restrict) onConfirm;
  const UserFollowButton({
    super.key,
    required this.id,
    required this.followed,
    required this.onPressed,
    required this.onConfirm,
  });

  @override
  State<UserFollowButton> createState() => _UserFollowButtonState();
}

class _UserFollowButtonState extends State<UserFollowButton> {
  late bool _followed;
  bool _loading = false;

  @override
  void initState() {
    _followed = widget.followed;
    super.initState();
  }

  @override
  void didUpdateWidget(covariant UserFollowButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_followed != widget.followed) {
      setState(() {
        _followed = widget.followed;
      });
    }
  }

  Future<void> _handlePress() async {
    if (_loading) return;
    if (_followed) {
      HapticUtil.light();
    } else {
      HapticUtil.medium();
    }
    setState(() {
      _loading = true;
    });
    try {
      await widget.onPressed();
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
    final colorScheme = Theme.of(context).colorScheme;
    final ButtonStyle compactStyle = const ButtonStyle(
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: WidgetStatePropertyAll<Size>(Size(72, 36)),
      padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 16),
      ),
    );

    if (_loading) {
      return FilledButton.tonal(
        style: compactStyle,
        onPressed: null,
        child: SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: colorScheme.onSecondaryContainer,
          ),
        ),
      );
    }

    if (_followed) {
      return FilledButton.tonal(
        style: compactStyle,
        onPressed: _handlePress,
        onLongPress: _longPressAction,
        child: Text(I18n.of(context).followed),
      );
    }

    return FilledButton(
      style: compactStyle,
      onPressed: _handlePress,
      onLongPress: _longPressAction,
      child: Text(I18n.of(context).follow),
    );
  }

  void _longPressAction() {
    HapticUtil.heavy();
    showDialog<void>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (context) {
        return FollowDetailAlert(
          id: widget.id,
          onConfirm: (follow, restrict) {
            widget.onConfirm(follow, restrict);
          },
        );
      },
    );
  }
}
