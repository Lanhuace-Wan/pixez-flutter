import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';

typedef FutureFunc = Future<dynamic> Function();

class ReportItemsPage extends StatefulWidget {
  final FutureFunc onSubmit;
  const ReportItemsPage({super.key, required this.onSubmit});

  @override
  State<ReportItemsPage> createState() => _ReportItemsPageState();
}

class Reporter {
  static Future<void> show(BuildContext context, FutureFunc onSubmit) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ReportItemsPage(onSubmit: onSubmit),
      ),
    );
  }
}

class _ReportItemsPageState extends State<ReportItemsPage> {
  final items = const [
    'Sexual Content and Profanity',
    'Hate Speech',
    'Terrorist Content',
    'Dangerous Organizations and Movements',
    'Sensitive Events',
    'Bullying and Harassment',
    'Dangerous Products',
    'Marijuana',
    'Tobacco and Alcohol',
  ]; //政策合规问题，应该不需要翻译，或者说翻译有风险

  int _selectItem = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.report)),
      body: ListView.builder(
        padding: EdgeInsets.symmetric(vertical: tokens.spacingSm),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final title = items[index];
          final isSelected = index == _selectItem;
          return ListTile(
            title: Text(title),
            selected: isSelected,
            selectedTileColor: colorScheme.secondaryContainer,
            selectedColor: colorScheme.onSecondaryContainer,
            trailing: isSelected
                ? Icon(Icons.check, color: colorScheme.onSecondaryContainer)
                : null,
            onTap: () {
              setState(() {
                _selectItem = index;
              });
            },
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(tokens.spacingLg),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
            ),
            onPressed: () async {
              final cancel = AppFeedback.showLoading();
              try {
                await widget.onSubmit();
              } finally {
                cancel();
              }
              if (context.mounted) {
                Navigator.of(context).pop();
              }
              AppFeedback.showMessage(I18n.ofContext().thanks_for_your_feedback);
            },
            child: Text(l10n.submit),
          ),
        ),
      ),
    );
  }
}
