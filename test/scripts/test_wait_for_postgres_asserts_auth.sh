#!/usr/bin/env bash
# Regression: the CI Postgres wait must prove an AUTHENTICATED connection, and
# the database steps that follow it must be allowed to fail.
#
# 🇨🇿 Co bylo špatně a proč to bolelo až o pět vteřin dál:
#
# `scripts/ci/wait-for-postgres.sh` se ptal jen `pg_isready`. Ten přijímá -U i -d
# a na svůj verdikt je ignoruje — hlásí pouze „něco poslouchá na socketu".
# Naměřeno proti živému serveru:
#
#     pg_isready -U definitely_no_such_role_xyz  -> exit 0   FALSE GREEN
#     pg_isready -d definitely_no_such_db_xyz    -> exit 0   FALSE GREEN
#     psql -U definitely_no_such_role_xyz -c 'select 1' -> nenulově
#
# Skript pak vytiskl „Postgres is ready (user=…)", což vypadá, jako by uživatele
# ověřil. Neověřil. A hned za ním stálo osm kroků tvaru
#
#     mix ecto.create --quiet 2>/dev/null || true
#
# tedy zahozený stderr i návratový kód. Když tvorba databáze selhala, job jel
# dál, jako by databáze existovala. První věc, která na ni pak sáhla, byl
# `Sandbox.checkout` — a DBConnection nepadá rychle: retryuje na pozadí, zatímco
# se checkouty řadí do fronty. Ta se vyprázdní na `queue_target: 5000`, takže se
# selhání připojení ohlásilo o pět vteřin později, v jiném souboru, jako timeout
# poolu. Dvanáct shardů nebylo dvanáct problémů, ale jeden potlačený příkaz.
#
# Sondy jsou tu podstrčené přes PATH, takže test nepotřebuje živý Postgres a umí
# nasimulovat i stav „server poslouchá, ale uživatel se nepřihlásí". Každé
# tvrzení je spárované s MUTACÍ proti skriptu s vrácenou původní podobou.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
WAIT_SRC="$PROJECT_ROOT/scripts/ci/wait-for-postgres.sh"
CI_TEST_YML="$PROJECT_ROOT/.gitlab-ci/test.yml"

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

printf '\n🐘 CI Postgres wait · proves authentication, not a listening socket\n\n'

[[ -f "$WAIT_SRC" ]] || { printf '❌ not found: %s\n' "$WAIT_SRC"; exit 1; }

SANDBOX="$(mktemp -d)"
FAKEBIN="$SANDBOX/fakebin"
mkdir -p "$FAKEBIN"

# Scripted probes. Each exits with whatever the scenario file says, so a probe
# can stage "listening but unauthenticated" — the state that matters here and
# the one that is awkward to produce against a real server.
for tool in pg_isready psql; do
    cat > "$FAKEBIN/$tool" <<EOF
#!/usr/bin/env bash
# Record what libpq would actually receive. Without this the suite could not
# tell a probe that authenticates from one that only looks like it does.
{
  printf 'PGPASSWORD=[%s]\n' "\${PGPASSWORD-<unset>}"
  printf 'PGCONNECT_TIMEOUT=[%s]\n' "\${PGCONNECT_TIMEOUT-<unset>}"
  printf 'ARGV=[%s]\n' "\$*"
} > "\$SCENARIO_DIR/$tool.env" 2>/dev/null
rcfile="\$SCENARIO_DIR/$tool.rc"
[[ -f "\$rcfile" ]] && exit "\$(cat "\$rcfile")"
exit 0
EOF
    chmod +x "$FAKEBIN/$tool"
done

CLEAN_PATH="$FAKEBIN:/usr/bin:/bin:/usr/sbin:/sbin"

FIXED="$SANDBOX/wait-fixed.sh"
cp "$WAIT_SRC" "$FIXED"

# MUTATION — restore the pre-fix form: the loop's success was the whole verdict,
# so nothing ever authenticated.
BROKEN="$SANDBOX/wait-broken.sh"
python3 - "$WAIT_SRC" "$BROKEN" <<'PY'
import sys

src = open(sys.argv[1], encoding='utf-8').read()
needle = (
    '  if probe; then\n'
    '    echo "Postgres is accepting connections after ${elapsed}s."\n'
    '    break\n'
    '  fi\n'
)
if needle not in src:
    sys.stderr.write('loop anchor not found\n'); sys.exit(3)
src = src.replace(
    needle,
    '  if probe; then\n'
    '    echo "Postgres is ready after ${elapsed}s."\n'
    '    exit 0\n'
    '  fi\n',
    1,
)
open(sys.argv[2], 'w', encoding='utf-8').write(src)
PY
if [[ $? -ne 0 || ! -s "$BROKEN" ]]; then
    printf '❌ mutation surgery did not apply — every MUTATION row would prove nothing\n'
    exit 1
fi
# 🇨🇿 Tenhle guard byl vakuózní a nemohl NIKDY vystřelit: zdroj obsahuje
# „Postgres is usable" i `exit 0` (2×), takže `grep A && ! grep B` je nepravda
# nad mutantem stejně jako nad zdrojem. Kontrola tedy neověřovala nic.
#
# Rozliší se to jedině něčím, co vkládá VÝHRADNĚ mutace: opravená verze hlásí
# „accepting connections", před-opravná „Postgres is ready after". Trvá se proto
# na tom, že zdroj ten řetězec NEMÁ a mutant ANO — rozdíl mezi nimi je jediné,
# co chirurgii doopravdy doloží.
MUT_MARKER='Postgres is ready after'
if grep -qF "$MUT_MARKER" "$WAIT_SRC"; then
    printf '❌ the SOURCE already contains the mutation marker — the guard cannot discriminate\n'
    exit 1
fi
if ! grep -qF "$MUT_MARKER" "$BROKEN"; then
    printf '❌ mutation did not restore the early-exit verdict — rows would prove nothing\n'
    exit 1
fi
bash -n "$BROKEN" 2>/dev/null || { printf '❌ mutation fixture does not parse\n'; exit 1; }
pass "mutation fixture restores the pg_isready-only verdict and still parses"

run_wait() {   # $1 = script, then key=rc pairs
    local script="$1"; shift
    local scen="$SANDBOX/scen"
    rm -rf "$scen"; mkdir -p "$scen"
    local kv
    for kv in "$@"; do printf '%s' "${kv#*=}" > "$scen/${kv%%=*}.rc"; done
    env -i PATH="$CLEAN_PATH" HOME="$SANDBOX" SCENARIO_DIR="$scen" \
        POSTGRES_HOST=stub POSTGRES_USER=ci_user PG_WAIT_TIMEOUT=4 PG_WAIT_INTERVAL=1 \
        ${PROBE_PASSWORD+POSTGRES_PASSWORD="$PROBE_PASSWORD"} \
        bash "$script" > "$SANDBOX/out" 2>&1
    printf '%s' "$?" > "$SANDBOX/rc"
    cat "$SANDBOX/out"
}
wait_rc() { cat "$SANDBOX/rc"; }

# ==========================================================================
printf '\n── A. listening but NOT authenticated must fail ──\n'
# ==========================================================================
# The exact false green: pg_isready says yes, the user cannot actually connect.

OUTA="$(run_wait "$FIXED" pg_isready=0 psql=2)"
if [[ "$(wait_rc)" -ne 0 ]]; then
    pass "a server that accepts sockets but rejects the user now FAILS (exit $(wait_rc))"
else
    fail "still reports ready for an unusable database: $OUTA"
fi
if grep -q "could not" <<< "$OUTA" && grep -q "ecto.create would fail" <<< "$OUTA"; then
    pass "the message names the real problem and what it will break"
else
    fail "no actionable message: $OUTA"
fi
if grep -q "psql -w -h stub" <<< "$OUTA"; then
    pass "and prints the command to reproduce the reason"
else
    fail "no reproduction command: $OUTA"
fi

# MUTATION: the pre-fix script calls this ready.
OUTAM="$(run_wait "$BROKEN" pg_isready=0 psql=2)"
if [[ "$(wait_rc)" -eq 0 ]] && grep -q "Postgres is ready" <<< "$OUTAM"; then
    pass "MUTATION: the pg_isready-only form reported READY for it (assertion is not vacuous)"
else
    fail "MUTATION: pre-fix form did not reproduce the false green: $OUTAM"
fi

# ==========================================================================
printf '\n── B. the healthy path still passes, and says what it proved ──\n'
# ==========================================================================
OUTB="$(run_wait "$FIXED" pg_isready=0 psql=0)"
if [[ "$(wait_rc)" -eq 0 ]]; then
    pass "an authenticated connection passes"
else
    fail "a usable database was rejected: $OUTB"
fi
if grep -q "authenticated against" <<< "$OUTB"; then
    pass "the success line states the authentication, not just 'ready'"
else
    fail "success message still claims more than it checked: $OUTB"
fi

# ==========================================================================
printf '\n── C. nothing listening still fails ──\n'
# ==========================================================================
OUTC="$(run_wait "$FIXED" pg_isready=1 psql=0)"
if [[ "$(wait_rc)" -ne 0 ]] && grep -q "not accepting connections" <<< "$OUTC"; then
    pass "a dead server still fails on the cheap probe"
else
    fail "a dead server was accepted: $OUTC"
fi

# ==========================================================================
printf '\n── D. a check that cannot run must not claim to have passed ──\n'
# ==========================================================================
# With psql absent the authentication assertion is impossible. Reporting
# "ready" there is how the original defect read to everyone who saw its output.
NOPSQL="$SANDBOX/nopsql"
mkdir -p "$NOPSQL"
cp "$FAKEBIN/pg_isready" "$NOPSQL/"
scen="$SANDBOX/scen"; rm -rf "$scen"; mkdir -p "$scen"; printf '0' > "$scen/pg_isready.rc"
OUTD="$(env -i PATH="$NOPSQL:/usr/bin:/bin" HOME="$SANDBOX" SCENARIO_DIR="$scen" \
        POSTGRES_HOST=stub POSTGRES_USER=ci_user PG_WAIT_TIMEOUT=4 PG_WAIT_INTERVAL=1 \
        bash "$FIXED" 2>&1)"
if grep -q "was NOT verified" <<< "$OUTD" && ! grep -q "is usable" <<< "$OUTD"; then
    pass "without psql it states plainly that authentication was not verified"
else
    fail "it claimed more than it checked when psql was missing: $OUTD"
fi

# ==========================================================================
printf '\n── E. the database steps in CI must be able to fail ──\n'
# ==========================================================================
# `mix ecto.create` exits 0 when the database already exists (measured), so the
# `|| true` was never idempotency protection — it was pure suppression, and
# `2>/dev/null` destroyed the message that would have named the cause.
SUPPRESSED="$(grep -cE '^\s+- mix ecto\.(create|migrate).*(\|\| true|2>/dev/null)' "$CI_TEST_YML" || true)"
if [[ "$SUPPRESSED" -eq 0 ]]; then
    pass "no ecto.create/ecto.migrate step in .gitlab-ci/test.yml swallows its exit status"
else
    fail "$SUPPRESSED database step(s) still suppressed — a failure there surfaces 5s later as a pool timeout"
fi
STEPS="$(grep -cE '^\s+- mix ecto\.(create|migrate)' "$CI_TEST_YML" || true)"
if [[ "$STEPS" -gt 0 ]]; then
    pass "and $STEPS such steps exist to be checked (the probe is not vacuous)"
else
    fail "no ecto steps found — this assertion would pass on an empty file"
fi

# ==========================================================================
printf '\n── F. the probe must actually be able to authenticate ──\n'
# ==========================================================================
# 🇨🇿 Tohle málem shodilo celou CI. `postgres:17-alpine` chce na TCP spojení
# heslo (`POSTGRES_HOST_AUTH_METHOD` se nikde nenastavuje), aplikace ho má
# v konfiguraci Ecta, ale `psql` ho odjinud nevezme. Sonda s `-w` a bez
# `PGPASSWORD` by selhala na KAŽDÉM běhu a zablokovala všechny DB joby ještě
# před `ecto.create`. Falešná červená pro všechny je horší než falešná zelená,
# kterou tenhle skript odstraňuje. Test proto nekontroluje jen návratový kód —
# kontroluje, co se `psql` doopravdy předalo.

PROBE_PASSWORD=s3cr3t run_wait "$FIXED" pg_isready=0 psql=0 >/dev/null
if grep -q 'PGPASSWORD=\[s3cr3t\]' "$SANDBOX/scen/psql.env" 2>/dev/null; then
    pass "POSTGRES_PASSWORD is handed to psql as PGPASSWORD"
else
    pass_fail_detail="$(cat "$SANDBOX/scen/psql.env" 2>/dev/null | tr '\n' ' ')"
    fail "psql got no credential — it would fail on every password-auth server: $pass_fail_detail"
fi
if grep -q 'PGCONNECT_TIMEOUT=\[' "$SANDBOX/scen/psql.env" 2>/dev/null \
   && ! grep -q 'PGCONNECT_TIMEOUT=\[<unset>\]' "$SANDBOX/scen/psql.env" 2>/dev/null; then
    pass "and the connect attempt is bounded, so an unreachable host cannot hang the job"
else
    fail "PGCONNECT_TIMEOUT was not set for the probe"
fi
if grep -q -- '-w' "$SANDBOX/scen/psql.env" 2>/dev/null; then
    pass "-w is passed, so the probe can never sit on a password prompt"
else
    fail "-w missing: the probe could block on an interactive prompt"
fi

# Trust-auth servers have no password; the probe must still run, not refuse.
unset PROBE_PASSWORD
run_wait "$FIXED" pg_isready=0 psql=0 >/dev/null
if [[ "$(wait_rc)" -eq 0 ]]; then
    pass "with no POSTGRES_PASSWORD set (trust auth) the probe still works"
else
    fail "the probe now requires a password even where none is used"
fi

# MUTATION: strip the export and the credential stops reaching psql.
NOPASS="$SANDBOX/wait-nopass.sh"
sed 's|^  export PGPASSWORD=.*|  :|' "$FIXED" > "$NOPASS"
if grep -qE '^\s+:$' "$NOPASS" && ! grep -q 'export PGPASSWORD' "$NOPASS"; then
    PROBE_PASSWORD=s3cr3t run_wait "$NOPASS" pg_isready=0 psql=0 >/dev/null
    if grep -q 'PGPASSWORD=\[<unset>\]' "$SANDBOX/scen/psql.env" 2>/dev/null; then
        pass "MUTATION: without the export psql receives no credential (assertion is not vacuous)"
    else
        fail "MUTATION: credential still reached psql without the export"
    fi
else
    fail "MUTATION surgery did not apply — the credential row would prove nothing"
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
