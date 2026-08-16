#!/usr/bin/env bash
# Regression: the PostgreSQL readiness probe must prove the APPLICATION's
# database is usable, and `_check_services` must propagate failure.
#
# 🇨🇿 Dvě vady v jednom receptu:
#
#  1. Sonda byla `pg_isready -U <user> -d <db> -q`. `pg_isready` ale odpovídá
#     jen na otázku "přijímá postmaster spojení?" — přepínače -U/-d jeho verdikt
#     neovlivňují. Změřeno na živém stroji:
#
#         $ pg_isready -U totally_bogus_user_xyz -d nonexistent_db_xyz
#         /tmp:5432 - accepting connections   (exit 0)
#
#     Recept proto hlásil "PostgreSQL: ✅ Running" i tehdy, když aplikační
#     databáze neexistovala a aplikace nemohla nastartovat. Klasické
#     "proces běží, tedy je připraveno".
#
#  2. Recept končil vždy nulou. `_verify_setup` na něm staví
#     `&& "Services verified" || "Service issues"`, takže druhá větev nemohla
#     nastat nikdy — setup hlásil ověřené služby i s vypnutým Postgresem.
#
# Sondy jsou tu podstrčené přes PATH, takže test nepotřebuje živý Postgres a
# umí nasimulovat i stav "server běží, databáze chybí", který je na skutečném
# stroji těžké vyrobit. Každé tvrzení je spárované s MUTACÍ proti justfile s
# vrácenou původní sondou.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
JUSTFILE_SRC="$PROJECT_ROOT/justfile"
DEV_CONFIG="$PROJECT_ROOT/config/dev.exs"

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

printf '\n🔌 service readiness · PostgreSQL probe proves the database\n\n'

if ! command -v just >/dev/null 2>&1; then
    printf '❌ `just` is not on PATH — this test cannot run the recipe it is about\n'
    exit 1
fi

SANDBOX="$(mktemp -d)"
FAKEBIN="$SANDBOX/fakebin"
mkdir -p "$FAKEBIN" "$SANDBOX/work"

# Each fake probe exits with whatever the scenario file says. Absent file = 0.
for tool in psql pg_isready redis-cli curl; do
    cat > "$FAKEBIN/$tool" <<EOF
#!/usr/bin/env bash
rcfile="\$SCENARIO_DIR/$tool.rc"
[[ -f "\$rcfile" ]] && exit "\$(cat "\$rcfile")"
exit 0
EOF
    chmod +x "$FAKEBIN/$tool"
done

JUST_BIN="$(command -v just)"
CLEAN_PATH="$FAKEBIN:$(dirname "$JUST_BIN"):/usr/bin:/bin:/usr/sbin:/sbin"

# ---------------------------------------------------------------------------
# Fixtures: the live justfile, and a mutation restoring the old probe.
# ---------------------------------------------------------------------------
FIXED="$SANDBOX/justfile-fixed"
cp "$JUSTFILE_SRC" "$FIXED"

BROKEN="$SANDBOX/justfile-broken"
python3 - "$JUSTFILE_SRC" "$BROKEN" <<'PY'
import sys

src = open(sys.argv[1], encoding='utf-8').read()
subs = [
    (
        "    if PGCONNECT_TIMEOUT=\"${PGCONNECT_TIMEOUT:-5}\" \\\n"
        "       psql -w -U {{POSTGRES_USER}} -d {{POSTGRES_DB}} -tAc 'select 1' >/dev/null 2>&1; then",
        "    if pg_isready -U {{POSTGRES_USER}} -d {{POSTGRES_DB}} -q 2>/dev/null; then",
    ),
    (
        '    exit "$CORE_FAILED"',
        "    exit 0",
    ),
]
for needle, replacement in subs:
    if needle not in src:
        sys.stderr.write('mutation needle not found: %r\n' % needle)
        sys.exit(3)
    src = src.replace(needle, replacement, 1)
open(sys.argv[2], 'w', encoding='utf-8').write(src)
PY
if [[ $? -ne 0 ]]; then
    printf '❌ mutation surgery did not apply — every MUTATION row would prove nothing\n'
    exit 1
fi
pass "mutation fixture restores the pg_isready probe and the unconditional exit 0"

# Run _check_services under a scenario. Scenario = per-tool exit codes.
# Usage: scenario <name> psql=<rc> pg_isready=<rc> ...
run_scenario() {
    local justfile="$1"; shift
    local scen="$SANDBOX/scen"
    rm -rf "$scen"; mkdir -p "$scen"
    local kv
    for kv in "$@"; do
        printf '%s' "${kv#*=}" > "$scen/${kv%%=*}.rc"
    done
    env -i \
        PATH="$CLEAN_PATH" \
        HOME="$SANDBOX" \
        SCENARIO_DIR="$scen" \
        "$JUST_BIN" --justfile "$justfile" --working-directory "$SANDBOX/work" _check_services \
        > "$SANDBOX/scen.out" 2>&1
    printf '%s' "$?" > "$SANDBOX/scen.exit"
    cat "$SANDBOX/scen.out"
}
scen_exit() { cat "$SANDBOX/scen.exit"; }

# ==========================================================================
printf '\n── A. server up, application database NOT reachable ──\n'
# ==========================================================================
# The state the old probe could not see: a postmaster answers, but the app's
# database does not exist. pg_isready says "accepting connections" anyway.

OUTA="$(run_scenario "$FIXED" psql=2 pg_isready=0 redis-cli=0 curl=0)"

if [[ "$(scen_exit)" -ne 0 ]]; then
    pass "reports failure (exit $(scen_exit))"
else
    fail "still exits 0 with an unusable database: $OUTA"
fi
if grep -q 'NOT reachable' <<< "$OUTA"; then
    pass "the message says the database is unreachable, not that Postgres is 'Running'"
else
    fail "message does not name the real problem: $OUTA"
fi
if grep -q '_setup_database' <<< "$OUTA"; then
    pass "the message names the next action"
else
    fail "no actionable next step printed: $OUTA"
fi

# MUTATION: the old probe calls this healthy.
OUTAM="$(run_scenario "$BROKEN" psql=2 pg_isready=0 redis-cli=0 curl=0)"
if [[ "$(scen_exit)" -eq 0 ]] && grep -q 'PostgreSQL: ✅' <<< "$OUTAM"; then
    pass "MUTATION: the old probe reported ✅ Running for a missing database (assertion is not vacuous)"
else
    fail "MUTATION: old probe did not reproduce the false green: $OUTAM"
fi

# ==========================================================================
printf '\n── B. no server at all ──\n'
# ==========================================================================

OUTB="$(run_scenario "$FIXED" psql=2 pg_isready=2 redis-cli=1 curl=1)"
if [[ "$(scen_exit)" -ne 0 ]]; then
    pass "a down Postgres exits non-zero"
else
    fail "a down Postgres exited 0: $OUTB"
fi
if grep -q 'services-start postgres' <<< "$OUTB"; then
    pass "and says how to start it"
else
    fail "no actionable next step: $OUTB"
fi

# MUTATION: the unconditional exit 0 hid even this.
OUTBM="$(run_scenario "$BROKEN" psql=2 pg_isready=2 redis-cli=1 curl=1)"
if [[ "$(scen_exit)" -eq 0 ]]; then
    pass "MUTATION: the old recipe exited 0 with every service down"
else
    fail "MUTATION: old recipe did not reproduce the swallowed failure: $OUTBM"
fi

# ==========================================================================
printf '\n── C. optional services must not block boot ──\n'
# ==========================================================================
# A basic development boot must not require every optional integration.

OUTC="$(run_scenario "$FIXED" psql=0 pg_isready=0 redis-cli=1 curl=1)"
if [[ "$(scen_exit)" -eq 0 ]]; then
    pass "Redis and Meilisearch down is not a boot failure"
else
    fail "an optional service blocked boot: $OUTC"
fi
for needle in 'Redis: ⚠️' 'Meilisearch: ⚠️'; do
    if grep -q "$needle" <<< "$OUTC"; then
        pass "still reported as degraded: $needle"
    else
        fail "degraded optional service not reported: $needle"
    fi
done

# ==========================================================================
printf '\n── D. the healthy path ──\n'
# ==========================================================================

OUTD="$(run_scenario "$FIXED" psql=0 pg_isready=0 redis-cli=0 curl=0)"
if [[ "$(scen_exit)" -eq 0 ]] && grep -q 'PostgreSQL: ✅' <<< "$OUTD"; then
    pass "all services healthy exits 0"
else
    fail "a healthy stack was reported unhealthy: $OUTD"
fi

# ==========================================================================
printf '\n── E. the probe credentials match the application config ──\n'
# ==========================================================================
# The default was POSTGRES_USER=prismatic while config/dev.exs connects as
# "postgres". It stayed invisible only because pg_isready ignored it; a real
# query does not, so this pins the two together.

JUST_PG_USER="$(grep -E '^POSTGRES_USER := ' "$JUSTFILE_SRC" | sed -E 's/.*"([^"]+)"\)$/\1/')"
JUST_PG_DB="$(grep -E '^POSTGRES_DB := ' "$JUSTFILE_SRC" | sed -E 's/.*"([^"]+)"\)$/\1/')"

if grep -qE "^[[:space:]]*username: \"$JUST_PG_USER\"," "$DEV_CONFIG"; then
    pass "POSTGRES_USER default ($JUST_PG_USER) matches a username in config/dev.exs"
else
    fail "POSTGRES_USER default ($JUST_PG_USER) matches no username in config/dev.exs"
fi
if grep -qE "^[[:space:]]*database: \"$JUST_PG_DB\"," "$DEV_CONFIG"; then
    pass "POSTGRES_DB default ($JUST_PG_DB) matches a database in config/dev.exs"
else
    fail "POSTGRES_DB default ($JUST_PG_DB) matches no database in config/dev.exs"
fi

# ==========================================================================
printf '\n── F. the probe is bounded and never prompts ──\n'
# ==========================================================================
# 🇨🇿 `pg_isready` měl vlastní timeout. Náhrada přes `psql` ho nemá zadarmo:
# bez `-w` se na stroji s heslovou autentizací zeptá na heslo INTERAKTIVNĚ a
# sonda připravenosti místo rychlého selhání zůstane viset. Sonda, která umí
# čekat donekonečna, je horší než ta, kterou nahrazuje.

PROBE_LINE="$(grep -n "psql .*-tAc 'select 1'" "$JUSTFILE_SRC" | head -1)"

if grep -q 'psql -w ' <<< "$PROBE_LINE"; then
    pass "psql is invoked with -w — it can never sit on a password prompt"
else
    fail "psql has no -w; on password auth the probe prompts and hangs: $PROBE_LINE"
fi

if grep -qE 'PGCONNECT_TIMEOUT' <<< "$(grep -B3 "psql .*-tAc 'select 1'" "$JUSTFILE_SRC")"; then
    pass "the connection attempt is bounded by PGCONNECT_TIMEOUT"
else
    fail "the probe has no connect timeout — an unreachable host blocks it"
fi

# Behavioural: a probe binary that would block must not be reachable without -w.
# The scenario harness stubs psql, so this asserts the invocation shape instead;
# a hang cannot be asserted by waiting for one.

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
