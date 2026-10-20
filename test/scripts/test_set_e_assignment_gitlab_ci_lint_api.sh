#!/usr/bin/env bash
# Regression (GitLab #2109): scripts/ci/gitlab-ci-lint-api.sh runs under
# `set -euo pipefail` and infers the project id with
#
#     remote_url=$(git -C "$REPO_ROOT" config --get remote.origin.url 2>/dev/null)
#     if [ -z "$remote_url" ]; then log_error ...; exit 2; fi
#
# `git config --get` exits 1 when the key is unset, so the assignment aborted
# the script with exit 1 and no message; the branch that explains the problem
# and exits 2 was unreachable.
#
# `git` is a stub on PATH; runs use --dry-run so no request is sent.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/ci/gitlab-ci-lint-api.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

if ! command -v jq >/dev/null 2>&1 || ! command -v curl >/dev/null 2>&1; then
  echo "SKIP: jq and curl are required by the script under test" >&2
  exit 1
fi

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
mkdir -p "$SANDBOX/scripts/ci" "$SANDBOX/bin"
cp "$TARGET" "$SANDBOX/scripts/ci/gitlab-ci-lint-api.sh"
printf 'stages: [test]\n' > "$SANDBOX/.gitlab-ci.yml"

# git stub: `config --get remote.origin.url` answers from $REMOTE_URL, or
# exits 1 (key unset) like real git when it is empty.
cat > "$SANDBOX/bin/git" <<'EOF'
#!/usr/bin/env bash
if [[ "$*" == *"config --get remote.origin.url"* ]]; then
  [[ -n "${REMOTE_URL:-}" ]] || exit 1
  echo "$REMOTE_URL"
  exit 0
fi
exit 0
EOF
chmod +x "$SANDBOX/bin/git"

run_target() {
  (cd "$SANDBOX" && env -u GITLAB_PROJECT_ID REMOTE_URL="$1" GITLAB_TOKEN=stub-token \
    PATH="$SANDBOX/bin:$PATH" bash "$SANDBOX/scripts/ci/gitlab-ci-lint-api.sh" --dry-run 2>&1)
}

printf '\nset -e assignment: gitlab-ci-lint-api.sh\n\n'

# ── 1. No origin remote configured ──────────────────────────────────────────
printf 'No remote.origin.url\n'
out="$(run_target "")" && rc=0 || rc=$?
if [[ "$rc" -eq 2 && "$out" == *"Could not read git remote origin URL"* ]]; then
  pass "reaches the remote-URL error and exits 2"
else
  fail "expected the remote-URL error and exit 2; rc=$rc tail: $(tail -2 <<<"$out")"
fi

# ── 2. Positive control: the project id is inferred from the remote ─────────
printf 'SSH remote\n'
out="$(run_target "git@gitlab.com:korczis/prismatic-platform.git")" && rc=0 || rc=$?
if [[ "$rc" -eq 0 && "$out" == *"PROJECT_ID=korczis%2Fprismatic-platform"* ]]; then
  pass "namespace/path is inferred and URL-encoded"
else
  fail "positive control: rc=$rc tail: $(tail -3 <<<"$out")"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
