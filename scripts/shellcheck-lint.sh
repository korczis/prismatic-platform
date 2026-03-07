#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# ShellCheck Linting Script - Prismatic Platform
# =============================================================================
#
# Comprehensive shell script linting for development and CI.
#
# Usage:
#   ./scripts/shellcheck-lint.sh              # Lint all scripts
#   ./scripts/shellcheck-lint.sh --quick      # Lint only changed scripts
#   ./scripts/shellcheck-lint.sh --fix        # Show fix suggestions
#   ./scripts/shellcheck-lint.sh --ci         # CI mode (machine-readable)
#   ./scripts/shellcheck-lint.sh path/to/file # Lint specific file
#
# Authority: ARCHER SUPREME Quality Enforcement
# Doctrine: NO MERCY, NO DOUBTS
# Version: 1.0.0
# =============================================================================

set -Eeuo pipefail

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Source common library if available
if [[ -f "$SCRIPT_DIR/lib/common.sh" ]]; then
  # shellcheck source=lib/common.sh
  source "$SCRIPT_DIR/lib/common.sh"
else
  # Fallback colors
  RED='\033[0;31m'
  GREEN='\033[0;32m'
  YELLOW='\033[1;33m'
  BLUE='\033[0;34m'
  CYAN='\033[0;36m'
  NC='\033[0m'
  BOLD='\033[1m'
  DIM='\033[2m'
fi

cd "$PROJECT_ROOT"

# Defaults
MODE="full"
SEVERITY="warning"
FORMAT="tty"
FIX_MODE=false
VERBOSE=false
TARGET_FILES=()

# -----------------------------------------------------------------------------
# Argument Parsing
# -----------------------------------------------------------------------------

while [[ $# -gt 0 ]]; do
  case "$1" in
    --quick|-q)
      MODE="quick"
      shift
      ;;
    --full|-f)
      MODE="full"
      shift
      ;;
    --ci)
      MODE="ci"
      FORMAT="gcc"
      shift
      ;;
    --fix)
      FIX_MODE=true
      shift
      ;;
    --verbose|-v)
      VERBOSE=true
      shift
      ;;
    --severity=*)
      SEVERITY="${1#*=}"
      shift
      ;;
    --help|-h)
      cat << 'EOF'
ShellCheck Linting Script - Prismatic Platform

Usage:
  ./scripts/shellcheck-lint.sh [OPTIONS] [FILES...]

Options:
  --quick, -q       Lint only changed scripts (git diff)
  --full, -f        Lint all scripts (default)
  --ci              CI mode (machine-readable output)
  --fix             Show detailed fix suggestions
  --verbose, -v     Show verbose output
  --severity=LEVEL  Set severity (error, warning, info, style)
  --help, -h        Show this help

Examples:
  ./scripts/shellcheck-lint.sh                    # Full lint
  ./scripts/shellcheck-lint.sh --quick            # Changed files only
  ./scripts/shellcheck-lint.sh scripts/deploy.sh  # Specific file
  ./scripts/shellcheck-lint.sh --ci --severity=error  # CI strict mode

Exit Codes:
  0  All scripts pass
  1  One or more scripts have issues
  2  ShellCheck not installed
EOF
      exit 0
      ;;
    -*)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
    *)
      TARGET_FILES+=("$1")
      shift
      ;;
  esac
done

# -----------------------------------------------------------------------------
# Prerequisites Check
# -----------------------------------------------------------------------------

check_shellcheck() {
  if ! command -v shellcheck &>/dev/null; then
    echo -e "${RED}ERROR: shellcheck is not installed${NC}"
    echo ""
    echo "Install with:"
    echo "  macOS:  brew install shellcheck"
    echo "  Ubuntu: apt-get install shellcheck"
    echo "  Fedora: dnf install ShellCheck"
    echo "  Docker: docker run --rm -v \"\$PWD:/mnt\" koalaman/shellcheck:stable"
    echo ""
    echo "Or run via Docker:"
    echo "  docker run --rm -v \"\$PWD:/mnt\" koalaman/shellcheck:stable scripts/*.sh"
    exit 2
  fi

  if $VERBOSE; then
    echo -e "${DIM}ShellCheck version: $(shellcheck --version | head -2 | tail -1)${NC}"
  fi
}

# -----------------------------------------------------------------------------
# Script Discovery
# -----------------------------------------------------------------------------

find_scripts() {
  local scripts=()

  if [[ ${#TARGET_FILES[@]} -gt 0 ]]; then
    # Use provided files
    for file in "${TARGET_FILES[@]}"; do
      if [[ -f "$file" ]]; then
        scripts+=("$file")
      else
        echo -e "${YELLOW}Warning: File not found: $file${NC}" >&2
      fi
    done
  elif [[ "$MODE" == "quick" ]]; then
    # Find changed scripts
    local changed
    if git diff --cached --name-only &>/dev/null; then
      # Staged changes
      changed=$(git diff --cached --name-only | grep -E '\.(sh)$|/pre-|/post-|/commit-msg$' || true)
    fi
    if [[ -z "$changed" ]]; then
      # Unstaged changes
      changed=$(git diff --name-only | grep -E '\.(sh)$|/pre-|/post-|/commit-msg$' || true)
    fi
    if [[ -z "$changed" ]]; then
      # Last commit
      changed=$(git diff --name-only HEAD~1 2>/dev/null | grep -E '\.(sh)$|/pre-|/post-|/commit-msg$' || true)
    fi

    while IFS= read -r script; do
      [[ -n "$script" && -f "$script" ]] && scripts+=("$script")
    done <<< "$changed"
  else
    # Full scan
    while IFS= read -r -d '' script; do
      scripts+=("$script")
    done < <(find scripts .gitlab-ci/scripts .githooks \
      -type f \( -name "*.sh" -o -name "pre-*" -o -name "post-*" -o -name "commit-msg" \) \
      -not -path "*/garden/*" \
      -not -path "*/.git/*" \
      -print0 2>/dev/null)
  fi

  printf '%s\n' "${scripts[@]}"
}

# -----------------------------------------------------------------------------
# Linting
# -----------------------------------------------------------------------------

lint_script() {
  local script="$1"
  local result=0

  # Check if it's actually a shell script
  local shebang
  shebang=$(head -1 "$script" 2>/dev/null || true)

  case "$shebang" in
    *bash*|*sh*|"")
      # It's a shell script, lint it
      if $FIX_MODE; then
        # Show with wiki links for fixes
        if ! shellcheck --severity="$SEVERITY" --format="$FORMAT" --wiki-link-count=3 "$script" 2>&1; then
          result=1
        fi
      else
        if ! shellcheck --severity="$SEVERITY" --format="$FORMAT" "$script" 2>&1; then
          result=1
        fi
      fi
      ;;
    *)
      if $VERBOSE; then
        echo -e "${DIM}Skipping (not shell): $script${NC}"
      fi
      ;;
  esac

  return $result
}

run_lint() {
  local scripts
  mapfile -t scripts < <(find_scripts)

  local total=${#scripts[@]}
  local passed=0
  local failed=0
  local failed_scripts=()

  if [[ $total -eq 0 ]]; then
    echo -e "${GREEN}No shell scripts to check${NC}"
    return 0
  fi

  echo -e "${BOLD}${CYAN}ShellCheck Analysis${NC}"
  echo -e "${DIM}Mode: $MODE | Severity: $SEVERITY | Scripts: $total${NC}"
  echo ""

  for script in "${scripts[@]}"; do
    if [[ "$MODE" != "ci" ]]; then
      echo -ne "  ${CYAN}Checking:${NC} $script... "
    fi

    local output
    output=$(lint_script "$script" 2>&1) || true
    local exit_code=$?

    if [[ -z "$output" ]]; then
      ((passed++))
      if [[ "$MODE" != "ci" ]]; then
        echo -e "${GREEN}OK${NC}"
      fi
    else
      ((failed++))
      failed_scripts+=("$script")
      if [[ "$MODE" != "ci" ]]; then
        echo -e "${RED}FAIL${NC}"
        echo "$output" | sed 's/^/    /'
        echo ""
      else
        echo "$output"
      fi
    fi
  done

  # Summary
  echo ""
  echo -e "${BOLD}Summary${NC}"
  echo -e "  Total:  $total"
  echo -e "  Passed: ${GREEN}$passed${NC}"
  echo -e "  Failed: ${RED}$failed${NC}"

  if [[ $failed -gt 0 ]]; then
    echo ""
    echo -e "${RED}SHELLCHECK FAILED${NC}"
    echo "Scripts with issues:"
    for script in "${failed_scripts[@]}"; do
      echo "  - $script"
    done
    echo ""
    echo "Run with --fix for detailed suggestions:"
    echo "  ./scripts/shellcheck-lint.sh --fix ${failed_scripts[0]}"
    return 1
  fi

  echo ""
  echo -e "${GREEN}SHELLCHECK PASSED${NC}"
  return 0
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------

main() {
  check_shellcheck
  run_lint
}

main
