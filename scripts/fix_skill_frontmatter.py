#!/usr/bin/env python3
"""Repair YAML frontmatter in .claude/skills/*/SKILL.md so Claude Code loads every skill.

Failure modes seen in the wild:
  - description value ends with ":" -> YAML reads as a nested mapping
  - description / argument-hint contain inline ": " or "[...] [...]" tokens
  - block scalar ("|" / ">") with bad indentation
  - duplicate "---" markers from copy-paste templates

Strategy: re-emit the frontmatter with PyYAML using safe_dump and force-quoted
string scalars; preserve the body verbatim. Idempotent: running twice is a no-op.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

import yaml

FRONTMATTER_KEYS_ORDER = [
    "name",
    "description",
    "argument-hint",
    "allowed-tools",
    "model",
    "version",
    "category",
]


def split_frontmatter(text: str) -> tuple[str, str] | None:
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


_KV_RE = re.compile(r"^([A-Za-z][\w-]*)\s*:\s*(.*)$")
_KV_NOSPACE_RE = re.compile(r"^([A-Za-z][\w-]*):(\S.*)$")


def naive_kv_parse(fm: str) -> dict[str, str]:
    """Best-effort line-by-line key/value extraction for malformed YAML.

    Tolerates ":" and "[]" inside values. Stops a value when the next line
    starts with "<key>:" matching the key pattern.
    """
    out: dict[str, str] = {}
    current_key: str | None = None
    buf: list[str] = []
    for raw in fm.splitlines():
        line = raw.rstrip()
        m = _KV_RE.match(line)
        if m is None:
            m = _KV_NOSPACE_RE.match(line)
        is_new_key = m is not None and not line.startswith(" ")
        if is_new_key:
            if current_key is not None:
                out[current_key] = "\n".join(buf).strip()
            current_key = m.group(1)
            buf = [m.group(2)]
        else:
            buf.append(line)
    if current_key is not None:
        out[current_key] = "\n".join(buf).strip()
    return out


def render_frontmatter(data: dict[str, str]) -> str:
    ordered: dict[str, str] = {}
    for k in FRONTMATTER_KEYS_ORDER:
        if k in data:
            ordered[k] = data[k]
    for k, v in data.items():
        if k not in ordered:
            ordered[k] = v
    body = yaml.safe_dump(
        ordered,
        sort_keys=False,
        default_style='"',
        allow_unicode=True,
        width=10_000,
    )
    return f"---\n{body}---\n"


def repair_file(path: Path, *, write: bool) -> tuple[str, str | None]:
    text = path.read_text(encoding="utf-8", errors="replace")
    parts = split_frontmatter(text)
    if parts is None:
        return ("no-frontmatter", None)
    fm, body = parts
    try:
        parsed = yaml.safe_load(fm)
        if isinstance(parsed, dict) and "name" in parsed and "description" in parsed:
            return ("ok", None)
    except yaml.YAMLError:
        parsed = None

    kv = naive_kv_parse(fm)
    if "description" not in kv:
        return ("unparseable", None)

    new_fm = render_frontmatter(kv)
    new_text = new_fm + body

    yaml.safe_load(new_fm.split("---", 2)[1])

    if write:
        path.write_text(new_text, encoding="utf-8")
    return ("repaired", new_text)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="report only, exit 1 on errors")
    ap.add_argument(
        "--roots",
        nargs="+",
        default=[".claude/skills/*/SKILL.md", ".claude/commands/*.md"],
        help="glob patterns to walk (frontmatter is repaired in any matching .md)",
    )
    args = ap.parse_args()

    counts = {"ok": 0, "repaired": 0, "unparseable": 0, "no-frontmatter": 0}
    repaired: list[Path] = []
    failed: list[Path] = []

    targets: list[Path] = []
    for pattern in args.roots:
        targets.extend(sorted(Path().glob(pattern)))

    for md in targets:
        if md.is_symlink() and not md.exists():
            continue
        if not md.is_file():
            continue
        status, _ = repair_file(md, write=not args.check)
        counts[status] = counts.get(status, 0) + 1
        if status == "repaired":
            repaired.append(md)
        elif status in ("unparseable",):
            failed.append(md)

    print(f"OK: {counts['ok']}")
    print(f"Repaired: {counts['repaired']}")
    print(f"Unparseable: {counts['unparseable']}")
    print(f"Missing frontmatter: {counts['no-frontmatter']}")
    if repaired and not args.check:
        print("\nRepaired files:")
        for p in repaired:
            print(f"  - {p}")
    if failed:
        print("\nUnable to repair:", file=sys.stderr)
        for p in failed:
            print(f"  - {p}", file=sys.stderr)
    return 1 if failed or (args.check and counts["repaired"] > 0) else 0


if __name__ == "__main__":
    sys.exit(main())
