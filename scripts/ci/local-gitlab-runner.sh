#!/usr/bin/env bash
# local-gitlab-runner.sh — Interface to GitLab Runner for local CI job execution
#
# Usage:
#   scripts/ci/local-gitlab-runner.sh list              # list known quality jobs
#   scripts/ci/local-gitlab-runner.sh run <job>         # run a specific CI job locally
#   scripts/ci/local-gitlab-runner.sh doctor            # check runner health
#
# Safety:
#   - Deploy/release jobs are blocked unless ALLOW_LOCAL_DEPLOY_JOB=1
#   - Safe local env loaded from scripts/ci/ci-env.local (if present)
#   - Registration tokens are NEVER printed

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

COMMAND="${1:-doctor}"
JOB_ARG="${2:-}"
ALLOW_LOCAL_DEPLOY_JOB="${ALLOW_LOCAL_DEPLOY_JOB:-0}"

# Jobs blocked locally (deploy/release/production)
BLOCKED_JOBS_PATTERN="deploy:|release:|production:|staging:|canary:|rollback:|migration:|fly:"

section() { echo ""; echo "=== $* ==="; }
info()    { echo "[info] $*"; }
warn()    { echo "[warn] $*"; }
fail_exit() { echo "[FAIL] $*"; exit 1; }

# Load safe local env (no secrets)
LOCAL_ENV="$REPO_ROOT/scripts/ci/ci-env.local"
if [ -f "$LOCAL_ENV" ]; then
  # shellcheck disable=SC1090
  source "$LOCAL_ENV"
  info "Loaded: $LOCAL_ENV"
fi

case "$COMMAND" in
  doctor)
    section "local-gitlab-runner doctor"

    echo -n "  gitlab-runner: "
    if command -v gitlab-runner &>/dev/null; then
      gitlab-runner --version | head -1
    else
      echo "NOT FOUND — install: brew install gitlab-runner"
    fi

    echo -n "  docker:        "
    if command -v docker &>/dev/null; then
      docker --version 2>/dev/null | head -1
    else
      echo "NOT FOUND"
    fi

    echo -n "  docker daemon: "
    if docker info &>/dev/null 2>&1; then
      echo "running"
    else
      echo "not running (start Docker Desktop)"
    fi

    echo -n "  runner list:   "
    if gitlab-runner list 2>&1 | grep -q "executor"; then
      echo "registered"
      gitlab-runner list 2>&1 | grep -v "^$" | grep -v "Listing" | head -5
    else
      echo "no runners registered"
    fi

    echo ""
    info "To start Docker: open -a Docker"
    info "To register runner: gitlab-runner register"
    ;;

  list)
    section "Quality jobs available for local execution"
    echo ""
    echo "  CANONICAL SCRIPT EQUIVALENTS (recommended):"
    echo "  -----------------------------------------------"
    echo "  quality:fast         -> scripts/ci/quality-fast.sh"
    echo "  quality:unified      -> scripts/ci/quality-full.sh"
    echo "  quality:comprehensive -> scripts/ci/quality-full.sh"
    echo "  quality:parity       -> scripts/ci/quality-parity-check.sh"
    echo "  doctrine:enforcement -> mix check.doctrines (within quality-full.sh)"
    echo ""
    echo "  GITLAB RUNNER (docker executor, requires Docker):"
    echo "  -----------------------------------------------"
    echo "  Run any of the above via local runner with correct tags:"
    echo "  gitlab-runner exec docker <job-name> --docker-image elixir:1.17-otp-27"
    echo ""
    echo "  BLOCKED LOCALLY (deploy/release jobs):"
    echo "  -----------------------------------------------"
    echo "  deploy:*             -> blocked (requires ALLOW_LOCAL_DEPLOY_JOB=1)"
    echo "  release:*            -> blocked"
    echo "  production:*         -> blocked"
    ;;

  run)
    if [ -z "$JOB_ARG" ]; then
      fail_exit "Usage: $0 run <job-name>"
    fi

    section "Running job: $JOB_ARG"

    # Block deploy jobs
    if echo "$JOB_ARG" | grep -qE "$BLOCKED_JOBS_PATTERN"; then
      if [ "$ALLOW_LOCAL_DEPLOY_JOB" != "1" ]; then
        fail_exit "Job '$JOB_ARG' is a deploy/release job. Blocked locally. Set ALLOW_LOCAL_DEPLOY_JOB=1 to override (dangerous)."
      else
        warn "ALLOW_LOCAL_DEPLOY_JOB=1 — running deploy job locally (dangerous)"
      fi
    fi

    # Map known CI job names to canonical scripts
    case "$JOB_ARG" in
      quality:fast|"quality fast")
        exec bash "$REPO_ROOT/scripts/ci/quality-fast.sh"
        ;;
      quality:unified|quality:comprehensive|"quality:full")
        exec bash "$REPO_ROOT/scripts/ci/quality-full.sh"
        ;;
      quality:parity|"parity check")
        exec bash "$REPO_ROOT/scripts/ci/quality-parity-check.sh"
        ;;
      "doctrine:enforcement"|"doctrine enforcement")
        exec mix check.doctrines
        ;;
      "doctrine:no-verify-detector")
        echo "[info] doctrine:no-verify-detector: checking for bypass markers"
        exec bash "$REPO_ROOT/.githooks/pre-commit.d/47-bypass-counter" 2>&1 || true
        ;;
      *)
        # Try direct gitlab-runner exec
        if command -v gitlab-runner &>/dev/null; then
          info "Attempting: gitlab-runner exec docker '$JOB_ARG'"
          info "Note: Local runner uses tags [local, macos, docker-local, development]"
          info "      SaaS jobs (saas-linux-*) cannot run locally."
          exec gitlab-runner exec docker "$JOB_ARG" \
            --docker-image "elixir:1.17-otp-27" \
            --env "MIX_ENV=test" \
            --env "CI=true" 2>&1
        else
          fail_exit "Unknown job '$JOB_ARG' and gitlab-runner not installed. Use canonical scripts instead."
        fi
        ;;
    esac
    ;;

  *)
    echo "Usage: $0 {doctor|list|run <job>}"
    exit 1
    ;;
esac
