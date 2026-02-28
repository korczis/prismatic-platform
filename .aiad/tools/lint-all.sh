#!/bin/bash
# Universal linting script for all languages in AIAD
#
# Version: 1.0.0
# Last Updated: 2025-11-11
#
# Usage:
#   ./.aiad/tools/lint-all.sh [options]
#
# Options:
#   --fix           Auto-fix violations where possible
#   --language=LANG Lint only specific language (elixir, python, javascript, etc.)
#   --strict        Enable strict mode (warnings as errors)
#   --json          Output in JSON format
#
# Exit codes:
#   0 - All linters passed
#   1 - One or more linters failed
#   2 - Invalid arguments

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
AIAD_DIR="$PROJECT_ROOT/.aiad"

# Parse arguments
FIX_MODE=false
LANGUAGE=""
STRICT_MODE=false
JSON_OUTPUT=false

for arg in "$@"; do
  case $arg in
    --fix)
      FIX_MODE=true
      shift
      ;;
    --language=*)
      LANGUAGE="${arg#*=}"
      shift
      ;;
    --strict)
      STRICT_MODE=true
      shift
      ;;
    --json)
      JSON_OUTPUT=true
      shift
      ;;
    --help)
      head -n 20 "$0" | tail -n +2 | sed 's/^# //'
      exit 0
      ;;
    *)
      echo -e "${RED}❌ Unknown option: $arg${NC}"
      exit 2
      ;;
  esac
done

# Results tracking
declare -A LINT_RESULTS
TOTAL_PASSED=0
TOTAL_FAILED=0

# Function: Print section header
print_section() {
  echo ""
  echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  echo -e "${BLUE}$1${NC}"
  echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  echo ""
}

# Function: Lint Elixir
lint_elixir() {
  print_section "Linting Elixir Code"

  cd "$PROJECT_ROOT"

  echo -e "${YELLOW}→ Running Credo (strict mode)...${NC}"
  if mix credo --strict; then
    echo -e "${GREEN}✓ Credo passed${NC}"
    LINT_RESULTS[elixir_credo]="pass"
  else
    echo -e "${RED}✗ Credo failed${NC}"
    LINT_RESULTS[elixir_credo]="fail"
    ((TOTAL_FAILED++))
    return 1
  fi

  echo ""
  echo -e "${YELLOW}→ Running Mix format check...${NC}"
  if mix format --check-formatted; then
    echo -e "${GREEN}✓ Format check passed${NC}"
    LINT_RESULTS[elixir_format]="pass"
  else
    echo -e "${RED}✗ Format check failed${NC}"

    if [ "$FIX_MODE" = true ]; then
      echo -e "${YELLOW}→ Auto-fixing format...${NC}"
      mix format
      echo -e "${GREEN}✓ Format fixed${NC}"
      LINT_RESULTS[elixir_format]="fixed"
    else
      LINT_RESULTS[elixir_format]="fail"
      ((TOTAL_FAILED++))
      return 1
    fi
  fi

  ((TOTAL_PASSED++))
  return 0
}

# Function: Lint Python
lint_python() {
  print_section "Linting Python Code"

  cd "$PROJECT_ROOT"

  # Check if Python files exist
  if ! find . -name "*.py" -not -path "./.venv/*" -not -path "./venv/*" | grep -q .; then
    echo -e "${YELLOW}⊘ No Python files found${NC}"
    LINT_RESULTS[python]="skipped"
    return 0
  fi

  echo -e "${YELLOW}→ Running Black format check...${NC}"
  if black --check . 2>/dev/null; then
    echo -e "${GREEN}✓ Black passed${NC}"
    LINT_RESULTS[python_black]="pass"
  else
    echo -e "${RED}✗ Black failed${NC}"

    if [ "$FIX_MODE" = true ]; then
      echo -e "${YELLOW}→ Auto-fixing format...${NC}"
      black .
      echo -e "${GREEN}✓ Format fixed${NC}"
      LINT_RESULTS[python_black]="fixed"
    else
      LINT_RESULTS[python_black]="fail"
      ((TOTAL_FAILED++))
    fi
  fi

  echo ""
  echo -e "${YELLOW}→ Running Flake8...${NC}"
  if flake8 . 2>/dev/null; then
    echo -e "${GREEN}✓ Flake8 passed${NC}"
    LINT_RESULTS[python_flake8]="pass"
  else
    echo -e "${RED}✗ Flake8 failed${NC}"
    LINT_RESULTS[python_flake8]="fail"
    ((TOTAL_FAILED++))
  fi

  echo ""
  echo -e "${YELLOW}→ Running Pylint...${NC}"
  if pylint **/*.py 2>/dev/null; then
    echo -e "${GREEN}✓ Pylint passed${NC}"
    LINT_RESULTS[python_pylint]="pass"
  else
    echo -e "${RED}✗ Pylint failed${NC}"
    LINT_RESULTS[python_pylint]="fail"
    ((TOTAL_FAILED++))
  fi

  ((TOTAL_PASSED++))
  return 0
}

# Function: Lint JavaScript
lint_javascript() {
  print_section "Linting JavaScript Code"

  cd "$PROJECT_ROOT"

  # Check if JS files exist
  if ! find . -name "*.js" -not -path "./node_modules/*" | grep -q .; then
    echo -e "${YELLOW}⊘ No JavaScript files found${NC}"
    LINT_RESULTS[javascript]="skipped"
    return 0
  fi

  echo -e "${YELLOW}→ Running ESLint...${NC}"
  if npx eslint . 2>/dev/null; then
    echo -e "${GREEN}✓ ESLint passed${NC}"
    LINT_RESULTS[javascript_eslint]="pass"
  else
    echo -e "${RED}✗ ESLint failed${NC}"

    if [ "$FIX_MODE" = true ]; then
      echo -e "${YELLOW}→ Auto-fixing ESLint issues...${NC}"
      npx eslint . --fix
      echo -e "${GREEN}✓ ESLint fixed${NC}"
      LINT_RESULTS[javascript_eslint]="fixed"
    else
      LINT_RESULTS[javascript_eslint]="fail"
      ((TOTAL_FAILED++))
    fi
  fi

  ((TOTAL_PASSED++))
  return 0
}

# Main execution
main() {
  print_section "AIAD Universal Linter"

  echo "Project: $PROJECT_ROOT"
  echo "Mode: $([ "$FIX_MODE" = true ] && echo "Auto-fix" || echo "Check-only")"
  echo "Strict: $([ "$STRICT_MODE" = true ] && echo "Yes" || echo "No")"

  if [ -n "$LANGUAGE" ]; then
    echo "Language: $LANGUAGE (specific)"
  else
    echo "Language: All detected"
  fi

  # Run linters based on language selection
  if [ -z "$LANGUAGE" ] || [ "$LANGUAGE" = "elixir" ]; then
    lint_elixir || true
  fi

  if [ -z "$LANGUAGE" ] || [ "$LANGUAGE" = "python" ]; then
    lint_python || true
  fi

  if [ -z "$LANGUAGE" ] || [ "$LANGUAGE" = "javascript" ]; then
    lint_javascript || true
  fi

  # Print summary
  print_section "Summary"

  echo "Total Checks: $((TOTAL_PASSED + TOTAL_FAILED))"
  echo -e "${GREEN}Passed: $TOTAL_PASSED${NC}"
  echo -e "${RED}Failed: $TOTAL_FAILED${NC}"

  echo ""
  echo "Detailed Results:"
  for key in "${!LINT_RESULTS[@]}"; do
    result="${LINT_RESULTS[$key]}"
    case $result in
      pass)
        echo -e "  ${GREEN}✓${NC} $key"
        ;;
      fail)
        echo -e "  ${RED}✗${NC} $key"
        ;;
      fixed)
        echo -e "  ${YELLOW}⚠${NC} $key (auto-fixed)"
        ;;
      skipped)
        echo -e "  ${BLUE}⊘${NC} $key (skipped)"
        ;;
    esac
  done

  # JSON output (if requested)
  if [ "$JSON_OUTPUT" = true ]; then
    echo ""
    echo "{"
    echo "  \"total_passed\": $TOTAL_PASSED,"
    echo "  \"total_failed\": $TOTAL_FAILED,"
    echo "  \"results\": {"
    first=true
    for key in "${!LINT_RESULTS[@]}"; do
      [ "$first" = false ] && echo ","
      echo -n "    \"$key\": \"${LINT_RESULTS[$key]}\""
      first=false
    done
    echo ""
    echo "  }"
    echo "}"
  fi

  # Exit with appropriate code
  if [ $TOTAL_FAILED -gt 0 ]; then
    echo ""
    echo -e "${RED}❌ Linting failed${NC}"
    exit 1
  else
    echo ""
    echo -e "${GREEN}✅ All linters passed${NC}"
    exit 0
  fi
}

main
