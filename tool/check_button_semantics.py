#!/usr/bin/env python3
"""Static accessibility check for icon and floating action buttons in PixEz Flutter.

Flags raw `IconButton` / `IconButton.*` and `FloatingActionButton` /
`FloatingActionButton.*` instantiations outside the shared wrapper files, as
well as empty `semanticLabel` string literals passed to shared wrappers.

Usage:
  python3 tool/check_button_semantics.py
  python3 tool/check_button_semantics.py lib/page/zoom/photo_zoom_page.dart ...
"""

from __future__ import annotations

import argparse
import pathlib
import re
import sys
from dataclasses import dataclass

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent

EXCLUDED_DIR_PREFIXES = (
    "lib/l10n/",
    "lib/generated/",
    "lib/src/generated/",
)

EXCLUDED_FILE_SUFFIXES = (
    ".g.dart",
    ".freezed.dart",
)

# Only these shared wrapper files may instantiate raw IconButton / FloatingActionButton.
ALLOWED_WRAPPER_FILES = {
    "lib/component/pixez_icon_button.dart",
    "lib/component/pixez_fab.dart",
    "lib/fluent/component/pixez_button.dart",
    "lib/fluent/component/pixez_icon_button.dart",
}

RAW_BUTTON_RE = re.compile(
    r"\b(?:IconButton(?:\.filledTonal|\.filled|\.outlined)?|"
    r"FloatingActionButton(?:\.extended|\.small|\.large)?)\s*\("
)

EMPTY_SEMANTIC_LABEL_RE = re.compile(
    r"\bsemanticLabel\s*:\s*(?:''|\"\"|'\s+'|\"\s+\")"
)


@dataclass(frozen=True)
class Violation:
    path: str
    line: int
    kind: str
    line_text: str


def is_excluded_path(rel_path: str) -> bool:
    normalized = rel_path.replace("\\", "/")
    if not normalized.endswith(".dart"):
        return True
    if any(normalized.startswith(prefix) for prefix in EXCLUDED_DIR_PREFIXES):
        return True
    if any(normalized.endswith(suffix) for suffix in EXCLUDED_FILE_SUFFIXES):
        return True
    return False


def _strip_comments(text: str) -> list[str]:
    """Return lines with /* ... */ and // comments stripped, preserving line numbers."""
    result: list[str] = []
    in_block = False
    for raw_line in text.splitlines():
        out = []
        i = 0
        n = len(raw_line)
        while i < n:
            if in_block:
                end = raw_line.find("*/", i)
                if end == -1:
                    break
                in_block = False
                i = end + 2
            else:
                if raw_line[i : i + 2] == "/*":
                    in_block = True
                    i += 2
                elif raw_line[i : i + 2] == "//":
                    break
                else:
                    out.append(raw_line[i])
                    i += 1
        result.append("".join(out))
    return result


def scan_text(rel_path: str, text: str) -> list[Violation]:
    normalized = rel_path.replace("\\", "/")
    violations: list[Violation] = []
    raw_lines = text.splitlines()
    code_lines = _strip_comments(text)

    for idx, code_line in enumerate(code_lines):
        line_no = idx + 1
        raw_line = raw_lines[idx].strip() if idx < len(raw_lines) else ""

        if normalized not in ALLOWED_WRAPPER_FILES:
            for match in RAW_BUTTON_RE.finditer(code_line):
                violations.append(
                    Violation(
                        path=normalized,
                        line=line_no,
                        kind=f"raw {match.group(0).rstrip('(').strip()}",
                        line_text=raw_line,
                    )
                )

        if EMPTY_SEMANTIC_LABEL_RE.search(code_line):
            violations.append(
                Violation(
                    path=normalized,
                    line=line_no,
                    kind="empty semanticLabel",
                    line_text=raw_line,
                )
            )

    return violations


def collect_dart_files(paths: list[str], root: pathlib.Path = REPO_ROOT) -> list[pathlib.Path]:
    files: list[pathlib.Path] = []
    if not paths:
        lib_dir = root / "lib"
        if lib_dir.exists():
            files.extend(sorted(lib_dir.rglob("*.dart")))
    else:
        for p in paths:
            target = pathlib.Path(p)
            if not target.is_absolute():
                target = root / target
            if target.is_dir():
                files.extend(sorted(target.rglob("*.dart")))
            elif target.is_file():
                files.append(target)
    return files


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Verify all IconButton and FloatingActionButton controls use shared labeled wrappers."
    )
    parser.add_argument(
        "paths",
        nargs="*",
        help="Optional files or directories to scan (defaults to lib/).",
    )
    args = parser.parse_args(argv)

    dart_files = collect_dart_files(args.paths)
    all_violations: list[Violation] = []
    scanned = 0

    for file_path in dart_files:
        try:
            rel_path = file_path.resolve().relative_to(REPO_ROOT.resolve()).as_posix()
        except ValueError:
            rel_path = file_path.as_posix()
        if is_excluded_path(rel_path):
            continue
        scanned += 1
        text = file_path.read_text(encoding="utf-8")
        all_violations.extend(scan_text(rel_path, text))

    print(
        f"Button Semantics Audit: scanned {scanned} Dart files | "
        f"violations: {len(all_violations)}"
    )
    if all_violations:
        for v in all_violations:
            print(f"  {v.path}:{v.line} [{v.kind}] -> {v.line_text}")
        print(
            "\nERROR: Use PixEzIconButton, PixEzFab, PixEzFluentIconButton, or "
            "PixEzButton with a non-empty localized semanticLabel."
        )
        return 1

    print("PASS: All icon and floating action buttons use shared labeled wrappers.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
