import 'package:fluent_ui/fluent_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/toaster.dart';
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
    await Leader.push(
      context,
      ReportItemsPage(onSubmit: onSubmit),
      icon: Icon(FluentIcons.report_document),
      title: Text(I18n.of(context).report),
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
      Toaster.showText(thanksMessage, severity: ToastSeverity.success);
    } catch (e) {
      if (mounted) {
        Toaster.showText(
          I18n.of(context).failed,
          severity: ToastSeverity.error,
        );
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
    final accentColor = FluentTheme.of(context).accentColor;
    return ScaffoldPage(
      header: PageHeader(title: Text(I18n.of(context).report)),
      content: Column(
        children: [
          Expanded(
            child: ListView.builder(
              itemBuilder: (context, index) {
                final title = items[index];
                final isSelected = index == _selectItem;
                return Container(
                  color: isSelected
                      ? accentColor.withValues(alpha: 0.2)
                      : Colors.transparent,
                  child: ListTile(
                    title: Text(title),
                    onPressed: _isSubmitting
                        ? null
                        : () {
                            setState(() {
                              _selectItem = index;
                            });
                          },
                  ),
                );
              },
              itemCount: items.length,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 16),
            child: FilledButton(
              onPressed: _isSubmitting ? null : _submit,
              child: _isSubmitting
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: Semantics(
                        label: I18n.of(context).footer_loading,
                        child: const ProgressRing(strokeWidth: 2),
                      ),
                    )
                  : Text(I18n.of(context).submit),
            ),
          ),
        ],
      ),
    );
  }
}
