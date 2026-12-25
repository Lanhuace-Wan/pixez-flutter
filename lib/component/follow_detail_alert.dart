import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/network/api_client.dart';

class FollowDetailAlert extends StatefulHookConsumerWidget {
  final int id;
  final Function(bool follow, String restrict) onConfirm;
  const FollowDetailAlert({
    super.key,
    required this.id,
    required this.onConfirm,
  });

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _State();
}

class _State extends ConsumerState<FollowDetailAlert> {
  late final id = widget.id;
  bool _isFollowed = false;
  String _restrict = 'private';
  bool _isLoading = false;
  @override
  void initState() {
    super.initState();
    _init();
  }

  _init() async {
    try {
      setState(() {
        _isLoading = true;
      });
      final followDetail = await apiClient.getUserFollowDetail(id);
      if (mounted) {
        setState(() {
          _isFollowed = followDetail.isFollowed;
          _restrict = followDetail.restrict.isNotEmpty
              ? followDetail.restrict
              : 'private';
          _isLoading = false;
        });
      }
    } catch (e) {
      print(e);
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28.0),
      ),
      content: _isLoading
          ? const SizedBox(
              height: 100,
              child: Center(child: CircularProgressIndicator()),
            )
          : SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _restrict == 'private',
              title: Text(I18n.of(context).quietly_follow),
              onChanged: (value) {
                setState(() {
                  _restrict = value ? 'private' : 'public';
                });
              },
            ),
      actions: _isLoading
          ? null
          : [
              if (_isFollowed)
                TextButton(
                  onPressed: () {
                    widget.onConfirm(false, _restrict);
                    Navigator.of(context).pop();
                  },
                  child: Text(I18n.of(context).cancel_follow),
                ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: Text(I18n.of(context).cancel),
              ),
              _rightButton(),
            ],
    );
  }

  Widget _rightButton() {
    if (_isFollowed)
      return TextButton(
        onPressed: () {
          widget.onConfirm(true, _restrict);
          Navigator.of(context).pop();
        },
        child: Text(I18n.of(context).save),
      );
    else
      return TextButton(
        onPressed: () {
          widget.onConfirm(true, _restrict);
          Navigator.of(context).pop();
        },
        child: Text(I18n.of(context).start_follow),
      );
  }
}
