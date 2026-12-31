import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/show_ai_response.dart';
import 'package:pixez/network/api_client.dart';

class UserShowAISetting extends StatefulWidget {
  final bool showAI;

  const UserShowAISetting({Key? key, required this.showAI}) : super(key: key);

  @override
  State<UserShowAISetting> createState() => _UserShowAISettingState();
}

class _UserShowAISettingState extends State<UserShowAISetting> {
  bool _showAI = false;
  bool _isUpdating = false;
  bool? _pendingValue;

  @override
  void initState() {
    super.initState();
    _showAI = widget.showAI;
  }

  Future<void> _changeShowAI(bool value) async {
    if (_isUpdating) return;
    setState(() {
      _isUpdating = true;
      _pendingValue = value;
    });
    try {
      final Response response = await apiClient.postUserAIShowSettings(value);
      final showAIResponse = ShowAIResponse.fromJson(response.data);
      if (mounted) {
        setState(() {
          _showAI = showAIResponse.showAI;
        });
      }
    } catch (e) {
      if (mounted) {
        Toaster.showAction(
          I18n.of(context).failed,
          actionLabel: I18n.of(context).retry,
          severity: ToastSeverity.error,
          onAction: () {
            if (mounted) {
              _changeShowAI(value);
            }
          },
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
          _pendingValue = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget buildTrailing({required bool isTargetOption, required bool isSelected}) {
      if (_isUpdating && _pendingValue == isTargetOption) {
        return SizedBox(
          width: 16,
          height: 16,
          child: Semantics(
            label: I18n.of(context).footer_loading,
            child: const ProgressRing(strokeWidth: 2),
          ),
        );
      }
      return isSelected ? Icon(FluentIcons.check_mark) : const SizedBox.shrink();
    }

    return ScaffoldPage.scrollable(
      header: PageHeader(
        title: Text(I18n.of(context).ai_work_display_settings),
      ),
      children: [
        ListTile(
          title: Text(I18n.of(context).show),
          trailing: buildTrailing(isTargetOption: true, isSelected: _showAI),
          onPressed: _isUpdating
              ? null
              : () {
                  if (!_showAI) {
                    _changeShowAI(true);
                  }
                },
        ),
        ListTile(
          title: Text(I18n.of(context).partially_hidden),
          trailing: buildTrailing(isTargetOption: false, isSelected: !_showAI),
          onPressed: _isUpdating
              ? null
              : () {
                  if (_showAI) {
                    _changeShowAI(false);
                  }
                },
        ),
      ],
    );
  }
}
