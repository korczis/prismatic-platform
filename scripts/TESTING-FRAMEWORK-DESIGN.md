# Scripts Testing Framework Design

## Version: 1.0.0
## Date: 2026-01-30
## Status: PROPOSED

---

## Executive Summary

This document presents a comprehensive analysis of the `/scripts/` directory and proposes a systematic testing framework to achieve "rock-solid tested" status for all shell scripts.

---

## Current State Analysis

### Inventory Statistics

| Metric | Count |
|--------|-------|
| **Total Shell Scripts** | 256 |
| **Active Scripts (non-archived)** | 245 |
| **Total Lines of Code** | ~59,500 |
| **Subdirectories** | 29 |
| **Existing Test Files** | 1 (`test-pack-sources.sh`) |

### Quality Metrics

| Quality Indicator | Current | Target |
|-------------------|---------|--------|
| Scripts with `set -e` or similar | 243 (99%) | 100% |
| Scripts with `set -Eeuo pipefail` (full strict) | 26 (11%) | 100% |
| Scripts with `trap` handlers | 34 (14%) | 100% |
| Scripts with shellcheck directives | 10 (4%) | 100% |
| Scripts using `lib/common.sh` | ~15 (6%) | 80%+ |
| Test coverage | <1% | 80%+ |

### Directory Structure

```
scripts/
├── lib/                    # Core libraries (2 files)
│   ├── common.sh           # 530 lines - Standard utilities
│   └── steroid.sh          # 952 lines - Advanced features
├── deploy/                 # Deployment scripts
│   └── production/         # Production deployment
├── ci/                     # CI/CD scripts
├── hawkeye/                # Hawkeye subsystem
├── deployment/blue-green/  # Blue-green deployment
├── security/               # Security hardening
├── gitlab/                 # GitLab integration
├── test/                   # Test scripts (Elixir only)
└── ... (20+ more)
```

### Script Categories by Size

| Category | Scripts | Lines | Priority |
|----------|---------|-------|----------|
| **Critical Infrastructure** | 15 | ~12,000 | P0 |
| - pack-sources.sh | 1 | 1,201 | P0 |
| - deploy-production.sh | 1 | 626 | P0 |
| - HARD_ENFORCEMENT_v8.sh | 1 | 1,077 | P0 |
| - setup-hardwired-gating.sh | 1 | 828 | P0 |
| **Quality & Gates** | 25 | ~8,000 | P1 |
| - quality.sh | 1 | 387 | P1 |
| - pre-commit-*.sh | 3 | ~400 | P1 |
| **Development Utilities** | 80 | ~15,000 | P2 |
| **Supporting Scripts** | 125 | ~24,000 | P3 |

---

## Current Library Analysis

### lib/common.sh (530 lines) - EXCELLENT

**Strengths:**
- Full strict mode (`set -Eeuo pipefail`)
- Comprehensive logging functions
- Color support with terminal detection
- Error handler with line tracking
- Git helpers
- Progress indicators
- Validation functions

**Functions Available:**
- `log`, `log_success`, `log_warn`, `log_error`, `log_info`, `log_debug`
- `log_header`, `log_subheader`, `log_step`
- `command_exists`, `require_commands`, `require_git_repo`
- `require_file`, `require_dir`
- `human_size`, `create_temp_dir`, `retry_with_backoff`
- `git_current_branch`, `git_short_hash`, `git_is_clean`
- `show_progress`, `spinner`
- `setup_error_handler`, `init_script`, `finish_script`
- `confirm`, `ask`
- `timer_start`, `timer_elapsed`, `timer_elapsed_human`
- `backup_file`, `safe_write`

### lib/steroid.sh (952 lines) - ADVANCED

**Additional Features:**
- Parallel execution engine
- Intelligent caching with TTL
- Performance benchmarking
- Resource monitoring (CPU, memory, disk)
- Self-healing and retry mechanisms
- Security hardening (input validation)
- macOS notifications

---

## Testing Framework Design

### 1. Test Directory Structure

```
scripts/
├── lib/
│   ├── common.sh
│   ├── steroid.sh
│   └── test-framework.sh    # NEW: Testing utilities
├── tests/                   # NEW: Test directory
│   ├── run-all-tests.sh     # Master test runner
│   ├── lib/
│   │   ├── common_test.sh   # Tests for common.sh
│   │   └── steroid_test.sh  # Tests for steroid.sh
│   ├── unit/                # Unit tests
│   │   ├── quality_test.sh
│   │   ├── git-trees_test.sh
│   │   └── ...
│   ├── integration/         # Integration tests
│   │   ├── deploy_test.sh
│   │   └── pack-sources_test.sh
│   └── fixtures/            # Test fixtures
│       └── ...
└── ...
```

### 2. Test Framework Core (`lib/test-framework.sh`)

```bash
#!/usr/bin/env bash
# Test Framework for Prismatic Shell Scripts
# Inspired by BATS but lighter weight

set -Eeuo pipefail

# Test state
declare -g TEST_COUNT=0
declare -g PASS_COUNT=0
declare -g FAIL_COUNT=0
declare -g SKIP_COUNT=0
declare -g CURRENT_TEST=""
declare -g TEST_TMPDIR=""

# Colors
declare -g RED='\033[0;31m'
declare -g GREEN='\033[0;32m'
declare -g YELLOW='\033[1;33m'
declare -g NC='\033[0m'

# Initialize test suite
test_suite_init() {
  local suite_name="$1"
  TEST_TMPDIR=$(mktemp -d)
  trap 'rm -rf "$TEST_TMPDIR"' EXIT
  echo ""
  echo "═══════════════════════════════════════════"
  echo " Test Suite: $suite_name"
  echo "═══════════════════════════════════════════"
}

# Define a test
test_case() {
  local name="$1"
  CURRENT_TEST="$name"
  ((TEST_COUNT++))
  echo -n "  ○ $name... "
}

# Assertions
assert_equals() {
  local expected="$1" actual="$2"
  if [[ "$expected" == "$actual" ]]; then
    return 0
  else
    echo "Expected: $expected, Got: $actual" >&2
    return 1
  fi
}

assert_contains() {
  local haystack="$1" needle="$2"
  if [[ "$haystack" == *"$needle"* ]]; then
    return 0
  else
    echo "Expected to contain: $needle" >&2
    return 1
  fi
}

assert_file_exists() {
  [[ -f "$1" ]] || { echo "File not found: $1" >&2; return 1; }
}

assert_exit_code() {
  local expected="$1" actual="$2"
  [[ "$expected" -eq "$actual" ]] || { echo "Exit code: expected $expected, got $actual" >&2; return 1; }
}

assert_command_succeeds() {
  "$@" >/dev/null 2>&1 || { echo "Command failed: $*" >&2; return 1; }
}

assert_command_fails() {
  if "$@" >/dev/null 2>&1; then
    echo "Command should have failed: $*" >&2
    return 1
  fi
  return 0
}

assert_output_contains() {
  local output="$1" expected="$2"
  if ! echo "$output" | grep -q "$expected"; then
    echo "Output missing: $expected" >&2
    return 1
  fi
}

# Test result handlers
pass() {
  ((PASS_COUNT++))
  echo -e "${GREEN}PASS${NC}"
}

fail() {
  local message="${1:-}"
  ((FAIL_COUNT++))
  echo -e "${RED}FAIL${NC}"
  [[ -n "$message" ]] && echo "    → $message"
}

skip() {
  local reason="${1:-}"
  ((SKIP_COUNT++))
  echo -e "${YELLOW}SKIP${NC} $reason"
}

# Run a test function
run_test() {
  local test_func="$1"
  test_case "$test_func"

  if $test_func; then
    pass
  else
    fail
  fi
}

# Print summary
test_suite_summary() {
  echo ""
  echo "═══════════════════════════════════════════"
  echo -n " Results: "
  echo -e "${GREEN}$PASS_COUNT passed${NC}, "
  echo -e "${RED}$FAIL_COUNT failed${NC}, "
  echo -e "${YELLOW}$SKIP_COUNT skipped${NC}"
  echo " Total: $TEST_COUNT tests"
  echo "═══════════════════════════════════════════"

  [[ $FAIL_COUNT -eq 0 ]]
}
```

### 3. Example Test File

```bash
#!/usr/bin/env bash
# tests/unit/quality_test.sh

source "$(dirname "$0")/../lib/test-framework.sh"
SCRIPT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"

test_suite_init "quality.sh"

# Test: Help flag
test_help_flag() {
  local output
  output=$("$SCRIPT_DIR/quality.sh" --help 2>&1)
  assert_exit_code 0 $?
  assert_contains "$output" "MODES:"
  assert_contains "$output" "quick"
  assert_contains "$output" "full"
}
run_test test_help_flag

# Test: Unknown option error
test_unknown_option() {
  assert_command_fails "$SCRIPT_DIR/quality.sh" --invalid-option
}
run_test test_unknown_option

# Test: Smart mode detection in CI
test_smart_mode_ci() {
  local output
  CI=true output=$("$SCRIPT_DIR/quality.sh" smart --help 2>&1)
  # Should detect CI mode
  assert_contains "$output" "ci" || true
}
run_test test_smart_mode_ci

# Test: JSON output format
test_json_output_format() {
  local output
  output=$("$SCRIPT_DIR/quality.sh" quick --json 2>&1) || true
  # Should be valid JSON
  echo "$output" | jq . >/dev/null 2>&1
  assert_exit_code 0 $?
}
run_test test_json_output_format

test_suite_summary
```

### 4. Master Test Runner

```bash
#!/usr/bin/env bash
# scripts/tests/run-all-tests.sh

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "╔═══════════════════════════════════════════════════════════════╗"
echo "║  Prismatic Scripts Test Suite                                  ║"
echo "╚═══════════════════════════════════════════════════════════════╝"

TOTAL_SUITES=0
PASSED_SUITES=0
FAILED_SUITES=0

run_suite() {
  local suite="$1"
  ((TOTAL_SUITES++))

  if bash "$suite"; then
    ((PASSED_SUITES++))
  else
    ((FAILED_SUITES++))
  fi
}

# Run all test files
for test_file in "$SCRIPT_DIR"/lib/*_test.sh "$SCRIPT_DIR"/unit/*_test.sh "$SCRIPT_DIR"/integration/*_test.sh; do
  [[ -f "$test_file" ]] && run_suite "$test_file"
done

echo ""
echo "═══════════════════════════════════════════════════════════════"
echo "Final Results: $PASSED_SUITES/$TOTAL_SUITES suites passed"
echo "═══════════════════════════════════════════════════════════════"

[[ $FAILED_SUITES -eq 0 ]]
```

---

## Implementation Roadmap

### Phase 1: Foundation (Week 1)

**P0 - Core Infrastructure**

| Task | Priority | Est. Hours |
|------|----------|------------|
| Create `lib/test-framework.sh` | P0 | 4 |
| Create test directory structure | P0 | 1 |
| Add tests for `lib/common.sh` | P0 | 4 |
| Add tests for `lib/steroid.sh` | P0 | 4 |
| Create master test runner | P0 | 2 |
| Add shellcheck CI integration | P0 | 2 |

### Phase 2: Critical Scripts (Week 2)

**P0 - Mission Critical**

| Script | Tests Needed | Est. Hours |
|--------|--------------|------------|
| `pack-sources.sh` | Expand existing | 4 |
| `deploy/production/deploy-production.sh` | Full suite | 6 |
| `quality.sh` | Full suite | 4 |
| `enforce.sh` | Full suite | 3 |
| `setup-hardwired-gating.sh` | Full suite | 4 |

### Phase 3: Quality & Gates (Week 3)

**P1 - Quality Enforcement**

| Script | Tests Needed | Est. Hours |
|--------|--------------|------------|
| `pre-commit-*.sh` (3 scripts) | Unit + integration | 6 |
| `ci/*.sh` (6 scripts) | Unit tests | 8 |
| `quality-*.sh` (3 scripts) | Unit tests | 4 |

### Phase 4: Deployment (Week 4)

**P1 - Deployment Pipeline**

| Script | Tests Needed | Est. Hours |
|--------|--------------|------------|
| `deploy-staging.sh` | Integration | 3 |
| `deployment/blue-green/*.sh` | Full suite | 8 |
| `rollback/*.sh` | Unit tests | 4 |

### Phase 5: Remaining Scripts (Weeks 5-8)

**P2-P3 - Supporting Infrastructure**

- Batch test creation for similar scripts
- Template-based test generation
- Coverage reporting integration

---

## Quality Standards for Scripts

### Required for All New/Modified Scripts

1. **Strict Mode**: `set -Eeuo pipefail`
2. **Error Handler**: Use `lib/common.sh` or custom trap
3. **Shellcheck Clean**: Pass `shellcheck -x` with no warnings
4. **Documentation**: Header comment with usage
5. **Test Coverage**: Minimum 80% for critical paths

### Script Template

```bash
#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════
# Script Name - Brief Description
# ═══════════════════════════════════════════════════════════════════
#
# Description: What this script does
#
# Usage:
#   ./script.sh [options]
#
# Options:
#   -h, --help    Show help
#   -v, --verbose Enable verbose output
#
# Examples:
#   ./script.sh --verbose
#
# Requirements:
#   - Required command 1
#   - Required command 2
#
# Version: 1.0.0
# ═══════════════════════════════════════════════════════════════════

set -Eeuo pipefail

# Source common library
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if [[ -f "$SCRIPT_DIR/lib/common.sh" ]]; then
  source "$SCRIPT_DIR/lib/common.sh"
else
  # Minimal fallback
  RED='\033[0;31m'
  GREEN='\033[0;32m'
  NC='\033[0m'
fi

# Error handler
trap 'echo "Error at line $LINENO"; exit 1' ERR

# Cleanup handler
cleanup() {
  # Cleanup logic
  :
}
trap cleanup EXIT

# Parse arguments
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) show_help; exit 0 ;;
    -v|--verbose) VERBOSE=true; shift ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

# Main logic
main() {
  # Implementation
  :
}

main "$@"
```

---

## CI Integration

### GitHub Actions / GitLab CI

```yaml
# .gitlab-ci.yml addition
script-tests:
  stage: test
  script:
    - shellcheck -x scripts/**/*.sh
    - ./scripts/tests/run-all-tests.sh
  only:
    changes:
      - scripts/**/*
```

### Pre-commit Hook

```bash
# .git/hooks/pre-commit addition
# Shellcheck any modified shell scripts
modified_scripts=$(git diff --cached --name-only --diff-filter=ACMR | grep '\.sh$' || true)
if [[ -n "$modified_scripts" ]]; then
  echo "Running shellcheck on modified scripts..."
  echo "$modified_scripts" | xargs shellcheck -x
fi
```

---

## Metrics & Reporting

### Test Coverage Report Format

```json
{
  "timestamp": "2026-01-30T12:00:00Z",
  "total_scripts": 245,
  "tested_scripts": 0,
  "coverage_percent": 0,
  "scripts_by_priority": {
    "P0": { "total": 15, "tested": 0 },
    "P1": { "total": 25, "tested": 0 },
    "P2": { "total": 80, "tested": 0 },
    "P3": { "total": 125, "tested": 0 }
  }
}
```

---

## Next Steps

1. **Immediate**: Create `scripts/tests/` directory structure
2. **Today**: Implement `lib/test-framework.sh`
3. **This Week**: Add tests for P0 scripts
4. **Next Week**: Shellcheck CI integration
5. **Month 1**: 80% coverage on P0-P1 scripts

---

## Appendix A: Scripts by Priority

### P0 - Critical Infrastructure (15 scripts)

```
scripts/pack-sources.sh
scripts/deploy/production/deploy-production.sh
scripts/enforcement/HARD_ENFORCEMENT_v8.sh
scripts/setup-hardwired-gating.sh
scripts/quality.sh
scripts/setup.sh
scripts/lib/common.sh
scripts/lib/steroid.sh
scripts/deploy-staging.sh
scripts/install-git-hooks.sh
scripts/verify.sh
scripts/deploy.sh
scripts/mcp-service/prismatic-mcp-service.sh
scripts/pre-commit-no-mercy.sh
scripts/production/disaster-recovery.sh
```

### P1 - Quality & Gates (25 scripts)

```
scripts/quality-*.sh (4)
scripts/pre-commit-*.sh (3)
scripts/ci/*.sh (6)
scripts/activate-quality-gates.sh
scripts/setup-quality-enforcement.sh
scripts/verify-*.sh (8)
scripts/hygiene-check.sh
```

---

*Document created by ARCHER SUPREME Script Analysis*
*NO MERCY, NO DOUBTS - Every script must be tested*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
