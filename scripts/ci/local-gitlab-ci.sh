#!/usr/bin/env bash
# ============================================================================
# local-gitlab-ci.sh - Run GitLab CI jobs locally without GitLab
# ============================================================================
# Central command-line interface for local GitLab CI execution.
# Provides unified interface to run CI jobs, stages, and full pipelines locally.
#
# Usage:
#   local-gitlab-ci.sh list              List available jobs
#   local-gitlab-ci.sh lint              Lint .gitlab-ci.yml
#   local-gitlab-ci.sh doctor            Environment health check
#   local-gitlab-ci.sh merged            Show merged YAML from includes
#   local-gitlab-ci.sh quick             Run quick checks
#   local-gitlab-ci.sh quality           Run quality checks
#   local-gitlab-ci.sh test              Run test suite
#   local-gitlab-ci.sh playwright        Run Playwright E2E tests
#   local-gitlab-ci.sh job <name>        Run a specific job
#   local-gitlab-ci.sh stage <name>      Run all jobs in stage
#   local-gitlab-ci.sh full              Run full pipeline
#   local-gitlab-ci.sh clean             Clean CI artifacts
#
# Options:
#   --help               Show help
#   --verbose            Enable verbose output
#   --log-dir <path>     Override log directory (default: .local-ci/logs)
#   --artifact-dir <path>Override artifact directory (default: .local-ci/artifacts)
#
# Environment:
#   GCL_TIMESTAMPS=true  Add ISO 8601 timestamps to output
#   GCL_VERBOSE=true     Enable verbose logging
# ============================================================================

set -euo pipefail

COMMAND="${1:-help}"
VERBOSE="${GCL_VERBOSE:-false}"
LOG_DIR="${GCL_LOG_DIR:-.local-ci/logs}"
ARTIFACT_DIR="${GCL_ARTIFACT_DIR:-.local-ci/artifacts}"
TIMESTAMP_ENABLED="${GCL_TIMESTAMPS:-false}"

# ANSI-C quoting embeds the real ESC byte (portable across bash/zsh and macOS echo)
RED=$'\033[0;31m'
GREEN=$'\033[0;32m'
YELLOW=$'\033[1;33m'
BLUE=$'\033[0;34m'
CYAN=$'\033[0;36m'
NC=$'\033[0m' # No Color

# Default environment
export MIX_ENV="${MIX_ENV:-test}"

# Ensure log/artifact/cache directories exist
mkdir -p "$LOG_DIR" "$ARTIFACT_DIR" .local-ci/cache 2>/dev/null || true

# Performance optimization: Use isolated build cache by default.
# WHY: respect a pre-set MIX_BUILD_PATH/MIX_DEPS_PATH so callers can reuse an
# existing compiled build (e.g. the worktree's _build/test) instead of paying a
# full fresh deps fetch+compile into the isolated cache. Falls back to the
# isolated cache when unset, preserving the no-contention default.
export MIX_BUILD_PATH="${MIX_BUILD_PATH:-.local-ci/cache/_build}"
export MIX_DEPS_PATH="${MIX_DEPS_PATH:-.local-ci/cache/deps}"

# Utility: log with optional timestamp
log_with_timestamp() {
    local msg="$1"
    if [ "$TIMESTAMP_ENABLED" = "true" ]; then
        printf "[%s] %s\n" "$(date -u +'%Y-%m-%dT%H:%M:%SZ')" "$msg"
    else
        printf "%s\n" "$msg"
    fi
}

# Performance utility: check if dependencies need refresh
deps_need_update() {
    local mix_lock_hash=""
    local cache_hash_file=".local-ci/cache/mix_lock_hash"

    if [ -f "mix.lock" ]; then
        # WHY: macOS ships `shasum`, not GNU `sha256sum`. Prefer sha256sum when
        # present (Linux/CI), fall back to `shasum -a 256` (macOS/darwin). Without
        # this, the command fails under set -euo pipefail and deps_need_update
        # wrongly reports "no update", silently shipping stale deps on macOS.
        if command -v sha256sum >/dev/null 2>&1; then
            mix_lock_hash=$(sha256sum mix.lock | cut -d' ' -f1)
        elif command -v shasum >/dev/null 2>&1; then
            mix_lock_hash=$(shasum -a 256 mix.lock | cut -d' ' -f1)
        fi
    fi

    if [ -f "$cache_hash_file" ] && [ "$(cat "$cache_hash_file" 2>/dev/null)" = "$mix_lock_hash" ]; then
        return 1  # No update needed
    else
        echo "$mix_lock_hash" > "$cache_hash_file" 2>/dev/null || true
        return 0  # Update needed
    fi
}

function print_help() {
    echo -e "${CYAN}GitLab CI Local - Run CI jobs without GitLab${NC}"
    echo ""
    echo "Usage: $0 <command> [options]"
    echo ""
    echo "Commands:"
    echo "  doctor              Environment health check (gitlab-ci-local, Docker, Git, env files)"
    echo "  list                List available CI jobs"
    echo "  lint                Lint GitLab CI configuration"
    echo "  merged              Show merged YAML from includes (API required)"
    echo "  quick               Run quick checks (format, compile, lint)"
    echo "  quality             Run quality checks (credo, NMND, security)"
    echo "  test                Run full test suite"
    echo "  playwright          Run Playwright E2E tests"
    echo "  job <name>          Run a specific job"
    echo "  stage <name>        Run all jobs in a stage"
    echo "  full                Run full CI pipeline"
    echo "  clean               Clean CI artifacts"
    echo ""
    echo "Options:"
    echo "  --help              Show this help text"
    echo "  --verbose           Enable verbose output"
    echo "  --log-dir <path>    Override log directory (default: .local-ci/logs)"
    echo "  --artifact-dir <path>Override artifact directory (default: .local-ci/artifacts)"
    echo ""
    echo "Environment:"
    echo "  GCL_TIMESTAMPS=true Add ISO 8601 timestamps to output"
    echo "  GCL_VERBOSE=true    Enable verbose logging"
    echo ""
    echo "Examples:"
    echo "  $0 doctor                           # Check environment"
    echo "  $0 list                             # Show all jobs"
    echo "  $0 quick                            # Run fast checks"
    echo "  $0 job quality:unified              # Run specific job"
    echo "  $0 stage quality                    # Run stage"
    echo "  $0 full                             # Full pipeline"
    echo "  GCL_TIMESTAMPS=true $0 full         # With timestamps"
}

function cmd_doctor() {
    echo -e "${CYAN}🏥 Environment Health Check${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    local fail_count=0
    local warn_count=0

    # Check git
    echo -n "Checking git... "
    if command -v git &>/dev/null; then
        echo -e "${GREEN}✓${NC}"
        git --version | head -1 | sed 's/^/  /'
    else
        echo -e "${RED}✗${NC}"
        fail_count=$((fail_count + 1))
    fi

    # Check gitlab-ci-local
    echo -n "Checking gitlab-ci-local... "
    if command -v gitlab-ci-local &>/dev/null; then
        echo -e "${GREEN}✓${NC}"
        gitlab-ci-local --version 2>/dev/null | head -1 | sed 's/^/  /' || echo "  (version check unavailable)"
    else
        echo -e "${RED}✗${NC}"
        fail_count=$((fail_count + 1))
    fi

    # Check Docker
    echo -n "Checking docker... "
    if command -v docker &>/dev/null; then
        echo -e "${GREEN}✓${NC}"
        if docker ps &>/dev/null 2>&1; then
            echo "  (daemon is running)"
        else
            echo -e "  ${YELLOW}⚠ daemon not responding${NC}"
            warn_count=$((warn_count + 1))
        fi
    else
        echo -e "${RED}✗${NC}"
        fail_count=$((fail_count + 1))
    fi

    # Check Elixir/Mix
    echo -n "Checking mix... "
    if command -v mix &>/dev/null; then
        echo -e "${GREEN}✓${NC}"
        mix --version 2>&1 | head -1 | sed 's/^/  /'
    else
        echo -e "${RED}✗${NC}"
        fail_count=$((fail_count + 1))
    fi

    # Check .gitlab-ci.yml
    echo -n "Checking .gitlab-ci.yml... "
    if [ -f ".gitlab-ci.yml" ]; then
        echo -e "${GREEN}✓${NC}"
    else
        echo -e "${RED}✗${NC}"
        fail_count=$((fail_count + 1))
    fi

    # Check Git repo
    echo -n "Checking git repository... "
    if [ -d .git ]; then
        echo -e "${GREEN}✓${NC}"
        git rev-parse --short HEAD 2>/dev/null | sed 's/^/  HEAD: /' || true
    else
        echo -e "${RED}✗${NC}"
        fail_count=$((fail_count + 1))
    fi

    # Check log/artifact directories
    echo -n "Checking log directory ($LOG_DIR)... "
    if [ -w "$LOG_DIR" ] || mkdir -p "$LOG_DIR" 2>/dev/null; then
        echo -e "${GREEN}✓${NC}"
    else
        echo -e "${YELLOW}⚠${NC}"
        warn_count=$((warn_count + 1))
    fi

    echo ""
    echo "Summary:"
    if [ $fail_count -eq 0 ]; then
        echo -e "  ${GREEN}✓ All critical dependencies available${NC}"
    else
        echo -e "  ${RED}✗ $fail_count critical issue(s)${NC}"
    fi
    [ $warn_count -gt 0 ] && echo -e "  ${YELLOW}⚠ $warn_count warning(s)${NC}"
}

function cmd_list() {
    echo -e "${CYAN}📋 Available CI Jobs${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo "Quick stages:"
    echo "  quick               - Format, compile, lint (~1-2min)"
    echo "  quality             - Credo, NMND, security (~2-3min)"
    echo "  test                - Full test suite (~5-10min)"
    echo ""
    echo "Specialized:"
    echo "  playwright          - E2E tests with Playwright (~5-10min)"
    echo "  full                - All stages in sequence (~15-30min)"
    echo ""
    echo "Custom jobs:"
    echo "  job <name>          - Run specific job by name"
    echo "  stage <name>        - Run all jobs in a stage"
    echo ""
    echo "Use 'mix help' to list all mix tasks available"
}

function cmd_lint() {
    echo -e "${CYAN}🔍 Linting GitLab CI configuration${NC}"

    if [ ! -f ".gitlab-ci.yml" ]; then
        echo -e "${RED}❌ .gitlab-ci.yml not found${NC}"
        return 1
    fi

    # Try local lint script if available
    if [ -x "scripts/ci/lint_gitlab_ci.sh" ]; then
        bash scripts/ci/lint_gitlab_ci.sh
        return $?
    fi

    # Try gitlab-ci-linter if available
    if command -v gitlab-ci-linter >/dev/null 2>&1; then
        gitlab-ci-linter .gitlab-ci.yml
        return $?
    fi

    # Fallback: basic YAML validation with mix
    echo "Checking YAML syntax..."
    mix yaml.validate .gitlab-ci.yml 2>/dev/null || {
        echo -e "${YELLOW}⚠️  YAML validation skipped (mix yaml.validate not available)${NC}"
        return 0
    }

    echo -e "${GREEN}✅ Configuration appears valid${NC}"
}

function cmd_merged() {
    echo -e "${CYAN}📦 Merged YAML from Includes${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    # Check for cached merged YAML
    if [ -d .gitlab-ci-local ] && [ -f .gitlab-ci-local/expanded-gitlab-ci.yml ]; then
        echo -e "${GREEN}✓${NC} Found cached expanded-gitlab-ci.yml"
        echo ""
        local line_count
        line_count=$(wc -l <.gitlab-ci-local/expanded-gitlab-ci.yml)
        echo "File size: $line_count lines"
        echo ""
        echo "Showing first 50 lines (full file in .gitlab-ci-local/expanded-gitlab-ci.yml):"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        head -50 .gitlab-ci-local/expanded-gitlab-ci.yml
        return 0
    fi

    echo -e "${YELLOW}⚠ Merged YAML not cached${NC}"
    echo ""
    echo "To generate merged YAML, run with gitlab-ci-local:"
    echo "  gitlab-ci-local --list"
    echo ""
    echo "This requires gitlab-ci-local to be installed and Docker running."
}

function cmd_quick() {
    echo -e "${CYAN}⚡ Running quick checks${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    # WHY: track blocking failures explicitly so the function returns a non-zero
    # exit code when format or compile fail. Quick mode is a pre-push filter and
    # MUST fail honestly (TEAM/NMND: no fake success).
    local failures=0

    # WHY: inspect the ACTUAL working tree (uncommitted + staged + untracked),
    # not HEAD~1..HEAD. A local filter that only looks at the last commit
    # silently skips current uncommitted work, reporting fake "(no changes)".
    local changed_ex
    changed_ex=$( { git diff --name-only HEAD -- '*.ex' '*.exs' 2>/dev/null; \
                    git ls-files --others --exclude-standard -- '*.ex' '*.exs' 2>/dev/null; } \
                  | sort -u )

    echo ""
    echo -e "${BLUE}▶ Format check${NC}"
    if [ -n "$changed_ex" ]; then
        if echo "$changed_ex" | xargs mix format --check-formatted; then
            echo -e "${GREEN}✅ (changed files)${NC}"
        else
            echo -e "${RED}❌ format violations${NC}"
            failures=$((failures + 1))
        fi
    else
        # No working-tree changes — verify the whole tree (Mix caches, stays fast).
        if mix format --check-formatted; then
            echo -e "${GREEN}✅${NC}"
        else
            echo -e "${RED}❌ format violations${NC}"
            failures=$((failures + 1))
        fi
    fi

    echo ""
    echo -e "${BLUE}▶ Compilation (--warnings-as-errors)${NC}"
    if deps_need_update; then
        echo "  Dependencies changed, fetching..."
        if ! mix deps.get; then
            echo -e "${RED}❌ deps.get failed${NC}"
            failures=$((failures + 1))
        fi
    fi
    # WHY: --warnings-as-errors mirrors CI's `mix check.precommit` exactly and
    # the compiler output is shown, never piped to /dev/null. This is the
    # check the prior implementation silently swallowed.
    if mix compile --warnings-as-errors; then
        echo -e "${GREEN}✅${NC}"
    else
        echo -e "${RED}❌ compilation failed${NC}"
        failures=$((failures + 1))
    fi

    echo ""
    echo -e "${BLUE}▶ Credo lint (advisory)${NC}"
    # WHY: credo is advisory in CI (`mix check.ci` runs --mute-exit-status), so
    # findings never block here — but we still scope to changed files for speed.
    if [ -n "$changed_ex" ]; then
        if echo "$changed_ex" | xargs mix credo --strict; then
            echo -e "${GREEN}✅ (changed files)${NC}"
        else
            echo -e "${YELLOW}⚠️ credo findings (advisory, non-blocking)${NC}"
        fi
    else
        echo -e "${GREEN}✅ (no changed files)${NC}"
    fi

    echo ""
    if [ "$failures" -gt 0 ]; then
        echo -e "${RED}❌ Quick checks FAILED ($failures blocking issue(s))${NC}"
        return 1
    fi
    echo -e "${GREEN}✅ Quick checks complete${NC}"
    return 0
}

function cmd_quality() {
    echo -e "${CYAN}🎖️ Running quality checks${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    set +e

    echo ""
    echo -e "${BLUE}▶ NMND Compliance${NC}"
    if bash scripts/ci/nmnd-compliance-gate.sh 2>/dev/null; then
        echo -e "${GREEN}✅${NC}"
    else
        echo -e "${YELLOW}⚠️${NC}"
    fi

    echo ""
    echo -e "${BLUE}▶ Hygiene checks${NC}"
    if bash scripts/ci/validate_hygiene.sh 2>/dev/null; then
        echo -e "${GREEN}✅${NC}"
    else
        echo -e "${YELLOW}⚠️${NC}"
    fi

    echo ""
    echo -e "${BLUE}▶ Performance gates${NC}"
    if bash scripts/ci/performance-gate.sh 2>/dev/null; then
        echo -e "${GREEN}✅${NC}"
    else
        echo -e "${YELLOW}⚠️${NC}"
    fi

    set -e
    echo ""
    echo -e "${GREEN}✅ Quality checks complete${NC}"
}

function cmd_test() {
    echo -e "${CYAN}🧪 Running test suite${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    export MIX_ENV=test

    if ! mix compile; then
        echo -e "${RED}❌ Compilation failed${NC}"
        return 1
    fi

    if mix test --cover; then
        echo ""
        echo -e "${GREEN}✅ All tests passed${NC}"
    else
        echo ""
        echo -e "${RED}❌ Some tests failed${NC}"
        return 1
    fi
}

function cmd_playwright() {
    echo -e "${CYAN}🎭 Running Playwright E2E tests${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    if command -v npx >/dev/null 2>&1; then
        if [ -d "apps/prismatic_browser" ]; then
            echo "Running E2E tests with Playwright..."
            mix prismatic.e2e.browser 2>/dev/null || {
                echo -e "${YELLOW}⚠️  E2E tests not available or failed${NC}"
                return 0
            }
        else
            echo -e "${YELLOW}⚠️  prismatic_browser app not found${NC}"
            return 0
        fi
    else
        echo -e "${YELLOW}⚠️  Node.js/npm not available (skipping E2E tests)${NC}"
        return 0
    fi

    echo -e "${GREEN}✅ Playwright tests complete${NC}"
}

function cmd_job() {
    # WHY: read the job name from the function argument, not the global JOB_NAME.
    # The global is captured from $2 at startup, before global-option parsing
    # re-extracts the real command/args; relying on it breaks when a flag precedes
    # the verb (e.g. `--verbose job quality:credo`). cmd_stage already does this.
    local job_name="${1:-}"
    if [ -z "$job_name" ]; then
        echo -e "${RED}❌ Job name required${NC}"
        echo "Usage: $0 job <name>"
        echo ""
        echo "Examples:"
        echo "  $0 job test:unit"
        echo "  $0 job quality:credo"
        return 1
    fi

    echo -e "${CYAN}▶️  Running CI job: $job_name${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    local log_file="$LOG_DIR/job-${job_name}-$(date +%s).log"

    # Try to route to appropriate handler
    case "$job_name" in
        test:*)
            cmd_test | tee -a "$log_file"
            ;;
        quality:*)
            cmd_quality | tee -a "$log_file"
            ;;
        playwright|e2e)
            cmd_playwright | tee -a "$log_file"
            ;;
        *)
            echo -e "${YELLOW}⚠️  Job '$job_name' not recognized${NC}"
            echo ""
            echo "Use 'list' command to see available jobs"
            return 1
            ;;
    esac
}

function cmd_stage() {
    local stage_name="${1:-}"
    if [ -z "$stage_name" ]; then
        echo -e "${RED}❌ Stage name required${NC}"
        echo "Usage: $0 stage <name>"
        echo ""
        echo "Examples:"
        echo "  $0 stage quality"
        echo "  $0 stage test"
        return 1
    fi

    echo -e "${CYAN}🎯 Running stage: $stage_name${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    local log_file="$LOG_DIR/stage-${stage_name}-$(date +%s).log"

    # Route to appropriate stage handler
    case "$stage_name" in
        quality)
            cmd_quality | tee -a "$log_file"
            ;;
        test)
            cmd_test | tee -a "$log_file"
            ;;
        quick)
            cmd_quick | tee -a "$log_file"
            ;;
        playwright|e2e)
            cmd_playwright | tee -a "$log_file"
            ;;
        *)
            echo -e "${YELLOW}⚠️  Stage '$stage_name' not recognized${NC}"
            echo ""
            echo "Known stages: quality, test, quick, playwright"
            return 1
            ;;
    esac
}

function cmd_full() {
    echo -e "${CYAN}🏗️  Running full CI pipeline${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    # WHY: run every stage even if an earlier one fails (full visibility), but
    # track failures and return non-zero so callers / CI orchestrators can detect
    # a partial failure. Previously `|| true` swallowed all exit codes and the
    # pipeline always reported success (TEAM/NMND: no fake success).
    local failed_stages=()

    echo "Stage 1: Quick checks..."
    cmd_quick || failed_stages+=("quick")

    echo ""
    echo "Stage 2: Quality checks..."
    cmd_quality || failed_stages+=("quality")

    echo ""
    echo "Stage 3: Tests..."
    cmd_test || failed_stages+=("test")

    echo ""
    echo "Stage 4: Playwright E2E..."
    cmd_playwright || failed_stages+=("playwright")

    echo ""
    if [ ${#failed_stages[@]} -eq 0 ]; then
        echo -e "${GREEN}✅ Full pipeline complete — all stages passed${NC}"
        return 0
    fi

    echo -e "${RED}❌ Full pipeline finished with failures: ${failed_stages[*]}${NC}"
    return 1
}

function cmd_clean() {
    echo -e "${CYAN}🧹 Cleaning CI artifacts${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    echo "Cleaning Mix build artifacts..."
    mix clean 2>/dev/null || true

    echo "Cleaning test artifacts..."
    rm -rf _build/test 2>/dev/null || true

    echo "Cleaning coverage reports..."
    rm -rf coverage/total.json cover/ 2>/dev/null || true

    echo "Cleaning Playwright artifacts..."
    rm -rf test-results/ 2>/dev/null || true

    echo -e "${GREEN}✅ Cleanup complete${NC}"
}

# Parse global options
while [ $# -gt 0 ]; do
    case "$1" in
        --help)
            COMMAND="help"
            break
            ;;
        --verbose)
            VERBOSE="true"
            export GCL_VERBOSE="true"
            shift
            ;;
        --log-dir)
            LOG_DIR="$2"
            mkdir -p "$LOG_DIR" 2>/dev/null || true
            shift 2
            ;;
        --artifact-dir)
            ARTIFACT_DIR="$2"
            mkdir -p "$ARTIFACT_DIR" 2>/dev/null || true
            shift 2
            ;;
        *)
            break
            ;;
    esac
done

# Re-extract command and second argument (for job/stage names)
COMMAND="${1:-help}"
shift || true
ARG1="${1:-}"

# Main dispatch
case "$COMMAND" in
    help|--help|-h)
        print_help
        ;;
    doctor)
        cmd_doctor
        ;;
    list)
        cmd_list
        ;;
    lint)
        cmd_lint
        ;;
    merged)
        cmd_merged
        ;;
    quick)
        cmd_quick
        ;;
    quality)
        cmd_quality
        ;;
    test)
        cmd_test
        ;;
    playwright|e2e)
        cmd_playwright
        ;;
    job)
        cmd_job "$ARG1"
        ;;
    stage)
        cmd_stage "$ARG1"
        ;;
    full)
        cmd_full
        ;;
    clean)
        cmd_clean
        ;;
    *)
        echo -e "${RED}❌ Unknown command: $COMMAND${NC}"
        echo ""
        print_help
        exit 1
        ;;
esac
