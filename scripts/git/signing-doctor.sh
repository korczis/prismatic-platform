#!/bin/bash
# signing-doctor.sh — diagnose and (optionally) fix commit-signing setup.
#
# Usage:
#   bash scripts/git/signing-doctor.sh            # diagnose only
#   bash scripts/git/signing-doctor.sh --fix       # diagnose + auto-configure SSH signing
#
# Checks, in order:
#   1. gpg.format / user.signingkey / commit.gpgsign are set
#   2. the configured signing key is usable right now (file readable / agent
#      has it loaded, for ssh; secret key present in keyring, for gpg)
#   3. gpg.ssh.allowedSignersFile is set so `git log --show-signature` and
#      `git verify-commit` work locally
#   4. a live test commit in a scratch repo actually produces a valid
#      signature end to end
#
# --fix uses SSH signing against the first usable key in ~/.ssh (preferring
# id_ed25519), matching the setup already used on this machine. It never
# generates a new key and never touches remote GitHub/GitLab settings.

set -uo pipefail

RED=$'\e[0;31m'; YELLOW=$'\e[1;33m'; GREEN=$'\e[0;32m'; CYAN=$'\e[0;36m'; BOLD=$'\e[1m'; NC=$'\e[0m'

FIX=0
[ "${1:-}" = "--fix" ] && FIX=1

pass() { echo "  ${GREEN}✓${NC} $1"; }
fail() { echo "  ${RED}✗${NC} $1"; }
warn() { echo "  ${YELLOW}!${NC} $1"; }

# Resolves `user.signingkey` to actual public-key material regardless of
# which form it's in: a path to a .pub file (the common case), or git's
# inline `key::<literal ssh public key>` syntax (valid for gpg.format=ssh,
# used when signingkey isn't a file — e.g. copied from ssh-agent). Prints
# the key material to stdout, or nothing (exit 1) if neither form resolves.
resolve_ssh_key_material() {
    local signingkey="$1"
    if [ "${signingkey#key::}" != "$signingkey" ]; then
        printf '%s\n' "${signingkey#key::}"
        return 0
    fi
    if [ -r "$signingkey" ]; then
        cat "$signingkey"
        return 0
    fi
    return 1
}

# True if the configured ssh signing key is usable right now: either it
# resolves to readable key material (file or inline key::), or ssh-agent
# has at least one identity loaded (covers agent-only setups where
# user.signingkey names a key not present as a local file).
ssh_key_usable() {
    local signingkey="$1"
    resolve_ssh_key_material "$signingkey" >/dev/null 2>&1 && return 0
    ssh-add -l >/dev/null 2>&1
}

echo "${BOLD}Commit signing doctor${NC}"
echo "identity: $(git config user.name 2>/dev/null) <$(git config user.email 2>/dev/null)>"
echo

# Per-check outcome, not a shared decrementing counter — avoids a fix path
# desyncing the count if a future edit adds a fix branch without the
# matching fail path incrementing first.
CHECK1_OK=0; CHECK2_OK=0; CHECK3_OK=0; CHECK4_OK=0

FORMAT="$(git config --global gpg.format 2>/dev/null || echo '')"
SIGNINGKEY="$(git config --global user.signingkey 2>/dev/null || echo '')"
GPGSIGN="$(git config --global commit.gpgsign 2>/dev/null || echo 'false')"
ALLOWED_SIGNERS="$(git config --global gpg.ssh.allowedSignersFile 2>/dev/null || echo '')"

echo "1. base config"
if [ "$GPGSIGN" = "true" ] && [ -n "$FORMAT" ] && [ -n "$SIGNINGKEY" ]; then
    pass "gpg.format=$FORMAT, user.signingkey=$SIGNINGKEY, commit.gpgsign=true"
    CHECK1_OK=1
else
    fail "signing not fully configured (gpgsign=$GPGSIGN format=${FORMAT:-<unset>} key=${SIGNINGKEY:-<unset>})"

    if [ "$FIX" = "1" ]; then
        echo "  ${CYAN}→ fixing:${NC} configuring SSH signing"
        KEY=""
        for candidate in id_ed25519 id_rsa id_ecdsa; do
            if [ -f "$HOME/.ssh/${candidate}.pub" ]; then
                KEY="$HOME/.ssh/${candidate}.pub"
                break
            fi
        done
        if [ -z "$KEY" ]; then
            fail "  no usable SSH public key found in ~/.ssh — run ssh-keygen first, then re-run --fix"
        else
            git config --global gpg.format ssh
            git config --global user.signingkey "$KEY"
            git config --global commit.gpgsign true
            pass "  configured gpg.format=ssh, user.signingkey=$KEY, commit.gpgsign=true"
            FORMAT=ssh; SIGNINGKEY="$KEY"; GPGSIGN=true
            CHECK1_OK=1
        fi
    fi
fi
echo

echo "2. signing key usable"
case "$FORMAT" in
    ssh)
        if resolve_ssh_key_material "$SIGNINGKEY" >/dev/null 2>&1; then
            pass "key material resolvable: $SIGNINGKEY"
            CHECK2_OK=1
        elif ssh-add -l >/dev/null 2>&1; then
            pass "key loaded in ssh-agent"
            CHECK2_OK=1
        else
            fail "key unresolvable (not a readable file, not inline key::, nothing in ssh-agent)"
        fi
        ;;
    openpgp)
        if command -v gpg >/dev/null 2>&1 && gpg --list-secret-keys "$SIGNINGKEY" >/dev/null 2>&1; then
            pass "gpg secret key present: $SIGNINGKEY"
            CHECK2_OK=1
        else
            fail "gpg secret key not found for $SIGNINGKEY"
        fi
        ;;
    "")
        warn "skipped (no format configured yet)"
        CHECK2_OK=1
        ;;
esac
echo

echo "3. local verification (allowedSignersFile)"
if [ "$FORMAT" = "ssh" ]; then
    if [ -n "$ALLOWED_SIGNERS" ] && [ -f "$ALLOWED_SIGNERS" ]; then
        pass "gpg.ssh.allowedSignersFile=$ALLOWED_SIGNERS"
        CHECK3_OK=1
    else
        fail "gpg.ssh.allowedSignersFile not set — git log --show-signature won't verify locally"
        if [ "$FIX" = "1" ] && KEY_MATERIAL="$(resolve_ssh_key_material "$SIGNINGKEY" 2>/dev/null)"; then
            mkdir -p "$HOME/.config/git"
            EMAIL="$(git config --global user.email 2>/dev/null)"
            printf '%s %s\n' "$EMAIL" "$KEY_MATERIAL" > "$HOME/.config/git/allowed_signers"
            git config --global gpg.ssh.allowedSignersFile "$HOME/.config/git/allowed_signers"
            pass "  wrote $HOME/.config/git/allowed_signers and configured it"
            CHECK3_OK=1
        elif [ "$FIX" = "1" ]; then
            fail "  cannot auto-fix: signing key material unresolvable (see check 2)"
        fi
    fi
else
    warn "n/a for gpg.format=$FORMAT"
    CHECK3_OK=1
fi
echo

echo "4. live signing test"
if [ "$GPGSIGN" = "true" ] && [ -n "$FORMAT" ]; then
    TMPDIR="$(mktemp -d)"
    ERR_LOG="$(mktemp)"
    trap 'rm -rf "$TMPDIR" "$ERR_LOG"' EXIT
    (
        cd "$TMPDIR" || exit 1
        git init -q
        git config user.name "$(git config --global user.name)"
        git config user.email "$(git config --global user.email)"
        echo x > f
        git add f
        git commit -q -m "signing-doctor test" 2>"$ERR_LOG"
    )
    if git -C "$TMPDIR" log --show-signature -1 2>&1 | grep -q "Good "; then
        pass "test commit produced a valid signature"
        CHECK4_OK=1
    else
        fail "test commit did NOT verify as signed"
        sed 's/^/    /' "$ERR_LOG"
    fi
else
    warn "skipped (base config not ready)"
fi
echo

if [ "$CHECK1_OK" = 1 ] && [ "$CHECK2_OK" = 1 ] && [ "$CHECK3_OK" = 1 ] && [ "$CHECK4_OK" = 1 ]; then
    echo "${GREEN}${BOLD}All checks passed.${NC} Commits from this identity will be signed and verifiable."
    echo
    echo "Register yourself as a blocking-enforced signer:"
    echo "  ${CYAN}echo \"\$(git config --global user.name) <\$(git config --global user.email)>\" >> scripts/git/signers.allow${NC}"
    exit 0
else
    echo "${RED}${BOLD}Issues found.${NC} Re-run with ${CYAN}--fix${NC} to auto-configure what's fixable."
    exit 1
fi
