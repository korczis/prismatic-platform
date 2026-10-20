#!/usr/bin/env bash
# Regression (GitLab #2109): scripts/verify-production-secrets.sh runs under
# `set -Eeuo pipefail` and is called by scripts/deploy-production.sh.
#   - `SECRETS_LIST=$(get_secrets_list)` aborted the script when
#     `flyctl secrets list` failed, so the warning written for that case never
#     printed and no secret was reported missing.
#   - `((VERIFIED_COUNT++))` on the zero counter aborted it at the first secret
#     that WAS present, so the success path could never exit 0.
#
# flyctl is a stub on PATH.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/verify-production-secrets.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
mkdir -p "$SANDBOX/bin"

cat > "$SANDBOX/bin/flyctl" <<'EOF'
#!/usr/bin/env bash
case "$1 $2" in
  "auth whoami") echo "stub@example.invalid"; exit 0 ;;
  "secrets list")
    [[ "${FLY_SECRETS_FAIL:-0}" == "1" ]] && { echo "Error: app not found" >&2; exit 1; }
    echo "NAME            DIGEST  CREATED AT"
    for s in $FLY_SECRETS; do echo "$s  abc123  1h ago"; done
    exit 0
    ;;
esac
exit 0
EOF
chmod +x "$SANDBOX/bin/flyctl"

run_target() {
  local rc=0 raw
  raw="$(env "$@" PATH="$SANDBOX/bin:$PATH" bash "$TARGET" stub-app 2>&1)" || rc=$?
  sed $'s/\033\\[[0-9;]*m//g' <<<"$raw"   # strip colour codes
  return "$rc"
}

printf '\nset -e assignment: verify-production-secrets.sh\n\n'

# ── 1. flyctl secrets list fails ────────────────────────────────────────────
printf 'flyctl secrets list fails\n'
out="$(run_target FLY_SECRETS_FAIL=1 FLY_SECRETS=)" && rc=0 || rc=$?
if [[ "$out" == *"unable to fetch secrets list"* ]]; then
  pass "the fetch-failure warning is printed"
else
  fail "fetch-failure warning missing (aborted at the assignment?); tail: $(tail -2 <<<"$out")"
fi
if [[ "$out" == *"SECRET_KEY_BASE"*"(REQUIRED)"* && "$rc" -eq 1 ]]; then
  pass "required secrets are reported missing and the script exits 1"
else
  fail "expected missing required secrets and exit 1; got rc=$rc"
fi

# ── 2. Every required and recommended secret present ───────────────────────
printf 'All required secrets present\n'
out="$(run_target FLY_SECRETS_FAIL=0 \
  FLY_SECRETS="SECRET_KEY_BASE DATABASE_URL JWT_SECRET GITLAB_TOKEN")" && rc=0 || rc=$?
if [[ "$rc" -eq 0 ]]; then
  pass "present secrets exit 0"
else
  fail "expected exit 0, got $rc (aborted at the first verified secret?)"
fi
if grep -qE 'Verified secrets: 4$' <<<"$out"; then
  pass "four secrets counted as verified"
else
  fail "verified count missing or wrong"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
