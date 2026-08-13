#!/bin/bash
set -euo pipefail

# ═══════════════════════════════════════════════════════════════════════════════
# CLI Integration Testing & PATH Verification Suite
# ═══════════════════════════════════════════════════════════════════════════════
#
# Purpose: Comprehensive validation of CLI availability and integration
# Usage: ./scripts/test-cli-integration.sh [--verbose] [--quick] [--fix]
#
# Version: 1.0.0
# Doctrine: DEPS + HYGIENE + ZERO + SEAL
# ═══════════════════════════════════════════════════════════════════════════════

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'
BOLD='\033[1m'

# Options
VERBOSE=${VERBOSE:-false}
QUICK_MODE=false
FIX_MODE=false
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Results tracking
TESTS_PASSED=0
TESTS_FAILED=0
TESTS_SKIPPED=0
ISSUES_FOUND=()

# ─────────────────────────────────────────────────────────────────────────────
# Utility Functions
# ─────────────────────────────────────────────────────────────────────────────

log() { echo -e "${BLUE}▸${NC} $1"; }
log_success() { echo -e "${GREEN}✓${NC} $1"; TESTS_PASSED=$((TESTS_PASSED + 1)); }
log_fail() { echo -e "${RED}✗${NC} $1"; TESTS_FAILED=$((TESTS_FAILED + 1)); ISSUES_FOUND+=("$1"); }
log_skip() { echo -e "${YELLOW}⊘${NC} $1"; TESTS_SKIPPED=$((TESTS_SKIPPED + 1)); }
log_warn() { echo -e "${YELLOW}⚠${NC} $1"; }
log_header() { echo -e "\n${BOLD}${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}\n${BOLD}$1${NC}\n${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"; }

# Test wrapper with timeout
run_test() {
  local test_name="$1"
  local command="$2"
  local expected_pattern="${3:-.}"
  local timeout_sec="${4:-5}"

  if [ "$VERBOSE" = "true" ]; then
    log "Testing: $test_name"
    log "Command: $command"
  fi

  if ! output=$(timeout "$timeout_sec" bash -c "$command" 2>&1); then
    log_fail "$test_name (timeout or error)"
    return 1
  fi

  if echo "$output" | grep -qE "$expected_pattern"; then
    log_success "$test_name"
    return 0
  else
    log_fail "$test_name (pattern not matched: expected '$expected_pattern')"
    if [ "$VERBOSE" = "true" ]; then
      echo "  Got: $output"
    fi
    return 1
  fi
}

cd "$PROJECT_ROOT"

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --verbose) VERBOSE=true; shift ;;
    --quick) QUICK_MODE=true; shift ;;
    --fix) FIX_MODE=true; shift ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

# ═══════════════════════════════════════════════════════════════════════════════
# PHASE 1: PATH VERIFICATION
# ═══════════════════════════════════════════════════════════════════════════════

log_header "PHASE 1: PATH VERIFICATION"

log "Verifying base PATH structure..."
run_test "PATH contains /bin" "echo \$PATH | grep -q '/bin'" "/" 2 || true
run_test "PATH contains /usr/bin" "echo \$PATH | grep -q '/usr/bin'" "/" 2 || true
run_test "PATH contains /usr/local/bin" "echo \$PATH | grep -q '/usr/local/bin'" "/" 2 || true

log "Verifying Prismatic-specific PATH entries..."
for path_entry in ".aiad/bin" "bin" "scripts" ".claude/tools"; do
  full_path="${PROJECT_ROOT}/${path_entry}"
  if [ -d "$full_path" ]; then
    run_test "PATH contains $path_entry" "echo \$PATH | grep -q '$path_entry'" "/" 2 || log_skip "$path_entry not in PATH (may not be loaded via direnv)"
  fi
done

log "Checking for PATH duplicates..."
dup_count=$(echo $PATH | tr ':' '\n' | sort | uniq -c | awk '$1>1 { sum++ } END { print sum+0 }')
if [ "$dup_count" -eq 0 ]; then
  log_success "No duplicate entries in PATH"
else
  log_fail "Found $dup_count duplicate entries in PATH"
fi

# ═══════════════════════════════════════════════════════════════════════════════
# PHASE 2: FOUNDATION CLI VERIFICATION
# ═══════════════════════════════════════════════════════════════════════════════

log_header "PHASE 2: FOUNDATION CLI VERIFICATION"

run_test "Git CLI available" "which git" "/" 3 || log_warn "Git not found in PATH"
run_test "Git version check" "git --version" "git version" 3 || log_warn "Git version check failed"

run_test "Mix CLI available" "which mix" "/" 5 || log_warn "Mix not found in PATH"
run_test "Mix version check" "mix --version" "Mix" 5 || log_warn "Mix version check failed"

run_test "Elixir CLI available" "which elixir" "/" 5 || log_warn "Elixir not found in PATH"
run_test "Elixir version check" "elixir --version" "Elixir" 5 || log_warn "Elixir version check failed"

run_test "Just CLI available" "which just" "/" 3 || log_warn "Just not found in PATH"
run_test "Just version check" "just --version" "just" 3 || log_warn "Just version check failed"

# ═══════════════════════════════════════════════════════════════════════════════
# PHASE 3: PRISMATIC CUSTOM CLI VERIFICATION
# ═══════════════════════════════════════════════════════════════════════════════

log_header "PHASE 3: PRISMATIC CUSTOM CLI VERIFICATION"

# Check AIAD binaries
if [ -d ".aiad/bin" ]; then
  log "Checking AIAD binaries..."
  if [ -x ".aiad/bin/aiad" ]; then
    run_test "AIAD binary executable" "test -x .aiad/bin/aiad && echo 'yes'" "yes" 2
  else
    log_fail "AIAD binary not executable: .aiad/bin/aiad"
  fi

  if [ -x ".aiad/bin/aiad-doctor" ]; then
    run_test "AIAD Doctor binary executable" "test -x .aiad/bin/aiad-doctor && echo 'yes'" "yes" 2
  else
    log_skip "AIAD Doctor binary not found or not executable"
  fi
fi

# Check bin directory binaries
if [ -d "bin" ]; then
  log "Checking bin/ executables..."
  for bin_file in bin/*; do
    if [ -f "$bin_file" ]; then
      bin_name=$(basename "$bin_file")
      if [ -x "$bin_file" ]; then
        run_test "Binary executable: $bin_name" "test -x $bin_file && echo 'yes'" "yes" 2
      else
        log_warn "Binary not executable: $bin_name"
      fi
    fi
  done
fi

# ═══════════════════════════════════════════════════════════════════════════════
# PHASE 4: GIT HOOKS CONFIGURATION
# ═══════════════════════════════════════════════════════════════════════════════

log_header "PHASE 4: GIT HOOKS CONFIGURATION"

if [ -d ".githooks" ]; then
  run_test "Git hooks directory exists" "test -d .githooks && echo 'yes'" "yes" 2

  hooks_path=$(git config core.hooksPath 2>/dev/null || echo "")
  if [ "$hooks_path" = ".githooks" ]; then
    log_success "core.hooksPath correctly configured"
  else
    log_fail "core.hooksPath not configured correctly (found: '$hooks_path', expected: '.githooks')"
  fi

  # Check core hooks are executable
  for hook in "pre-commit" "pre-push" "commit-msg"; do
    if [ -f ".githooks/$hook" ]; then
      if [ -x ".githooks/$hook" ]; then
        log_success "Hook executable: $hook"
      else
        log_fail "Hook not executable: $hook"
        if [ "$FIX_MODE" = "true" ]; then
          chmod +x ".githooks/$hook"
          log "Fixed: chmod +x .githooks/$hook"
        fi
      fi
    fi
  done

  # Check hook subdirectories
  if [ -d ".githooks/pre-commit.d" ]; then
    hook_count=$(find .githooks/pre-commit.d -type f | wc -l)
    if [ "$hook_count" -gt 0 ]; then
      log_success "Found $hook_count pre-commit hook handlers"
    else
      log_skip "pre-commit.d directory exists but is empty"
    fi
  fi
else
  log_fail "Git hooks directory not found: .githooks"
fi

# ═══════════════════════════════════════════════════════════════════════════════
# PHASE 5: ENVIRONMENT VALIDATION
# ═══════════════════════════════════════════════════════════════════════════════

log_header "PHASE 5: ENVIRONMENT VALIDATION"

# Check critical environment variables
if [ -n "${MIX_ENV:-}" ]; then
  if [[ "$MIX_ENV" =~ ^(dev|test|prod)$ ]]; then
    log_success "MIX_ENV set correctly: $MIX_ENV"
  else
    log_fail "MIX_ENV has unexpected value: $MIX_ENV"
  fi
else
  log_skip "MIX_ENV not set"
fi

if [ -n "$PWD" ] && [ -d "$PWD" ]; then
  log_success "PWD is valid: $PWD"
else
  log_fail "PWD is invalid or not set"
fi

if [ -n "$HOME" ] && [ -d "$HOME" ]; then
  log_success "HOME is valid: $HOME"
else
  log_fail "HOME is invalid or not set"
fi

# Check for banned bypass variables (NMND doctrine)
log "Checking for banned bypass variables..."
banned_vars=("SKIP_QUALITY_GATES" "SKIP_PRE_COMMIT" "SKIP_HOOKS" "NO_VERIFY")
bypass_found=false
for var in "${banned_vars[@]}"; do
  if [ -n "${!var:-}" ]; then
    log_fail "Banned bypass variable detected: $var"
    bypass_found=true
  fi
done
if [ "$bypass_found" = "false" ]; then
  log_success "No banned bypass variables detected"
fi

# ═══════════════════════════════════════════════════════════════════════════════
# PHASE 6: CROSS-CLI INTEGRATION TESTS
# ═══════════════════════════════════════════════════════════════════════════════

if [ "$QUICK_MODE" != "true" ]; then
  log_header "PHASE 6: CROSS-CLI INTEGRATION TESTS"

  # Git + Mix integration
  log "Testing Git + Mix integration..."
  if [ -d ".git" ] && command -v mix &> /dev/null; then
    if git rev-parse --git-dir &>/dev/null && mix --version &>/dev/null; then
      log_success "Git and Mix are integrated"
    else
      log_fail "Git/Mix integration check failed"
    fi
  fi

  # Git + Just integration
  log "Testing Git + Just integration..."
  if [ -f "justfile" ] && command -v just &> /dev/null; then
    if just --list &>/dev/null; then
      log_success "Just recipes are discoverable"
    else
      log_fail "Just recipes not discoverable"
    fi
  fi

  # Direnv integration
  log "Testing direnv integration..."
  if [ -f ".envrc" ]; then
    if command -v direnv &> /dev/null; then
      log_success "direnv is available"
      if direnv status 2>&1 | grep -q "allowed\|Allowed\|loaded"; then
        log_success "direnv has loaded .envrc"
      else
        log_warn "direnv status: $(direnv status 2>&1 | head -1)"
      fi
    else
      log_warn "direnv not installed but .envrc present"
    fi
  fi
fi

# ═══════════════════════════════════════════════════════════════════════════════
# PHASE 7: SCRIPT ACCESSIBILITY
# ═══════════════════════════════════════════════════════════════════════════════

if [ "$QUICK_MODE" != "true" ]; then
  log_header "PHASE 7: SCRIPT ACCESSIBILITY"

  # Check scripts directory
  if [ -d "scripts" ]; then
    script_count=$(find scripts -name "*.sh" -type f | wc -l)
    log "Found $script_count shell scripts"

    # Check for non-executable scripts
    non_exec=$(find scripts -name "*.sh" -type f ! -executable | wc -l)
    if [ "$non_exec" -eq 0 ]; then
      log_success "All scripts are executable"
    else
      log_fail "Found $non_exec non-executable scripts"
      if [ "$FIX_MODE" = "true" ]; then
        find scripts -name "*.sh" -type f ! -executable -exec chmod +x {} \;
        log "Fixed: chmod +x applied to all scripts"
      fi
    fi
  fi
fi

# ═══════════════════════════════════════════════════════════════════════════════
# PHASE 8: SUMMARY & REPORT
# ═══════════════════════════════════════════════════════════════════════════════

log_header "TEST SUMMARY"

echo ""
echo -e "${BOLD}Results:${NC}"
echo -e "  ${GREEN}✓ Passed:${NC}  $TESTS_PASSED"
echo -e "  ${RED}✗ Failed:${NC}  $TESTS_FAILED"
echo -e "  ${YELLOW}⊘ Skipped:${NC} $TESTS_SKIPPED"
echo ""

if [ "$TESTS_FAILED" -gt 0 ]; then
  echo -e "${RED}${BOLD}Issues Found:${NC}"
  for issue in "${ISSUES_FOUND[@]}"; do
    echo -e "  ${RED}•${NC} $issue"
  done
  echo ""
  echo -e "${YELLOW}To fix common issues, run:${NC}"
  echo "  ./scripts/test-cli-integration.sh --fix"
  echo ""
  exit 1
else
  echo -e "${GREEN}${BOLD}All checks passed! Environment is healthy.${NC}"
  echo ""
  exit 0
fi
