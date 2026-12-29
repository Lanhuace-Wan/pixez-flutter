import unittest

from check_button_semantics import is_excluded_path, scan_text


class CheckButtonSemanticsTest(unittest.TestCase):
    def test_flags_raw_icon_button_and_fab_outside_wrappers(self):
        sample = """
import 'package:material_ui/material_ui.dart';
Widget build() {
  return Column(children: [
    IconButton(icon: Icon(Icons.add), onPressed: () {}),
    IconButton.filledTonal(icon: Icon(Icons.edit), onPressed: () {}),
    FloatingActionButton(onPressed: () {}, child: Icon(Icons.save)),
    FloatingActionButton.extended(onPressed: () {}, label: Text('OK')),
    // IconButton(icon: Icon(Icons.close), onPressed: () {}),
    /* FloatingActionButton(onPressed: () {}) */
  ]);
}
"""
        violations = scan_text("lib/page/sample_page.dart", sample)
        self.assertEqual(len(violations), 4)
        self.assertEqual(
            [v.kind for v in violations],
            [
                "raw IconButton",
                "raw IconButton.filledTonal",
                "raw FloatingActionButton",
                "raw FloatingActionButton.extended",
            ],
        )

    def test_allows_raw_buttons_inside_shared_wrappers(self):
        sample = """
Widget build() {
  return IconButton(icon: const Icon(Icons.add), onPressed: () {});
}
"""
        self.assertEqual(scan_text("lib/component/pixez_icon_button.dart", sample), [])
        self.assertEqual(scan_text("lib/fluent/component/pixez_icon_button.dart", sample), [])
        self.assertEqual(scan_text("lib/fluent/component/pixez_button.dart", sample), [])

    def test_flags_empty_semantic_label(self):
        sample = """
Widget build() {
  return PixEzIconButton(
    icon: const Icon(Icons.add),
    semanticLabel: '',
    onPressed: () {},
  );
}
"""
        violations = scan_text("lib/page/sample_page.dart", sample)
        self.assertEqual(len(violations), 1)
        self.assertEqual(violations[0].kind, "empty semanticLabel")

    def test_ignores_icon_button_style_from_and_excludes_generated(self):
        sample = """
final style = IconButton.styleFrom(minimumSize: const Size(48, 48));
"""
        self.assertEqual(scan_text("lib/page/sample_page.dart", sample), [])
        self.assertTrue(is_excluded_path("lib/src/generated/i18n/app_localizations.dart"))
        self.assertTrue(is_excluded_path("lib/models/illust.g.dart"))
        self.assertFalse(is_excluded_path("lib/page/zoom/photo_zoom_page.dart"))


if __name__ == "__main__":
    unittest.main()
