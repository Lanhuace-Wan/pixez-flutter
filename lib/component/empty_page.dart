import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/i18n.dart';

@Deprecated('Use AppEmptyView instead.')
class EmptyPage extends StatelessWidget {
  const EmptyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    return AppEmptyView(
      title: l10n.state_empty_title,
      message: l10n.state_empty_message,
    );
  }
}
