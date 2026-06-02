#!/usr/bin/env bash
# =============================================================================
# scripts/ci/local-ci-doctor.sh — Local CI Environment Health Check
# =============================================================================
#
# Validates the local CI environment before execution. Checks:
#   1. gitlab-ci-local installed and version compatible
#   2. Docker daemon running and accessible
#   3. Git repository state (clean or consistent)
#   4. .gitlab-ci-local-variables.yml optional config present
#   5. Port availability (5432 postgres, 7700 meilisearch, 4000 phoenix)
#   6. Docker connectivity and resource availability
#
# Exit codes:
#   0 — all critical checks pass (environment ready)
#   1 — critical check failed (environment broken)
#   2 — warnings present (environment partial, may work)
#
# Environment variables (optional):
#   SKIP_DOCKER_CHECK    set to 1 to skip Docker connectivity test
#   SKIP_PORT_CHECK      set to 1 to skip port conflict detection
#   VERBOSE              set to 1 for detailed output
#
# Usage:
#   ./scripts/ci/local-ci-doctor.sh
#   ./scripts/ci/local-ci-doctor.sh --verbose
#   SKIP_PORT_CHECK=1 ./scripts/ci/local-ci-doctor.sh
#
# WHY: Pre-execution validation prevents cryptic failures during job runs.
# Local CI setup is often overlooked; this catches common issues upfront.
# =============================================================================

set -euo pipefail

# ==============================================================================
# Configuration & State
# ==============================================================================

readonly SCRIPT_NAME="$(basename "$0")"
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# ANSI colors (safe for CI logs)
# WHY: ANSI-C quoting ($'...') interprets the ESC escape at definition time so
# printf '%s' emits a real ESC byte instead of the literal characters \033.
readonly RED=$'\033[0;31m'
readonly GREEN=$'\033[0;32m'
readonly YELLOW=$'\033[1;33m'
readonly BLUE=$'\033[0;34m'
readonly NC=$'\033[0m'  # No Color

# Counters
CRITICAL_FAILURES=0
WARNINGS=0
CHECKS_PASSED=0

# Flags
VERBOSE="${VERBOSE:-0}"

# ==============================================================================
# Helper Functions
# ==============================================================================

log_critical() {
  printf '%s[FAIL]%s %s\n' "$RED" "$NC" "$1" >&2
  CRITICAL_FAILURES=$((CRITICAL_FAILURES + 1))
}

log_warning() {
  printf '%s[WARN]%s %s\n' "$YELLOW" "$NC" "$1" >&2
  WARNINGS=$((WARNINGS + 1))
}

log_pass() {
  printf '%s[PASS]%s %s\n' "$GREEN" "$NC" "$1"
  CHECKS_PASSED=$((CHECKS_PASSED + 1))
}

log_info() {
  printf '%s[INFO]%s %s\n' "$BLUE" "$NC" "$1"
}

log_verbose() {
  if [ "$VERBOSE" = "1" ]; then
    printf '%s[VERBOSE]%s %s\n' "$BLUE" "$NC" "$1"
  fi
}

command_exists() {
  command -v "$1" >/dev/null 2>&1
}

# ==============================================================================
# Check 1: gitlab-ci-local Installation
# ==============================================================================

check_gitlab_ci_local() {
  log_info "Check 1/6: gitlab-ci-local availability"

  if ! command_exists gitlab-ci-local; then
    log_critical "gitlab-ci-local not found in PATH"
    log_info "Install via: npm install -g @barebones/gitlab-ci-local"
    log_info "Or via: brew install gitlab-ci-local (macOS)"
    return 1
  fi

  local version
  version=$(gitlab-ci-local --version 2>/dev/null || echo "unknown")
  log_pass "gitlab-ci-local installed (version: $version)"

  if [[ "$version" =~ ^0\. ]]; then
    log_warning "gitlab-ci-local version is < 1.0.0; consider upgrading"
  fi
}

# ==============================================================================
# Check 2: Docker Daemon Running
# ==============================================================================

check_docker_daemon() {
  log_info "Check 2/6: Docker daemon"

  if [ "${SKIP_DOCKER_CHECK:-0}" = "1" ]; then
    log_verbose "SKIP_DOCKER_CHECK=1; skipping Docker validation"
    return 0
  fi

  if ! command_exists docker; then
    log_critical "docker command not found; install Docker Desktop or docker CLI"
    return 1
  fi

  if ! docker ps >/dev/null 2>&1; then
    log_critical "Docker daemon not accessible; start Docker or check socket permissions"
    log_info "macOS: open /Applications/Docker.app"
    log_info "Linux: sudo systemctl start docker"
    return 1
  fi

  log_pass "Docker daemon running and accessible"
}

# ==============================================================================
# Check 3: Git Repository State
# ==============================================================================

check_git_state() {
  log_info "Check 3/6: Git repository state"

  if [ ! -d "$REPO_ROOT/.git" ]; then
    log_critical "Not in a Git repository (.git missing)"
    return 1
  fi

  if ! git -C "$REPO_ROOT" rev-parse HEAD >/dev/null 2>&1; then
    log_critical "Git HEAD is invalid (rebase/merge in progress?)"
    return 1
  fi

  local dirty_files
  dirty_files=$(git -C "$REPO_ROOT" status --porcelain 2>/dev/null | wc -l)

  if [ "$dirty_files" -gt 0 ]; then
    log_warning "Working directory has $dirty_files uncommitted changes"
    if [ "$VERBOSE" = "1" ]; then
      git -C "$REPO_ROOT" status --short | sed 's/^/  /'
    fi
  else
    log_pass "Git working directory is clean"
  fi
}

# ==============================================================================
# Check 4: Configuration Files
# ==============================================================================

check_config_files() {
  log_info "Check 4/6: Configuration files"

  local root_yaml="$REPO_ROOT/.gitlab-ci.yml"
  if [ ! -f "$root_yaml" ]; then
    log_critical ".gitlab-ci.yml missing (not a GitLab CI repository)"
    return 1
  fi
  log_pass ".gitlab-ci.yml present"

  local local_vars="$REPO_ROOT/.gitlab-ci-local-variables.yml"
  if [ ! -f "$local_vars" ]; then
    log_warning ".gitlab-ci-local-variables.yml not found (optional)"
  else
    log_pass ".gitlab-ci-local-variables.yml present"
  fi

  local local_ci_dir="$REPO_ROOT/.gitlab-ci-local"
  if [ ! -d "$local_ci_dir" ]; then
    log_warning ".gitlab-ci-local/ directory not found (will be created on first run)"
  else
    log_pass ".gitlab-ci-local/ directory present"
  fi
}

# ==============================================================================
# Check 5: Port Availability
# ==============================================================================

check_ports() {
  log_info "Check 5/6: Port availability"

  if [ "${SKIP_PORT_CHECK:-0}" = "1" ]; then
    log_verbose "SKIP_PORT_CHECK=1; skipping port checks"
    return 0
  fi

  # WHY: Port conflicts are common and prevent service startup.
  # We check early to surface the issue before long job execution.
  local ports_in_use=0

  # NOTE: no 6379/Redis check — platform doctrine forbids Redis (ETS/DETS/Cachex).
  for port_info in "5432:PostgreSQL" "7700:Meilisearch" "4000:Phoenix dev server"; do
    local port="${port_info%%:*}"
    local service="${port_info##*:}"

    if command_exists lsof; then
      if lsof -i ":$port" >/dev/null 2>&1; then
        local proc_info
        proc_info=$(lsof -i ":$port" 2>/dev/null | tail -1 | awk '{print $1, "PID", $2}' || echo "unknown")
        log_warning "Port $port ($service) in use by: $proc_info"
        ports_in_use=$((ports_in_use + 1))
      else
        log_verbose "Port $port ($service) available"
      fi
    elif command_exists netstat; then
      if netstat -tuln 2>/dev/null | grep -q ":$port "; then
        log_warning "Port $port ($service) may be in use"
        ports_in_use=$((ports_in_use + 1))
      fi
    else
      log_verbose "Port check tool unavailable (lsof/netstat missing)"
    fi
  done

  if [ "$ports_in_use" -gt 0 ]; then
    log_warning "Found $ports_in_use port conflicts; local services may fail"
  else
    log_pass "All critical ports available"
  fi
}

# ==============================================================================
# Check 6: Docker Resources
# ==============================================================================

check_docker_resources() {
  log_info "Check 6/6: Docker resources"

  if [ "${SKIP_DOCKER_CHECK:-0}" = "1" ]; then
    return 0
  fi

  if ! command_exists docker; then
    log_verbose "Docker not available; skipping resource check"
    return 0
  fi

  local disk_usage
  disk_usage=$(docker system df 2>/dev/null | tail -1 | awk '{print $2}' || echo "N/A")
  log_verbose "Docker total disk: $disk_usage"

  # WHY: `wc -l` pads with whitespace on macOS and pipefail can append the
  # `|| echo 0` fallback, producing a multi-line value that breaks `-gt`.
  # tr -dc keeps only digits, guaranteeing a clean integer for comparison.
  local dangling_count
  dangling_count=$(docker images -f "dangling=true" -q 2>/dev/null | wc -l | tr -dc '0-9')
  dangling_count="${dangling_count:-0}"
  if [ "$dangling_count" -gt 5 ]; then
    log_warning "Found $dangling_count dangling Docker images; consider: docker image prune -f"
  fi

  log_pass "Docker resources checked"
}

# ==============================================================================
# Summary & Exit
# ==============================================================================

print_summary() {
  echo ""
  echo "=========================================="
  echo "Local CI Doctor Summary"
  echo "=========================================="
  printf "%s[PASS]%s  %d checks passed\n" "$GREEN" "$NC" "$CHECKS_PASSED"

  if [ "$WARNINGS" -gt 0 ]; then
    printf "%s[WARN]%s  %d warnings\n" "$YELLOW" "$NC" "$WARNINGS"
  fi

  if [ "$CRITICAL_FAILURES" -gt 0 ]; then
    printf "%s[FAIL]%s  %d critical failures\n" "$RED" "$NC" "$CRITICAL_FAILURES"
  fi

  echo "=========================================="

  if [ "$CRITICAL_FAILURES" -gt 0 ]; then
    echo ""
    echo "⚠️  Fix critical failures before running local CI."
    return 1
  fi

  if [ "$WARNINGS" -gt 0 ]; then
    echo ""
    echo "⚠️  Local CI may work with warnings present."
    return 2
  fi

  echo ""
  echo "✅ Environment ready for local CI execution."
  return 0
}

# ==============================================================================
# Main Execution
# ==============================================================================

main() {
  log_info "Local CI Environment Doctor"
  echo ""

  check_gitlab_ci_local || true
  check_docker_daemon || true
  check_git_state || true
  check_config_files || true
  check_ports || true
  check_docker_resources || true

  print_summary
}

trap 'log_critical "Script interrupted"; exit 1' INT TERM

main "$@"
