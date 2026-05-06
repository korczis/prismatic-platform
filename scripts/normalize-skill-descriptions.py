#!/usr/bin/env python3
"""Truncate verbose `description:` fields in `.claude/skills/*/SKILL.md` so
Claude Code can load all skill descriptions within the per-session budget.

Why: A new Claude Code session reports "N skill descriptions dropped" when
the cumulative size of skill descriptions exceeds the harness budget. Each
skill's `description:` is what the model uses to match a user query to the
right skill — so dropping descriptions silently degrades discoverability.

Strategy:
  - Read each SKILL.md frontmatter.
  - Truncate `description:` value to the first sentence, capped at MAX_LEN.
  - Preserve the rest of the frontmatter and body verbatim.
  - Idempotent: descriptions already <= MAX_LEN are untouched.

Defaults: MAX_LEN = 120 (Anthropic-recommended sweet spot).
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

MAX_LEN = 120
SKILL_GLOB = ".claude/skills/*/SKILL.md"


def split_frontmatter(text: str):
    """Return (frontmatter, body) or None if no frontmatter found."""
    if not text.startswith("---"):
        return None
    rest = text[3:]
    end = rest.find("\n---")
    if end < 0:
        return None
    fm = rest[:end].lstrip("\n")
    body = rest[end + len("\n---"):]
    if body.startswith("\n"):
        body = body[1:]
    return fm, body


def truncate_at_sentence(value: str, max_len: int) -> str:
    """Cut at first sentence boundary; if none found, cut at last word boundary
    before max_len. Always strip trailing punctuation.
    """
    value = value.strip().strip('"').strip("'")

    if len(value) <= max_len:
        return value

    # Try first sentence boundary within max_len
    head = value[:max_len + 1]
    for sep in (". ", "! ", "? "):
        idx = head.find(sep)
        if 30 <= idx <= max_len:
            return value[:idx + 1].rstrip()

    # Otherwise cut at last word boundary
    cut = value[:max_len].rstrip()
    last_space = cut.rfind(" ")
    if last_space > max_len - 30:
        cut = cut[:last_space]
    return cut.rstrip(",;:-") + "…"


def normalize_description(fm: str, max_len: int) -> tuple[str, str | None]:
    """Returns (new_frontmatter, new_description_or_None_if_unchanged)."""
    lines = fm.split("\n")
    new_lines = []
    changed = None

    for line in lines:
        # Match key: value (possibly quoted)
        m = re.match(r'^(description)\s*:\s*(.*)$', line)
        if not m:
            new_lines.append(line)
            continue

        key, raw_value = m.group(1), m.group(2)
        value = raw_value.strip().strip('"').strip("'")

        new_value = truncate_at_sentence(value, max_len)
        if new_value != value:
            changed = (value, new_value)
            new_lines.append(f'{key}: "{new_value}"')
        else:
            new_lines.append(line)

    return "\n".join(new_lines), changed


def process(path: Path, max_len: int, apply: bool) -> tuple[bool, int, int]:
    """Process a single SKILL.md. Returns (changed, old_len, new_len)."""
    text = path.read_text(encoding="utf-8")
    parts = split_frontmatter(text)
    if not parts:
        return (False, 0, 0)

    fm, body = parts
    new_fm, change = normalize_description(fm, max_len)
    if change is None:
        return (False, 0, 0)

    old_value, new_value = change
    new_text = "---\n" + new_fm + "\n---\n" + body

    if apply:
        path.write_text(new_text, encoding="utf-8")

    return (True, len(old_value), len(new_value))


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument(
        "--apply",
        action="store_true",
        help="Write changes (default: dry-run)",
    )
    ap.add_argument(
        "--max-len",
        type=int,
        default=MAX_LEN,
        help=f"Max description length (default: {MAX_LEN})",
    )
    ap.add_argument(
        "--root",
        default=".",
        help="Repository root (default: cwd)",
    )
    args = ap.parse_args()

    root = Path(args.root).resolve()
    files = sorted(root.glob(SKILL_GLOB))

    if not files:
        print(f"No SKILL.md files found under {root}/{SKILL_GLOB}",
              file=sys.stderr)
        return 1

    changed_count = 0
    saved = 0
    print(f"Scanning {len(files)} SKILL.md files (max_len={args.max_len})…\n")

    for path in files:
        changed, old_len, new_len = process(path, args.max_len, args.apply)
        if changed:
            changed_count += 1
            saved += old_len - new_len
            rel = path.relative_to(root)
            print(f"  {rel}: {old_len} → {new_len} (-{old_len - new_len})")

    mode = "APPLIED" if args.apply else "DRY-RUN"
    print()
    print(f"[{mode}] {changed_count} files would be modified")
    print(f"[{mode}] total chars saved: {saved}")
    if not args.apply and changed_count > 0:
        print(f"\nApply with: python {Path(__file__).name} --apply")

    return 0


if __name__ == "__main__":
    sys.exit(main())
