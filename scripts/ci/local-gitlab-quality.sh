#!/usr/bin/env bash
# local-gitlab-quality.sh — Run all required GitLab CI quality jobs locally
# Iterates the canonical quality job list and runs each through local runner
# or canonical script equivalent. Fails if any required local-capable job fails.
#
# Remote-only jobs (secret-dependent, SaaS-specific) are documented and skipped.
#
# Usage:
#   scripts/ci/local-gitlab-quality.sh                    # full suite (local dev, pre-push)
#   scripts/ci/local-gitlab-quality.sh --contract-only     # check parity only, don't run
#   scripts/ci/local-gitlab-quality.sh --stage=build       # deps.get + format + compile only
#   scripts/ci/local-gitlab-quality.sh --stage=checks      # doctrine + precommit only
#   scripts/ci/local-gitlab-quality.sh --stage=rest        # credo/truth/gates/security/parity
#
# WHY --stage exists: a single end-to-end run on the lundra CI runner
# (ci:local-mirror:quality, cold cache, concurrent=1, 8 vCPU) blew through a
# 30m then a 60m (the project's build_timeout ceiling) GitLab job timeout —
# `mix check.doctrines` alone varied 11m40s to 36m+ between two cold runs
# with no host resource contention (verified via `docker exec ... ps aux`
# and host `uptime`/`free -h`, 2026-08-30, job 16189651605). No single
# GitLab job timeout can safely be raised further, so the CI job itself is
# split into three GitLab jobs (build -> checks -> rest) chained via
# `needs:`, each with its own bounded timeout, all sharing the same
# `deps/`+`_build/` cache key. Local dev usage (no --stage) is unaffected
# and still runs the complete suite in one shot.

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

CONTRACT_ONLY=0
STAGE="all"
for arg in "$@"; do
  case "$arg" in
    --contract-only) CONTRACT_ONLY=1 ;;
    --stage=*)       STAGE="${arg#--stage=}" ;;
    *)
      echo "FAIL: unknown argument: $arg" >&2
      exit 1
      ;;
  esac
done

case "$STAGE" in
  all|build|checks|rest) ;;
  *)
    echo "FAIL: --stage must be one of: build, checks, rest (got: $STAGE)" >&2
    exit 1
    ;;
esac

PASS=0
FAIL=0
SKIP_REMOTE=0
FAILED_JOBS=()

section()      { echo ""; echo "=== $* ==="; }
job_pass()     { echo "  [pass] $1"; PASS=$((PASS + 1)); }
job_fail()     { echo "  [FAIL] $1"; FAIL=$((FAIL + 1)); FAILED_JOBS+=("$1"); }
job_remote()   { echo "  [remote-only] $1 — $2"; SKIP_REMOTE=$((SKIP_REMOTE + 1)); }

section "local-gitlab-quality — required CI quality jobs"
echo "Date:   $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "Mode:   $([ $CONTRACT_ONLY -eq 1 ] && echo 'contract-only' || echo 'execute')"
echo "Stage:  $STAGE"

# ─────────────────────────────────────────────────────────────────────────────
# REQUIRED QUALITY JOBS (must pass before push)
# Source: .gitlab-ci.yml — quality stage, required = true, allow_failure = false
# ─────────────────────────────────────────────────────────────────────────────

run_or_skip() {
  local job_name="$1"
  local local_cmd="$2"
  local remote_reason="${3:-}"

  if [ -n "$remote_reason" ]; then
    job_remote "$job_name" "$remote_reason"
    return
  fi

  if [ $CONTRACT_ONLY -eq 1 ]; then
    echo "  [contract] $job_name -> $local_cmd"
    if ! command -v "$(echo "$local_cmd" | awk '{print $1}')" &>/dev/null 2>&1; then
      job_fail "$job_name (command not found: $local_cmd)"
    fi
    return
  fi

  echo ""
  echo "--- $job_name ---"
  set +e
  eval "$local_cmd" 2>&1
  EXIT_CODE=$?
  set -e

  if [ $EXIT_CODE -eq 0 ]; then
    job_pass "$job_name"
  else
    job_fail "$job_name (exit=$EXIT_CODE)"
  fi
}

# WHY: on a fresh checkout (no deps/ yet — e.g. a CI container with no warm
# cache) `mix compile` fails outright with "Can't continue due to errors on
# dependencies". Every check below depends on a compiled tree, so fetch deps
# unconditionally before the first one runs. Discovered 2026-08-27 running
# ci:local-mirror:quality on the lundra runner (fresh container per job).
# Cheap/idempotent when deps/ was already restored from cache (checks/rest
# stages), so it is safe to run in every --stage, not just build.
section "dependencies"
if ! mix deps.get; then
  echo "FAIL: mix deps.get" >&2
  exit 1
fi

if [ "$STAGE" = "all" ] || [ "$STAGE" = "build" ]; then
  # --- Format / Compile ---
  # #2072: drop mix format's subdirectory cache (absolute paths, reused on
  # mtime alone) and refuse a build dir that belongs to another checkout.
  run_or_skip "quality:format" "bash scripts/dev/format-cache-guard.sh && mix format --check-formatted"
  # compile.strict: a root `mix compile --warnings-as-errors` exits 0 while a
  # child app prints a warning (#2070).
  run_or_skip "quality:compile" "mix compile.strict"
fi

if [ "$STAGE" = "all" ] || [ "$STAGE" = "checks" ]; then
  # --- Doctrine ---
  run_or_skip "doctrine:enforcement" "mix check.doctrines"
  # check.precommit starts with the format check: same guard (#2072).
  run_or_skip "quality:precommit" "bash scripts/dev/format-cache-guard.sh && mix check.precommit"
fi

if [ "$STAGE" = "all" ] || [ "$STAGE" = "rest" ]; then
  # --- Credo ---
  run_or_skip "quality:credo" "mix credo --strict"

  # --- Truth ---
  run_or_skip "quality:truth" "mix truth.validate"

  # --- Quality gates ---
  run_or_skip "quality:gates" "mix quality.gates"

  # --- Security ---
  run_or_skip "security:sobelow" "mix sobelow --config"
  run_or_skip "security:deps" "mix deps.audit"

  # --- Parity ---
  run_or_skip "quality:parity" "bash $REPO_ROOT/scripts/ci/quality-parity-check.sh"

  # --- Remote-only jobs (require GitLab secrets, SaaS runner, or external services) ---
  job_remote "security:secrets"        "requires GITLEAKS_LICENSE (GitLab SaaS secret)"
  job_remote "deploy:production"       "requires FLY_API_TOKEN + production secrets"
  job_remote "deploy:staging"          "requires FLY_API_TOKEN + staging secrets"
  job_remote "quality:coverage-report" "artifact from parallel test shards (SaaS CI only)"
  job_remote "docker:build"            "SaaS runner with privileged Docker access"
  job_remote "deploy:review-app"       "requires GitLab-managed review environments"
fi

# ─────────────────────────────────────────────────────────────────────────────
# Summary
# ─────────────────────────────────────────────────────────────────────────────
section "summary"
echo "Passed:       $PASS"
echo "Failed:       $FAIL"
echo "Remote-only:  $SKIP_REMOTE"

if [ $FAIL -gt 0 ]; then
  echo ""
  echo "FAILED jobs:"
  for j in "${FAILED_JOBS[@]}"; do echo "  - $j"; done
  echo ""
  echo "Remote CI WILL fail for these jobs. Fix locally before pushing."
  exit 1
fi

echo ""
echo "All local-capable required quality jobs for stage '$STAGE': PASSED"
if [ "$STAGE" = "all" ] || [ "$STAGE" = "rest" ]; then
  echo "Remote-only jobs documented above ($SKIP_REMOTE) — will be validated by GitLab CI."
fi
exit 0
