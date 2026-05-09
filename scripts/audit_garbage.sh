#!/usr/bin/env bash
# ==============================================================================
# audit_garbage.sh — Repository Hygiene Sentinel
# ==============================================================================
#
# WHAT: Scans the working tree for "sedimentary debris" — temp files, backups,
#       crash dumps, generated reports, AI session artifacts, root-level junk —
#       and reports any findings that are NOT in `.garbage-audit-allowlist.yml`.
#
# WHEN: Run on demand, by CI, or as a pre-push hook.
#       - `bash scripts/audit_garbage.sh`              # report only (exit 0 unless findings)
#       - `bash scripts/audit_garbage.sh --strict`     # exit 1 on any finding
#       - `bash scripts/audit_garbage.sh --verbose`    # detailed output
#       - `bash scripts/audit_garbage.sh --json`       # machine-readable
#
# WHY:  After /archer-supreme repository hygiene eradication mission (2026-05-09),
#       prevention is the only durable cure. Establishes a feedback loop so AI
#       agents and humans are warned BEFORE re-committing the same junk.
#
# DOCTRINE: Pillar HYGIENE (#18) + supports pillars NMND, TEAM.
# POLICY:   docs/engineering/repository-hygiene.md
# ALLOWLIST: .garbage-audit-allowlist.yml (path / reason / owner / expires)
# ==============================================================================

set -euo pipefail

# --- config ------------------------------------------------------------------
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ALLOWLIST="${ROOT}/.garbage-audit-allowlist.yml"
EXIT_CODE=0
STRICT=0
VERBOSE=0
JSON=0

# Excluded paths (NEVER flag inside these — submodules, gitignored work zones,
# or canonical zones with intentionally tracked metric files)
EXCLUDE_PRUNE=(
  -path "./garden" -o
  -path "./data/reference" -o
  -path "./_build" -o
  -path "./deps" -o
  -path "./.elixir_ls" -o
  -path "./node_modules" -o
  -path "./.git" -o
  -path "./tmp/garbage-audit" -o
  -path "./tmp/worktrees" -o
  -path "./.aiad/baselines"
)

for arg in "$@"; do
  case "$arg" in
    --strict)  STRICT=1 ;;
    --verbose) VERBOSE=1 ;;
    --json)    JSON=1 ;;
    -h|--help)
      sed -n '1,30p' "$0"
      exit 0
      ;;
  esac
done

cd "$ROOT"

# --- helpers -----------------------------------------------------------------

is_allowlisted() {
  local path="$1"
  [[ -f "$ALLOWLIST" ]] || return 1
  grep -qE "^[[:space:]]*${path}:" "$ALLOWLIST" 2>/dev/null
}

report() {
  local category="$1" path="$2" detail="${3:-}"
  if (( JSON )); then
    printf '{"category":"%s","path":"%s","detail":"%s"}\n' "$category" "$path" "$detail"
  else
    printf "  [%s] %s%s\n" "$category" "$path" "${detail:+ ($detail)}"
  fi
  EXIT_CODE=1
}

section() {
  (( JSON )) && return 0
  printf "\n== %s ==\n" "$1"
}

# --- check 1: temp / backup / intermediate files -----------------------------
section "TEMP / BACKUP / INTERMEDIATE"

# Build find-name expression
TEMP_PATTERNS=(
  "*.tmp" "*.temp" "*.bak" "*.backup" "*.old" "*.orig" "*.rej"
  "*.clean" "*.count" "*.pid" "*.dump" "*~" "*.swp" "*.swo"
)

while IFS= read -r p; do
  [[ -z "$p" ]] && continue
  is_allowlisted "$p" && continue
  report "TEMP" "$p"
done < <(
  find . \( "${EXCLUDE_PRUNE[@]}" \) -prune -o -type f \( \
    -name "*.tmp" -o -name "*.temp" -o -name "*.bak" -o -name "*.backup" \
    -o -name "*.old" -o -name "*.orig" -o -name "*.rej" -o -name "*.clean" \
    -o -name "*.count" -o -name "*.pid" -o -name "*~" -o -name "*.swp" -o -name "*.swo" \
  \) -print 2>/dev/null
)

# --- check 2: erlang crash dumps ---------------------------------------------
section "ERLANG CRASH DUMPS"
while IFS= read -r p; do
  [[ -z "$p" ]] && continue
  is_allowlisted "$p" && continue
  report "CRASH_DUMP" "$p"
done < <(find . \( "${EXCLUDE_PRUNE[@]}" \) -prune -o -type f -name "erl_crash.dump" -print 2>/dev/null)

# --- check 3: root-level junk markdowns --------------------------------------
section "ROOT-LEVEL GENERATED REPORTS"
ROOT_BAD_PATTERNS='_REPORT|_SUMMARY|_COMPLETE|_PLAN|_AUDIT|_ANALYSIS|_VALIDATION|_ROADMAP|_STATUS|_IMPLEMENTATION|_MIGRATION|_FIX|_ELIMINATED|_REVOLUTION|_TRANSCENDENCE|MISSION_COMPLETE|OPERATION_'
while IFS= read -r p; do
  [[ -z "$p" ]] && continue
  base="${p##*/}"
  # whitelist canonical files
  case "$base" in
    README.md|CLAUDE.md|AGENTS.md|CHANGELOG.md|LICENSE.md|SECURITY.md|GLOSSARY.md|\
    INTENT.md|FOCUS.md|CORE_LOCK.md|CURRENT_STATE.md|CODEOWNERS|CONTRIBUTING.md|\
    ADR-*.md) continue ;;
  esac
  is_allowlisted "$p" && continue
  if [[ "$base" =~ $ROOT_BAD_PATTERNS ]]; then
    report "ROOT_MD_LANDFILL" "$p"
  fi
done < <(find . -maxdepth 1 -type f -name "*.md" 2>/dev/null)

# --- check 4: archive snapshots ----------------------------------------------
section "ARCHIVE SNAPSHOTS / TARBALLS"
while IFS= read -r p; do
  [[ -z "$p" ]] && continue
  is_allowlisted "$p" && continue
  report "ARCHIVE_SNAPSHOT" "$p"
done < <(
  find . -maxdepth 1 -type f \( \
    -name "prismatic-all-*.zip" -o -name "prismatic-src-*.zip" \
    -o -name "prismatic-platform-*.zip" -o -name "prismatic-platform-*.tar" \
    -o -name "prismatic-platform-*.tar.gz" -o -name "tree.txt.zip" \
  \) 2>/dev/null
)

# --- check 5: AIAD backup directories ----------------------------------------
section "AIAD BACKUP DIRECTORIES"
while IFS= read -r p; do
  [[ -z "$p" ]] && continue
  is_allowlisted "$p" && continue
  report "AIAD_BACKUP" "$p"
done < <(
  find . -maxdepth 1 -type d \( -name ".aiad-backup-*" -o -name ".aiad.backup-*" \) 2>/dev/null
)

# --- check 6: orphan AIAD/mission session dirs -------------------------------
section "ORPHAN MISSION/SESSION DIRS"
for d in .archer .evolve .enforcement .debug-reports .wave2_pending .qdp-session-2025-12-06 \
         _handoff EMERGENCY_BACKUP_SYSTEM ARCHER-SUPREME-MISSION-ARCHIVE \
         prismatic_context_package cer_reports reports artifacts; do
  [[ -d "$d" ]] || continue
  is_allowlisted "$d" && continue
  report "ORPHAN_DIR" "$d"
done

# --- check 7: root-level explicit junk ---------------------------------------
section "ROOT-LEVEL EXPLICIT JUNK"
EXPLICIT_JUNK=(
  all_warnings.txt cascade_violations.json compilation_warnings.txt
  coverage_analysis_report.txt coverage_enforcement_log.txt coveralls.json
  detailed_warnings.txt Dockerfile.new hawkeye-postman-collection.json
  hopax_response_*.html justfile.backup mission-golf-*.json
  navigation-performance-report.json navigation-test-results.xml
  test_execution_plan.json test_swagger_ui.html test-javascript-fixes.html
  tree.txt tree.txt.zip server.pid
  # NOTE: .trinity-hooks.log removed 2026-05-10 — it is a legitimate audit
  # trail produced at repo root by 6 git hooks (.githooks/{commit-msg,
  # pre-push, pre-commit.d/{46,47,53,54}-*}). It is gitignored (.gitignore:773)
  # and intended to be retained locally as operator-visible hook telemetry.
)
shopt -s nullglob
for g in "${EXPLICIT_JUNK[@]}"; do
  for f in $g; do
    [[ -e "$f" ]] || continue
    is_allowlisted "$f" && continue
    report "EXPLICIT_JUNK" "$f"
  done
done
shopt -u nullglob

# --- summary -----------------------------------------------------------------
if (( JSON )); then
  exit "$EXIT_CODE"
fi

echo ""
if (( EXIT_CODE == 0 )); then
  echo "✓ Repository is clean — no garbage detected."
else
  echo "✗ Garbage detected. Review findings above."
  echo ""
  echo "Resolution options:"
  echo "  1. Delete the file: rm <path>"
  echo "  2. Move to archive: mv <path> docs/reports/archive/$(date +%Y-%m-%d)/"
  echo "  3. Allowlist (with expiry) in .garbage-audit-allowlist.yml"
  echo ""
  echo "Policy: docs/engineering/repository-hygiene.md"
  if (( STRICT )); then
    exit 1
  fi
fi
