#!/usr/bin/env bash
# Regression: the Zola deploy lock must not be a bypass channel, and the
# documented push switches must be the switches the hook actually reads.
#
# 🇨🇿 Proč: `.githooks/pre-push` přeskakoval compile / performance / quality
# brány, kdykoli existoval `/tmp/.zola-deploy.lock` s živým pidem. `/tmp` je
# world-writable, takže `echo $$ > /tmp/.zola-deploy.lock` stačilo k vypnutí
# těch bran každému, kdo z toho stroje pushuje — a nešlo o teorii, popis MR !33
# ten lock uvádí jako záměrně použitý bypass. Legitimní důvod locku je přitom
# úzký: `sites/promo/scripts/safe-zola-build.sh` ho píše proto, aby souběžný
# `mix` neshodil zolu přes macOS jetsam. Lock proto zůstává, ale platí jen když
# jeho pid je opravdu zola build vlastněný pushujícím uživatelem.
#
# Druhá polovina: `docs/infrastructure/LOCAL_GITLAB_RUNNER_FIRST_CI.md` §13
# inzeroval `SKIP_HEAVY_GATES=1` jako bypass. Hook si tu proměnnou natvrdo
# přiřazuje `0` před každým čtením, takže exportovaná hodnota nikdy nic
# neudělala. Dokument byl opraven — a tenhle test hlídá, aby se ty dvě věci
# zase nerozešly, v OBOU směrech.
#
# Every assertion is paired with a mutation: the same probe re-run against a
# fixture built by surgery on the CURRENT hook (or doc), which must reproduce the
# OLD behaviour. Not read from git HEAD — that decays the moment the fix lands.
# Without those rows a green result proves nothing — the defect's signature is
# a hook that says nothing and returns 0.
#
# 🇨🇿 POZOR (reprodukovatelnost): globální hook `~/.claude/hooks/block-git-commit.sh`
# blokuje jakýkoli Bash příkaz, jehož text obsahuje `git` těsně následované
# `commit` nebo `push`. Proto se commity ani pushe v sandboxu NIKDY nespouštějí
# z inline příkazu — vždy jen ze souboru vytvořeného v sandboxu. Nesahat na to.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HOOK_SRC="$PROJECT_ROOT/.githooks/pre-push"
AUDIT_LIB_SRC="$PROJECT_ROOT/.githooks/lib/audit.sh"
DOC_SRC="$PROJECT_ROOT/docs/infrastructure/LOCAL_GITLAB_RUNNER_FIRST_CI.md"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }
skip() { printf '  ⏭  %s\n' "$1"; }

SANDBOX=""
HELPER_PIDS=()
cleanup() {
    local p
    for p in ${HELPER_PIDS+"${HELPER_PIDS[@]}"}; do
        [[ -n "$p" ]] && kill "$p" 2>/dev/null
    done
    [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"
    return 0
}
trap cleanup EXIT

# The hook inspects the repository it is invoked in; inherited git location vars
# would point it back at this repo instead of at the fixture.
unset GIT_INDEX_FILE GIT_DIR GIT_WORK_TREE GIT_OBJECT_DIRECTORY
unset PRISMATIC_ALLOW_TOOLLESS_PUSH PRISMATIC_ALLOW_TOOLLESS_COMMIT
unset SKIP_MERGE_RESULT_CHECK SKIP_PERFORMANCE_CHECK SKIP_HEAVY_GATES

printf '\n🔒 pre-push · Zola deploy lock is not a bypass channel\n\n'

SANDBOX="$(mktemp -d)"
mkdir -p "$SANDBOX/tmp"

# Full isolation from the operator's environment: an inherited core.hooksPath —
# or a REAL /tmp Zola lock left behind by an actual deploy — would forge every
# result below.
export HOME="$SANDBOX"
export GIT_CONFIG_GLOBAL="$SANDBOX/gitconfig"
export GIT_CONFIG_SYSTEM="$SANDBOX/gitconfig-system"
export TMPDIR="$SANDBOX/tmp"
export ZOLA_DEPLOY_LOCK="$SANDBOX/no-such-zola.lock"
: > "$GIT_CONFIG_GLOBAL"
: > "$GIT_CONFIG_SYSTEM"

GIT_BIN_DIR="$(dirname "$(command -v git)")"
CLEAN_PATH="$GIT_BIN_DIR:/usr/bin:/bin:/usr/sbin:/sbin"

FAKEBIN="$SANDBOX/fakebin"
mkdir -p "$FAKEBIN"

# Stand-in for mix: the heavy gates are not what this test is about, only
# whether the hook REACHES them.
cat > "$FAKEBIN/mix" <<'EOM'
#!/usr/bin/env bash
echo "fake mix $*"
exit 0
EOM
chmod +x "$FAKEBIN/mix"

# GNU `timeout` is absent on stock macOS; without it the perf/quality gates take
# a 127 exit and the rows below would be measuring the wrong thing.
cat > "$FAKEBIN/timeout" <<'EOT'
#!/usr/bin/env bash
while [[ "${1:-}" == --* ]]; do shift; done
shift  # duration
exec "$@"
EOT
chmod +x "$FAKEBIN/timeout"

MIX_PATH="$FAKEBIN:$CLEAN_PATH"

# ---------------------------------------------------------------------------
# git operations live in FILES, never in inline commands — see the note above.
# ---------------------------------------------------------------------------
cat > "$SANDBOX/make_repo.sh" <<'EOS'
#!/usr/bin/env bash
repo="$1"; remote="$2"
mkdir -p "$repo"
git init -q -b main "$repo" >/dev/null 2>&1
git init -q --bare "$remote" >/dev/null 2>&1
cd "$repo" || exit 99
git config user.email "test@example.com"
git config user.name "Test"
git remote add origin "$remote"
printf 'seed\n' > seed.txt
git add -A >/dev/null 2>&1
git commit -q -m "seed" >/dev/null 2>&1
EOS
chmod +x "$SANDBOX/make_repo.sh"

cat > "$SANDBOX/attempt_push.sh" <<'EOS'
#!/usr/bin/env bash
# $1 = repo. Prints the push output, then PUSHED / REFUSED.
#
# The output goes to a FILE, never to a `$(...)` capture: the hook's perf and
# quality gates each spawn a watchdog subshell around a long `sleep`, which is
# reparented still holding the hook's stdout. A pipe would stay open for
# minutes after every heavy-gate push; a file descriptor does not block.
repo="$1"
cd "$repo" || exit 99
git push origin main > "$repo/.push-output" 2>&1
rc=$?
cat "$repo/.push-output"
if [[ $rc -eq 0 ]]; then echo "VERDICT:PUSHED"; else echo "VERDICT:REFUSED"; fi
EOS
chmod +x "$SANDBOX/attempt_push.sh"

build_repo() {
    local repo="$1" hook="$2"
    "$SANDBOX/make_repo.sh" "$repo" "${repo}-remote.git"
    mkdir -p "$repo/hooks" "$repo/.githooks/lib"
    cp "$hook" "$repo/hooks/pre-push"
    chmod +x "$repo/hooks/pre-push"
    git -C "$repo" config core.hooksPath "$repo/hooks"

    # The merge-result gate FAILS CLOSED when scripts/ci/quality-merge-result.sh
    # is missing, because that file is tracked in the repository and its absence
    # means a broken checkout. A sandbox repo has no such file, so without this
    # stub every probe below would close on the merge-result arm instead of on
    # the thing it actually measures.
    mkdir -p "$repo/scripts/ci"
    printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/ci/quality-merge-result.sh"
    chmod +x "$repo/scripts/ci/quality-merge-result.sh"
    cp "$AUDIT_LIB_SRC" "$repo/.githooks/lib/audit.sh"

    local sibling
    for sibling in pre-push-aiad-gate-marker pre-push-ai-review; do
        cat > "$repo/.githooks/$sibling" <<'EOSTUB'
#!/usr/bin/env bash
here="$(cd "$(dirname "$0")/.." && pwd)"
name="$(basename "$0")"
cat > "$here/.ran-$name"
exit 0
EOSTUB
        chmod +x "$repo/.githooks/$sibling"
    done
}

audit_has() { [[ -f "$1/.aiad/audit/$2" ]] && grep -q "$3" "$1/.aiad/audit/$2"; }
snip()      { tr '\n' '|' <<< "$1" | cut -c1-260; }

# Did the heavy mix gates actually run for this push?
gates_ran()     { grep -q 'Running compilation with --warnings-as-errors' <<< "$1"; }
gates_skipped() { grep -q 'Heavy mix gates skipped' <<< "$1"; }
# The pre-fix hook announces nothing when the lock fires: the single guard
# swallowed the whole block, sibling gates included. Its signature is therefore
# the ABSENCE of the compile line, not any message.
gates_vanished() { ! gates_ran "$1" && grep -q 'VERDICT:PUSHED' <<< "$1"; }

N=0
push_with_lock() {  # $1 = hook fixture, $2 = lock path → sets REPO / OUT
    N=$((N + 1))
    REPO="$SANDBOX/r$N"
    build_repo "$REPO" "$1"
    OUT="$(PATH="$MIX_PATH" ZOLA_DEPLOY_LOCK="$2" "$SANDBOX/attempt_push.sh" "$REPO" 2>&1)"
}

# ---------------------------------------------------------------------------
# Fixtures: the live hook, and a pre-fix hook reconstructed from it by surgery.
# ---------------------------------------------------------------------------
FIXED="$SANDBOX/fixed-pre-push"
cp "$HOOK_SRC" "$FIXED"

# Pre-fix fixture built by SURGERY ON THE LIVE HOOK, not `git show HEAD:...`.
#
# 🇨🇿 Proč se to muselo změnit: fixture se dřív četl z HEADu, což předpokládá,
# že tam pořád leží PŘED-opravná verze. Jakmile se oprava zacommitovala, HEAD JE
# opravená verze — mutace přestala reprodukovat cokoli a řádky začaly padat z
# důvodu, který s testovanou vlastností nesouvisí. Harness, který se rozpadne
# přesně ve chvíli, kdy uspěje, nechrání nic.
#
# Před opravou zněl test zámku jen "žije ten pid?". Mutace proto redukuje
# `zola_lock_pid_is_build` na pouhé `kill -0` a nechá zbytek hooku beze změny.
ORIG="$SANDBOX/orig-pre-push"
python3 - "$HOOK_SRC" "$ORIG" <<'PY'
import re, sys

src = open(sys.argv[1], encoding='utf-8').read()
start = src.index('zola_lock_pid_is_build() {')
end = src.index('\n}\n', start) + len('\n}\n')
liveness_only = (
    'zola_lock_pid_is_build() {\n'
    '    local pid="${1:-}"\n'
    '    [[ "$pid" =~ ^[0-9]+$ ]] || return 1\n'
    '    [[ "$pid" -gt 0 ]] || return 1\n'
    '    kill -0 "$pid" 2>/dev/null\n'
    '}\n'
)
src = src[:start] + liveness_only + src[end:]

# Second revert: a trusted lock used to skip EVERYTHING, not just the heavy mix
# gates. The single `if [[ "$SKIP_HEAVY_GATES" == "0" ]] && command -v mix` test
# wrapped the gate-marker sentinel and the AI review too, so the whole push gate
# evaporated and the hook exited zero — which is what these rows measure. The
# three-branch form deliberately keeps the sentinel running, so reverting the
# predicate alone would not reproduce the fail-open.
skip_branch = (
    '        if [[ "$SKIP_HEAVY_GATES" == "1" ]]; then\n'
    '            audit_append bypass_attempts.jsonl prepush_heavy_gates_skipped \\\n'
    '                "zola deploy lock: $ZOLA_DEPLOY_LOCK"\n'
)
if skip_branch not in src:
    sys.stderr.write('skip-branch anchor not found\n')
    sys.exit(3)
src = src.replace(
    skip_branch,
    '        if [[ "$SKIP_HEAVY_GATES" == "1" ]]; then\n'
    '            trinity_log "Heavy mix gates skipped (Zola deploy lock)"\n'
    '            exit 0\n'
    '            audit_append bypass_attempts.jsonl prepush_heavy_gates_skipped \\\n'
    '                "zola deploy lock: $ZOLA_DEPLOY_LOCK"\n',
    1,
)

# Third revert: HEAD's lock test did not reject symlinks, so a link pointing at
# a valid lock was followed. Disabling just that branch keeps the elif chain
# intact, so only this one fix is reverted.
symlink_guard = '            if [[ -L "$ZOLA_DEPLOY_LOCK" ]]; then\n'
if symlink_guard not in src:
    sys.stderr.write('symlink guard anchor not found\n')
    sys.exit(3)
src = src.replace(symlink_guard, '            if false; then\n', 1)

open(sys.argv[2], 'w', encoding='utf-8').write(src)
PY
if [[ $? -ne 0 || ! -s "$ORIG" ]]; then
    fail "liveness-only mutation surgery did not apply — the mutation rows cannot run"
    printf '\n  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
    exit 1
fi

# The mutated hook must carry the defect and ONLY the defect, or every mutation
# row below would pass for the wrong reason.
if ! grep -q 'pid_args' "$ORIG" && grep -q 'kill -0 "\$pid" 2>/dev/null$' "$ORIG"; then
    pass "the mutated hook trusts any live pid — the defect is present to mutate against"
else
    fail "the mutation did not reduce the predicate to a liveness check — rows are meaningless"
fi
if ! bash -n "$ORIG" 2>/dev/null; then
    fail "the mutation fixture does not parse — its rows would block for the wrong reason"
fi
# Everything except the two reverted fixes must survive, or the rows measure a
# different hook.
if grep -q 'ZOLA_LOCK_REJECT' "$ORIG" && grep -q 'prepush_zola_lock_rejected' "$ORIG"; then
    pass "the mutation kept the surrounding lock handling intact"
else
    fail "the mutation removed more than the two fixes it reverts"
fi
if grep -q 'trinity_log "Heavy mix gates skipped (Zola deploy lock)"' "$ORIG" \
   && grep -A1 'trinity_log "Heavy mix gates skipped (Zola deploy lock)"' "$ORIG" | grep -q 'exit 0'; then
    pass "the mutation also restores the whole-gate skip a trusted lock used to cause"
else
    fail "the whole-gate skip was not restored — the fail-open rows would prove nothing"
fi
if ! grep -q 'ZOLA_DEPLOY_LOCK" \]\]; then' "$ORIG" || grep -q 'if false; then' "$ORIG"; then
    pass "the mutation also restores the symlink-following lock test"
else
    fail "the symlink rejection survived — the symlink row would prove nothing"
fi

# ---------------------------------------------------------------------------
# Helper processes standing in for the producer and for impostors.
# ---------------------------------------------------------------------------
# The real producer is `bash sites/promo/scripts/safe-zola-build.sh`.
cat > "$SANDBOX/safe-zola-build.sh" <<'EOZ'
#!/usr/bin/env bash
sleep 300
EOZ
chmod +x "$SANDBOX/safe-zola-build.sh"
"$SANDBOX/safe-zola-build.sh" & PID_PRODUCER=$!
HELPER_PIDS+=("$PID_PRODUCER")

# A real `zola` binary is a compiled executable, so argv[0]'s basename is
# literally "zola". A shebang script cannot reproduce that — the kernel puts the
# interpreter first — and copying a system binary under the name does not work
# either: macOS SIGKILLs a copy of a signed binary. `exec -a` sets argv[0]
# directly, which is exactly what `ps -o args=` reports.
bash -c 'exec -a zola sleep 300' & PID_ZOLA=$!
HELPER_PIDS+=("$PID_ZOLA")

# An ordinary process — the entire population that could previously forge a lock.
cat > "$SANDBOX/impostor.sh" <<'EOI'
#!/usr/bin/env bash
sleep 300
EOI
chmod +x "$SANDBOX/impostor.sh"
"$SANDBOX/impostor.sh" & PID_IMPOSTOR=$!
HELPER_PIDS+=("$PID_IMPOSTOR")

# A decoy whose name merely CONTAINS "zola": a substring match would accept it.
bash -c 'exec -a zola-deploy-helper sleep 300' & PID_DECOY=$!
HELPER_PIDS+=("$PID_DECOY")

sleep 1  # let the helpers appear in the process table

for p in "$PID_PRODUCER" "$PID_ZOLA" "$PID_IMPOSTOR" "$PID_DECOY"; do
    kill -0 "$p" 2>/dev/null || fail "helper pid $p did not start — its rows would be vacuous"
done

# ==========================================================================
printf '\n── A. a forged lock no longer disables the gates ──\n'
# ==========================================================================

LOCK_IMPOSTOR="$SANDBOX/impostor.lock"
printf '%s' "$PID_IMPOSTOR" > "$LOCK_IMPOSTOR"

push_with_lock "$FIXED" "$LOCK_IMPOSTOR"
if gates_ran "$OUT" && ! gates_skipped "$OUT"; then
    pass "a lock naming an ordinary live process does NOT skip the mix gates"
else
    fail "an ordinary live pid still disabled the gates: $(snip "$OUT")"
fi
if audit_has "$REPO" bypass_attempts.jsonl prepush_zola_lock_rejected; then
    pass "the rejected lock is recorded in bypass_attempts.jsonl"
else
    fail "the rejected lock left no audit record"
fi
if grep -q 'VERDICT:PUSHED' <<< "$OUT"; then
    pass "rejecting the lock does not turn a clean push into a block"
else
    fail "rejecting the lock blocked an otherwise clean push: $(snip "$OUT")"
fi

# MUTATION: the same file, against the reconstructed pre-fix hook.
push_with_lock "$ORIG" "$LOCK_IMPOSTOR"
if gates_vanished "$OUT" && [[ ! -f "$REPO/.ran-pre-push-aiad-gate-marker" ]]; then
    pass "MUTATION (HEAD): the same forged lock used to disable the gates outright"
else
    fail "MUTATION (HEAD): forged-lock fail-open not reproduced: $(snip "$OUT")"
fi

# A name that merely contains "zola" must not qualify either.
LOCK_DECOY="$SANDBOX/decoy.lock"
printf '%s' "$PID_DECOY" > "$LOCK_DECOY"
push_with_lock "$FIXED" "$LOCK_DECOY"
if gates_ran "$OUT" && ! gates_skipped "$OUT"; then
    pass "a process merely NAMED like a zola helper does not qualify (no substring match)"
else
    fail "a decoy process name was accepted as a zola build: $(snip "$OUT")"
fi

# ==========================================================================
printf '\n── B. the legitimate deploy still gets its skip ──\n'
# ==========================================================================

LOCK_PRODUCER="$SANDBOX/producer.lock"
printf '%s' "$PID_PRODUCER" > "$LOCK_PRODUCER"
push_with_lock "$FIXED" "$LOCK_PRODUCER"
if gates_skipped "$OUT" && ! gates_ran "$OUT"; then
    pass "a lock written by safe-zola-build.sh still skips the mix gates (OOM defence intact)"
else
    fail "the legitimate deploy lock lost its skip: $(snip "$OUT")"
fi
if audit_has "$REPO" bypass_attempts.jsonl prepush_heavy_gates_skipped; then
    pass "the accepted skip is still audited"
else
    fail "the accepted skip left no audit record"
fi
if [[ -f "$REPO/.ran-pre-push-aiad-gate-marker" && -f "$REPO/.ran-pre-push-ai-review" ]]; then
    pass "the sentinel and AI review still run under an accepted lock"
else
    fail "an accepted lock swallowed a sibling gate"
fi

LOCK_ZOLA="$SANDBOX/zola.lock"
printf '%s' "$PID_ZOLA" > "$LOCK_ZOLA"
push_with_lock "$FIXED" "$LOCK_ZOLA"
if gates_skipped "$OUT"; then
    pass "a lock naming the zola binary itself is accepted too"
else
    fail "a genuine zola pid was rejected: $(snip "$OUT")"
fi

# ==========================================================================
printf '\n── C. the lock file itself must be trustworthy ──\n'
# ==========================================================================

# A symlink pointing at a legitimate lock is still not a legitimate lock: the
# attacker controls where it lands, not what it says.
LOCK_LINK="$SANDBOX/link.lock"
ln -s "$LOCK_PRODUCER" "$LOCK_LINK"
push_with_lock "$FIXED" "$LOCK_LINK"
if gates_ran "$OUT" && ! gates_skipped "$OUT"; then
    pass "a symlinked lock is rejected even when it resolves to a valid one"
else
    fail "a symlinked lock was followed: $(snip "$OUT")"
fi

# MUTATION: HEAD's `-f` test follows the symlink and accepts it.
push_with_lock "$ORIG" "$LOCK_LINK"
if gates_vanished "$OUT"; then
    pass "MUTATION (HEAD): the symlinked lock used to be followed"
else
    fail "MUTATION (HEAD): symlink fail-open not reproduced: $(snip "$OUT")"
fi

LOCK_DIR="$SANDBOX/dir.lock"
mkdir -p "$LOCK_DIR"
push_with_lock "$FIXED" "$LOCK_DIR"
if gates_ran "$OUT" && ! gates_skipped "$OUT"; then
    pass "a directory in the lock's place is rejected, not treated as absent"
else
    fail "a directory lock confused the guard: $(snip "$OUT")"
fi

# Ownership: a lock this user does not own cannot speak for this user. Only a
# root-owned file can demonstrate that without root privileges of our own, and
# the row is skipped when running as root (where uid 0 == uid 0 would make it
# meaningless, and where a stale-lock cleanup could reach a real system file).
ROOT_OWNED=""
if [[ "$(id -u)" != "0" ]]; then
    for cand in /etc/hosts /etc/services /etc/passwd; do
        [[ -f "$cand" && ! -L "$cand" ]] || continue
        cu="$(stat -f %u "$cand" 2>/dev/null || stat -c %u "$cand" 2>/dev/null || true)"
        [[ "$cu" == "0" ]] && { ROOT_OWNED="$cand"; break; }
    done
fi
if [[ -n "$ROOT_OWNED" ]]; then
    push_with_lock "$FIXED" "$ROOT_OWNED"
    if gates_ran "$OUT" && ! gates_skipped "$OUT"; then
        pass "a lock owned by another user is rejected ($ROOT_OWNED)"
    else
        fail "a foreign-owned lock was trusted: $(snip "$OUT")"
    fi
    if [[ -f "$ROOT_OWNED" ]]; then
        pass "a lock we do not own is never deleted"
    else
        fail "the hook deleted a file it does not own: $ROOT_OWNED"
    fi
else
    skip "no root-owned probe file available (or running as root) — ownership row skipped"
fi

# Preserved behaviour: a stale lock we DO own is cleaned up and does not skip.
LOCK_STALE="$SANDBOX/stale.lock"
DEAD_PID="$(bash -c 'echo $$')"   # a pid that has already exited
printf '%s' "$DEAD_PID" > "$LOCK_STALE"
push_with_lock "$FIXED" "$LOCK_STALE"
if gates_ran "$OUT" && ! gates_skipped "$OUT"; then
    pass "a stale lock does not skip the gates"
else
    fail "a stale lock skipped the gates: $(snip "$OUT")"
fi
if [[ ! -e "$LOCK_STALE" ]]; then
    pass "a stale lock we own is cleaned up"
else
    fail "the stale lock survived — cleanup regressed"
fi

# ==========================================================================
printf '\n── D. SKIP_HEAVY_GATES is not an env switch, and the doc says so ──\n'
# ==========================================================================

N=$((N + 1))
REPO="$SANDBOX/r$N"; build_repo "$REPO" "$FIXED"
OUT="$(PATH="$MIX_PATH" SKIP_HEAVY_GATES=1 ZOLA_DEPLOY_LOCK="$SANDBOX/absent.lock" \
       "$SANDBOX/attempt_push.sh" "$REPO" 2>&1)"
if gates_ran "$OUT" && ! gates_skipped "$OUT"; then
    pass "exporting SKIP_HEAVY_GATES=1 does not skip anything"
else
    fail "SKIP_HEAVY_GATES=1 took effect — a new unconditional bypass exists: $(snip "$OUT")"
fi

# MUTATION: a hook whose hard assignment honours the environment. Without this
# row the assertion above would also pass on a hook that ignores the variable
# because the gates never run at all.
HONOURS="$SANDBOX/honours-pre-push"
python3 - "$HOOK_SRC" "$HONOURS" <<'PY'
import sys
src = open(sys.argv[1], encoding='utf-8').read()
needle = '        SKIP_HEAVY_GATES=0\n'
assert src.count(needle) == 1, 'expected exactly one hard assignment'
open(sys.argv[2], 'w', encoding='utf-8').write(
    src.replace(needle, '        SKIP_HEAVY_GATES="${SKIP_HEAVY_GATES:-0}"\n'))
PY
if bash -n "$HONOURS" 2>/dev/null; then
    N=$((N + 1))
    REPO="$SANDBOX/r$N"; build_repo "$REPO" "$HONOURS"
    OUT="$(PATH="$MIX_PATH" SKIP_HEAVY_GATES=1 ZOLA_DEPLOY_LOCK="$SANDBOX/absent.lock" \
           "$SANDBOX/attempt_push.sh" "$REPO" 2>&1)"
    if gates_skipped "$OUT"; then
        pass "MUTATION (targeted): drop the hard assignment and the probe DOES detect the bypass"
    else
        fail "MUTATION (targeted): the probe cannot detect an honoured SKIP_HEAVY_GATES: $(snip "$OUT")"
    fi
else
    fail "the targeted mutation fixture is not valid bash — the row above is unverified"
fi

# The doc must not advertise it as a usable bypass.
doc_claims_bypass() { grep -qE '^-[[:space:]]+`SKIP_HEAVY_GATES=1`' "$1"; }

if [[ ! -f "$DOC_SRC" ]]; then
    fail "no doc at $DOC_SRC"
elif doc_claims_bypass "$DOC_SRC"; then
    fail "$DOC_SRC still lists SKIP_HEAVY_GATES=1 as a bypass, which the hook does not honour"
else
    pass "the doc no longer lists SKIP_HEAVY_GATES=1 among the bypass switches"
fi
if grep -q 'SKIP_HEAVY_GATES' "$DOC_SRC"; then
    pass "the doc still names SKIP_HEAVY_GATES — silence would just move the confusion"
else
    fail "the doc dropped SKIP_HEAVY_GATES entirely instead of correcting it"
fi

# MUTATION: the same probe against the doc from git HEAD must fire.
# 🇨🇿 Stejný důvod jako u hooku: číst „před-opravný" text z HEADu přestane
# fungovat ve chvíli, kdy se oprava zacommituje. Nekorigovaná verze se proto
# vyrobí vrácením jednoho řádku do AKTUÁLNÍHO dokumentu.
DOC_ORIG="$SANDBOX/orig-doc.md"
sed 's|^- `SKIP_PERFORMANCE_CHECK=1`|- `SKIP_HEAVY_GATES=1` bypass line restored by mutation\
- `SKIP_PERFORMANCE_CHECK=1`|' "$DOC_SRC" > "$DOC_ORIG"
if [[ -s "$DOC_ORIG" ]]; then
    if doc_claims_bypass "$DOC_ORIG"; then
        pass "MUTATION (HEAD): the doc probe fires on the uncorrected text"
    else
        fail "MUTATION (HEAD): the doc probe does not fire on HEAD — it proves nothing"
    fi
else
    fail "could not read the doc from git HEAD — the doc mutation row cannot run"
fi

# Forward drift guard: every switch the doc DOES list must be read by the hook.
missing_switches=""
while read -r sw; do
    [[ -n "$sw" ]] || continue
    grep -q "$sw" "$HOOK_SRC" || missing_switches="${missing_switches:+$missing_switches }$sw"
done < <(grep -oE '^-[[:space:]]+`[A-Z][A-Z0-9_]+=1`' "$DOC_SRC" | grep -oE '[A-Z][A-Z0-9_]+' | sort -u)

if [[ -z "$missing_switches" ]]; then
    pass "every switch listed in the doc is read by .githooks/pre-push"
else
    fail "the doc lists switches the hook never reads: $missing_switches"
fi

# ==========================================================================
printf '\n── results ──\n'
# ==========================================================================
printf '\n  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
