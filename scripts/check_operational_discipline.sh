#!/bin/bash
#
# check_operational_discipline.sh
#
# Operational Discipline Linter - Scans for problematic language in markdown files
#
# PURPOSE:
#   Detects and warns about risky terminology that may indicate inappropriate
#   tone or concerning concepts (e.g., "secret agency", "weaponized", "psyops").
#   Helps maintain professional, ethical communication standards.
#
# USAGE:
#   ./check_operational_discipline.sh [options] [files...]
#
# OPTIONS:
#   STRICT=1              Exit with nonzero if violations found (default: exit 0)
#   ALLOWLIST=path        Load allowlist YAML (default: .operational-discipline-allowlist.yml)
#   QUIET=1               Suppress header/footer messages
#
# ENVIRONMENT:
#   STRICT                Set to "1" to exit nonzero on findings (CI/pre-commit mode)
#   ALLOWLIST             Override allowlist file path
#   QUIET                 Suppress diagnostic output
#
# EXAMPLES:
#   # Scan all markdown files (non-blocking)
#   ./scripts/check_operational_discipline.sh
#
#   # Scan with strict mode (blocking, e.g., for CI)
#   STRICT=1 ./scripts/check_operational_discipline.sh
#
#   # Scan specific files
#   ./scripts/check_operational_discipline.sh docs/*.md README.md
#
#   # Use custom allowlist
#   ALLOWLIST=.custom-allowlist.yml ./scripts/check_operational_discipline.sh
#

set -e

# POSIX-compatible defaults
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
STRICT="${STRICT:-0}"
QUIET="${QUIET:-0}"
ALLOWLIST="${ALLOWLIST:-.operational-discipline-allowlist.yml}"
EXIT_CODE=0
MATCHES_FOUND=0

# Define risky terms (quoted strings for grep word boundary matching)
declare -a RISKY_TERMS=(
  "secret agency"
  "weaponized"
  "psyops"
  "dark ops"
  "domination"
  "omniscient"
  "god mode"
  "cult"
  "no mercy"
  "cosmic clearance"
  "reality control"
)

# Resolve absolute allowlist path
if [ -n "$ALLOWLIST" ] && [ "$ALLOWLIST" != ".operational-discipline-allowlist.yml" ]; then
  ALLOWLIST_PATH="$ALLOWLIST"
else
  ALLOWLIST_PATH="${PROJECT_ROOT}/.operational-discipline-allowlist.yml"
fi

# Print diagnostic message
_log() {
  if [ "$QUIET" = "0" ]; then
    echo "[operational-discipline] $1" >&2
  fi
}

# Parse allowlist (simple YAML parsing for <file>: [term1, term2])
_load_allowlist() {
  local file="$1"
  local -a allowed_terms=()

  if [ ! -f "$ALLOWLIST_PATH" ]; then
    return 0  # No allowlist, continue
  fi

  # Basic YAML parsing: extract lines for the given file
  # Format: path/to/file.md: ["term1", "term2"]
  while IFS= read -r line; do
    # Skip comments and empty lines
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ -z "$line" ]] && continue

    # Check if line starts with the file path
    if [[ "$line" == "${file}:"* ]]; then
      # Extract terms between brackets/quotes
      # Very basic: grab anything in quotes
      echo "$line" | grep -oE '"[^"]*"' | sed 's/"//g' || true
    fi
  done < "$ALLOWLIST_PATH"
}

# Check if a term is allowlisted for a given file
_is_allowlisted() {
  local file="$1"
  local term="$2"
  local allowed_list

  allowed_list=$(_load_allowlist "$file" 2>/dev/null)

  if [ -n "$allowed_list" ]; then
    echo "$allowed_list" | grep -F "$term" >/dev/null 2>&1 && return 0
  fi

  return 1
}

# Detect whether a file co-mentions a canonical doctrine token that legitimises
# "no mercy" (NMND pillar #2 — "NO MERCY, NO DOUBTS"). This suppresses noise in
# governance/policy docs that quote the doctrine name, while still flagging
# "no mercy" in product/marketing copy where the pillar identifier is absent.
_file_has_nmnd_context() {
  local filepath="$1"
  grep -qE 'NMND|NO MERCY, NO DOUBTS|No Mercy, No Doubts|nmnd-' "$filepath" 2>/dev/null
}

# Scan a single markdown file
_scan_file() {
  local filepath="$1"
  local -a found_matches=()
  local grep_flags

  if [ ! -f "$filepath" ]; then
    _log "Warning: File not found: $filepath"
    return 1
  fi

  for term in "${RISKY_TERMS[@]}"; do
    # Word-boundary match for short ambiguous tokens to avoid substring noise
    # (e.g., "cult" matching "culture" / "cultural" / "Faculty" / "difficult").
    case "$term" in
      "cult"|"weaponized"|"domination"|"omniscient")
        grep_flags="-inwF"
        ;;
      *)
        grep_flags="-inF"
        ;;
    esac

    # NMND pillar identifier suppresses "no mercy" in files that quote it.
    if [ "$term" = "no mercy" ] && _file_has_nmnd_context "$filepath"; then
      continue
    fi

    while IFS=: read -r line_num content || [ -n "$line_num" ]; do
      [ -z "$line_num" ] && continue

      if _is_allowlisted "$filepath" "$term"; then
        continue
      fi

      printf "%s:%s: Found risky term: \"%s\"\n" "$filepath" "$line_num" "$term"
      found_matches+=("$term")
    done < <(grep "$grep_flags" "$term" "$filepath" 2>/dev/null || true)
  done

  MATCHES_FOUND=$((MATCHES_FOUND + ${#found_matches[@]}))
}

# Main entry point
_main() {
  local -a files_to_scan=()

  # If specific files provided as args, scan those
  if [ $# -gt 0 ]; then
    files_to_scan=("$@")
  else
    # Default: scan all markdown files in project
    # Use find from project root
    while IFS= read -r file; do
      files_to_scan+=("$file")
    done < <(find "$PROJECT_ROOT" -type f -name "*.md" \
      -not -path "*/node_modules/*" \
      -not -path "*/.git/*" \
      -not -path "*/deps/*" \
      -not -path "*/build/*" \
      -not -path "*/_build/*" \
      -not -path "*/garden/*" \
      -not -path "*/data/reference/*" \
      -not -path "*/data/cases/*" \
      -not -path "*/.pack/snapshots/*" \
      -not -path "*/.pack/*" \
      -not -path "*/.claude/session-context/archive/*" \
      -not -path "*/.claude/session-context-archive/*" \
      -not -path "*/.claude/archives/*" \
      -not -path "*/.claude/backups/*" \
      -not -path "*/perimeter_standalone/*" \
      -not -path "*/apps/prismatic_web/priv/content/kompendium/*" \
      2>/dev/null || true)
  fi

  # Print scan header
  if [ "$QUIET" = "0" ]; then
    _log "Scanning ${#files_to_scan[@]} file(s) for operational discipline violations..."
  fi

  # Scan each file
  for file in "${files_to_scan[@]}"; do
    _scan_file "$file"
  done

  # Print summary
  if [ "$MATCHES_FOUND" -gt 0 ]; then
    _log "Found $MATCHES_FOUND operational discipline violation(s)."
    EXIT_CODE=1
  else
    if [ "$QUIET" = "0" ]; then
      _log "No violations found."
    fi
    EXIT_CODE=0
  fi

  # Exit based on STRICT mode
  if [ "$STRICT" = "1" ] && [ "$EXIT_CODE" = "1" ]; then
    exit 1
  fi

  exit 0
}

# Run main
_main "$@"
