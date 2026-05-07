#!/usr/bin/env bash
# Regression test for skill / command frontmatter (Refs: /fix 456 skill descriptions drop).
# Asserts that every .claude/skills/*/SKILL.md and every frontmatter-bearing
# .claude/commands/*.md parses as YAML and exposes a "description". This is what
# Claude Code's loader expects; broken frontmatter silently corrupts the prompt
# attachment and is visible only via `claude --debug-file ...`.
#
# Exit 0 = clean. Exit 1 = at least one file fails. Run via:
#   bash scripts/test_skill_frontmatter.sh
# Auto-fix via:
#   python3 scripts/fix_skill_frontmatter.py
set -euo pipefail

cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

python3 - <<'PY'
import sys, pathlib, yaml

failures = []

def check(path: pathlib.Path, *, require_name: bool) -> None:
    text = path.read_text(encoding="utf-8", errors="replace")
    if not text.startswith("---"):
        return  # commands without frontmatter are fine; they just have no metadata
    try:
        _, fm, _ = text.split("---", 2)
    except ValueError:
        failures.append((path, "missing closing --- delimiter"))
        return
    try:
        data = yaml.safe_load(fm)
    except yaml.YAMLError as e:
        failures.append((path, f"yaml: {str(e).splitlines()[0]}"))
        return
    if not isinstance(data, dict):
        failures.append((path, "frontmatter is not a mapping"))
        return
    if "description" not in data or not isinstance(data["description"], str) or not data["description"].strip():
        failures.append((path, "missing or empty description"))
        return
    if require_name and ("name" not in data or not isinstance(data["name"], str)):
        failures.append((path, "missing name"))
        return

skills = sorted(pathlib.Path(".claude/skills").glob("*/SKILL.md"))
commands = [p for p in sorted(pathlib.Path(".claude/commands").glob("*.md")) if p.is_file()]

for p in skills:
    check(p, require_name=True)
for p in commands:
    check(p, require_name=False)

if failures:
    print(f"FAIL: {len(failures)} file(s) with broken frontmatter")
    for path, reason in failures:
        print(f"  - {path}: {reason}")
    print()
    print("Run: python3 scripts/fix_skill_frontmatter.py")
    sys.exit(1)

print(f"OK: {len(skills)} skills + {len(commands)} commands have valid frontmatter")
PY
