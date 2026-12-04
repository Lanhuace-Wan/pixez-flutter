import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/show_ai_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/theme/app_feedback.dart';

class UserShowAISetting extends StatefulWidget {
  final bool showAI;

  const UserShowAISetting({super.key, required this.showAI});

  @override
  State<UserShowAISetting> createState() => _UserShowAISettingState();
}

class _UserShowAISettingState extends State<UserShowAISetting> {
  late bool _showAI;

  @override
  void initState() {
    super.initState();
    _showAI = widget.showAI;
  }

  Future<void> _changeShowAI(bool value) async {
    final cancel = AppFeedback.showLoading();
    try {
      final Response response = await apiClient.postUserAIShowSettings(value);
      final showAIResponse = ShowAIResponse.fromJson(response.data);
      if (mounted) {
        setState(() {
          _showAI = showAIResponse.showAI;
        });
      }
    } catch (_) {
    } finally {
      cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.ai_work_display_settings)),
      body: ListView(
        children: [
          ListTile(
            title: Text(l10n.show),
            selected: _showAI,
            selectedTileColor: colorScheme.secondaryContainer,
            selectedColor: colorScheme.onSecondaryContainer,
            trailing: _showAI
                ? Icon(Icons.check, color: colorScheme.onSecondaryContainer)
                : null,
            onTap: () {
              if (!_showAI) {
                _changeShowAI(true);
              }
            },
          ),
          ListTile(
            title: Text(l10n.partially_hidden),
            selected: !_showAI,
            selectedTileColor: colorScheme.secondaryContainer,
            selectedColor: colorScheme.onSecondaryContainer,
            trailing: !_showAI
                ? Icon(Icons.check, color: colorScheme.onSecondaryContainer)
                : null,
            onTap: () {
              if (_showAI) {
                _changeShowAI(false);
              }
            },
          ),
        ],
      ),
    );
  }
}
