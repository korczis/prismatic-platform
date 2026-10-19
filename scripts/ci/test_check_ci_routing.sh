#!/usr/bin/env bash
# Regression tests for scripts/ci/check_ci_routing.py (lint_gitlab_ci.sh
# Check 8): the effective-configuration runner-routing policy must reject
# every way a job can end up on GitLab-hosted, Mac, bare-docker or untagged
# compute — including through include: precedence and extends: chains — and
# must accept the documented vocabulary plus explicit allowlist entries.
#
# Run: bash scripts/ci/test_check_ci_routing.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
CHECKER="$SCRIPT_DIR/check_ci_routing.py"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX=""
cleanup() { [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"; }
trap cleanup EXIT
SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/ci-routing-test.XXXXXX")"

# fixture <name> — creates $SANDBOX/<name>/ with an empty allowlist; caller
# writes .gitlab-ci.yml (and optional includes) into it.
fixture() {
  local dir="$SANDBOX/$1"
  mkdir -p "$dir/scripts/ci" "$dir/.gitlab-ci"
  : > "$dir/scripts/ci/ci-routing-allowlist.tsv"
  printf '%s' "$dir"
}

# expect <exit-code> <fixture-dir> <label>
expect() {
  local want="$1" dir="$2" label="$3" got=0
  python3 "$CHECKER" --root "$dir" >"$dir/out.txt" 2>&1 || got=$?
  if [[ "$got" == "$want" ]]; then
    pass "$label"
  else
    fail "$label (expected exit $want, got $got)"
    sed 's/^/       /' "$dir/out.txt" | head -8
  fi
}

printf '\n== check_ci_routing ==\n'

# 1. The repository as committed must pass, or Check 8 is unrunnable.
if (cd "$PROJECT_ROOT" && python3 "$CHECKER" >/dev/null 2>&1); then
  pass "the repository's own CI config is compliant"
else
  fail "the repository's own CI config violates the routing policy"
  (cd "$PROJECT_ROOT" && python3 "$CHECKER" 2>&1 | sed 's/^/       /' | head -12)
fi

# 2. Compliant minimal config: default routes to lundra, untagged job inherits it.
d="$(fixture ok_default)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
build:
  script: [echo hi]
EOF
expect 0 "$d" "untagged job inheriting a lundra default: passes"

# 3. default: still on SaaS → fail even if every job is fine.
d="$(fixture bad_default)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [saas-linux-medium-amd64]
build:
  tags: [prismatic-linux-amd64]
  script: [echo hi]
EOF
expect 1 "$d" "saas-linux default: block is rejected"

# 4. Job-level SaaS tag → fail.
d="$(fixture bad_job_tag)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
heavy:
  tags: [saas-linux-large-amd64]
  script: [echo hi]
EOF
expect 1 "$d" "job with an explicit saas-linux-* tag is rejected"

# 5. SaaS tag smuggled in through an extends: chain → fail (and the hidden
#    template itself is reported).
d="$(fixture bad_extends)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
.big:
  tags: [saas-linux-large-amd64]
.mid:
  extends: .big
job:
  extends: .mid
  script: [echo hi]
EOF
expect 1 "$d" "saas tag inherited through a two-level extends: chain is rejected"

# 6. No default tags and an untagged job → fail (untagged routing forbidden).
d="$(fixture untagged)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
job:
  script: [echo hi]
EOF
expect 1 "$d" "untagged job with no default: tags is rejected"

# 7. Bare docker tag → fail.
d="$(fixture docker_tag)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
job:
  tags: [docker]
  script: [echo hi]
EOF
expect 1 "$d" "bare docker tag is rejected"

# 8. Mac tag without allowlist → fail; with allowlist + reason → pass.
d="$(fixture mac_noallow)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
ci:runner:diagnostics:
  tags: [local-macos-arm64]
  script: [uname -a]
EOF
expect 1 "$d" "local-macos-arm64 without an allowlist entry is rejected"
printf 'ci:runner:diagnostics\tlocal-macos-arm64\tmanual web-only Mac diagnostics\n' > "$d/scripts/ci/ci-routing-allowlist.tsv"
expect 0 "$d" "local-macos-arm64 with an allowlist entry (job, tag, reason) passes"

# 9. Allowlist entry without a reason is itself a violation.
d="$(fixture allow_noreason)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
job:
  script: [echo hi]
EOF
printf 'job\tsaas-linux-medium-amd64\t\n' > "$d/scripts/ci/ci-routing-allowlist.tsv"
expect 1 "$d" "allowlist entry with an empty reason is rejected"

# 10. Deploy boundary tag is part of the vocabulary → pass.
d="$(fixture deploy_tag)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
deploy:production:
  tags: [prismatic-local-deploy]
  script: [flyctl deploy]
EOF
expect 0 "$d" "prismatic-local-deploy boundary tag passes"

# 11. include: precedence — a later include overriding an earlier one's job
#     onto SaaS must be seen (the earlier, clean definition is shadowed).
d="$(fixture include_lastwins)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
include:
  - local: .gitlab-ci/a.yml
  - local: .gitlab-ci/b.yml
default:
  tags: [prismatic-linux-amd64]
EOF
cat > "$d/.gitlab-ci/a.yml" <<'EOF'
shared:
  tags: [prismatic-linux-amd64]
  script: [echo a]
EOF
cat > "$d/.gitlab-ci/b.yml" <<'EOF'
shared:
  tags: [saas-linux-medium-amd64]
  script: [echo b]
EOF
expect 1 "$d" "same-named job re-defined onto SaaS by a LATER include is rejected"

# 12. include: precedence — the root file overrides includes (root wins).
d="$(fixture root_wins)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
include:
  - local: .gitlab-ci/a.yml
default:
  tags: [prismatic-linux-amd64]
shared:
  tags: [prismatic-linux-amd64]
  script: [echo root]
EOF
cat > "$d/.gitlab-ci/a.yml" <<'EOF'
shared:
  tags: [saas-linux-medium-amd64]
  script: [echo a]
EOF
expect 0 "$d" "root .gitlab-ci.yml overriding an include's SaaS job passes (root wins)"

# 13. Config-only stubs (rules: [{when: never}]) are ignored even if tagged badly.
d="$(fixture stub)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
sast:
  tags: [saas-linux-medium-amd64]
  rules:
    - when: never
  script: [exit 1]
EOF
expect 0 "$d" "when:never config-only stub is skipped"

# 14. A variable-derived tag cannot be proven and is rejected.
d="$(fixture var_tag)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
job:
  tags: [$RUNNER_TAG]
  script: [echo hi]
EOF
expect 1 "$d" "variable-derived tag is rejected as unprovable"

# 15. GitLab's !reference tag must not crash the parser.
d="$(fixture reference_tag)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
.setup:
  script: [echo setup]
job:
  script:
    - !reference [.setup, script]
    - echo hi
EOF
expect 0 "$d" "!reference tags parse without error"

# 15b. `inherit: {default: false}` drops the default tags (#2106): the job is
#      untagged, which the policy forbids. Before, the default tags were applied
#      regardless and the job looked routed to lundra.
d="$(fixture inherit_off)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
job:
  inherit:
    default: false
  script: [echo hi]
EOF
expect 1 "$d" "inherit: {default: false} leaves the job untagged and is rejected"

d="$(fixture inherit_tags)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
job:
  inherit:
    default: [tags, image]
  script: [echo hi]
EOF
expect 0 "$d" "inherit: {default: [tags, ...]} keeps the lundra default"

# 15c. GitLab deep-merges hashes across extends:, so the parent's
#      `default: false` survives a child that only adds `variables: false`.
d="$(fixture inherit_extends)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
.bare:
  inherit:
    default: false
job:
  extends: .bare
  inherit:
    variables: false
  script: [echo hi]
EOF
expect 1 "$d" "inherit: deep-merged across extends: still drops the default tags"

# 15d. An explicit empty `tags:` key is an untagged job, never a fallback to the
#      default tags: key presence decides, not truthiness.
d="$(fixture explicit_empty_tags)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
job:
  tags: []
  script: [echo hi]
EOF
expect 1 "$d" "an explicit tags: [] is untagged and rejected"

# 15e. `tags: null` is untagged too, and is reported as such, not as a tag
#      literally named "None".
d="$(fixture explicit_null_tags)"
cat > "$d/.gitlab-ci.yml" <<'EOF'
default:
  tags: [prismatic-linux-amd64]
job:
  tags:
  script: [echo hi]
EOF
expect 1 "$d" "an explicit tags: null is untagged and rejected"
if grep -q 'has NO effective tags' "$d/out.txt" && ! grep -q 'None' "$d/out.txt"; then
  pass "tags: null is reported as untagged, not as a tag named None"
else
  fail "tags: null was not reported as untagged"
  sed 's/^/       /' "$d/out.txt" | head -8
fi

# 16. Missing root file → usage error (2), not a silent pass.
d="$(fixture missing_root)"
expect 2 "$d" "missing .gitlab-ci.yml exits 2"

printf '\n  %d passed, %d failed\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]] || exit 1
