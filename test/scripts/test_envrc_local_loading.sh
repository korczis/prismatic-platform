#!/usr/bin/env bash
# Regression: .envrc must load .envrc.local regardless of the caller's working
# directory.
#
# 🇨🇿 Proč: `.envrc` střežil načítání tajemství testem `[ -f .envrc.local ]`.
# direnv ale vyhodnocuje `.envrc` z jiné pracovní složky, než do které pak
# exportuje prostředí, takže ten test byl nepravdivý i se souborem ležícím
# přímo vedle `.envrc` — v rootu repa i v každém worktree. Důsledek byl tichý a
# úplný: každé tajemství, které má `.envrc.local` dodávat, prostě chybělo a nic
# to neohlásilo.
#
# The fix resolves the path against ${BASH_SOURCE[0]}. This test pins both
# halves: that the fixed form works from a foreign CWD, and that the relative
# form — the actual bug — does not, so the assertion cannot pass vacuously.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
ENVRC="$PROJECT_ROOT/.envrc"

PASS=0
FAIL=0

pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX=""
cleanup() { [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"; }
trap cleanup EXIT

printf '\n🔐 .envrc.local loading\n\n'

SANDBOX="$(mktemp -d)"
HOME_DIR="$SANDBOX/project"
ELSEWHERE="$SANDBOX/elsewhere"
mkdir -p "$HOME_DIR" "$ELSEWHERE"

cat > "$HOME_DIR/.envrc.local" <<'EOF'
export ENVRC_LOCAL_MARKER=reached
EOF

# ── The bug: relative test, evaluated from a foreign CWD ────────────────────
cat > "$HOME_DIR/envrc_relative.sh" <<'EOF'
if [ -f .envrc.local ]; then
  source .envrc.local
fi
EOF

marker="$(cd "$ELSEWHERE" && bash -c '
  source "'"$HOME_DIR"'/envrc_relative.sh"
  echo "${ENVRC_LOCAL_MARKER-NOTSET}"')"

if [[ "$marker" == "NOTSET" ]]; then
    pass "the relative form silently skips .envrc.local from another CWD"
else
    fail "expected the relative form to miss the file; got '$marker'"
fi

# ── The fix: resolved against the script's own directory ────────────────────
cat > "$HOME_DIR/envrc_absolute.sh" <<'EOF'
_envrc_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "${_envrc_dir}/.envrc.local" ]; then
  source "${_envrc_dir}/.envrc.local"
fi
unset _envrc_dir
EOF

marker="$(cd "$ELSEWHERE" && bash -c '
  source "'"$HOME_DIR"'/envrc_absolute.sh"
  echo "${ENVRC_LOCAL_MARKER-NOTSET}"')"

if [[ "$marker" == "reached" ]]; then
    pass "the absolute form loads .envrc.local from another CWD"
else
    fail "expected the absolute form to load the file; got '$marker'"
fi

# A missing .envrc.local must stay a no-op rather than an error: it is optional.
rm -f "$HOME_DIR/.envrc.local"
rc=0
( cd "$ELSEWHERE" && bash -c 'source "'"$HOME_DIR"'/envrc_absolute.sh"' ) >/dev/null 2>&1 || rc=$?

if [[ "$rc" -eq 0 ]]; then
    pass "an absent .envrc.local is a no-op, not an error"
else
    fail "sourcing without .envrc.local exited $rc"
fi

# ── The real file must use the fixed form ───────────────────────────────────
printf '\nThe repository .envrc\n'

if [[ ! -f "$ENVRC" ]]; then
    fail "no .envrc at $ENVRC"
elif grep -qE '^\s*if \[ -f \.envrc\.local \]' "$ENVRC"; then
    fail ".envrc still tests .envrc.local relatively"
else
    pass ".envrc does not test .envrc.local relatively"
fi

if grep -q 'BASH_SOURCE\[0\]' "$ENVRC" &&
   grep -q '_envrc_dir}/.envrc.local' "$ENVRC"; then
    pass ".envrc resolves .envrc.local against its own directory"
else
    fail ".envrc does not resolve .envrc.local against BASH_SOURCE"
fi

# The loader must be defined BEFORE .envrc.local is sourced, or every
# Keychain-backed export in it silently produces an empty string.
loader_line="$(grep -n '^load_keychain_secret()' "$ENVRC" | head -1 | cut -d: -f1)"
source_line="$(grep -n '_envrc_dir}/.envrc.local' "$ENVRC" | head -1 | cut -d: -f1)"

if [[ -n "$loader_line" && -n "$source_line" && "$loader_line" -lt "$source_line" ]]; then
    pass "load_keychain_secret is defined before .envrc.local is sourced"
else
    fail "load_keychain_secret is not defined before .envrc.local (loader=$loader_line source=$source_line)"
fi

printf '\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n'
printf '  %s passed, %s failed\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
