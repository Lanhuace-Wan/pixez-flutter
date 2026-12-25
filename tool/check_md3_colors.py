#!/usr/bin/env python3
"""Static Material Design 3 color lint check for PixEz Flutter.

Flags hardcoded `Colors.*` (excluding `Colors.transparent`) and hex
`Color(0x...)` literals in Material UI Dart files outside explicit allowlists.

Usage:
  # Default CI ratchet mode (uses tool/md3_color_baseline.json):
  python3 tool/check_md3_colors.py

  # Strict mode on specific files (must have 0 hardcoded color literals):
  python3 tool/check_md3_colors.py --strict lib/page/task/job_page.dart ...

  # Update the legacy baseline file after remediating additional screens:
  python3 tool/check_md3_colors.py --update-baseline
"""

from __future__ import annotations

import argparse
import json
import pathlib
import re
import sys
from dataclasses import dataclass

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
DEFAULT_BASELINE_PATH = REPO_ROOT / "tool" / "md3_color_baseline.json"

# Directories excluded from Material Design 3 color checks.
EXCLUDED_DIR_PREFIXES = (
    "lib/fluent/",
    "lib/component/picker/",
    "lib/l10n/",
    "lib/generated/",
    "lib/src/generated/",
)

# Generated file suffixes excluded from checks.
EXCLUDED_FILE_SUFFIXES = (
    ".g.dart",
    ".freezed.dart",
)

# Intentional media backdrop files (e.g., pure black behind fullscreen photo zoom).
ALLOWLISTED_FILES = {
    "lib/page/zoom/photo_zoom_page.dart",
    "lib/page/zoom/zoom_page.dart",
}

INLINE_ALLOW_MARKER = "md3-color-allow"

HARDCODED_COLOR_RE = re.compile(
    r"\bColors\.(?!transparent\b)[a-zA-Z_][a-zA-Z0-9_]*"
    r"|\bColor\s*\(\s*0x[0-9a-fA-F]+\s*\)"
)
COLORSCHEME_TOKEN_RE = re.compile(r"\bcolorScheme\.[a-zA-Z_][a-zA-Z0-9_]*")


@dataclass(frozen=True)
class Violation:
    path: str
    line: int
    match: str
    line_text: str


def is_excluded_path(rel_path: str) -> bool:
    normalized = rel_path.replace("\\", "/")
    if not normalized.endswith(".dart"):
        return True
    if any(normalized.startswith(prefix) for prefix in EXCLUDED_DIR_PREFIXES):
        return True
    if any(normalized.endswith(suffix) for suffix in EXCLUDED_FILE_SUFFIXES):
        return True
    if normalized in ALLOWLISTED_FILES:
        return True
    return False


def _strip_block_comments(text: str) -> list[str]:
    """Return lines with /* ... */ comments replaced by spaces, preserving line numbers."""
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
                else:
                    out.append(raw_line[i])
                    i += 1
        result.append("".join(out))
    return result


def scan_text(rel_path: str, text: str) -> tuple[list[Violation], int]:
    """Scan Dart source text for hardcoded color literals and ColorScheme references."""
    violations: list[Violation] = []
    color_scheme_refs = 0
    lines = _strip_block_comments(text)

    for line_no, line in enumerate(lines, start=1):
        if INLINE_ALLOW_MARKER in line:
            color_scheme_refs += len(COLORSCHEME_TOKEN_RE.findall(line))
            continue

        # Strip single-line comments before matching code tokens.
        code_part = line.split("//", 1)[0]
        color_scheme_refs += len(COLORSCHEME_TOKEN_RE.findall(code_part))

        for m in HARDCODED_COLOR_RE.finditer(code_part):
            violations.append(
                Violation(
                    path=rel_path,
                    line=line_no,
                    match=m.group(0),
                    line_text=line.strip(),
                )
            )
    return violations, color_scheme_refs


def collect_target_files(
    root: pathlib.Path, explicit_files: list[str] | None
) -> list[pathlib.Path]:
    if explicit_files:
        paths: list[pathlib.Path] = []
        for f in explicit_files:
            p = pathlib.Path(f)
            if not p.is_absolute():
                p = root / p
            if p.is_dir():
                paths.extend(sorted(p.rglob("*.dart")))
            elif p.is_file():
                paths.append(p)
        return sorted(set(paths))
    lib_dir = root / "lib"
    if not lib_dir.exists():
        return []
    return sorted(lib_dir.rglob("*.dart"))


def audit_repository(
    root: pathlib.Path, explicit_files: list[str] | None = None
) -> tuple[dict[str, list[Violation]], int, int]:
    """Return (violations_by_file, total_colorscheme_refs, scanned_file_count)."""
    violations_by_file: dict[str, list[Violation]] = {}
    total_cs = 0
    scanned = 0

    for file_path in collect_target_files(root, explicit_files):
        try:
            rel_path = file_path.resolve().relative_to(root.resolve()).as_posix()
        except ValueError:
            rel_path = file_path.as_posix()

        if is_excluded_path(rel_path):
            continue

        scanned += 1
        text = file_path.read_text(encoding="utf-8", errors="ignore")
        file_violations, cs_refs = scan_text(rel_path, text)
        total_cs += cs_refs
        if file_violations:
            violations_by_file[rel_path] = file_violations

    return violations_by_file, total_cs, scanned


def load_baseline(baseline_path: pathlib.Path) -> dict[str, int]:
    if not baseline_path.exists():
        return {}
    data = json.loads(baseline_path.read_text(encoding="utf-8"))
    files = data.get("files", {})
    return {str(k): int(v) for k, v in files.items()}


def save_baseline(
    baseline_path: pathlib.Path, violations_by_file: dict[str, list[Violation]]
) -> None:
    payload = {
        "description": (
            "Legacy hardcoded Material color counts per file. "
            "New files and remediated files must stay at 0; counts may only decrease."
        ),
        "files": {
            path: len(vs) for path, vs in sorted(violations_by_file.items()) if vs
        },
    }
    baseline_path.parent.mkdir(parents=True, exist_ok=True)
    baseline_path.write_text(
        json.dumps(payload, indent=2, sort_keys=False) + "\n", encoding="utf-8"
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Check Material UI Dart files for hardcoded Colors.*/Color(0x..) literals."
    )
    parser.add_argument(
        "files",
        nargs="*",
        help="Optional files or directories to scan (defaults to lib/).",
    )
    parser.add_argument(
        "--root",
        type=pathlib.Path,
        default=REPO_ROOT,
        help="Repository root directory.",
    )
    parser.add_argument(
        "--strict",
        action="store_true",
        help="Fail on any hardcoded color literal (ignores baseline).",
    )
    parser.add_argument(
        "--baseline",
        type=pathlib.Path,
        default=DEFAULT_BASELINE_PATH,
        help="Path to baseline JSON file for ratchet mode.",
    )
    parser.add_argument(
        "--update-baseline",
        action="store_true",
        help="Update the baseline JSON file with current hardcoded color counts.",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="Print audit summary as JSON.",
    )
    args = parser.parse_args(argv)

    root = args.root.resolve()
    violations_by_file, total_cs, scanned_files = audit_repository(
        root, args.files or None
    )
    total_hardcoded = sum(len(vs) for vs in violations_by_file.values())
    total_tokens = total_hardcoded + total_cs
    adoption_pct = (total_cs / total_tokens * 100.0) if total_tokens else 100.0

    if args.update_baseline:
        save_baseline(args.baseline, violations_by_file)
        print(
            f"Updated baseline at {args.baseline} "
            f"({len(violations_by_file)} files, {total_hardcoded} hardcoded literals)."
        )
        return 0

    failing: list[tuple[str, int, int, list[Violation]]] = []
    if args.strict:
        for path, vs in sorted(violations_by_file.items()):
            failing.append((path, 0, len(vs), vs))
    else:
        baseline = load_baseline(args.baseline)
        for path, vs in sorted(violations_by_file.items()):
            allowed = baseline.get(path, 0)
            if len(vs) > allowed:
                failing.append((path, allowed, len(vs), vs))

    if args.json:
        summary = {
            "scanned_files": scanned_files,
            "hardcoded_literals": total_hardcoded,
            "color_scheme_refs": total_cs,
            "color_scheme_adoption_pct": round(adoption_pct, 2),
            "failing_files": [
                {
                    "path": path,
                    "allowed": allowed,
                    "found": found,
                    "violations": [
                        {"line": v.line, "match": v.match, "text": v.line_text}
                        for v in vs
                    ],
                }
                for path, allowed, found, vs in failing
            ],
        }
        print(json.dumps(summary, indent=2))
    else:
        print(
            f"MD3 Color Audit: scanned {scanned_files} Material UI files | "
            f"hardcoded literals: {total_hardcoded} | "
            f"ColorScheme refs: {total_cs} | "
            f"adoption: {adoption_pct:.1f}%"
        )
        if failing:
            print("\nERROR: Hardcoded Material color literals detected:")
            for path, allowed, found, vs in failing:
                print(f"  {path} (found {found}, allowed {allowed}):")
                for v in vs:
                    print(f"    L{v.line}: {v.match} -> {v.line_text}")
            print(
                "\nUse Theme.of(context).colorScheme tokens instead of hardcoded "
                "Colors.* or Color(0x..) literals, or annotate intentional media "
                f"overlays with '// {INLINE_ALLOW_MARKER}: <reason>'."
            )
        else:
            print("PASS: No new or disallowed hardcoded Material color literals found.")

    return 1 if failing else 0


if __name__ == "__main__":
    sys.exit(main())
