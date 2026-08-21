#!/usr/bin/env bash
# =============================================================================
# scripts/test-signing-doctor.sh
# =============================================================================
# Regression tests for the commit-signature-check hook and its supporting
# scripts (added alongside #1995):
#
#   T1.  hook passes when signing is fully configured and key readable
#   T2.  hook blocks a registered signer with signing unconfigured
#   T3.  hook is advisory-only (exit 0) for a non-registered identity with
#        signing unconfigured
#   T4.  hook blocks a registered signer whose ssh key is unreadable and
#        not in ssh-agent
#   T5.  signer matching is case-insensitive on email, ignores display name
#   T6.  SKIP_SIGNATURE_CHECK=1 bypasses and logs to bypass_attempts.jsonl
#   T7.  signing-doctor.sh --help-free invocation is syntactically valid
#        (bash -n) for both scripts
#   T8.  signing-verify-recent.sh classifies %G?=N as unsigned (nonzero exit)
#   T9.  a malformed signers.allow line (shell metacharacters, embedded
#        spaces) doesn't crash the hook or falsely grant/deny enforcement
#   T10. user.signingkey with a literal `~/` prefix resolves via tilde
#        expansion instead of being falsely treated as unreadable
#   T11. hook does not hang beyond AGENT_TIMEOUT when ssh-add is stubbed
#        to never return (simulates a hung/unresponsive ssh-agent)
#
# All tests run against an isolated scratch git repo with local (not
# --global) config, so this never touches the real machine's signing setup.
#
# Usage:
#   bash scripts/test-signing-doctor.sh
#
# Exit codes:
#   0   all tests pass
#   1   >=1 test failed
# =============================================================================
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK="$REPO_ROOT/.githooks/pre-commit.d/60-commit-signature-check"
DOCTOR="$REPO_ROOT/scripts/git/signing-doctor.sh"
VERIFY_RECENT="$REPO_ROOT/scripts/git/signing-verify-recent.sh"

C_RED=$'\033[0;31m'; C_GREEN=$'\033[0;32m'; C_BLU=$'\033[0;34m'; C_RST=$'\033[0m'
PASS=0; FAIL=0
pass() { printf '%s  ✓%s %s\n' "$C_GREEN" "$C_RST" "$*"; PASS=$((PASS + 1)); }
fail() { printf '%s  ✗%s %s\n' "$C_RED" "$C_RST" "$*"; FAIL=$((FAIL + 1)); }
hdr()  { printf '\n%s== %s ==%s\n' "$C_BLU" "$*" "$C_RST"; }

for f in "$HOOK" "$DOCTOR" "$VERIFY_RECENT"; do
    [[ -f "$f" ]] || { echo "required file not found: $f"; exit 1; }
done

SCRATCH="$(mktemp -d)"
trap 'rm -rf "$SCRATCH"' EXIT

new_scratch_repo() {
    local dir="$SCRATCH/$1"
    mkdir -p "$dir"
    (
        cd "$dir" && git init -q \
            && git config user.name "Test User" \
            && git config user.email "test@example.com" \
            && git config commit.gpgsign false \
            && git config --unset gpg.format 2>/dev/null || true \
            && git config --unset user.signingkey 2>/dev/null || true
    ) >/dev/null 2>&1
    echo "$dir"
}

hdr "T1: hook passes with valid ssh signing configured"
repo="$(new_scratch_repo t1)"
(
    cd "$repo" || exit 1
    git config gpg.format ssh
    git config user.signingkey "$HOME/.ssh/id_ed25519.pub"
    git config commit.gpgsign true
)
if [[ -r "$HOME/.ssh/id_ed25519.pub" ]]; then
    if (cd "$repo" && bash "$HOOK") >/tmp/t1.log 2>&1; then
        pass "T1 hook exits 0 with valid config"
    else
        fail "T1 hook should exit 0 — $(cat /tmp/t1.log)"
    fi
else
    echo "  (skipped: no ~/.ssh/id_ed25519.pub on this machine)"
fi

hdr "T2: hook blocks a registered signer with signing unconfigured"
repo="$(new_scratch_repo t2)"
mkdir -p "$repo/scripts/git"
printf 'Test User <test@example.com>\n' > "$repo/scripts/git/signers.allow"
(cd "$repo" && bash "$HOOK") >/tmp/t2.log 2>&1
rc=$?
if [[ $rc -eq 1 ]] && grep -q "BLOCKED" /tmp/t2.log; then
    pass "T2 hook blocks (exit 1) registered signer with no signing config"
else
    fail "T2 expected exit 1 + BLOCKED, got exit=$rc: $(cat /tmp/t2.log)"
fi

hdr "T3: hook is advisory-only for a non-registered identity"
repo="$(new_scratch_repo t3)"
mkdir -p "$repo/scripts/git"
printf 'Someone Else <someone@else.example>\n' > "$repo/scripts/git/signers.allow"
(cd "$repo" && bash "$HOOK") >/tmp/t3.log 2>&1
rc=$?
if [[ $rc -eq 0 ]]; then
    pass "T3 hook exits 0 (advisory) for non-registered identity"
else
    fail "T3 expected exit 0, got exit=$rc: $(cat /tmp/t3.log)"
fi

hdr "T4: hook blocks a registered signer with unreadable key + no agent"
repo="$(new_scratch_repo t4)"
mkdir -p "$repo/scripts/git"
printf 'Test User <test@example.com>\n' > "$repo/scripts/git/signers.allow"
(
    cd "$repo" || exit 1
    git config gpg.format ssh
    git config user.signingkey "/nonexistent/key.pub"
    git config commit.gpgsign true
)
(cd "$repo" && SSH_AUTH_SOCK="" bash "$HOOK") >/tmp/t4.log 2>&1
rc=$?
if [[ $rc -eq 1 ]] && grep -q "unreadable" /tmp/t4.log; then
    pass "T4 hook blocks on unreadable key with no agent identities"
else
    fail "T4 expected exit 1 + 'unreadable', got exit=$rc: $(cat /tmp/t4.log)"
fi

hdr "T5: signer matching is case-insensitive on email, ignores display name"
repo="$(new_scratch_repo t5)"
mkdir -p "$repo/scripts/git"
printf 'Totally Different Name <TEST@EXAMPLE.COM>\n' > "$repo/scripts/git/signers.allow"
(cd "$repo" && bash "$HOOK") >/tmp/t5.log 2>&1
rc=$?
if [[ $rc -eq 1 ]] && grep -q "BLOCKED" /tmp/t5.log; then
    pass "T5 email-only case-insensitive match still triggers blocking"
else
    fail "T5 expected exit 1 + BLOCKED (email match should ignore display name/case), got exit=$rc: $(cat /tmp/t5.log)"
fi

hdr "T6: SKIP_SIGNATURE_CHECK=1 bypasses and logs"
repo="$(new_scratch_repo t6)"
mkdir -p "$repo/scripts/git" "$repo/.aiad/audit"
printf 'Test User <test@example.com>\n' > "$repo/scripts/git/signers.allow"
(cd "$repo" && SKIP_SIGNATURE_CHECK=1 bash "$HOOK") >/tmp/t6.log 2>&1
rc=$?
if [[ $rc -eq 0 ]] && grep -q "bypassed" /tmp/t6.log && [[ -f "$repo/.aiad/audit/bypass_attempts.jsonl" ]]; then
    pass "T6 bypass exits 0 and writes audit log entry"
else
    fail "T6 expected exit 0 + bypass log, got exit=$rc: $(cat /tmp/t6.log)"
fi

hdr "T7: scripts are syntactically valid"
if bash -n "$HOOK" && bash -n "$DOCTOR" && bash -n "$VERIFY_RECENT"; then
    pass "T7 all three scripts pass bash -n"
else
    fail "T7 bash -n failed on one or more scripts"
fi

hdr "T8: signing-verify-recent.sh flags unsigned commits (nonzero exit)"
repo="$(new_scratch_repo t8)"
(
    cd "$repo" || exit 1
    git config commit.gpgsign false
    echo x > f
    git add f
    git commit -q -m "unsigned test commit"
)
(cd "$repo" && bash "$VERIFY_RECENT" 1) >/tmp/t8.log 2>&1
rc=$?
if [[ $rc -ne 0 ]] && grep -q "unsigned" /tmp/t8.log; then
    pass "T8 verify-recent reports unsigned commit and exits nonzero"
else
    fail "T8 expected nonzero exit + 'unsigned', got exit=$rc: $(cat /tmp/t8.log)"
fi

hdr "T9: malformed signers.allow line doesn't crash the hook"
repo="$(new_scratch_repo t9)"
mkdir -p "$repo/scripts/git"
# Embedded spaces, shell metacharacters, and a semicolon — none of this
# should be interpreted, only compared as literal text within <...>.
printf 'Weird Name <test@example.com; rm -rf / #comment>\nAnother <te st@ example . com>\n' \
    > "$repo/scripts/git/signers.allow"
(cd "$repo" && timeout 10 bash "$HOOK") >/tmp/t9.log 2>&1
rc=$?
if [[ $rc -eq 0 ]]; then
    pass "T9 malformed signers.allow doesn't crash hook (falls through to advisory, exit 0)"
else
    fail "T9 expected exit 0 (no real match, no crash), got exit=$rc: $(cat /tmp/t9.log)"
fi

hdr "T10: tilde-prefixed user.signingkey resolves via expansion"
repo="$(new_scratch_repo t10)"
if [[ -r "$HOME/.ssh/id_ed25519.pub" ]]; then
    key_rel="~/.ssh/id_ed25519.pub"
    (
        cd "$repo" || exit 1
        git config gpg.format ssh
        git config user.signingkey "$key_rel"
        git config commit.gpgsign true
    )
    (cd "$repo" && bash "$HOOK") >/tmp/t10.log 2>&1
    rc=$?
    if [[ $rc -eq 0 ]] && ! grep -q "unreadable" /tmp/t10.log; then
        pass "T10 tilde-prefixed signingkey resolves, hook passes"
    else
        fail "T10 expected exit 0 with no 'unreadable' error, got exit=$rc: $(cat /tmp/t10.log)"
    fi
else
    echo "  (skipped: no ~/.ssh/id_ed25519.pub on this machine)"
fi

hdr "T11: hook doesn't hang when ssh-agent is unresponsive"
repo="$(new_scratch_repo t11)"
mkdir -p "$repo/bin"
# Stub `ssh-add` that hangs forever, simulating a stuck/unresponsive agent.
cat > "$repo/bin/ssh-add" <<'STUB'
#!/bin/bash
sleep 300
STUB
chmod +x "$repo/bin/ssh-add"
(
    cd "$repo" || exit 1
    git config gpg.format ssh
    git config user.signingkey "/nonexistent/key.pub"
    git config commit.gpgsign true
)
start_ts=$(date +%s)
(cd "$repo" && PATH="$repo/bin:$PATH" bash "$HOOK") >/tmp/t11.log 2>&1
rc=$?
elapsed=$(( $(date +%s) - start_ts ))
if [[ $rc -eq 1 ]] && [[ $elapsed -lt 15 ]]; then
    pass "T11 hook returns (exit 1) within ${elapsed}s despite hung ssh-add, not a 300s hang"
else
    fail "T11 expected exit 1 within ~15s, got exit=$rc after ${elapsed}s: $(cat /tmp/t11.log)"
fi

echo
printf '%s%d passed%s, %s%d failed%s\n' "$C_GREEN" "$PASS" "$C_RST" "$C_RED" "$FAIL" "$C_RST"
[[ $FAIL -eq 0 ]]
