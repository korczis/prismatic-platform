#!/usr/bin/env bash
# Regression tests for scripts/ci/check_runner_coverage.py: a tag set that awaited jobs
# require and no online, unpaused, unprotected runner holds must fail the check (GitLab
# #2090); every case that is not that must pass; and anything the check cannot know —
# unreadable runners or CI files, includes it cannot resolve, its own crash — must be
# exit 2, never a verdict. Offline: runners come from --runners-json.
#
# Run: bash scripts/ci/test_check_runner_coverage.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECKER="$SCRIPT_DIR/check_runner_coverage.py"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX=""
cleanup() { [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"; }
trap cleanup EXIT
SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/runner-coverage-test.XXXXXX")"

BASE_CI='default:
  tags: [prismatic-linux-amd64]
build:
  script: [make]
diagnostics:
  tags: [local-macos-arm64]
  script: [uname -a]
  rules:
    - if: '"'"'$CI_PIPELINE_SOURCE == "web"'"'"'
      when: manual
deploy:
  tags: [prismatic-local-deploy]
  script: [deploy]
'

# fixture <name> <ci-yaml> <runners-json> — prints the fixture directory
fixture() {
  local dir="$SANDBOX/$1"
  mkdir -p "$dir"
  printf '%s' "$2" > "$dir/.gitlab-ci.yml"
  printf '%s\n' "$3" > "$dir/runners.json"
  echo "$dir"
}

# expect <label> <want-exit> <dir> [grep-pattern]
expect() {
  local label="$1" want="$2" dir="$3" pattern="${4:-}" out code=0
  out="$(python3 "$CHECKER" --root "$dir" --runners-json "$dir/runners.json" 2>&1)" || code=$?
  if [[ "$code" != "$want" ]]; then
    fail "$label: exit $code, want $want"; printf '%s\n' "$out" | sed 's/^/      /'; return
  fi
  if [[ -n "$pattern" ]] && ! grep -qE "$pattern" <<<"$out"; then
    fail "$label: output lacks /$pattern/"; printf '%s\n' "$out" | sed 's/^/      /'; return
  fi
  pass "$label"
}

runner() { # runner <id> <status> <paused> <run_untagged> <access_level> <tags-json>
  printf '{"id": %s, "description": "r%s", "status": "%s", "paused": %s, "run_untagged": %s,
           "access_level": "%s", "tag_list": %s}' "$1" "$1" "$2" "$3" "$4" "$5" "$6"
}

LUNDRA_TAGS='["prismatic-linux-amd64", "prismatic-self-hosted"]'
LUNDRA="$(runner 1 online false false not_protected "$LUNDRA_TAGS")"

echo "check_runner_coverage.py"

d="$(fixture covered "$BASE_CI" "[$LUNDRA]")"
expect "online runner with a superset of the tags covers the default jobs" 0 "$d" \
  '^COVERED +prismatic-linux-amd64'
expect "rules-manual job on an uncovered tag does not fail" 0 "$d" '^IDLE +local-macos-arm64'
expect "fail-closed deploy tag is reported, not failed" 0 "$d" '^FAIL-CLOSED prismatic-local-deploy'

LINUX='["prismatic-linux-amd64"]'
d="$(fixture stale "$BASE_CI" "[$(runner 1 stale false false not_protected "$LINUX")]")"
expect "stale runner leaves the default tag uncovered (the #2090 case)" 1 "$d" \
  '^UNCOVERED +prismatic-linux-amd64'

d="$(fixture paused "$BASE_CI" "[$(runner 1 online true false not_protected "$LINUX")]")"
expect "paused runner does not count" 1 "$d" '^UNCOVERED +prismatic-linux-amd64'

# #2106: a protected-refs-only runner leaves every job on an unprotected ref pending.
# `build` has no rules, so it runs on MR pipelines too: that must fail, not pass green.
d="$(fixture protected "$BASE_CI" "[$(runner 1 online false false ref_protected "$LINUX")]")"
expect "a protected-refs-only runner holding awaited jobs that run anywhere fails" 1 "$d" \
  '^COVERED-PROTECTED prismatic-linux-amd64 .*can run on unprotected refs'
expect "and the summary names the protected-only tag set" 1 "$d" \
  'held only by protected-refs runners'

d="$(fixture protected-main 'default:
  tags: [prismatic-linux-amd64]
release:
  script: [make release]
  rules:
    - if: '"'"'$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH'"'"'
    - if: '"'"'$CI_COMMIT_REF_PROTECTED == "true"'"'"'
' "[$(runner 1 online false false ref_protected "$LINUX")]")"
expect "awaited jobs confined to protected refs by their rules pass on a protected runner" 0 \
  "$d" '^COVERED-PROTECTED prismatic-linux-amd64 .*runs on protected refs only'

d="$(fixture protected-web 'default:
  tags: [prismatic-linux-amd64]
release:
  script: [make release]
  rules:
    - if: '"'"'$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH'"'"'
    - if: '"'"'$CI_PIPELINE_SOURCE == "web"'"'"'
' "[$(runner 1 online false false ref_protected "$LINUX")]")"
expect "one rule a topic branch can satisfy (a web pipeline) is enough to fail" 1 "$d" \
  '^COVERED-PROTECTED prismatic-linux-amd64 .*can run on unprotected refs'

d="$(fixture protected-manual 'default:
  tags: [prismatic-linux-amd64]
probe:
  script: [uname]
  when: manual
' "[$(runner 1 online false false ref_protected "$LINUX")]")"
expect "a protected runner holding only on-request jobs passes" 0 "$d" '^COVERED-PROTECTED'

# The deploy runner LOCAL_RUNNER.md §3d prescribes is protected-refs only by design.
DEPLOY='["prismatic-local-deploy"]'
d="$(fixture protected-deploy "$BASE_CI" \
  "[$LUNDRA, $(runner 9 online false false ref_protected "$DEPLOY")]")"
expect "the prescribed protected deploy runner holding prismatic-local-deploy passes" 0 "$d" \
  '^COVERED-PROTECTED prismatic-local-deploy .*by design'

SELF='["prismatic-self-hosted"]'
d="$(fixture subset "$BASE_CI" "[$(runner 1 online false false not_protected "$SELF")]")"
expect "runner without the required tag does not count" 1 "$d" '^UNCOVERED +prismatic-linux-amd64'

d="$(fixture legacy "$BASE_CI" \
  '[{"id": 1, "online": true, "paused": false, "tag_list": ["prismatic-linux-amd64"]}]')"
expect "a runner reporting only the deprecated online field is read" 0 "$d" '^COVERED'

d="$(fixture none "$BASE_CI" '[]')"
expect "no runners at all fails" 1 "$d" 'awaited tag set\(s\) have no runner'

d="$(fixture extends 'default:
  tags: [prismatic-linux-amd64]
.mac:
  tags: [local-macos-arm64]
probe:
  extends: .mac
  script: [uname]
' "[$LUNDRA]")"
expect "extends: overrides default: and the inherited tag is awaited" 1 "$d" \
  '^UNCOVERED +local-macos-arm64'

d="$(fixture jobmanual 'default:
  tags: [prismatic-linux-amd64]
probe:
  tags: [local-macos-arm64]
  when: manual
  script: [uname]
' "[$LUNDRA]")"
expect "job-level when: manual is on request, not awaited" 0 "$d" '^IDLE +local-macos-arm64'

d="$(fixture nevers 'default:
  tags: [prismatic-linux-amd64]
probe:
  tags: [local-macos-arm64]
  script: [uname]
  rules:
    - if: $NEVER_A
      when: never
    - if: $NEVER_B
      when: never
' "[$LUNDRA]")"
expect "a job whose every rule is never is not awaited" 0 "$d"

UNTAGGED='probe:
  tags: []
  script: [uname]
'
d="$(fixture untagged-no "$UNTAGGED" "[$LUNDRA]")"
expect "an untagged job needs a run_untagged runner" 1 "$d" '^UNCOVERED +\(untagged\)'
d="$(fixture untagged-yes "$UNTAGGED" "[$(runner 2 online false true not_protected '[]')]")"
expect "a run_untagged runner covers an untagged job" 0 "$d" '^COVERED +\(untagged\)'

d="$(fixture template "default:
  tags: [prismatic-linux-amd64]
include:
  - template: Security/SAST.gitlab-ci.yml
build:
  script: [make]
" "[$LUNDRA]")"
expect "a template include's jobs are counted on the default tags" 0 "$d" \
  'NOTE +template: Security/SAST'

d="$(fixture remote "default:
  tags: [prismatic-linux-amd64]
include:
  - remote: https://example.invalid/ci.yml
build:
  script: [make]
" "[$LUNDRA]")"
expect "an unreadable remote include is unknown (2), never a pass" 2 "$d" 'coverage NOT verified'

d="$(fixture trigger 'default:
  tags: [local-macos-arm64]
downstream:
  trigger: other/project
build:
  tags: [prismatic-linux-amd64]
  script: [make]
' "[$LUNDRA]")"
expect "a trigger job needs no runner and is not counted" 0 "$d"

d="$(fixture variable 'default:
  tags: [prismatic-linux-amd64]
probe:
  tags: [$RUNNER_TAG]
  script: [uname]
' "[$LUNDRA]")"
expect "a tag set from a CI variable is noted, not judged" 0 "$d" 'NOTE +tags set from CI variables'

d="$(fixture nulltags 'probe:
  tags:
  script: [uname]
' "[$LUNDRA]")"
expect "tags: null is untagged, not the literal tag None" 1 "$d" '^UNCOVERED +\(untagged\)'

# #2106: `inherit: default:` decides whether the default tags apply at all.
d="$(fixture inherit-off 'default:
  tags: [prismatic-linux-amd64]
probe:
  inherit:
    default: false
  script: [uname]
' "[$LUNDRA]")"
expect "inherit: {default: false} drops the default tags: the job is untagged" 1 "$d" \
  '^UNCOVERED +\(untagged\)'

d="$(fixture inherit-image 'default:
  tags: [prismatic-linux-amd64]
probe:
  inherit:
    default: [image]
  script: [uname]
' "[$LUNDRA]")"
expect "inherit: {default: [image]} keeps image only: the job is untagged" 1 "$d" \
  '^UNCOVERED +\(untagged\)'

d="$(fixture inherit-tags 'default:
  tags: [prismatic-linux-amd64]
probe:
  inherit:
    default: [tags]
  script: [uname]
' "[$LUNDRA]")"
expect "inherit: {default: [tags]} keeps the default tags" 0 "$d" '^COVERED +prismatic-linux-amd64'

# GitLab deep-merges hashes across extends:, so the parent's default: false survives
# a child that only adds variables: false. A shallow merge dropped it.
d="$(fixture inherit-extends 'default:
  tags: [prismatic-linux-amd64]
.no-defaults:
  inherit:
    default: false
probe:
  extends: .no-defaults
  inherit:
    variables: false
  script: [uname]
' "[$LUNDRA]")"
expect "inherit: is deep-merged across extends: (parent default: false survives)" 1 "$d" \
  '^UNCOVERED +\(untagged\)'

d="$(fixture unreadable "$BASE_CI" 'not json')"
expect "unreadable runner data is unknown (2)" 2 "$d" 'coverage NOT verified'

d="$(fixture dict "$BASE_CI" '{"id": 1}')"
expect "runner data that is not a list is unknown (2)" 2 "$d" 'must be a JSON list'

d="$(fixture noid "$BASE_CI" '[{"status": "online", "tag_list": []}]')"
expect "a runner record without an id is unknown (2), not a crash read as an outage" 2 "$d" \
  'malformed runner record'

d="$(fixture badyaml 'default: [unclosed
' "[$LUNDRA]")"
expect "unparseable CI configuration is unknown (2)" 2 "$d" 'cannot read the CI configuration'

# The live path: a stub glab on PATH answers the API calls.
STUB="$SANDBOX/bin"
mkdir -p "$STUB"
# live <label> <want-exit> <stub-body> [grep-pattern]
live() {
  local label="$1" want="$2" body="$3" pattern="${4:-}" dir out code=0
  printf '#!/usr/bin/env bash\n%s\n' "$body" > "$STUB/glab"
  chmod +x "$STUB/glab"
  dir="$(fixture "live-$PASS-$FAIL" "$BASE_CI" '[]')"
  out="$(PATH="$STUB:$PATH" python3 "$CHECKER" --root "$dir" 2>&1)" || code=$?
  if [[ "$code" != "$want" ]]; then
    fail "$label: exit $code, want $want"; printf '%s\n' "$out" | sed 's/^/      /'; return
  fi
  if [[ -n "$pattern" ]] && ! grep -qE "$pattern" <<<"$out"; then
    fail "$label: output lacks /$pattern/"; printf '%s\n' "$out" | sed 's/^/      /'; return
  fi
  pass "$label"
}

live "API: listing then per-runner detail" 0 'case "$2" in
  projects/*) echo "[{\"id\": 7}]" ;;
  runners/7) printf "{\"id\": 7, \"status\": \"online\", "
             echo "\"tag_list\": [\"prismatic-linux-amd64\"]}" ;;
esac' '^COVERED +prismatic-linux-amd64 .* 7'
live "API: glab failing is unknown (2)" 2 'echo "401 Unauthorized" >&2; exit 1' \
  'coverage NOT verified'
live "API: non-JSON answer is unknown (2)" 2 'echo "<html>"' 'not JSON'
live "API: a listing that never ends is unknown (2), not a hang" 2 \
  'python3 -c "import json; print(json.dumps([{\"id\": i} for i in range(100)]))"' \
  'did not end within'

# #2106: one runner the caller may not read must not make the whole answer unknown.
# The stderr line is glab's rendering of an HTTP 403; FORBIDDEN_RE is pinned to it.
live "API: a 403 on one runner's detail skips it and names it" 0 'case "$2" in
  projects/*) echo "[{\"id\": 7}, {\"id\": 8}]" ;;
  runners/7) printf "{\"id\": 7, \"status\": \"online\", "
             echo "\"tag_list\": [\"prismatic-linux-amd64\"]}" ;;
  runners/8) echo "glab: 403 Forbidden (HTTP 403)" >&2; exit 1 ;;
esac' 'NOTE +runner detail forbidden \(403\), skipped as non-takers: 8$'
live "API: a 403 on the listing itself stays unknown (2)" 2 \
  'echo "glab: 403 Forbidden (HTTP 403)" >&2; exit 1' 'coverage NOT verified'
live "API: the listing asks for project runners only" 0 'case "$2" in
  projects/*type=project_type*) echo "[{\"id\": 7}]" ;;
  projects/*) echo "unfiltered listing" >&2; exit 1 ;;
  runners/7) printf "{\"id\": 7, \"status\": \"online\", "
             echo "\"tag_list\": [\"prismatic-linux-amd64\"]}" ;;
esac' 'NOTE +project runners only'
live "API: more listed runners than MAX_DETAIL is unknown (2), not 201 calls" 2 'case "$2" in
  *\&page=1|*\&page=2)
    python3 -c "import json; print(json.dumps([{\"id\": i} for i in range(100)]))" ;;
  *\&page=3) echo "[{\"id\": 999}]" ;;
  runners/*) echo "detail call made" >&2; exit 1 ;;
esac' 'refusing more than 200 detail calls'

echo
echo "passed: $PASS, failed: $FAIL"
[[ "$FAIL" -eq 0 ]]
