#!/usr/bin/env python3
"""Unit tests for tool/check_md3_colors.py."""

from __future__ import annotations

import json
import pathlib
import tempfile
import unittest

import check_md3_colors as lint


class CheckMd3ColorsTest(unittest.TestCase):
    def test_excludes_fluent_picker_generated_and_zoom_files(self) -> None:
        self.assertTrue(lint.is_excluded_path("lib/fluent/page/foo.dart"))
        self.assertTrue(lint.is_excluded_path("lib/component/picker/color_picker.dart"))
        self.assertTrue(lint.is_excluded_path("lib/page/zoom/photo_zoom_page.dart"))
        self.assertTrue(lint.is_excluded_path("lib/page/zoom/zoom_page.dart"))
        self.assertTrue(lint.is_excluded_path("lib/page/foo.g.dart"))
        self.assertTrue(lint.is_excluded_path("lib/page/foo.freezed.dart"))
        self.assertTrue(lint.is_excluded_path("lib/l10n/app_localizations.dart"))
        self.assertFalse(lint.is_excluded_path("lib/page/series/illust_series_page.dart"))
        self.assertFalse(lint.is_excluded_path("lib/component/md3_badge.dart"))

    def test_detects_colors_and_hex_literals(self) -> None:
        source = """
        final a = Colors.white;
        final b = Colors.grey[200];
        final c = const Color(0xFF123456);
        final d = Colors.transparent;
        final e = Theme.of(context).colorScheme.onPrimary;
        // Colors.black in a comment should be ignored
        /* Color(0xFF000000) in block comment */
        final f = Colors.black; // md3-color-allow: intentional scrim
        """
        violations, cs_refs = lint.scan_text("lib/page/sample.dart", source)
        self.assertEqual([v.match for v in violations], ["Colors.white", "Colors.grey", "Color(0xFF123456)"])
        self.assertEqual(cs_refs, 1)

    def test_strict_and_baseline_modes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            (root / "lib" / "page").mkdir(parents=True)
            (root / "lib" / "fluent").mkdir(parents=True)
            (root / "lib" / "component" / "picker").mkdir(parents=True)

            # Clean Material file
            (root / "lib" / "page" / "clean.dart").write_text(
                "final c = Theme.of(context).colorScheme.primary;\n",
                encoding="utf-8",
            )
            # Legacy file with 1 hardcoded literal
            (root / "lib" / "page" / "legacy.dart").write_text(
                "final c = Colors.blue;\n",
                encoding="utf-8",
            )
            # Excluded fluent & picker files with hardcoded literals
            (root / "lib" / "fluent" / "f.dart").write_text(
                "final c = Colors.red;\n",
                encoding="utf-8",
            )
            (root / "lib" / "component" / "picker" / "p.dart").write_text(
                "final c = Color(0xFFFF0000);\n",
                encoding="utf-8",
            )

            baseline = root / "baseline.json"
            baseline.write_text(
                json.dumps({"files": {"lib/page/legacy.dart": 1}}),
                encoding="utf-8",
            )

            # Baseline mode passes when counts match baseline
            self.assertEqual(
                lint.main(["--root", str(root), "--baseline", str(baseline)]),
                0,
            )

            # Strict mode on clean file passes
            self.assertEqual(
                lint.main(["--root", str(root), "--strict", "lib/page/clean.dart"]),
                0,
            )

            # Adding a hardcoded color to clean.dart fails baseline mode
            (root / "lib" / "page" / "clean.dart").write_text(
                "final c = Colors.white;\n",
                encoding="utf-8",
            )
            self.assertEqual(
                lint.main(["--root", str(root), "--baseline", str(baseline)]),
                1,
            )


if __name__ == "__main__":
    unittest.main()
