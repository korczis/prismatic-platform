#!/usr/bin/env bash
# Regression: `.githooks/pre-push-aiad-gate-marker` must demand a gate marker for
# exactly the commits a push ADDS to the remote — no more, no less — and must not
# demand one from a commit that could never have carried it.
#
# 🇨🇿 Proč: sentinel počítal rozsah pushe jako
#
#     git rev-list "${remote}/${remote_branch}..${local_sha}"
#
# tedy vůči JEDNÉ větvi, do které se zapisuje. Jenže commit, který už na remote
# dorazil přes origin/main, není dosažitelný z origin/<tato-větev>, takže ho
# sentinel označkoval znovu při každém pushi. V reálném bloku z 2026-08-14 bylo
# 16 z 19 nahlášených commitů už předkem origin/main — tedy věci, které push
# vůbec neposílá (git je ani nepřenese) a které z lokálu nelze přepsat. Nabízené
# řešení „přepiš commity" na ně principiálně nesedí.
#
# Druhá vada: merge commit nemůže marker nést ani teoreticky. Git pro merge
# spouští `pre-merge-commit`, NE `pre-commit`, a tento repozitář žádný
# `pre-merge-commit` hook nemá — producent markeru tedy pro merge nikdy neběžel.
# Blokovat merge za chybějící marker znamená žádat nesplnitelné.
#
# 🇨🇿 To NENÍ plošná výjimka pro merge. Přijímá se jen merge, který sám o sobě
# nepřináší žádný obsah (`git diff-tree -c` prázdný); „evil merge" s ručním
# řešením konfliktu se blokuje dál. Commity, které merge přináší, jsou samy
# v rozsahu pushe a kontrolují se jednotlivě.
#
# Every assertion below is paired with a MUTATION: the same probe re-run against
# a hook with that one fix reverted, which must reproduce the OLD behaviour.
# Without those rows a green result proves nothing — an over-matching sentinel
# and a correct one both "block", and the two are indistinguishable unless the
# WHICH-COMMITS list is asserted and the pre-fix form is shown producing the
# wrong list. BOTH mutations are generated from the LIVE hook by targeted
# surgery, each isolating one fix, and each asserting that its own surgery
# applied — see the note at the scope surgery for why reading the "pre-fix"
# version from `git show HEAD:` decays the moment the fix is committed.
#
# 🇨🇿 POZOR (reprodukovatelnost): globální hook `~/.claude/hooks/block-git-commit.sh`
# blokuje jakýkoli Bash příkaz, jehož text obsahuje `git` těsně následované
# `commit` nebo `push`. Proto se commity v sandboxu NIKDY nespouštějí z inline
# příkazu — vždy jen ze souboru. Nesahat na to.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HOOK_SRC="$PROJECT_ROOT/.githooks/pre-push-aiad-gate-marker"

# CONTAINMENT — this file corrupted the shared repository before this guard
# existed, and it must never be able to again.
#
# 🇨🇿 Co se stalo: tenhle skript jako JEDINÝ ze čtyř sourozenců neodstraňoval
# zděděné git proměnné. `git -C <cesta>` nastaví jen pracovní adresář —
# NEPŘEBIJE GIT_DIR. Když tedy do prostředí unikl GIT_DIR ukazující na sdílené
# repo, zapsaly se do NĚJ `user.email`, `user.name`, `commit.gpgsign`,
# `core.hooksPath` a `remote.origin.url` sandboxu a dvě `update-ref`
# (`refs/remotes/origin/main`, `refs/remotes/origin/topic`). Původ je jistý:
# hodnota `core.hooksPath` nesla unikátní `mktemp` příponu jednoho konkrétního
# běhu tohohle souboru.
#
# Nejhorší z toho byl `core.hooksPath` mířící do neexistujícího adresáře. Git na
# to NIJAK neupozorní — jen tiše nespustí žádný hook. Každý následující commit
# proto minul pre-commit, ZERO, TACH i AI review, skončil nulou a vypadal úplně
# normálně. Jediná trvalá stopa: `committer` commitu je identita z fixture.
#
# 🇨🇿 Co tenhle skript NEZPŮSOBIL, ať se to netvrdí silněji, než je změřeno:
# `core.bare=true` na sdíleném repu. Naměřeno na git 2.54.0 — victim zbaven
# pracovního stromu JEN argumentem prostým `git init --bare`:
#
#   GIT_DIR=<victim> git -C <sandbox> init -b main   -> core.bare=false
#   GIT_DIR=<victim> git init          (cwd jinde)   -> false
#   GIT_DIR=<victim> git init --bare   (BEZ cesty)   -> TRUE
#   GIT_DIR=<victim> git init --bare <cesta>         -> false
#
# Tenhle soubor volá `git -C "$repo" init -q -b main`, tedy tvar, který bare
# nenastavuje. `core.bare=true` byla samostatná událost s neurčeným původcem.
#
# GIT_CEILING_DIRECTORIES tohle neřeší: omezuje jen hledání směrem nahoru, na
# explicitní GIT_DIR nemá vliv.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY
unset GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR

# Fingerprint of the real repository, taken BEFORE anything runs. The tripwire
# at the end compares against it.
REAL_GIT_DIR="$(git -C "$PROJECT_ROOT" rev-parse --absolute-git-dir 2>/dev/null || true)"
real_config_fingerprint() {
    local k
    for k in core.bare core.hooksPath user.email user.name commit.gpgsign remote.origin.url; do
        printf '%s=%s\n' "$k" "$(git -C "$PROJECT_ROOT" config --get "$k" 2>/dev/null || printf '<unset>')"
    done
}
REAL_CONFIG_BEFORE="$(real_config_fingerprint)"

# The fixture writes BOTH refs/remotes/origin/main and .../topic. `topic` is one
# this project never creates, so its mere existence is proof of escape. `main`
# legitimately exists, so for that one the tripwire has to compare the VALUE —
# an escape that repoints it is exactly how ahead/behind counts got corrupted
# for two and a half hours today.
REAL_ORIGIN_MAIN_BEFORE="$(git -C "$PROJECT_ROOT" rev-parse refs/remotes/origin/main 2>/dev/null || printf '<none>')"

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

SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/aiad-marker-scope.XXXXXX")"

[[ -f "$HOOK_SRC" ]] || { printf '❌ hook not found: %s\n' "$HOOK_SRC"; exit 1; }

# --------------------------------------------------------------------------
# Hook fixtures: live, genuine pre-fix, and merge-fix-reverted.
# --------------------------------------------------------------------------
HOOK_LIVE="$SANDBOX/hook-live"
HOOK_PREFIX_SCOPE="$SANDBOX/hook-prefix-scope"
HOOK_NO_MERGE_FIX="$SANDBOX/hook-no-merge-fix"

cp "$HOOK_SRC" "$HOOK_LIVE"

# Surgery on the LIVE hook, NOT `git show HEAD:...`.
#
# 🇨🇿 Proč se to muselo změnit: fixture se dřív četl z `git show HEAD:`, což
# předpokládá, že v HEADu pořád leží PŘED-opravná verze. Jenže jakmile se oprava
# zacommitovala, HEAD JE opravená verze — mutace tedy přestala reprodukovat
# cokoli a řádek začal padat z důvodu, který s testovanou vlastností nesouvisí.
# Takový harness se rozpadne přesně ve chvíli, kdy uspěje. Assertion 2 kvůli
# tomu zůstala rozbitá napříč dvěma revizemi a přitom hlásila pass.
#
# Pre-fix tvar je v hooku doslova zdokumentovaný ("The previous form was
# `git rev-list "${tracking}..${local_sha}"`"), takže se dá obnovit záměnou
# jednoho řádku.
sed 's|^  commits="\$(git rev-list "\$local_sha" "\${remote_scope\[@\]}" 2>/dev/null \|\| true)"$|  commits="$(git rev-list "${tracking}..${local_sha}" 2>/dev/null \|\| true)"|' \
    "$HOOK_LIVE" > "$HOOK_PREFIX_SCOPE"
if ! grep -q 'commits="\$(git rev-list "\${tracking}\.\.\${local_sha}"' "$HOOK_PREFIX_SCOPE"; then
    printf '❌ scope mutation surgery did not apply — assertion 2 would prove nothing\n'; exit 1
fi
if grep -q 'remote_scope\[@\]' "$HOOK_PREFIX_SCOPE"; then
    printf '❌ scope mutation left the fixed rev-list in place — assertion 2 would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_PREFIX_SCOPE" 2>/dev/null; then
    printf '❌ scope mutation fixture does not parse — assertion 2 would prove nothing\n'; exit 1
fi

# Surgery: neutralise ONLY the merge acceptance, leaving the scope fix intact.
# A later definition wins in bash, so redefining the predicate just before the
# scan loop reverts that one fix without disturbing anything else. The result is
# syntax-checked: a mutation fixture that cannot parse would "block" for the
# wrong reason and the paired assertion would prove nothing.
sed 's|^missing_count=0$|is_unmarkable_clean_merge() { return 1; }\
missing_count=0|' "$HOOK_LIVE" > "$HOOK_NO_MERGE_FIX"
if ! grep -q '^is_unmarkable_clean_merge() { return 1; }$' "$HOOK_NO_MERGE_FIX"; then
    printf '❌ merge-fix mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_NO_MERGE_FIX" 2>/dev/null; then
    printf '❌ merge-fix mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_LIVE" "$HOOK_PREFIX_SCOPE" "$HOOK_NO_MERGE_FIX"

# --------------------------------------------------------------------------
# Sandbox repository.
#
#   main:  A ── B ── C          (origin/main = C; B and C are MARKERLESS but
#                                already published, so unactionable from here)
#   topic: A ── D ── M          (origin/topic = A; D is markerless-new,
#                                M merges origin/main into topic)
#
# The push under test writes refs/heads/topic. Old scope (origin/topic..topic)
# = {D, M, B, C}. Correct scope (topic --not --remotes=origin) = {D, M}.
# --------------------------------------------------------------------------
build_repo() {
    local repo="$1" evil="$2"
    rm -rf "$repo"; mkdir -p "$repo"
    git -C "$repo" init -q -b main
    git -C "$repo" config user.email 'test@example.invalid'
    git -C "$repo" config user.name 'Marker Test'
    git -C "$repo" config commit.gpgsign false
    git -C "$repo" config core.hooksPath "$SANDBOX/no-such-hooks"
    git -C "$repo" config remote.origin.url 'file:///dev/null/fake-remote.git'
    mkdir -p "$repo/.aiad/audit"
    : > "$repo/.aiad/audit/commit-gate-passed.jsonl"

    _c() { # _c <file> <content> <iso-date> <subject>
        printf '%s\n' "$2" > "$repo/$1"
        git -C "$repo" add -A
        GIT_AUTHOR_DATE="$3" GIT_COMMITTER_DATE="$3" \
            git -C "$repo" commit -q --no-verify -m "$4"
    }

    _c base   base   '2025-06-01T00:00:00Z' 'A base'
    A="$(git -C "$repo" rev-parse HEAD)"
    _c mainf1 one    '2025-06-01T01:00:00Z' 'B published, markerless'
    B="$(git -C "$repo" rev-parse HEAD)"
    _c mainf2 two    '2025-06-01T02:00:00Z' 'C published, markerless'
    C="$(git -C "$repo" rev-parse HEAD)"

    git -C "$repo" update-ref refs/remotes/origin/main "$C"

    git -C "$repo" checkout -q -b topic "$A"
    git -C "$repo" update-ref refs/remotes/origin/topic "$A"
    _c topicf tfile  '2026-03-01T12:00:00Z' 'D new, gate status varies'
    D="$(git -C "$repo" rev-parse HEAD)"

    GIT_AUTHOR_DATE='2026-03-01T18:00:00Z' GIT_COMMITTER_DATE='2026-03-01T18:00:00Z' \
        git -C "$repo" merge -q --no-ff --no-verify -m 'M merge origin/main into topic' "$C" >/dev/null
    if [[ "$evil" == "evil" ]]; then
        # Amend the merge with content present in NO parent: an evil merge.
        printf 'hand-written\n' > "$repo/evil"
        git -C "$repo" add -A
        GIT_AUTHOR_DATE='2026-03-01T18:00:00Z' GIT_COMMITTER_DATE='2026-03-01T18:00:00Z' \
            git -C "$repo" commit -q --amend --no-verify --no-edit
    fi
    M="$(git -C "$repo" rev-parse HEAD)"
}

mark_commit() { # mark_commit <repo> <iso-ts>
    printf '{"ts":"%s","type":"gate_passed","staged_for_commit":"deadbeef","branch":"topic","user":"t","hostname":"h"}\n' \
        "$2" >> "$1/.aiad/audit/commit-gate-passed.jsonl"
}

# run_hook <hook> <repo> — writes combined output to $OUTFILE, returns the hook's
# exit code. Deliberately NOT used via $(...): the rc must survive, and a command
# substitution would strand it in a subshell.
OUTFILE="$SANDBOX/hook-output.txt"
run_hook() {
    local rc
    printf 'refs/heads/topic %s refs/heads/topic %s\n' \
        "$(git -C "$2" rev-parse topic)" "$(git -C "$2" rev-parse refs/remotes/origin/topic)" \
        | (cd "$2" && "$1" origin 'file:///dev/null/fake-remote.git') > "$OUTFILE" 2>&1
    rc=$?
    return "$rc"
}

printf '\n== 1. markerless NEW commit is still blocked ==\n'
REPO="$SANDBOX/r1"; build_repo "$REPO" clean
run_hook "$HOOK_LIVE" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$D" <<< "$OUT"; then
    pass "live hook blocks (rc=16) and names the markerless new commit D"
else
    fail "live hook did not block on markerless new commit D (rc=$RC)"; printf '%s\n' "$OUT"
fi

printf '\n== 2. already-published markerless commits are NOT flagged ==\n'
if grep -q "$B" <<< "$OUT" || grep -q "$C" <<< "$OUT"; then
    fail "live hook flagged B/C, which are already on origin/main"
else
    pass "live hook ignores B and C (already reachable from origin/main)"
fi
printf '   MUTATION (genuine pre-fix hook from HEAD):\n'
run_hook "$HOOK_PREFIX_SCOPE" "$REPO"; RC_PRE=$?; OUT_PRE="$(cat "$OUTFILE")"
if grep -q "$B" <<< "$OUT_PRE" && grep -q "$C" <<< "$OUT_PRE"; then
    pass "pre-fix hook DOES flag B and C — the old over-match is reproduced"
else
    fail "pre-fix hook did not reproduce the over-match; assertion 2 proves nothing"
    printf '%s\n' "$OUT_PRE"
fi

printf '\n== 3. clean merge is accepted once its own new commits are marked ==\n'
REPO="$SANDBOX/r3"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
run_hook "$HOOK_LIVE" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 0 ]] && grep -q 'clean merge' <<< "$OUT"; then
    pass "live hook passes and reports the merge as structurally unmarkable"
else
    fail "live hook did not accept the clean merge (rc=$RC)"; printf '%s\n' "$OUT"
fi
printf '   MUTATION (merge acceptance reverted, scope fix kept):\n'
run_hook "$HOOK_NO_MERGE_FIX" "$REPO"; RC_NM=$?; OUT_NM="$(cat "$OUTFILE")"
if [[ "$RC_NM" -ne 0 ]] && grep -q "$M" <<< "$OUT_NM"; then
    pass "without the merge fix the same merge is blocked — the fix is load-bearing"
else
    fail "merge mutation did not block; assertion 3 proves nothing"; printf '%s\n' "$OUT_NM"
fi

printf '\n== 4. EVIL merge is still blocked (no blanket merge exemption) ==\n'
REPO="$SANDBOX/r4"; build_repo "$REPO" evil
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D, so only the merge can fail
run_hook "$HOOK_LIVE" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT" && grep -q 'EVIL MERGE' <<< "$OUT"; then
    pass "live hook blocks the evil merge and labels it"
else
    fail "live hook let an evil merge through (rc=$RC)"; printf '%s\n' "$OUT"
fi

printf '\n== 5. a push whose new commits are all marked is not blocked ==\n'
REPO="$SANDBOX/r5"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'
run_hook "$HOOK_LIVE" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
[[ "$RC" -eq 0 ]] && pass "clean, fully-marked push exits 0" \
                  || { fail "fully-marked push was blocked (rc=$RC)"; printf '%s\n' "$OUT"; }
printf '   MUTATION (drop the marker again):\n'
: > "$REPO/.aiad/audit/commit-gate-passed.jsonl"
run_hook "$HOOK_LIVE" "$REPO"; RC_UM=$?; OUT_UM="$(cat "$OUTFILE")"
if [[ "$RC_UM" -eq 16 ]] && grep -q "$D" <<< "$OUT_UM"; then
    pass "removing D's ledger entry re-blocks the push — the marker check is live"
else
    fail "unmarked push was not blocked; assertion 5 proves nothing"; printf '%s\n' "$OUT_UM"
fi

printf '\n== 6. a >50-commit push on an existing tracking branch is not silently truncated ==\n'
# 🇨🇿 AIAD_PUSH_MARKER_MAX_NEW_BRANCH (default 50) existed to bound a
# first-ever push to a brand-new remote, where the "new" range could be the
# remote's entire prior history. It was applied unconditionally to $commits
# regardless of whether the remote had any ref in common at all, so an
# ORDINARY push on an already-tracked branch carrying more than 50 new
# commits (a big session, a rebase, a squash-undo) had `head -n 50` run over
# rev-list's newest-first output — silently keeping the 50 newest and
# dropping the OLDEST new commits from verification, with a stderr notice
# and no block. This builds exactly that shape: origin/main already exists
# (an ordinary tracked repo, not a brand-new remote), 55 new commits are
# pushed, and the 5th-oldest is deliberately left unmarked while the other
# 54 are marked — the commit `head -n 50` on newest-first output would drop.
REPO="$SANDBOX/r6"; rm -rf "$REPO"; mkdir -p "$REPO"
git -C "$REPO" init -q -b main
git -C "$REPO" config user.email 'test@example.invalid'
git -C "$REPO" config user.name 'Marker Test'
git -C "$REPO" config commit.gpgsign false
git -C "$REPO" config core.hooksPath "$SANDBOX/no-such-hooks"
git -C "$REPO" config remote.origin.url 'file:///dev/null/fake-remote.git'
mkdir -p "$REPO/.aiad/audit"
: > "$REPO/.aiad/audit/commit-gate-passed.jsonl"

printf 'base\n' > "$REPO/base"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-01-01T00:00:00Z' GIT_COMMITTER_DATE='2026-01-01T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'base'
git -C "$REPO" update-ref refs/remotes/origin/main "$(git -C "$REPO" rev-parse HEAD)"
git -C "$REPO" checkout -q -b topic
git -C "$REPO" update-ref refs/remotes/origin/topic "$(git -C "$REPO" rev-parse HEAD)"

N=55
BASE_EPOCH=1769904000   # 2026-02-01T00:00:00Z
STEP_S=7200             # 2h apart — comfortably past 2x WINDOW_S (1800s) so
                         # one commit's marker window can never reach another.
OLD_UNMARKED_SHA=""
for i in $(seq 1 "$N"); do
    ts="$(date -u -r "$((BASE_EPOCH + i * STEP_S))" +%Y-%m-%dT%H:%M:%SZ)"
    printf 'file %d\n' "$i" > "$REPO/f$i"
    git -C "$REPO" add -A
    GIT_AUTHOR_DATE="$ts" GIT_COMMITTER_DATE="$ts" \
        git -C "$REPO" commit -q --no-verify -m "commit $i of $N"
    if [[ "$i" -eq 5 ]]; then
        OLD_UNMARKED_SHA="$(git -C "$REPO" rev-parse HEAD)"
    else
        mark_commit "$REPO" "$ts"
    fi
done

run_hook "$HOOK_LIVE" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$OLD_UNMARKED_SHA" <<< "$OUT"; then
    pass "live hook checks past the 50-commit cap and blocks on the old unmarked commit"
else
    fail "live hook did not catch the unmarked commit beyond the cap (rc=$RC)"; printf '%s\n' "$OUT"
fi

printf '   MUTATION (cap re-applied unconditionally, ordinary large push):\n'
HOOK_UNCONDITIONAL_CAP="$SANDBOX/hook-unconditional-cap"
sed 's|^has_any_remote_ref="\$(git for-each-ref --count=1 "\$ref_namespace" 2>/dev/null)"$|has_any_remote_ref=""|' \
    "$HOOK_LIVE" > "$HOOK_UNCONDITIONAL_CAP"
if ! grep -q '^has_any_remote_ref=""$' "$HOOK_UNCONDITIONAL_CAP"; then
    printf '❌ cap mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_UNCONDITIONAL_CAP" 2>/dev/null; then
    printf '❌ cap mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_UNCONDITIONAL_CAP"
run_hook "$HOOK_UNCONDITIONAL_CAP" "$REPO"; RC_CAP=$?
if [[ "$RC_CAP" -eq 0 ]]; then
    pass "without the guard the truncated scope silently misses the old unmarked commit — the fix is load-bearing"
else
    fail "cap mutation did not reproduce the silent-truncation bug; assertion 6 proves nothing (rc=$RC_CAP)"
fi

printf '\n== 7. GC-1: a commit-message trailer must NOT authorize a push ==\n'
# 🇨🇿 MASTER to ověřil experimentem, ne čtením:
#   commit bez traileru                            -> blokován
#   commit s ručně napsaným "AIAD-Gate: passed"    -> AUTORIZOVÁN
#   commit s "AIAD-Gate: passed/<cizí sha>"        -> AUTORIZOVÁN
# `has_trailer_marker` se ptal jako PRVNÍ, takže ledger úplně zkratoval, a
# příponu `/<sha>` sice matchoval, ale s ničím ji neporovnával. Kdokoli si tedy
# autorizoval jakýkoli commit napsáním jednoho řádku do commit message.
# Autorizace nově stojí výhradně na ledgeru, který zapisuje sama brána.

# Sandbox commits bypass hooks deliberately: the fixture repo has
# core.hooksPath pointed at a nonexistent directory anyway, and the point is to
# construct a commit the sentinel has NOT seen. Same reason build_repo's `_c`
# does it. This is fixture construction, not a gate bypass.
_commit_in() { # _commit_in <repo> <subject> <trailer-or-empty>
    if [[ -n "$3" ]]; then
        git -C "$1" commit -q --no-verify -m "$2" -m "$3"
    else
        git -C "$1" commit -q --no-verify -m "$2"
    fi
}

# Isolated repo: ONE topic commit and an EMPTY ledger, so the only thing that
# could possibly authorize the push is the trailer itself.
trailer_repo() { # trailer_repo <repo> <trailer-line-or-empty>
    local repo="$1" trailer="$2"
    rm -rf "$repo"; mkdir -p "$repo"
    git -C "$repo" init -q -b main
    git -C "$repo" config user.email 'test@example.invalid'
    git -C "$repo" config user.name 'Marker Test'
    git -C "$repo" config commit.gpgsign false
    git -C "$repo" config core.hooksPath "$SANDBOX/no-such-hooks"
    git -C "$repo" config remote.origin.url 'file:///dev/null/fake-remote.git'
    mkdir -p "$repo/.aiad/audit"
    : > "$repo/.aiad/audit/commit-gate-passed.jsonl"     # deliberately empty
    printf 'seed\n' > "$repo/seed"
    git -C "$repo" add -A
    _commit_in "$repo" 'A base' ''
    git -C "$repo" update-ref refs/remotes/origin/main HEAD
    git -C "$repo" checkout -q -b topic
    git -C "$repo" update-ref refs/remotes/origin/topic HEAD
    printf 'work\n' > "$repo/work"
    git -C "$repo" add -A
    _commit_in "$repo" 'D work' "$trailer"
}

# MUTATION fixture: restore the trailer short-circuit exactly as it was.
HOOK_TRAILER_AUTH="$SANDBOX/hook-trailer-auth"
python3 - "$HOOK_SRC" "$HOOK_TRAILER_AUTH" <<'PYT'
import sys
src = open(sys.argv[1], encoding='utf-8').read()
needle = 'is_marker_bearing() {\n  local sha="$1"\n  has_ledger_marker "$sha" && return 0\n'
if needle not in src:
    sys.stderr.write('is_marker_bearing anchor not found\n'); sys.exit(3)
restored = (
    'has_trailer_marker() {\n'
    '  local sha="$1"\n'
    "  git log -1 --format='%B' \"$sha\" 2>/dev/null \\\n"
    "    | grep -qE '^AIAD-Gate:[[:space:]]*passed(/[A-Za-z0-9]+)?[[:space:]]*$'\n"
    '}\n\n'
    'is_marker_bearing() {\n'
    '  local sha="$1"\n'
    '  has_trailer_marker "$sha" && return 0\n'
    '  has_ledger_marker "$sha" && return 0\n'
)
open(sys.argv[2], 'w', encoding='utf-8').write(src.replace(needle, restored, 1))
PYT
if [[ $? -ne 0 ]] || ! grep -q 'has_trailer_marker "\$sha" && return 0' "$HOOK_TRAILER_AUTH"; then
    fail "GC-1 mutation surgery did not apply — section 7 would prove nothing"
elif ! bash -n "$HOOK_TRAILER_AUTH" 2>/dev/null; then
    fail "GC-1 mutation fixture does not parse — section 7 would prove nothing"
else
    chmod +x "$HOOK_TRAILER_AUTH"
    pass "mutation fixture restores the trailer short-circuit and parses"

    R7="$SANDBOX/r7"; trailer_repo "$R7" 'AIAD-Gate: passed'
    run_hook "$HOOK_LIVE" "$R7"; RC7=$?
    if [[ "$RC7" -ne 0 ]]; then
        pass "a hand-typed 'AIAD-Gate: passed' does NOT authorize (rc=$RC7)"
    else
        fail "a hand-typed trailer still authorized the push"
    fi
    printf '   MUTATION (trailer short-circuit restored):\n'
    run_hook "$HOOK_TRAILER_AUTH" "$R7"; RC7M=$?
    if [[ "$RC7M" -eq 0 ]]; then
        pass "with it back the same typed line DID authorize — the removal is load-bearing"
    else
        fail "mutation did not reproduce the bypass (rc=$RC7M); section 7 proves nothing"
    fi

    R7B="$SANDBOX/r7b"; trailer_repo "$R7B" 'AIAD-Gate: passed/deadbeefdeadbeef'
    run_hook "$HOOK_LIVE" "$R7B"; RC7B=$?
    if [[ "$RC7B" -ne 0 ]]; then
        pass "a forged 'passed/<other-sha>' does NOT authorize either (rc=$RC7B)"
    else
        fail "a forged sha suffix still authorized the push"
    fi

    # GC-1 must remove the trailer path WITHOUT breaking the legitimate one.
    R7C="$SANDBOX/r7c"; trailer_repo "$R7C" ''
    _ct="$(git -C "$R7C" show -s --format=%ct HEAD)"
    mark_commit "$R7C" "$(date -u -r "$_ct" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
                          || date -u -d "@$_ct" +%Y-%m-%dT%H:%M:%SZ)"
    run_hook "$HOOK_LIVE" "$R7C"; RC7C=$?
    if [[ "$RC7C" -eq 0 ]]; then
        pass "the ledger path still authorizes — GC-1 removed the trailer, not the gate"
    else
        fail "GC-1 broke the legitimate ledger path (rc=$RC7C)"
    fi
fi

# --------------------------------------------------------------------------
# TRIPWIRE — runs BEFORE the tally, and is FATAL.
#
# 🇨🇿 Proč ne v EXIT trapu: trap se spustí až PO vytištění součtu a po
# vyhodnocení návratového kódu. Kontrola v něm by tedy inkrementovala počítadlo,
# které už bylo vypsané, a `return 0` by zelený výsledek zachoval — detektor by
# hlásil 10/0 ve chvíli, kdy zrovna rozbil sdílené repo.
#
# 🇨🇿 Ať je to v záznamu přesně, protože jsem to nejdřív popsal silněji, než
# odpovídá měření: tahle verze souboru ŽÁDNOU takovou kontrolu neměla. Změřeno —
# `8762da6bb2` i `8e16b23392` mají 308 řádků, guard 0, tripwire 0. Při běhu,
# který repo poškodil, tedy nebylo co by selhalo; 10/0 byla poctivá odpověď na
# to, co ten soubor obsahoval. Vada s EXIT trapem je reálná, ale žije v jiné,
# nezapushované 1377řádkové revizi — se kterou se tenhle soubor jednou sloučí.
# Kontrola proto stojí tady, nahlas, a končí nenulově: ne jako oprava toho, co
# se stalo, ale aby ta druhá verze nepřinesla vadu s sebou.
# --------------------------------------------------------------------------
REAL_CONFIG_AFTER="$(real_config_fingerprint)"
if [[ "$REAL_CONFIG_AFTER" != "$REAL_CONFIG_BEFORE" ]]; then
    printf '\n💥 FATAL: this test modified the REAL repository at %s\n' "$PROJECT_ROOT"
    printf '   before:\n%s\n   after:\n%s\n' "$REAL_CONFIG_BEFORE" "$REAL_CONFIG_AFTER"
    printf '   A sandbox suite that escapes its sandbox is a defect, not a test result.\n'
    exit 2
fi
if [[ -n "$REAL_GIT_DIR" ]] \
   && git -C "$PROJECT_ROOT" show-ref --verify --quiet refs/remotes/origin/topic 2>/dev/null; then
    printf '\n💥 FATAL: refs/remotes/origin/topic exists in the REAL repository.\n'
    printf '   This project never creates that ref; only this fixture does.\n'
    exit 2
fi
REAL_ORIGIN_MAIN_AFTER="$(git -C "$PROJECT_ROOT" rev-parse refs/remotes/origin/main 2>/dev/null || printf '<none>')"
if [[ "$REAL_ORIGIN_MAIN_AFTER" != "$REAL_ORIGIN_MAIN_BEFORE" ]]; then
    printf '\n💥 FATAL: this test repointed refs/remotes/origin/main in the REAL repository.\n'
    printf '   before: %s\n   after:  %s\n' "$REAL_ORIGIN_MAIN_BEFORE" "$REAL_ORIGIN_MAIN_AFTER"
    printf '   Every ahead/behind measured against the ref name is wrong until this is restored.\n'
    exit 2
fi

printf '\n────────────────────────────────────────\n'
printf 'PASS: %d   FAIL: %d\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]] || exit 1
exit 0
