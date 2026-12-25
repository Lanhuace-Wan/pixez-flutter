import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/follow_detail_alert.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/utils/haptic_util.dart';

class UserFollowButton extends StatefulWidget {
  final int id;
  final bool followed;
  final Future<Null> Function() onPressed;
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
  late Future<Null> Function() _onPressed;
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
    if (_followed != widget.followed) {
      setState(() {
        _followed = widget.followed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (_loading) {
      return Container(
        height: 32,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 1,
                )),
          ),
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colorScheme.secondary,
          ),
        ),
      );
    }
    if (_followed) {
      return OutlinedButton(
        onPressed: () {
          HapticUtil.light();
          setState(() {
            _loading = true;
          });
          _onPressed().then((value) {
            if (mounted) {
              setState(() {
                _loading = false;
              });
            }
          });
        },
        onLongPress: _longPressAction,
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.secondary,
          side: BorderSide(color: colorScheme.secondary),
          minimumSize: const Size(0, 32),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w400,
          ),
        ),
        child: Text(I18n.of(context).followed),
      );
    }
    return FilledButton(
      onPressed: () {
        HapticUtil.medium();
        _onPressed();
      },
      onLongPress: _longPressAction,
      style: FilledButton.styleFrom(
        backgroundColor: colorScheme.secondary,
        foregroundColor: colorScheme.onSecondary,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
      ),
      child: Text(I18n.of(context).follow),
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
