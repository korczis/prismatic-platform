#!/usr/bin/env python3
"""migrate_cross_links — convert host-absolute markdown links to cross_link shortcodes.

CZ — Účel:
Migruje stávající `[text](/hub/dd/...)`, `[text](/osint/toolbox/...)`,
`[text](/academy/learn/...)`, `[text](/developers/mcp/...)` v promo
markdown contentu na Zola shortcode `{{ cross_link(path="/hub/dd/...",
text="text") }}`. Tyto odkazy ukazují na Phoenix LiveView routes, které
existují pouze na fly.io, ne v Zola contentu — shortcode automaticky
vybere absolute URL na fly.dev (pro GH Pages) nebo root-relative
(pro fly.io deploy).

EN — Purpose:
Migrate existing host-absolute markdown links to Phoenix-only routes
into the cross_link Zola shortcode. Idempotent: re-runs are safe.

Usage:
    python3 sites/promo/scripts/migrate_cross_links.py --dry-run
    python3 sites/promo/scripts/migrate_cross_links.py --apply
    python3 sites/promo/scripts/migrate_cross_links.py --apply --paths /hub/,/osint/toolbox

Exit codes:
    0 — success (no changes needed, or apply succeeded)
    1 — dry-run found pending changes (use --apply to commit)
    2 — invalid arguments
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[3]
CONTENT_ROOT = REPO_ROOT / "apps" / "prismatic_web" / "priv" / "content"

# Cross-product path prefixes — Phoenix-only routes (no Zola content equivalent).
# Order matters: longest-prefix-first to avoid /osint matching /osint/toolbox.
DEFAULT_PREFIXES = (
    "/hub/",
    "/osint/toolbox",
    "/academy/learn/",
    "/academy/cases/",
    "/developers/mcp",
    "/api/v1/",
    "/perimeter/",
    "/dashboard/",
    "/investigations/",
    "/mycelial/",
)

# Markdown link pattern: [text](path) — text may contain anything except newline
# and unescaped close-bracket; path must start with one of our prefixes.
LINK_RE = re.compile(
    r"\[(?P<text>[^\]\n]+)\]\((?P<path>/[a-z][a-z0-9_/-]*/?)\)"
)

# Skip lines inside fenced code blocks. Tracking via simple state machine.
FENCE_RE = re.compile(r"^[\s]*(?:```|~~~)")


def is_cross_product_path(path: str, prefixes: tuple[str, ...]) -> bool:
    """Return True if `path` starts with any of the cross-product prefixes."""
    return any(path.startswith(prefix) for prefix in prefixes)


def escape_for_shortcode(s: str) -> str:
    """Escape double-quotes for embedding in `{{ cross_link(text="...") }}`."""
    return s.replace("\\", "\\\\").replace('"', '\\"')


def transform_line(line: str, prefixes: tuple[str, ...]) -> tuple[str, int]:
    """Transform a single non-fenced line. Returns (new_line, replacements_count)."""
    count = 0

    def replace(match: re.Match) -> str:
        nonlocal count
        path = match.group("path")
        text = match.group("text")
        if not is_cross_product_path(path, prefixes):
            return match.group(0)
        # Skip if text already contains shortcode delimiters (already migrated).
        if "{{" in text or "{%" in text:
            return match.group(0)
        count += 1
        return f'{{{{ cross_link(path="{path}", text="{escape_for_shortcode(text)}") }}}}'

    return LINK_RE.sub(replace, line), count


def transform_file(path: Path, prefixes: tuple[str, ...]) -> tuple[str, int]:
    """Read file, transform non-fenced lines, return (new_content, replacements)."""
    original = path.read_text(encoding="utf-8")
    in_fence = False
    out_lines: list[str] = []
    total = 0
    for raw_line in original.splitlines(keepends=True):
        line_no_nl = raw_line.rstrip("\n").rstrip("\r")
        if FENCE_RE.match(line_no_nl):
            in_fence = not in_fence
            out_lines.append(raw_line)
            continue
        if in_fence:
            out_lines.append(raw_line)
            continue
        new_line, count = transform_line(raw_line, prefixes)
        out_lines.append(new_line)
        total += count
    return "".join(out_lines), total


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--dry-run", action="store_true", help="report changes without writing")
    mode.add_argument("--apply", action="store_true", help="write changes to disk")
    parser.add_argument(
        "--paths",
        type=str,
        default=None,
        help=f"comma-separated path prefixes to migrate (default: {','.join(DEFAULT_PREFIXES)})",
    )
    parser.add_argument(
        "--root",
        type=Path,
        default=CONTENT_ROOT,
        help="content root to scan (default: apps/prismatic_web/priv/content)",
    )
    args = parser.parse_args()

    if args.paths:
        prefixes = tuple(p.strip() for p in args.paths.split(",") if p.strip())
    else:
        prefixes = DEFAULT_PREFIXES

    if not args.root.is_dir():
        print(f"FAIL: content root not found: {args.root}", file=sys.stderr)
        return 2

    md_files = sorted(args.root.rglob("*.md"))
    total_files_changed = 0
    total_replacements = 0
    sample: list[tuple[Path, int]] = []

    for md in md_files:
        try:
            new_content, count = transform_file(md, prefixes)
        except (UnicodeDecodeError, OSError) as exc:
            print(f"WARN: skip {md}: {exc}", file=sys.stderr)
            continue

        if count == 0:
            continue

        total_files_changed += 1
        total_replacements += count
        if len(sample) < 10:
            sample.append((md.relative_to(REPO_ROOT), count))

        if args.apply:
            md.write_text(new_content, encoding="utf-8")

    mode_label = "APPLY" if args.apply else "DRY-RUN"
    print(f"[{mode_label}] files modified: {total_files_changed}")
    print(f"[{mode_label}] total replacements: {total_replacements}")
    print(f"[{mode_label}] prefixes: {', '.join(prefixes)}")
    if sample:
        print(f"[{mode_label}] sample (top {len(sample)} files):")
        for rel, n in sample:
            print(f"  {n:5d}  {rel}")

    if args.dry_run and total_replacements > 0:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
