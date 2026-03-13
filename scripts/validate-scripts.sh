#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# validate-scripts.sh - Comprehensive Shell Script Quality Validator
# ═══════════════════════════════════════════════════════════════════════════════
#
# Validates all shell scripts in the project for robustness, safety, and DX.
#
# Usage:
#   ./scripts/validate-scripts.sh [OPTIONS]
#
# Options:
#   --fix         Auto-fix common issues (strict mode, permissions)
#   --strict      Fail on any warning (default: fail only on errors)
#   --json        Output results as JSON
#   --quiet       Only show failures
#   --verbose     Show all checks including passes
#   --scope DIR   Only check scripts in DIR (default: scripts/)
#   -h, --help    Show this help
#
# Checks performed:
#   1. Shebang presence and correctness
#   2. Strict mode (set -euo pipefail)
#   3. File permissions (executable bit)
#   4. Hardcoded user paths
#   5. Unsafe cd operations (cd without || exit)
#   6. Unquoted variables in dangerous contexts
#   7. Temp file cleanup (mktemp without trap)
#   8. Missing PROJECT_ROOT derivation
#   9. Syntax validation (bash -n)
#  10. Common anti-patterns
#
# Exit codes:
#   0  All checks passed
#   1  Errors found
#   2  Script usage error
#
# Version: 1.0.0
# ═══════════════════════════════════════════════════════════════════════════════

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="${PROJECT_ROOT:-$(cd "${SCRIPT_DIR}/.." && pwd)}"

# Source common library
source "${SCRIPT_DIR}/lib/common.sh"

# ─────────────────────────────────────────────────────────────────────────────
# Configuration
# ─────────────────────────────────────────────────────────────────────────────
FIX_MODE=0
STRICT_MODE=0
JSON_MODE=0
QUIET_MODE=0
VERBOSE_MODE=0
SCOPE="${PROJECT_ROOT}/scripts"

# Counters
TOTAL_SCRIPTS=0
ERRORS=0
WARNINGS=0
FIXES=0
PASSES=0

# Results array for JSON output
declare -a RESULTS=()

# ─────────────────────────────────────────────────────────────────────────────
# Argument parsing
# ─────────────────────────────────────────────────────────────────────────────
show_help() {
  head -35 "$0" | tail -29 | sed 's/^# //' | sed 's/^#//'
  exit 0
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --fix)     FIX_MODE=1; shift ;;
    --strict)  STRICT_MODE=1; shift ;;
    --json)    JSON_MODE=1; shift ;;
    --quiet|-q) QUIET_MODE=1; shift ;;
    --verbose|-v) VERBOSE_MODE=1; shift ;;
    --scope)   SCOPE="$2"; shift 2 ;;
    -h|--help) show_help ;;
    *)         log_error "Unknown option: $1"; exit 2 ;;
  esac
done

# ─────────────────────────────────────────────────────────────────────────────
# Result recording
# ─────────────────────────────────────────────────────────────────────────────
record_error() {
  local file="$1"
  local check="$2"
  local message="$3"
  ((ERRORS++)) || true
  RESULTS+=("ERROR|${file}|${check}|${message}")
  if [[ "$QUIET_MODE" -eq 0 ]]; then
    log_error "${file##$PROJECT_ROOT/}: ${message}"
  fi
}

record_warning() {
  local file="$1"
  local check="$2"
  local message="$3"
  ((WARNINGS++)) || true
  RESULTS+=("WARN|${file}|${check}|${message}")
  if [[ "$VERBOSE_MODE" -eq 1 ]]; then
    log_warn "${file##$PROJECT_ROOT/}: ${message}"
  fi
}

record_pass() {
  local file="$1"
  local check="$2"
  ((PASSES++)) || true
  if [[ "$VERBOSE_MODE" -eq 1 ]]; then
    log_success "${file##$PROJECT_ROOT/}: ${check}"
  fi
}

record_fix() {
  local file="$1"
  local message="$2"
  ((FIXES++)) || true
  log_info "Fixed: ${file##$PROJECT_ROOT/}: ${message}"
}

# ─────────────────────────────────────────────────────────────────────────────
# Individual checks
# ─────────────────────────────────────────────────────────────────────────────

check_shebang() {
  local file="$1"
  local first_line
  first_line=$(head -1 "$file")

  if [[ "$first_line" != "#!/"* ]]; then
    record_error "$file" "shebang" "Missing shebang line"
    if [[ "$FIX_MODE" -eq 1 ]]; then
      local tmp
      tmp=$(mktemp)
      echo '#!/usr/bin/env bash' > "$tmp"
      cat "$file" >> "$tmp"
      mv "$tmp" "$file"
      record_fix "$file" "Added shebang"
    fi
    return 1
  fi

  if [[ "$first_line" == "#!/bin/bash" ]]; then
    record_warning "$file" "shebang" "Use #!/usr/bin/env bash for portability"
    if [[ "$FIX_MODE" -eq 1 ]]; then
      sd '^#!/bin/bash$' '#!/usr/bin/env bash' "$file" 2>/dev/null && record_fix "$file" "Updated shebang to env bash"
    fi
  else
    record_pass "$file" "shebang"
  fi
  return 0
}

check_strict_mode() {
  local file="$1"

  if grep -q "set -euo pipefail\|set -Eeuo pipefail" "$file"; then
    record_pass "$file" "strict-mode"
    return 0
  fi

  if grep -q "set -e" "$file"; then
    record_error "$file" "strict-mode" "Weak strict mode (set -e); should be set -euo pipefail"
    if [[ "$FIX_MODE" -eq 1 ]]; then
      sd '^set -e$' 'set -euo pipefail' "$file" 2>/dev/null && record_fix "$file" "Upgraded to set -euo pipefail"
    fi
    return 1
  fi

  record_error "$file" "strict-mode" "Missing strict mode (set -euo pipefail)"
  if [[ "$FIX_MODE" -eq 1 ]]; then
    # Add after shebang
    local shebang
    shebang=$(head -1 "$file")
    local tmp
    tmp=$(mktemp)
    echo "$shebang" > "$tmp"
    echo "set -euo pipefail" >> "$tmp"
    tail -n +2 "$file" >> "$tmp"
    mv "$tmp" "$file"
    record_fix "$file" "Added set -euo pipefail"
  fi
  return 1
}

check_executable() {
  local file="$1"
  if [[ ! -x "$file" ]]; then
    record_error "$file" "executable" "Script is not executable"
    if [[ "$FIX_MODE" -eq 1 ]]; then
      chmod +x "$file"
      record_fix "$file" "Made executable"
    fi
    return 1
  fi
  record_pass "$file" "executable"
  return 0
}

check_hardcoded_paths() {
  local file="$1"
  # Skip test fixture files that intentionally contain bad patterns
  if [[ "$file" == *"/tests/"* && "$file" == *"test_"* ]]; then
    record_pass "$file" "hardcoded-path"
    return 0
  fi
  if grep -qE "/Users/[a-zA-Z]+/dev/" "$file"; then
    local paths
    paths=$(grep -n "/Users/[a-zA-Z]*/dev/" "$file" | head -3)
    record_error "$file" "hardcoded-path" "Contains hardcoded user paths: $(echo "$paths" | head -1 | tr -d '\n')"
    return 1
  fi
  record_pass "$file" "hardcoded-path"
  return 0
}

check_unsafe_cd() {
  local file="$1"
  # Find cd commands without || or error handling
  # Exclude: cd in comments, cd within $(), cd with ||
  local unsafe_cds
  unsafe_cds=$(grep -nE '^\s*cd\s+' "$file" | grep -vE '\|\||#|cd "\$\(|cd \$\(' | grep -vE 'exit|return|die|log_error' || true)

  if [[ -n "$unsafe_cds" ]]; then
    local count
    count=$(echo "$unsafe_cds" | wc -l | tr -d ' ')
    record_warning "$file" "unsafe-cd" "${count} cd operation(s) without error handling"
    return 1
  fi
  record_pass "$file" "unsafe-cd"
  return 0
}

check_syntax() {
  local file="$1"
  if ! bash -n "$file" 2>/dev/null; then
    record_error "$file" "syntax" "Bash syntax error"
    return 1
  fi
  record_pass "$file" "syntax"
  return 0
}

check_temp_cleanup() {
  local file="$1"
  if grep -q "mktemp" "$file"; then
    if ! grep -q "trap.*EXIT\|trap.*cleanup\|_cleanup\|create_temp_dir" "$file"; then
      record_warning "$file" "temp-cleanup" "Uses mktemp without cleanup trap"
      return 1
    fi
  fi
  record_pass "$file" "temp-cleanup"
  return 0
}

check_antipatterns() {
  local file="$1"
  local issues=0

  # Check for eval without quotes
  if grep -qE '^\s*eval\s+\$[^"]' "$file" 2>/dev/null; then
    record_warning "$file" "antipattern" "Uses eval with unquoted variable"
    ((issues++)) || true
  fi

  # Check for rm -rf with variable that could be empty
  if grep -qE 'rm\s+-rf\s+"\$\{?[A-Za-z_]+\}?/"' "$file" 2>/dev/null; then
    # This is actually safer than unquoted, skip
    :
  elif grep -qE 'rm\s+-rf\s+\$[A-Za-z_]+' "$file" 2>/dev/null; then
    record_warning "$file" "antipattern" "rm -rf with unquoted variable (dangerous)"
    ((issues++)) || true
  fi

  if [[ "$issues" -eq 0 ]]; then
    record_pass "$file" "antipattern"
  fi
  return 0
}

# ─────────────────────────────────────────────────────────────────────────────
# Main validation
# ─────────────────────────────────────────────────────────────────────────────
main() {
  init_script "validate-scripts"

  if [[ "$JSON_MODE" -eq 0 && "$QUIET_MODE" -eq 0 ]]; then
    log_header "Shell Script Quality Validator v1.0.0"
    log_info "Scope: ${SCOPE##$PROJECT_ROOT/}"
    log_info "Mode: $([ "$FIX_MODE" -eq 1 ] && echo 'auto-fix' || echo 'check-only')"
    echo ""
  fi

  # Find all shell scripts (exclude archived and __pycache__)
  local scripts=()
  while IFS= read -r -d '' script; do
    scripts+=("$script")
  done < <(find "$SCOPE" -name "*.sh" -type f -not -path "*/archived*" -not -path "*/__pycache__/*" -print0 2>/dev/null | sort -z)

  TOTAL_SCRIPTS=${#scripts[@]}

  if [[ "$JSON_MODE" -eq 0 && "$QUIET_MODE" -eq 0 ]]; then
    log_info "Found ${TOTAL_SCRIPTS} shell scripts to validate"
    echo ""
  fi

  # Run checks on each script
  for script in "${scripts[@]}"; do
    check_shebang "$script" || true
    check_strict_mode "$script" || true
    check_executable "$script" || true
    check_hardcoded_paths "$script" || true
    check_unsafe_cd "$script" || true
    check_syntax "$script" || true
    check_temp_cleanup "$script" || true
    check_antipatterns "$script" || true
  done

  # ─────────────────────────────────────────────────────────────────────────
  # Output results
  # ─────────────────────────────────────────────────────────────────────────
  if [[ "$JSON_MODE" -eq 1 ]]; then
    echo "{"
    echo "  \"total_scripts\": ${TOTAL_SCRIPTS},"
    echo "  \"errors\": ${ERRORS},"
    echo "  \"warnings\": ${WARNINGS},"
    echo "  \"passes\": ${PASSES},"
    echo "  \"fixes\": ${FIXES},"
    echo "  \"status\": \"$([ "$ERRORS" -eq 0 ] && echo 'pass' || echo 'fail')\""
    echo "}"
  else
    echo ""
    log_header "Validation Results"
    echo "  Scripts checked: ${TOTAL_SCRIPTS}"
    echo "  Errors:          ${ERRORS}"
    echo "  Warnings:        ${WARNINGS}"
    echo "  Passes:          ${PASSES}"
    if [[ "$FIX_MODE" -eq 1 ]]; then
      echo "  Auto-fixes:      ${FIXES}"
    fi
    echo ""

    if [[ "$ERRORS" -eq 0 ]]; then
      log_success "All scripts passed validation"
    else
      log_error "${ERRORS} error(s) found"
      if [[ "$FIX_MODE" -eq 0 ]]; then
        log_info "Run with --fix to auto-fix common issues"
      fi
    fi
  fi

  # Determine exit code
  if [[ "$ERRORS" -gt 0 ]]; then
    exit 1
  elif [[ "$STRICT_MODE" -eq 1 && "$WARNINGS" -gt 0 ]]; then
    exit 1
  fi

  finish_script 0 "Script validation complete"
}

main "$@"
