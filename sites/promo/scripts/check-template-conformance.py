#!/usr/bin/env python3
"""Layout conformance linter for promo site templates.

Enforces the canonical layout pattern established by the
2026-05-06 layout audit (FLLM + mobile-first + Flowbite hygiene).

Usage:
    scripts/check-template-conformance.py             # check all eligible templates
    scripts/check-template-conformance.py path/...    # check specific file(s)

Exit codes:
    0  All templates conform.
    1  At least one violation found.

This script intentionally has zero dependencies (stdlib only) so it can run
in pre-commit hooks and CI without requiring a virtualenv.
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

# Templates excluded from the canonical-list-page contract.
# - kompendium/section.html: 43 subsections, follows kompendium-specific layout.
# - categories/*, tags/*: Zola taxonomy templates (no hero/sidebar).
# - section.html (root): fallback wrapper for kompendium subsections.
# - cases/list.html: full-bleed timeline view, no standard sidebar grid.
# - executive/list.html: scheduled for Phase 4 refactor (custom hero + outer wrap).
# - developers/list.html: scheduled for Phase 4 refactor (marketing landing layout).
EXCLUDED_PATHS = {
    "kompendium/section.html",
    "kompendium/page.html",
    "categories/list.html",
    "categories/single.html",
    "tags/list.html",
    "tags/single.html",
    "section.html",
    "cases/list.html",
    "developers-index.html",
    "developers-page.html",
    "developers-section.html",
    "registry/agents.html",
    "registry/commands.html",
    # glossary/list.html: uses richer custom JSON-LD (Schema.org DefinedTermSet
    # + SearchAction), which is more semantically appropriate than the
    # CollectionPage schema produced by social::meta_tags_section.
    "glossary/list.html",
}

# Rule definitions: (rule_id, regex, must_match, description).
# When must_match=True, regex MUST find at least one match.
# When must_match=False, regex MUST NOT find any match (negative rule).
RULES = [
    (
        "extends-base",
        re.compile(r'^\{%\s*extends\s+"base\.html"\s*%\}', re.MULTILINE),
        True,
        "Template must extend base.html",
    ),
    (
        "block-title",
        re.compile(r'^\{%\s*block\s+title\s*%\}', re.MULTILINE),
        True,
        "Template must define {% block title %} for SEO",
    ),
    (
        "social-meta-tags",
        re.compile(r"social::meta_tags_section\s*\("),
        True,
        "Template must call social::meta_tags_section macro for OG/Twitter cards",
    ),
    (
        "breadcrumbs-macro",
        re.compile(r"breadcrumbs::section\s*\("),
        True,
        "Template must render breadcrumbs::section macro in hero",
    ),
    (
        "canonical-container",
        # Order-agnostic: container must declare all three of max-w-screen-xl,
        # px-3 or px-4 (with optional sm:px-N), and mx-auto in any order on
        # the same class attribute.
        re.compile(
            r'class="(?=[^"]*\bmax-w-screen-xl\b)'
            r'(?=[^"]*\bpx-[34]\b)'
            r'(?=[^"]*\bmx-auto\b)[^"]*"'
        ),
        True,
        "Hero/main containers must combine max-w-screen-xl + px-3/4 + mx-auto",
    ),
    (
        "sidebar-grid-pattern",
        re.compile(r"hidden\s+lg:block\s+sticky\s+top-\d+\s+space-y-6\s+self-start"),
        True,
        "Sidebar div must use 'hidden lg:block sticky top-N space-y-6 self-start'",
    ),
    (
        "sidebar-full-macro",
        re.compile(r"sidebar::full_sidebar\s*\("),
        True,
        "Sidebar must call sidebar::full_sidebar macro for shared widgets",
    ),
    (
        "mobile-first-h1",
        re.compile(r'<h1\s+class="[^"]*\btext-3xl\b[^"]*\bsm:text-4xl\b'),
        True,
        "Hero H1 must be mobile-first: text-3xl sm:text-4xl lg:text-Nxl",
    ),
    (
        "mobile-first-hero-padding",
        re.compile(r'<section\s+class="[^"]*\bpy-1[02]\b[^"]*\bsm:py-1[26]\b'),
        True,
        "Hero <section> must use mobile-first padding ladder: py-10/12 + sm:py-12/16 + lg:py-N",
    ),
    # Negative rules
    (
        "no-style-block",
        re.compile(r"<style(?![^>]*FLLM:CUSTOM_CSS_OK)", re.IGNORECASE),
        False,
        "FLLM forbids <style> blocks (use Tailwind utilities; mark legitimate exceptions with FLLM:CUSTOM_CSS_OK)",
    ),
    (
        "no-inline-style",
        re.compile(r'\sstyle="[^"]*"'),
        False,
        "FLLM forbids inline style= attributes (use Tailwind utilities or arbitrary values; mark dynamic Alpine bindings with FLLM:CSS_OK comment)",
    ),
    (
        "no-dark-prefix",
        re.compile(r'\bdark:[a-z]'),
        False,
        "Promo site is always-dark (<html class='dark'>); use direct classes (bg-gray-900) NOT dark: prefix",
    ),
    (
        "no-min-h-screen-wrap",
        re.compile(r'^<div\s+class="[^"]*\bmin-h-screen\b[^"]*\bbg-gray-950\b', re.MULTILINE),
        False,
        "Templates must NOT wrap content in <div class='min-h-screen bg-gray-950'>; this breaks layout consistency vs canonical sections",
    ),
]


def find_targets(repo_root: Path) -> list[Path]:
    """Find all eligible templates/*/list.html files."""
    templates_dir = repo_root / "templates"
    if not templates_dir.is_dir():
        sys.stderr.write(f"FATAL: templates/ not found at {templates_dir}\n")
        sys.exit(2)
    candidates = sorted(templates_dir.rglob("list.html"))
    return [
        p for p in candidates
        if p.relative_to(templates_dir).as_posix() not in EXCLUDED_PATHS
    ]


def check_file(path: Path) -> list[tuple[str, str]]:
    """Return list of (rule_id, description) violations for one file."""
    text = path.read_text(encoding="utf-8")
    violations: list[tuple[str, str]] = []
    for rule_id, pattern, must_match, description in RULES:
        # Special case: no-inline-style allows preceding FLLM:CSS_OK comment within 8 lines.
        if rule_id == "no-inline-style":
            for m in pattern.finditer(text):
                start = m.start()
                preceding = text[max(0, start - 800):start]
                if "FLLM:CSS_OK" in preceding[-800:]:
                    continue
                violations.append((rule_id, description))
                break
            continue
        found = pattern.search(text) is not None
        if must_match and not found:
            violations.append((rule_id, description))
        elif not must_match and found:
            violations.append((rule_id, description))
    return violations


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    if len(sys.argv) > 1:
        targets = [Path(arg).resolve() for arg in sys.argv[1:]]
    else:
        targets = find_targets(repo_root)

    if not targets:
        print("No templates to check.")
        return 0

    total_violations = 0
    files_with_violations = 0
    print(f"Checking {len(targets)} template(s)...\n")
    for path in targets:
        try:
            rel = path.relative_to(repo_root)
        except ValueError:
            rel = path
        violations = check_file(path)
        if violations:
            files_with_violations += 1
            total_violations += len(violations)
            print(f"❌ {rel}")
            for rule_id, description in violations:
                print(f"   [{rule_id}] {description}")
            print()
        else:
            print(f"✅ {rel}")

    print()
    print(f"Summary: {len(targets)} files checked, "
          f"{files_with_violations} with violations, "
          f"{total_violations} total violations.")
    if total_violations > 0:
        print(f"\nSee canonical pattern in templates/applications/list.html or templates/hub/list.html.")
        print(f"FLLM policy: .aiad/policies/fllm-universal-enforcement.policy.md")
        print(f"Reference:   sites/promo/FLOWBITE-REFERENCE.md")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
