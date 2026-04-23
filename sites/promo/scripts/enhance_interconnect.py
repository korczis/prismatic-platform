#!/usr/bin/env python3
"""
enhance_interconnect.py — Promo-site interconnection preprocessor.

Two jobs:

  1. **Taxonomy migration** — copy `[extra].tags` and `[extra].category` into
     the top-level `[taxonomies]` section of each content page's frontmatter
     so Zola's taxonomy engine can index them. Idempotent: pages already
     carrying `[taxonomies]` are left alone.

  2. **see_also suggestion** — for any article whose `see_also` is empty or
     missing, compute the top-5 articles with the highest tag overlap and
     append them to `[extra].see_also`. Again idempotent: existing `see_also`
     lists are preserved.

Runs before `zola build`. Safe-by-default: pass `--apply` to write changes
back; without it, prints a summary to stdout for review.

Targets the symlinked content root at `content/` (symlinks to
`apps/prismatic_web/priv/content/`). Only processes the `blog/` subsection
to avoid touching glossary/agent/command pages where interconnection is
already handled by other systems.
"""
from __future__ import annotations

import argparse
import collections
import pathlib
import re
import sys
from typing import Dict, List, Tuple

CONTENT_ROOT = pathlib.Path(__file__).resolve().parent.parent / "content"
TARGET_SECTIONS = ("blog",)
FRONTMATTER_SPLITTER = re.compile(r"^\+\+\+\s*\n(.*?)\n\+\+\+\s*\n", re.DOTALL)
TAGS_LINE = re.compile(r"^\s*tags\s*=\s*(\[.*?\])\s*$", re.MULTILINE)
CATEGORY_LINE = re.compile(r'^\s*category\s*=\s*"([^"]+)"\s*$', re.MULTILINE)
SEE_ALSO_LINE = re.compile(r"^\s*see_also\s*=\s*(\[.*?\])\s*$", re.MULTILINE)


def parse_toml_array(raw: str) -> List[str]:
    """Minimal TOML array parser — inputs are always `["a", "b", ...]`."""
    inner = raw.strip().lstrip("[").rstrip("]").strip()
    if not inner:
        return []
    return [t.strip().strip('"').strip("'") for t in inner.split(",") if t.strip()]


def format_toml_array(items: List[str]) -> str:
    return "[" + ", ".join(f'"{i}"' for i in items) + "]"


def split_frontmatter(text: str) -> Tuple[str, str] | None:
    m = FRONTMATTER_SPLITTER.match(text)
    if not m:
        return None
    return m.group(1), text[m.end():]


def has_top_taxonomies(fm: str) -> bool:
    return "[taxonomies]" in fm


def extract_tags(fm: str) -> List[str]:
    m = TAGS_LINE.search(fm)
    return parse_toml_array(m.group(1)) if m else []


def extract_category(fm: str) -> str | None:
    m = CATEGORY_LINE.search(fm)
    return m.group(1) if m else None


def extract_see_also(fm: str) -> List[str]:
    m = SEE_ALSO_LINE.search(fm)
    return parse_toml_array(m.group(1)) if m else []


def inject_taxonomies(fm: str, tags: List[str], category: str | None) -> str:
    """Append a `[taxonomies]` block at end of frontmatter."""
    lines = ["", "[taxonomies]"]
    if tags:
        lines.append(f"tags = {format_toml_array(tags)}")
    if category:
        lines.append(f'categories = ["{category}"]')
    return fm.rstrip() + "\n" + "\n".join(lines) + "\n"


def inject_see_also(fm: str, suggestions: List[str]) -> str:
    """Either replace existing `see_also = [...]` or append to the `[extra]`
    block."""
    new_line = f"see_also = {format_toml_array(suggestions)}"
    if SEE_ALSO_LINE.search(fm):
        return SEE_ALSO_LINE.sub(new_line, fm)
    # Insert just before the closing of [extra] — we assume [extra] exists
    # in every content page (it does, per the audit).
    if "[extra]" in fm:
        return fm.rstrip() + "\n" + new_line + "\n"
    return fm


def gather_articles() -> List[Tuple[pathlib.Path, str, str]]:
    """Returns (path, frontmatter, body) for every markdown in target sections."""
    result = []
    for section in TARGET_SECTIONS:
        section_dir = CONTENT_ROOT / section
        if not section_dir.is_dir():
            continue
        for md in sorted(section_dir.glob("*.md")):
            if md.name.startswith("_"):
                continue
            text = md.read_text(encoding="utf-8")
            split = split_frontmatter(text)
            if split is None:
                continue
            result.append((md, split[0], split[1]))
    return result


def compute_see_also_map(
    articles: List[Tuple[pathlib.Path, str, str]]
) -> Dict[str, List[str]]:
    """For each article slug, rank other articles by shared-tag count and
    return top-5 slugs."""
    slug_tags: Dict[str, List[str]] = {}
    for path, fm, _body in articles:
        slug = path.stem
        slug_tags[slug] = extract_tags(fm)

    suggestions: Dict[str, List[str]] = {}
    for slug, tags in slug_tags.items():
        if not tags:
            suggestions[slug] = []
            continue
        tag_set = set(tags)
        scores: Dict[str, int] = {}
        for other_slug, other_tags in slug_tags.items():
            if other_slug == slug or not other_tags:
                continue
            overlap = len(tag_set & set(other_tags))
            if overlap > 0:
                scores[other_slug] = overlap
        ranked = sorted(scores.items(), key=lambda t: (-t[1], t[0]))
        suggestions[slug] = [s for s, _ in ranked[:5]]
    return suggestions


def process(apply: bool = False) -> int:
    articles = gather_articles()
    if not articles:
        print(f"No articles found under {CONTENT_ROOT}", file=sys.stderr)
        return 1

    see_also_map = compute_see_also_map(articles)

    stats = collections.Counter()
    changes: List[Tuple[pathlib.Path, str]] = []

    for path, fm, body in articles:
        new_fm = fm
        reasons: List[str] = []

        if not has_top_taxonomies(new_fm):
            tags = extract_tags(new_fm)
            category = extract_category(new_fm)
            if tags or category:
                new_fm = inject_taxonomies(new_fm, tags, category)
                reasons.append("taxonomies")
                stats["taxonomies"] += 1

        existing_see_also = extract_see_also(new_fm)
        if not existing_see_also:
            slug = path.stem
            suggestions = see_also_map.get(slug, [])
            if suggestions:
                new_fm = inject_see_also(new_fm, suggestions)
                reasons.append(f"see_also({len(suggestions)})")
                stats["see_also"] += 1

        if new_fm != fm:
            rebuilt = f"+++\n{new_fm}+++\n{body}"
            changes.append((path, rebuilt))
            print(f"  {path.relative_to(CONTENT_ROOT)}: {', '.join(reasons)}")

    print()
    print(f"Articles scanned:        {len(articles)}")
    print(f"Would add taxonomies:    {stats['taxonomies']}")
    print(f"Would add see_also:      {stats['see_also']}")
    print(f"Total articles changed:  {len(changes)}")

    if apply and changes:
        for path, content in changes:
            path.write_text(content, encoding="utf-8")
        print(f"\n✅ Applied {len(changes)} changes.")
    elif changes and not apply:
        print("\n(Dry run — re-run with --apply to write changes.)")

    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--apply",
        action="store_true",
        help="Write changes to disk (default: dry run).",
    )
    args = parser.parse_args()
    return process(apply=args.apply)


if __name__ == "__main__":
    sys.exit(main())
