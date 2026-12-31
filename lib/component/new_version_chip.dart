import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_badge.dart';
import 'package:pixez/i18n.dart';

class NewVersionChip extends StatelessWidget {
  const NewVersionChip({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Md3Badge(
      label: I18n.of(context).new_badge,
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
      borderRadius: const BorderRadius.all(Radius.circular(24.0)),
      backgroundColor: colorScheme.error,
      foregroundColor: colorScheme.onError,
      borderColor: colorScheme.error,
    );
  }
}
