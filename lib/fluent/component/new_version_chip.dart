
import 'package:fluent_ui/fluent_ui.dart';

class NewVersionChip extends StatelessWidget {
  /// Accessible dark red background achieving 6.75:1 contrast against white text
  /// per WCAG 2.2 SC 1.4.3.
  static const Color accessibleBackgroundColor = Color(0xFFB71C1C);

  const NewVersionChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
      decoration: const BoxDecoration(
        color: accessibleBackgroundColor,
        borderRadius: BorderRadius.all(Radius.circular(24.0)),
      ),
      child: const Text(
        "New",
        style: TextStyle(color: Colors.white, fontSize: 12.0),
      ),
    );
  }
}
