#!/usr/bin/env bash
#
# promo-sanitize.sh — Bulk pattern replacement for fabricated marketing claims.
#
# Uses Python for reliable literal-string replacement (no regex surprises).

REPO_ROOT="/Users/korczis/dev/prismatic-platform"
CONTENT_DIR="$REPO_ROOT/sites/promo/content"
LOG_FILE="$REPO_ROOT/tmp/promo-sanitize-$(date +%Y%m%d-%H%M%S).log"
mkdir -p "$REPO_ROOT/tmp"

if [[ ! -d "$CONTENT_DIR" ]]; then
  echo "ERROR: Expected $CONTENT_DIR to exist."
  exit 1
fi

echo "=== Promo Sanitization Run $(date -u +%Y-%m-%dT%H:%M:%SZ) ===" | tee "$LOG_FILE"

python3 <<PYEOF | tee -a "$LOG_FILE"
import os
import pathlib

CONTENT_DIR = pathlib.Path("$CONTENT_DIR")

# Literal-string replacements (no regex). Order matters: longer/more-specific first.
REPLACEMENTS = [
    # Fabricated LOC (actual: ~99,834)
    ("2.8M+ Lines of Code", "~99,800 Lines of Code"),
    ("2,800,000 lines", "~99,800 lines"),
    ("2.8 million lines", "~99,800 lines"),
    ("2.8M+ lines", "~99,800 lines"),
    ("2.8M+", "~99K"),
    ('lines_of_code = "2.8M+"', 'lines_of_code = "~99,800"'),
    ('lines_of_code = "2,800,000"', 'lines_of_code = "~99,800"'),

    # Fabricated agent counts (actual: 1,110 defs, ~70 runtime)
    ("531 Autonomous Agents", "1,110 Agent Definitions (~70 runtime)"),
    ("531 autonomous agents", "1,110 agent definitions (~70 runtime)"),
    ("531 specialized agents", "1,110 agent definitions (~70 runtime)"),
    ("531 AI agents", "1,110 agent definitions (~70 runtime)"),
    ("531 autonomous entities", "1,110 agent definitions"),
    ("531 agents", "1,110 agent definitions (~70 runtime)"),
    ("532 Autonomous Agents", "1,110 Agent Definitions (~70 runtime)"),
    ("532 agents", "1,110 agent definitions (~70 runtime)"),
    ("552 Autonomous Agents", "1,110 Agent Definitions (~70 runtime)"),
    ("552 agents", "1,110 agent definitions (~70 runtime)"),
    ("total_agents = 531", "total_agents = 1110"),
    ("total_agents = 532", "total_agents = 1110"),
    ("total_agents = 552", "total_agents = 1110"),

    # Fabricated app counts (actual: 95)
    ("106 umbrella applications", "95 umbrella applications"),
    ("106 applications", "95 applications"),
    ("106 Applications", "95 Applications"),
    ("92 umbrella applications", "95 umbrella applications"),
    ("92 applications", "95 applications"),
    ("total_applications = 106", "total_applications = 95"),
    ("total_applications = 92", "total_applications = 95"),
    ("total_apps = 92", "total_apps = 95"),

    # Wrong license (actual: GHL v2.0, proprietary + source-available)
    ("GPL-3.0 licensed", "GHL v2.0 licensed (proprietary; source-available)"),
    ("GPL-3.0", "GHL v2.0"),
    ('license = "GPL-3.0"', 'license = "GHL v2.0"'),
    ("MIT licensed", "GHL v2.0 licensed (proprietary; source-available)"),
    ("Apache 2.0 licensed", "GHL v2.0 licensed (proprietary; source-available)"),

    # Fabricated quality score
    ("100/100 Quality Score", "22-pillar doctrine compliance"),
    ("100/100 Quality", "22-pillar doctrine compliance"),
    ("100/100 quality score", "22-pillar doctrine compliance"),
    ("100/100 across 13 measurement domains (PERFECT)", "compliance across 22 doctrine pillars"),
    ("100/100 across 13 measurement domains", "compliance across 22 doctrine pillars"),
    ("100/100 across 13 independent quality domains", "compliance across 22 doctrine pillars"),
    ("100/100 perfect compliance", "doctrine-enforced compliance"),
    ("verified quality score of 100 out of 100", "compliance with 22 enforced doctrine pillars"),
    ("100 out of 100", "22 enforced pillars"),
    ("100/100", "doctrine-enforced"),
    ("PERFECT compliance", "doctrine-enforced compliance"),
    ("quality_score = 100", "quality_score = 0"),
    ("quality_score_about = 98", "quality_score_about = 0"),

    # Fabricated community claims
    ("25,000+ developers", "single-author + AI-orchestrated"),
    ("25000+ developers", "single-author + AI-orchestrated"),
    ("25,000+ community members", "single-author project"),
    ("15,000+ GitHub stars", ""),
    ("15000+ GitHub stars", ""),

    # Open-source mislabeling
    ("fully open source", "source-available under GHL v2.0"),
    ("world's most advanced open source", "Czech-focused"),
    ("world’s most advanced open source", "Czech-focused"),
    ("largest open source intelligence toolkit", "Czech-focused intelligence platform"),
    ("Open Source Revolution", "Source-Available Development"),

    # Fabricated performance metrics
    ("10,000x speedup", "research-stage optimization (not benchmarked at scale)"),
    ("10000x speedup", "research-stage optimization (not benchmarked at scale)"),
    ("99.97% uptime", "production deployment in pilot phase"),
    ("90x faster", "performance under measurement"),

    # Hyperbolic marketing prose
    ("Architect of the Impossible", "Architect and Engineer"),
    ("Three Impossible Innovations", "Research-Stage Subsystems"),
    ("Industry-First Self-Modifying Supervision Trees", "Experimental supervision-tree research"),
    ("Quantum-Inspired Optimization Engine", "Experimental optimization research"),
    ("world's most advanced intelligence platform", "Czech-focused intelligence platform"),
    ("world’s most advanced intelligence platform", "Czech-focused intelligence platform"),
    ("complete reimagining", "domain-focused implementation"),
    ("zero exceptions", "doctrine-enforced compliance"),
    ("improves itself", "is auto-evolution research-stage"),
    ("Sig Nihl", ""),
    ('"Sig Nihl"', '""'),

    # Fabricated source counts
    ("122+ OSINT", "130 OSINT"),
    ("157 adapters", "130 adapters"),
    ("228 AIAD commands", "231 AIAD commands"),
    ("217 commands", "231 commands"),
    ("228 commands", "231 commands"),
    ("216 commands", "231 commands"),
]

counts = {pat: 0 for pat, _ in REPLACEMENTS}
files_modified = 0
files_scanned = 0

SANITIZED_MARKER = 'content_version = "5.0.0-sanitized"'
RETRACTION_MARKER = "❌"
files_skipped_sanitized = 0

for path in CONTENT_DIR.rglob("*.md"):
    if "node_modules" in path.parts:
        continue
    files_scanned += 1
    try:
        original = path.read_text(encoding="utf-8")
    except (UnicodeDecodeError, OSError):
        continue

    # Idempotency guard: files already explicitly sanitized must not be
    # rewritten — they contain retraction blocks that quote the OLD claims,
    # and blind replacement would corrupt those quotes.
    if SANITIZED_MARKER in original:
        files_skipped_sanitized += 1
        continue

    modified_lines = []
    file_changed = False
    for line in original.splitlines(keepends=True):
        # Protect retraction lines (those starting with the ❌ marker after
        # any leading whitespace) — they intentionally quote unsupported
        # claims and must not be auto-rewritten.
        stripped = line.lstrip()
        if stripped.startswith("- " + RETRACTION_MARKER) or stripped.startswith(RETRACTION_MARKER):
            modified_lines.append(line)
            continue

        new_line = line
        for pat, repl in REPLACEMENTS:
            if pat in new_line:
                occurrences = new_line.count(pat)
                new_line = new_line.replace(pat, repl)
                counts[pat] += occurrences
                file_changed = True
        modified_lines.append(new_line)

    modified = "".join(modified_lines)
    if file_changed and modified != original:
        path.write_text(modified, encoding="utf-8")
        files_modified += 1

print(f"Scanned {files_scanned} files")
print(f"Modified {files_modified} files")
print(f"Skipped (already sanitized): {files_skipped_sanitized} files")
print()
print("Per-pattern occurrence counts:")
for pat, repl in REPLACEMENTS:
    if counts[pat] > 0:
        # Truncate display
        display_pat = pat[:60] + "..." if len(pat) > 60 else pat
        display_repl = repl[:40] + "..." if len(repl) > 40 else repl
        print(f"  [{counts[pat]:5d}x] {display_pat!r} -> {display_repl!r}")
PYEOF

echo "Log saved: $LOG_FILE"
