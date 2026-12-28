import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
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

  @override
  void initState() {
    super.initState();
    _showAI = widget.showAI;
  }

  Future<void> _changeShowAI(bool value) async {
    if (_isUpdating) return;
    setState(() {
      _isUpdating = true;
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
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).ai_work_display_settings),
      ),
      body: Column(
        children: [
          if (_isUpdating) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              children: [
                ListTile(
                  enabled: !_isUpdating,
                  title: Text(I18n.of(context).show),
                  trailing: !_showAI ? null : const Icon(Icons.check),
                  onTap: _isUpdating
                      ? null
                      : () {
                          if (!_showAI) {
                            _changeShowAI(true);
                          }
                        },
                ),
                ListTile(
                  enabled: !_isUpdating,
                  title: Text(I18n.of(context).partially_hidden),
                  trailing: _showAI ? null : const Icon(Icons.check),
                  onTap: _isUpdating
                      ? null
                      : () {
                          if (_showAI) {
                            _changeShowAI(false);
                          }
                        },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
