#!/usr/bin/env bash
# Regression: `just _check_database` must CHECK, never mutate.
#
# 🇨🇿 Co se stalo: recept se jmenoval "check database connectivity", ale jeho
# tělo bylo `mix ecto.reset --quiet >/dev/null 2>&1`. `ecto.reset` je v této
# umbrelle alias `["ecto.drop", "ecto.setup"]` (apps/prismatic_audit,
# prismatic_kernel, prismatic_prisc, prismatic_hawkeye) a Mix ho rekurzivně
# pouští do podaplikací. Volají ho tři recepty a všechny od něj čekají jen
# odpověď ano/ne:
#
#     serve     →  if ! just _check_database; then just _setup_database; fi
#     emergency →  just _check_database || true
#     doctor    →  just _check_database && echo "✅ Database OK" || ...
#
# Každé spuštění serveru, diagnostiky i "health checku" tedy zahodilo vývojovou
# databázi a naseedovalo ji znovu. Potichu — výstup šel do /dev/null.
#
# Tenhle test NEPOUŠTÍ skutečný Mix. Podstrčí na PATH falešný `mix`, který jen
# zapíše, s jakými argumenty byl zavolán, a pak se ptá na to jediné, na čem
# záleží: JAKÝ ÚKOL recept spustil. Každé tvrzení je spárované s MUTACÍ —
# stejná sonda proti justfile s vráceným původním tělem, která musí reprodukovat
# staré chování. Bez toho by zelený výsledek nedokazoval nic.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
JUSTFILE_SRC="$PROJECT_ROOT/justfile"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX=""
cleanup() {
    [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"
    return 0
}
trap cleanup EXIT

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

printf '\n🗄️  _check_database · read-only contract\n\n'

if ! command -v just >/dev/null 2>&1; then
    printf '❌ `just` is not on PATH — this test cannot run the recipe it is about\n'
    exit 1
fi

SANDBOX="$(mktemp -d)"
FAKEBIN="$SANDBOX/fakebin"
mkdir -p "$FAKEBIN" "$SANDBOX/work"

# Fake `mix`: records every invocation, never touches a database.
cat > "$FAKEBIN/mix" <<'EOM'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MIX_CALL_LOG"
exit 0
EOM
chmod +x "$FAKEBIN/mix"

JUST_BIN="$(command -v just)"
CLEAN_PATH="$FAKEBIN:$(dirname "$JUST_BIN"):/usr/bin:/bin:/usr/sbin:/sbin"

# ---------------------------------------------------------------------------
# Fixtures: the live justfile, and a mutation restoring the destructive body.
# ---------------------------------------------------------------------------
FIXED="$SANDBOX/justfile-fixed"
cp "$JUSTFILE_SRC" "$FIXED"

BROKEN="$SANDBOX/justfile-broken"
python3 - "$JUSTFILE_SRC" "$BROKEN" <<'PY'
import sys

src = open(sys.argv[1], encoding='utf-8').read()
# Needle is the COMMAND LINE only. Anchoring on the surrounding comment block
# made this fixture break every time the rationale above it was reworded, which
# turns a live regression test into a maintenance tax for no added strength.
needle = "    mix ecto.migrations >/dev/null 2>&1\n"
replacement = "    mix ecto.reset --quiet >/dev/null 2>&1\n"
if needle not in src:
    sys.stderr.write('mutation needle not found\n')
    sys.exit(3)
open(sys.argv[2], 'w', encoding='utf-8').write(src.replace(needle, replacement, 1))
PY
if [[ $? -ne 0 ]]; then
    printf '❌ mutation surgery did not apply — every MUTATION row would prove nothing\n'
    exit 1
fi
pass "mutation fixture restores the destructive body"

# Run a recipe against a fixture and return the recorded mix calls.
run_recipe() {
    local justfile="$1" recipe="$2"
    shift 2
    MIX_CALL_LOG="$SANDBOX/calls-$$.log"
    : > "$MIX_CALL_LOG"
    env -i \
        PATH="$CLEAN_PATH" \
        HOME="$SANDBOX" \
        MIX_CALL_LOG="$MIX_CALL_LOG" \
        "$@" \
        "$JUST_BIN" --justfile "$justfile" --working-directory "$SANDBOX/work" "$recipe" \
        >"$SANDBOX/recipe.out" 2>&1
    # Callers read this through $(...), which is a subshell — the exit code has
    # to travel through a file or it never reaches the assertions.
    printf '%s' "$?" > "$SANDBOX/recipe.exit"
    cat "$MIX_CALL_LOG"
}
recipe_exit() { cat "$SANDBOX/recipe.exit"; }

DESTRUCTIVE_RE='ecto\.reset|ecto\.drop'

# ==========================================================================
printf '\n── A. _check_database must not invoke a destructive task ──\n'
# ==========================================================================

CALLS_FIXED="$(run_recipe "$FIXED" _check_database)"

if [[ -z "$CALLS_FIXED" ]]; then
    fail "the recipe invoked no mix task at all — the probe measured nothing"
elif ! grep -qE "$DESTRUCTIVE_RE" <<< "$CALLS_FIXED"; then
    pass "no destructive ecto task invoked (calls: ${CALLS_FIXED//$'\n'/, })"
else
    fail "still destructive: ${CALLS_FIXED//$'\n'/, }"
fi

if grep -q 'ecto.migrations' <<< "$CALLS_FIXED"; then
    pass "it runs the read-only migration-status probe"
else
    fail "the read-only probe is gone: ${CALLS_FIXED//$'\n'/, }"
fi

# MUTATION: the old body drops the databases.
CALLS_BROKEN="$(run_recipe "$BROKEN" _check_database)"
if grep -qE "$DESTRUCTIVE_RE" <<< "$CALLS_BROKEN"; then
    pass "MUTATION: the old body did invoke ecto.reset (assertion is not vacuous)"
else
    fail "MUTATION: old body did not reproduce the destructive call: ${CALLS_BROKEN//$'\n'/, }"
fi

# ==========================================================================
printf '\n── B. no caller of _check_database expects reset semantics ──\n'
# ==========================================================================
# All three call sites treat it as a yes/no probe. If a future edit adds a
# caller that relies on the side effect, this pins the contract.

# Real invocations only — comment lines (including this fix's own rationale
# block) would otherwise be counted as call sites and make the row meaningless.
CALLERS="$(grep -n 'just _check_database' "$JUSTFILE_SRC" | grep -vE '^[0-9]+:[[:space:]]*#' || true)"
if [[ -n "$CALLERS" ]]; then
    pass "call sites present and enumerated:"
    while IFS= read -r line; do printf '       %s\n' "$line"; done <<< "$CALLERS"
else
    fail "no call sites found — the recipe may have been renamed without this test"
fi

if ! grep -E 'just _check_database' "$JUSTFILE_SRC" | grep -vE '^[[:space:]]*#' | grep -qiE 'reset|drop|seed'; then
    pass "no call site names a reset/drop/seed expectation"
else
    fail "a call site appears to depend on destructive behaviour"
fi

# ==========================================================================
printf '\n── C. the destructive path still exists, but is explicit and gated ──\n'
# ==========================================================================

# Without confirmation and with no tty, db-reset must abort before calling mix.
CALLS_UNCONFIRMED="$(run_recipe "$FIXED" db-reset < /dev/null)"
if [[ "$(recipe_exit)" -ne 0 ]]; then
    pass "db-reset without confirmation exits non-zero"
else
    fail "db-reset without confirmation exited 0"
fi
if ! grep -qE "$DESTRUCTIVE_RE" <<< "$CALLS_UNCONFIRMED"; then
    pass "db-reset without confirmation invoked no destructive task"
else
    fail "db-reset dropped databases without confirmation: ${CALLS_UNCONFIRMED//$'\n'/, }"
fi

# 🇨🇿 Tenhle řádek existuje kvůli slepé skvrně předchozí verze testu: ta
# ověřovala návratový kód a nepřítomnost `ecto.reset` — obojí platilo — a přesto
# jí uniklo, že `read -r reply` jako holý příkaz pod `set -euo pipefail` na EOF
# vrátí nenulu a `set -e` recept ukončí DŘÍV, než se hláška vytiskne. Bylo to
# tedy bezpečné, ale němé. Test, který je správný a zároveň slepý, je přesně ta
# třída vad, kterou tahle mise hledá.
if grep -q "Aborted" "$SANDBOX/recipe.out"; then
    pass "and it says so — the abort message survives EOF on stdin"
else
    fail "db-reset aborted silently; the operator sees the recipe vanish"
fi

# With explicit confirmation it must actually do the thing it advertises.
CALLS_CONFIRMED="$(run_recipe "$FIXED" db-reset CONFIRM=yes)"
if grep -qE "$DESTRUCTIVE_RE" <<< "$CALLS_CONFIRMED"; then
    pass "db-reset CONFIRM=yes performs the reset"
else
    fail "db-reset CONFIRM=yes did nothing: ${CALLS_CONFIRMED//$'\n'/, }"
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
