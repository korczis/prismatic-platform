#!/usr/bin/env bash
# Regression: `.githooks/lib/audit.sh` must actually record, in the ledger's
# schema, without ever being able to change a caller's verdict.
#
# 🇨🇿 Co se stalo: `.githooks/pre-push` tenhle soubor sourcuje od chvíle, kdy
# vznikl, ale v repozitáři NIKDY nebyl. Hook má pro ten případ degradaci:
#
#     else
#         audit_append() { :; }
#     fi
#
# Ta je míněná pro částečný checkout — jenže částečný checkout byl kanonický
# strom. `audit_append` byl tedy no-op VŽDY a všechny čtyři zápisy v pre-push
# mizely do prázdna, zatímco hook na obrazovku tiskl „recorded in
# .aiad/audit/bypass_attempts.jsonl". Brána tvrdila, že vede záznam, který
# nevedla; nejnovější záznam v tom ledgeru byl pět měsíců starý.
#
# Testuje se chování, ne existence souboru: že zápis dorazí, že je to platný
# JSON v přesném schématu ledgeru, že escapuje, že NIKDY neshodí volajícího pod
# `set -e`, a — pro tenhle repozitář nejdůležitější — že si kořen odvozuje z
# vlastní cesty, ne přes `git`, takže ho uniklý GIT_DIR nepřesměruje.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
LIB_SRC="$PROJECT_ROOT/.githooks/lib/audit.sh"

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

printf '\n🧾 audit_append · the ledger is actually written\n\n'

if [[ ! -f "$LIB_SRC" ]]; then
    printf '❌ %s is MISSING — this is the defect this file guards\n' "$LIB_SRC"
    exit 1
fi
pass ".githooks/lib/audit.sh exists in the tree"

if ! bash -n "$LIB_SRC" 2>/dev/null; then
    fail "audit.sh does not parse"
fi

SANDBOX="$(mktemp -d)"
FAKE_ROOT="$SANDBOX/repo"
mkdir -p "$FAKE_ROOT/.githooks/lib"
cp "$LIB_SRC" "$FAKE_ROOT/.githooks/lib/audit.sh"
LEDGER="$FAKE_ROOT/.aiad/audit/bypass_attempts.jsonl"

# ==========================================================================
printf '\n── A. a record is written, in the ledger schema ──\n'
# ==========================================================================
bash -c '
set -euo pipefail
. "'"$FAKE_ROOT"'/.githooks/lib/audit.sh"
audit_append bypass_attempts.jsonl prepush_heavy_gates_skipped "zola deploy lock: /tmp/.zola-deploy.lock"
' >/dev/null 2>&1

if [[ -f "$LEDGER" ]]; then
    pass "the ledger file was created and written"
else
    fail "nothing was written — audit_append is still a no-op"
fi

if [[ -f "$LEDGER" ]] && python3 - "$LEDGER" <<'PY'
import json, sys
want = {"timestamp", "type", "user", "hostname", "details"}
for line in open(sys.argv[1], encoding="utf-8"):
    d = json.loads(line)
    assert set(d) == want, f"schema drift: {sorted(d)}"
    assert d["type"] == "prepush_heavy_gates_skipped", d["type"]
    assert d["timestamp"].endswith("Z") and "T" in d["timestamp"], d["timestamp"]
    assert d["user"] and d["hostname"]
PY
then
    pass "valid JSON, exact ledger schema (timestamp/type/user/hostname/details), ISO-8601 Z"
else
    fail "record is not valid JSON in the ledger's schema"
fi

# ==========================================================================
printf '\n── A2. enforcement-breach.jsonl keeps ITS schema, not this one ──\n'
# ==========================================================================
# 🇨🇿 Každý ledger má vlastní zavedené schéma a vlastní konzumenty. Zápis
# cizího tvaru není jen nepořádek — `.githooks/pre-commit` čte z tohohle
# ledgeru pole `"ts"` sedem a páruje podle času, takže záznam s `"timestamp"`
# by TIŠE přeskočil. Naměřeno na existujícím ledgeru: 39 čitelných záznamů,
# 24 sedmipolých {ts,type,commit,branch,user,hostname,reason}, 15 pětipolých,
# ani jeden `timestamp`/`details`.

BREACH="$FAKE_ROOT/.aiad/audit/enforcement-breach.jsonl"
bash -c '
set -euo pipefail
export AUDIT_COMMIT=deadbeefcafe
export AUDIT_BRANCH=wt/some/branch
. "'"$FAKE_ROOT"'/.githooks/lib/audit.sh"
audit_append enforcement-breach.jsonl prepush_toolless_override "mix not on PATH"
' >/dev/null 2>&1

if [[ -f "$BREACH" ]] && python3 - "$BREACH" <<'PY2'
import json, sys
want = {"ts", "type", "commit", "branch", "user", "hostname", "reason"}
d = json.loads(open(sys.argv[1], encoding="utf-8").readline())
assert set(d) == want, f"schema drift: {sorted(d)}"
assert "timestamp" not in d and "details" not in d, sorted(d)
assert d["commit"] == "deadbeefcafe", d["commit"]
assert d["branch"] == "wt/some/branch", d["branch"]
assert d["reason"] == "mix not on PATH", d["reason"]
PY2
then
    pass "breach records use ts/commit/branch/reason, never timestamp/details"
else
    fail "breach ledger got the wrong schema — pre-commit's \"ts\" reader would skip it"
fi

# The consumer that actually reads this ledger must be able to find the record.
if [[ -f "$BREACH" ]] && sed -n 's/.*"ts":"\([^"]*\)".*/\1/p' "$BREACH" | grep -q "T"; then
    pass "the sed reader in .githooks/pre-commit can extract ts from the record"
else
    fail "the existing ts reader cannot parse the record"
fi

# commit/branch must never be invented: unset means empty, not a wrong SHA.
: > "$BREACH"
bash -c '
set -euo pipefail
. "'"$FAKE_ROOT"'/.githooks/lib/audit.sh"
audit_append enforcement-breach.jsonl prepush_gate_hook_missing "detail"
' >/dev/null 2>&1
if python3 - "$BREACH" <<'PY3'
import json, sys
d = json.loads(open(sys.argv[1], encoding="utf-8").readline())
assert d["commit"] == "" and d["branch"] == "", (d["commit"], d["branch"])
PY3
then
    pass "unsupplied commit/branch are empty, never guessed via git"
else
    fail "commit/branch were fabricated"
fi

# ==========================================================================
printf '\n── B. details are escaped, so the ledger stays machine-readable ──\n'
# ==========================================================================
# The existing ledger already contains a line whose unescaped quotes broke its
# JSON. A record that cannot be parsed is worth no more than no record at all.
: > "$LEDGER"
bash -c '
set -euo pipefail
. "'"$FAKE_ROOT"'/.githooks/lib/audit.sh"
audit_append bypass_attempts.jsonl quoting_probe "he said \"stop\", path C:\\tmp, tab:	end"
' >/dev/null 2>&1

if python3 - "$LEDGER" <<'PY'
import json, sys
d = json.loads(open(sys.argv[1], encoding="utf-8").readline())
det = d["details"]
assert '"stop"' in det, det
assert "C:\\tmp" in det, det
assert "\t" in det, repr(det)
PY
then
    pass "quotes, backslashes and tabs survive round-trip through JSON"
else
    fail "escaping is wrong — the ledger is not machine-readable"
fi

# ==========================================================================
printf '\n── C. it can never change the caller verdict ──\n'
# ==========================================================================
# Callers run under `set -e` and decide their verdict BEFORE recording it. An
# audit write that returns non-zero would turn a passed gate into a failed one.

if bash -c '
set -euo pipefail
. "'"$FAKE_ROOT"'/.githooks/lib/audit.sh"
audit_append bypass_attempts.jsonl some_event "detail"
audit_append "" missing_ledger
audit_append
echo REACHED_END
' 2>/dev/null | grep -q REACHED_END; then
    pass "malformed calls do not abort a caller running under set -euo pipefail"
else
    fail "a malformed call aborted the caller — an audit write can invert a verdict"
fi

# An unwritable ledger directory must still not abort the caller.
UNWRITABLE="$SANDBOX/unwritable"
mkdir -p "$UNWRITABLE/.githooks/lib"
cp "$LIB_SRC" "$UNWRITABLE/.githooks/lib/audit.sh"
mkdir -p "$UNWRITABLE/.aiad"
: > "$UNWRITABLE/.aiad/audit"          # a FILE where the directory must go
if bash -c '
set -euo pipefail
. "'"$UNWRITABLE"'/.githooks/lib/audit.sh"
audit_append bypass_attempts.jsonl blocked_write "detail"
echo REACHED_END
' 2>/dev/null | grep -q REACHED_END; then
    pass "an unwritable ledger path does not abort the caller either"
else
    fail "an unwritable ledger path aborted the caller"
fi

if bash -c '
set -euo pipefail
. "'"$UNWRITABLE"'/.githooks/lib/audit.sh"
audit_append bypass_attempts.jsonl blocked_write "detail"
' 2>&1 >/dev/null | grep -q 'not recorded'; then
    pass "and it says so on stderr instead of failing silently"
else
    fail "a failed write is silent — which is how the missing library stayed invisible"
fi

# ==========================================================================
printf '\n── D. the root comes from the file, not from git ──\n'
# ==========================================================================
# A leaked GIT_DIR overrides repository discovery and survives `cd`. In this
# repository that has already redirected hook-side git calls at the shared repo.
# audit.sh must resolve its root structurally, so a leak cannot move the ledger.

DECOY="$SANDBOX/decoy"
mkdir -p "$DECOY"
: > "$LEDGER"
bash -c '
set -euo pipefail
export GIT_DIR="'"$DECOY"'/.git"
export GIT_WORK_TREE="'"$DECOY"'"
cd "'"$DECOY"'"
. "'"$FAKE_ROOT"'/.githooks/lib/audit.sh"
audit_append bypass_attempts.jsonl git_dir_leak_probe "detail"
' >/dev/null 2>&1

if grep -q git_dir_leak_probe "$LEDGER" 2>/dev/null; then
    pass "record lands next to the library even with GIT_DIR/GIT_WORK_TREE pointing elsewhere"
else
    fail "a leaked GIT_DIR moved the ledger — resolution is not structural"
fi

if [[ ! -e "$DECOY/.aiad/audit/bypass_attempts.jsonl" ]]; then
    pass "and nothing was written into the decoy tree"
else
    fail "the decoy tree received the record"
fi

# The library must not resolve to the filesystem root when copied somewhere
# shallow — writing a ledger to / is never right.
SHALLOW="$SANDBOX/s/.githooks/lib"
mkdir -p "$SHALLOW"
sed 's#\$__AUDIT_LIB_DIR/\.\./\.\.#/#' "$LIB_SRC" > "$SHALLOW/audit.sh"
if bash -c '
set -euo pipefail
. "'"$SHALLOW"'/audit.sh"
audit_append bypass_attempts.jsonl root_guard_probe "detail"
echo REACHED_END
' 2>/dev/null | grep -q REACHED_END; then
    pass "a root that resolves to / is refused without aborting the caller"
else
    fail "the / guard aborted the caller"
fi

# ==========================================================================
printf '\n── E. the hook still degrades safely when the library is absent ──\n'
# ==========================================================================
# The no-op fallback is deliberate for a genuine partial checkout and must stay.
if grep -q 'audit_append() { :; }' "$PROJECT_ROOT/.githooks/pre-push"; then
    pass "pre-push keeps its no-op fallback for partial checkouts"
else
    fail "the no-op fallback was removed — a partial checkout would now abort"
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
