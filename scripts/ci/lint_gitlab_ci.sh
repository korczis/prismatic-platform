#!/bin/sh
# =============================================================================
# scripts/ci/lint_gitlab_ci.sh — POSIX-shell GitLab CI linter (token-free)
# =============================================================================
#
# Validates the local CI configuration without calling the GitLab API.
# Designed to run in the `ci:config:self-check` job and locally pre-push.
#
# Checks:
#   1. Root `.gitlab-ci.yml` exists and parses as YAML.
#   2. Every `local:` include path resolves to an existing file.
#   3. No included YAML file references a bare `docker` runner tag
#      (the `docker` tag lets local on-prem runners hijack jobs).
#   4. Only `ci:runner:diagnostics` may use `local-macos-arm64`.
#   5. Only `ci:local-mirror:quality:*` may use `local-linux-amd64`.
#   6. The `default:` block sets `tags: [prismatic-linux-amd64]` (lundra).
#   7. Heavy includes (deploy/integration/release/...) carry an include-level
#      `rules:` clause that gates them to schedule/web/api/tag.
#   8. Effective-configuration routing policy (scripts/ci/check_ci_routing.py):
#      resolves include/extends/default and fails on any job or hidden
#      template whose effective tags leave the closed vocabulary (no
#      `saas-linux-*`, no bare `docker`, no untagged routing) unless the
#      job/tag pair is allowlisted with a reason in ci-routing-allowlist.tsv.
#      Hard failure where python3+PyYAML exist (the CI job installs both),
#      soft warning otherwise.
#   9. The offline regression suites of the two python checks
#      (test_check_ci_routing.sh, test_check_runner_coverage.sh) pass. They
#      need bash, so this runs where bash and python3+PyYAML exist (the CI job
#      installs all three) and is a soft warning otherwise — including when
#      this linter is started as `sh scripts/ci/lint_gitlab_ci.sh`.
#
# Exit codes:
#   0 — all checks pass
#   1 — a hard validation failure (missing file, bare docker tag, ...)
#   2 — a soft warning surfaced (no parser available, etc.)
#
# Dependencies: POSIX sh, grep, sed, awk. Optional: python3 or ruby for YAML parse.
# =============================================================================

set -eu

ROOT_FILE=".gitlab-ci.yml"
INCLUDE_DIR=".gitlab-ci"
HEAVY_INCLUDES="deploy.yml integration.yml ultra-monitoring.yml ultra-performance.yml evolution.yml tamper-guard.yml chatgpt-sync.yml release.yml"

red()   { printf '\033[31m%s\033[0m\n' "$1" >&2; }
green() { printf '\033[32m%s\033[0m\n' "$1"; }
yellow(){ printf '\033[33m%s\033[0m\n' "$1" >&2; }

fail_count=0
warn_count=0

fail() { red   "FAIL: $1"; fail_count=$((fail_count + 1)); }
warn() { yellow "WARN: $1"; warn_count=$((warn_count + 1)); }
ok()   { green  "OK:   $1"; }

# -----------------------------------------------------------------------------
# Check 1: root file exists
# -----------------------------------------------------------------------------
if [ ! -f "$ROOT_FILE" ]; then
  fail "$ROOT_FILE missing — not a GitLab CI repo or wrong cwd"
  exit 1
fi
ok "$ROOT_FILE present"

# -----------------------------------------------------------------------------
# Check 2: root YAML parses (best-effort; not all runners ship python/ruby)
# -----------------------------------------------------------------------------
if command -v python3 >/dev/null 2>&1; then
  if python3 -c 'import yaml,sys; yaml.safe_load(open(sys.argv[1]))' "$ROOT_FILE" 2>/dev/null; then
    ok "$ROOT_FILE parses as YAML (python3)"
  else
    # python3 may lack PyYAML; fall through to ruby
    if command -v ruby >/dev/null 2>&1 && ruby -ryaml -e 'YAML.load_file(ARGV[0])' "$ROOT_FILE" 2>/dev/null; then
      ok "$ROOT_FILE parses as YAML (ruby)"
    else
      warn "no YAML parser available (PyYAML not installed; ruby missing) — skipping syntactic parse check"
    fi
  fi
elif command -v ruby >/dev/null 2>&1; then
  if ruby -ryaml -e 'YAML.load_file(ARGV[0])' "$ROOT_FILE" 2>/dev/null; then
    ok "$ROOT_FILE parses as YAML (ruby)"
  else
    fail "$ROOT_FILE does not parse as YAML"
  fi
else
  warn "no YAML parser available — skipping syntactic parse check"
fi

# -----------------------------------------------------------------------------
# Check 3: every `local:` include resolves to an existing file
# -----------------------------------------------------------------------------
# Pattern: lines like `  - local: '.gitlab-ci/foo.yml'` or with double quotes.
includes_listed=0
includes_missing=0
# shellcheck disable=SC2016
local_includes=$(grep -nE "^[[:space:]]+-?[[:space:]]+local:[[:space:]]*['\"]" "$ROOT_FILE" | sed -E "s/.*local:[[:space:]]*['\"]([^'\"]+)['\"].*/\1/")

if [ -n "$local_includes" ]; then
  echo "Local includes declared:"
  for path in $local_includes; do
    includes_listed=$((includes_listed + 1))
    # Strip leading slash if present for repo-relative match
    rel_path="${path#/}"
    if [ -f "$rel_path" ]; then
      printf '  ✓ %s\n' "$rel_path"
    else
      includes_missing=$((includes_missing + 1))
      fail "include points to missing file: $rel_path"
    fi
  done
fi
ok "checked $includes_listed local include(s); $includes_missing missing"

# -----------------------------------------------------------------------------
# Check 4: no bare `docker` tag in any included YAML
# -----------------------------------------------------------------------------
# The pattern `    - docker` (4-space indent, dash, space, docker, EOL) is the
# canonical YAML list-item form for a runner tag. We exclude image references
# like `docker:24-dind` and `image: docker:`.
docker_tag_hits=$(grep -nE "^[[:space:]]+- docker[[:space:]]*$" "$ROOT_FILE" "$INCLUDE_DIR"/*.yml 2>/dev/null || true)
if [ -n "$docker_tag_hits" ]; then
  fail "bare 'docker' runner tag found (forbidden — lets local runners hijack):"
  printf '%s\n' "$docker_tag_hits" | sed 's/^/    /'
else
  ok "no bare 'docker' runner tags"
fi

# -----------------------------------------------------------------------------
# Check 5: local-macos-arm64 only on ci:runner:diagnostics
# -----------------------------------------------------------------------------
local_mac_hits=$(grep -nE "^[[:space:]]+- local-macos-arm64[[:space:]]*$" "$ROOT_FILE" "$INCLUDE_DIR"/*.yml 2>/dev/null || true)
local_mac_count=$(printf '%s' "$local_mac_hits" | grep -c '.' 2>/dev/null || echo 0)
if [ "$local_mac_count" -gt 1 ]; then
  fail "'local-macos-arm64' tag used on $local_mac_count jobs (only ci:runner:diagnostics is allowed):"
  printf '%s\n' "$local_mac_hits" | sed 's/^/    /'
elif [ "$local_mac_count" -eq 1 ]; then
  # Single use — verify it's on the diagnostics job. Look 30 lines back for job name.
  hit_line=$(printf '%s' "$local_mac_hits" | sed -E 's/^[^:]+:([0-9]+):.*/\1/')
  hit_file=$(printf '%s' "$local_mac_hits" | sed -E 's/^([^:]+):.*/\1/')
  start=$((hit_line - 30))
  [ "$start" -lt 1 ] && start=1
  context=$(sed -n "${start},${hit_line}p" "$hit_file" 2>/dev/null || true)
  if printf '%s' "$context" | grep -qE '^ci:runner:diagnostics:|^[[:space:]]*ci:runner:diagnostics:'; then
    ok "'local-macos-arm64' tag used only by ci:runner:diagnostics (correct)"
  else
    fail "'local-macos-arm64' tag found on a job other than ci:runner:diagnostics: $hit_file:$hit_line"
  fi
else
  ok "'local-macos-arm64' tag is unused (no diagnostics job?)"
fi

# -----------------------------------------------------------------------------
# Check 5b: local-linux-amd64 only on the ci:local-mirror:quality:* job family
# -----------------------------------------------------------------------------
# The tag itself may appear either directly on a `ci:local-mirror:quality:*`
# job, or once on the `.local_mirror_quality_base` hidden template that those
# jobs `extends:` (split into build/checks/rest sub-jobs, 2026-08-30, to fit
# each within a GitLab job timeout — see .gitlab-ci.yml comment above
# ci:local-mirror:quality:build). Every occurrence must trace back to one of
# those two names.
local_linux_hits=$(grep -nE "^[[:space:]]+- local-linux-amd64[[:space:]]*$" "$ROOT_FILE" "$INCLUDE_DIR"/*.yml 2>/dev/null || true)
local_linux_count=$(printf '%s' "$local_linux_hits" | grep -c '.' 2>/dev/null || echo 0)
if [ "$local_linux_count" -eq 0 ]; then
  ok "'local-linux-amd64' tag is unused (no lundra mirror job?)"
else
  bad_hits=""
  printf '%s\n' "$local_linux_hits" | while IFS= read -r hit; do
    [ -z "$hit" ] && continue
    hit_line=$(printf '%s' "$hit" | sed -E 's/^[^:]+:([0-9]+):.*/\1/')
    hit_file=$(printf '%s' "$hit" | sed -E 's/^([^:]+):.*/\1/')
    start=$((hit_line - 30))
    [ "$start" -lt 1 ] && start=1
    context=$(sed -n "${start},${hit_line}p" "$hit_file" 2>/dev/null || true)
    if ! printf '%s' "$context" | grep -qE '^(ci:local-mirror:quality:|\.local_mirror_quality_base:)'; then
      echo "$hit_file:$hit_line"
    fi
  done > /tmp/lint_5b_bad_hits.$$ 2>/dev/null || true
  bad_hits=$(cat /tmp/lint_5b_bad_hits.$$ 2>/dev/null || true)
  rm -f /tmp/lint_5b_bad_hits.$$
  if [ -n "$bad_hits" ]; then
    fail "'local-linux-amd64' tag found outside the ci:local-mirror:quality:* job family:"
    printf '%s\n' "$bad_hits" | sed 's/^/    /'
  else
    ok "'local-linux-amd64' tag used only by ci:local-mirror:quality:* jobs ($local_linux_count occurrence(s), correct)"
  fi
fi

# -----------------------------------------------------------------------------
# Check 6: default tags route to SaaS AMD64
# -----------------------------------------------------------------------------
# Since 2026-08-30 (Build OS convergence) ordinary CI runs on lundra and
# GitLab-hosted runners are disabled project-side; the default block must
# route there. A `saas-linux-*` default would now mean "queue forever".
if grep -A 6 '^default:$' "$ROOT_FILE" | grep -qE '^[[:space:]]+- prismatic-linux-amd64$'; then
  ok "default tags route to prismatic-linux-amd64 (lundra)"
else
  fail "default block does not pin tags to prismatic-linux-amd64"
fi

# -----------------------------------------------------------------------------
# Check 7: heavy includes are gated with include-level rules
# -----------------------------------------------------------------------------
# We look for the pattern: `  - local: '.gitlab-ci/<heavy>.yml'` immediately
# followed (within ~6 lines) by `    rules:` line.
for heavy in $HEAVY_INCLUDES; do
  # find the line of the include
  incl_line=$(grep -nE "^[[:space:]]+-?[[:space:]]+local:[[:space:]]*['\"]\\.gitlab-ci/${heavy}['\"]" "$ROOT_FILE" | head -1 | cut -d: -f1 || true)
  if [ -z "$incl_line" ]; then
    warn "heavy include not declared: $heavy (skipped — may be removed intentionally)"
    continue
  fi
  next_lines=$(sed -n "${incl_line},$((incl_line + 8))p" "$ROOT_FILE")
  if printf '%s' "$next_lines" | grep -qE '^[[:space:]]+rules:'; then
    ok "$heavy include is gated with rules:"
  else
    fail "$heavy include is NOT gated (would run on every push)"
  fi
done

# -----------------------------------------------------------------------------
# Check 8: effective-configuration routing policy (closed tag vocabulary)
# -----------------------------------------------------------------------------
# Checks 4–6 are literal greps; this resolves the config the way GitLab does
# (include: last-wins + root-wins, extends: chains, default:) and validates
# every runnable job's EFFECTIVE tags. Its regression tests run in Check 9.
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
if command -v python3 >/dev/null 2>&1 && python3 -c 'import yaml' >/dev/null 2>&1; then
  if python3 "$SCRIPT_DIR/check_ci_routing.py"; then
    ok "effective-config routing policy (check_ci_routing.py) passed"
  else
    fail "effective-config routing policy violated — see check_ci_routing.py output above"
  fi
else
  warn "python3 + PyYAML unavailable: effective-config routing policy (Check 8) skipped"
fi

# -----------------------------------------------------------------------------
# Check 9: the python checks' own regression suites
# -----------------------------------------------------------------------------
# Check 8 and `just doctor` trust check_ci_routing.py and check_runner_coverage.py.
# Their offline suites existed but no runner executed them (#2106), so a
# regression in either check could land unseen. Both are offline: the routing
# suite builds fixture configs, the coverage suite reads runners from JSON files
# and a stub glab, so neither needs a token or the network.
# In CI the skip branches cannot pass silently: ci:config:self-check installs
# bash, python3 and py3-yaml (`apk add` in its before_script), and any warning
# makes this script exit 2, which fails that job.
if ! command -v bash >/dev/null 2>&1; then
  warn "bash unavailable: python-check regression suites (Check 9) skipped"
elif command -v python3 >/dev/null 2>&1 && python3 -c 'import yaml' >/dev/null 2>&1; then
  for suite in test_check_ci_routing.sh test_check_runner_coverage.sh; do
    if bash "$SCRIPT_DIR/$suite"; then
      ok "regression suite $suite passed"
    else
      fail "regression suite $suite failed — see its output above"
    fi
  done
else
  warn "python3 + PyYAML unavailable: python-check regression suites (Check 9) skipped"
fi

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------
echo ""
echo "=========================================="
echo "GitLab CI lint summary"
echo "  failures: $fail_count"
echo "  warnings: $warn_count"
echo "=========================================="

if [ "$fail_count" -gt 0 ]; then
  exit 1
fi
if [ "$warn_count" -gt 0 ]; then
  exit 2
fi
exit 0
