#!/usr/bin/env bash
# =============================================================================
# Regression suite: .envrc must hand the umbrella the Meilisearch key that was
# actually provisioned — never a placeholder.
#
# The bug this locks out: .envrc exported
#     MEILISEARCH_MASTER_KEY="${MEILISEARCH_MASTER_KEY:-***REMOVED***}"
# while scripts/dev/provision-local-services.sh had provisioned a real random
# master key into $(brew --prefix)/var/config.toml. config/dev.exs reads
#     MEILISEARCH_API_KEY || MEILISEARCH_MASTER_KEY
# and falls back to a nil api_key only when both are unset, so the always-present
# placeholder meant every request carried a wrong key. Meilisearch answered 403
# (401 would mean "no key at all"), and boot logged
#     ERROR [bootstrap] osint_sources_load: {:meilisearch_unavailable,
#                                            {:http_error, 403}}
# on every single `mix phx.server`.
#
# Sources the REAL .envrc — not a copy — against a stub `brew`, so a regression
# in the shipped file is caught rather than a regression in a fixture.
# =============================================================================
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ENVRC="$REPO_ROOT/.envrc"
PASS=0
FAIL=0

pass() { printf '\033[32m[pass]\033[0m %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '\033[31m[FAIL]\033[0m %s\n' "$1"; FAIL=$((FAIL + 1)); }

# Source .envrc in a subshell against a fake brew prefix, echo the resulting key.
# $1 = contents for config.toml, or the literal string NO_CONF to omit the file.
# $2 = optional pre-set MEILISEARCH_MASTER_KEY.
derive_key() {
  local conf_body="$1" preset="${2-}"
  local sandbox stub
  sandbox="$(mktemp -d)"
  mkdir -p "$sandbox/prefix/var" "$sandbox/bin"
  [[ "$conf_body" != "NO_CONF" ]] && printf '%s\n' "$conf_body" > "$sandbox/prefix/var/config.toml"

  stub="$sandbox/bin/brew"
  printf '#!/usr/bin/env bash\necho "%s/prefix"\n' "$sandbox" > "$stub"
  chmod +x "$stub"

  (
    PATH="$sandbox/bin:$PATH"
    PATH_add() { :; }          # direnv builtin, absent in plain bash
    export -f PATH_add 2>/dev/null || true
    if [[ -n "$preset" ]]; then export MEILISEARCH_MASTER_KEY="$preset"; else unset MEILISEARCH_MASTER_KEY; fi
    unset MEILISEARCH_API_KEY
    cd "$REPO_ROOT" || exit 1
    # shellcheck disable=SC1090
    source "$ENVRC" >/dev/null 2>&1
    printf '%s' "${MEILISEARCH_MASTER_KEY-}"
  )
  rm -rf "$sandbox"
}

echo "== .envrc Meilisearch key derivation =="

# 1. Provisioned key must reach the umbrella verbatim.
got="$(derive_key 'env = "development"
master_key = "real-provisioned-key-abc123"
no_analytics = true')"
if [[ "$got" == "real-provisioned-key-abc123" ]]; then
  pass "provisioned master_key is exported verbatim"
else
  fail "expected the provisioned key, got '${got}'"
fi

# 2. THE REGRESSION. No provisioned key => the variable must stay UNSET so that
#    config/dev.exs reaches its nil api_key fallback. A non-empty value here is
#    exactly the defect: it makes every request carry a key Meilisearch rejects.
got="$(derive_key 'env = "development"
no_analytics = true')"
if [[ -z "$got" ]]; then
  pass "keyless instance leaves MEILISEARCH_MASTER_KEY unset (nil api_key fallback)"
else
  fail "placeholder regression: expected empty, got '${got}'"
fi

# 3. Missing config.toml behaves the same as a keyless instance.
got="$(derive_key 'NO_CONF')"
if [[ -z "$got" ]]; then
  pass "absent config.toml leaves MEILISEARCH_MASTER_KEY unset"
else
  fail "expected empty with no config.toml, got '${got}'"
fi

# 4. An explicit operator-supplied key still wins over derivation.
got="$(derive_key 'env = "development"
master_key = "file-key"' 'operator-key')"
if [[ "$got" == "operator-key" ]]; then
  pass "pre-set MEILISEARCH_MASTER_KEY overrides the provisioned file"
else
  fail "expected the pre-set key to win, got '${got}'"
fi

# 6. A commented-out master_key must NOT be picked up as if it were active.
#    The extraction anchors on `^[[:space:]]*master_key`, and '#' is not whitespace,
#    so a commented line cannot match. Pinned here so a future loosening of the
#    pattern (say, to allow a leading '#') fails loudly instead of silently
#    exporting a key the server will reject.
got="$(derive_key 'env = "development"
# master_key = "commented-out-key"
no_analytics = true')"
if [[ -z "$got" ]]; then
  pass "a commented-out master_key is ignored"
else
  fail "commented-out master_key was exported as '${got}'"
fi

# 7. An indented comment is ignored too.
got="$(derive_key 'env = "development"
   #  master_key = "indented-comment-key"')"
if [[ -z "$got" ]]; then
  pass "an indented commented-out master_key is ignored"
else
  fail "indented commented-out master_key was exported as '${got}'"
fi

# 5. No hardcoded key literal may reappear in the shipped file.
if grep -qE 'MEILISEARCH_MASTER_KEY="\$\{MEILISEARCH_MASTER_KEY:-[^}]+\}"' "$ENVRC"; then
  fail "a hardcoded MEILISEARCH_MASTER_KEY default is back in .envrc"
else
  pass "no hardcoded MEILISEARCH_MASTER_KEY default in .envrc"
fi

echo
echo "passed=$PASS failed=$FAIL"
[[ "$FAIL" -eq 0 ]]
