import 'package:pixez/er/toaster.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';

class ReportItemsPage extends StatefulWidget {
  final Future<void> Function() onSubmit;
  const ReportItemsPage({super.key, required this.onSubmit});

  @override
  State<ReportItemsPage> createState() => _ReportItemsPageState();
}

class Reporter {
  static Future<void> show(
    BuildContext context,
    Future<void> Function() onSubmit,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ReportItemsPage(onSubmit: onSubmit),
      ),
    );
  }
}

class _ReportItemsPageState extends State<ReportItemsPage> {
  final items = [
    "Sexual Content and Profanity",
    "Hate Speech",
    "Terrorist Content",
    "Dangerous Organizations and Movements",
    "Sensitive Events",
    "Bullying and Harassment",
    "Dangerous Products",
    "Marijuana",
    "Tobacco and Alcohol",
  ]; //政策合规问题，应该不需要翻译，或者说翻译有风险

  var _selectItem = 0;
  bool _isSubmitting = false;

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
    });
    try {
      await widget.onSubmit();
      if (!mounted) return;
      final thanksMessage = I18n.of(context).thanks_for_your_feedback;
      Navigator.of(context).pop();
      Toaster.showText(thanksMessage);
    } catch (e) {
      if (mounted) {
        Toaster.showText(I18n.of(context).failed);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(I18n.of(context).report)),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              itemBuilder: (context, index) {
                final title = items[index];
                final isSelected = index == _selectItem;
                return ListTile(
                  selected: isSelected,
                  selectedTileColor: colorScheme.secondaryContainer,
                  selectedColor: colorScheme.onSecondaryContainer,
                  enabled: !_isSubmitting,
                  leading: Icon(
                    isSelected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(title),
                  onTap: _isSubmitting
                      ? null
                      : () {
                          setState(() {
                            _selectItem = index;
                          });
                        },
                );
              },
              itemCount: items.length,
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 16.0,
                horizontal: 16.0,
              ),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(I18n.of(context).submit),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
