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

# 🇨🇿 SKUTEČNÁ příčina incidentu (AI review gate, 6. kolo): `-C "$repo"` mění
# jen cwd pro dané volání git, ale NEPŘEBÍJÍ GIT_DIR/GIT_WORK_TREE/
# GIT_INDEX_FILE, pokud jsou tyto proměnné prostředí už nastavené — git jim
# dává přednost před discovery z cwd. Zdroj, kde se v prostředí spouštějícím
# tento soubor tyto proměnné nastavují, se dodatečně nepodařilo jednoznačně
# dohledat (nejde o žádný skript v tomto repozitáři — scripts/worktree-env.sh
# ani AI review gate scripty je samy nenastavují), ale AI review gate to
# reprodukoval naživo ve svém vlastním prostředí. Bez ohledu na PŘESNÝ zdroj
# je tohle obrana, co třídu chyby zavírá úplně: pokud jsou tyto proměnné
# nastavené odkudkoli (rodičovský proces, jiná session, cokoli), `-C`
# přestává být autoritativní a KAŽDÉ git volání níže — i s naprosto platnou,
# neprázdnou cestou v $repo — ticho zasáhne reálný repozitář místo sandboxu.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_ALTERNATE_OBJECT_DIRECTORIES 2>/dev/null || true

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

# --------------------------------------------------------------------------
# Isolation tripwire.
#
# 🇨🇿 Sandboxní repozitáře v tomto souboru jsou vždy volány přes `git -C
# "$repo" ...`, ale jednou v provozu unikla mutace do SDÍLENÉ konfigurace
# skutečného repozitáře (remote.origin.url přepsáno na file:///dev/null,
# core.bare true→false, core.hooksPath na smazaný sandbox, a navíc reálný
# `refs/remotes/origin/topic` s hodnotou přesně rovnou reálnému HEAD) —
# zasáhla VŠECHNY worktree sdílející jeden common gitdir. ROOT CAUSE byl
# dodatečně potvrzen právě přes ten poslední artefakt: `refs/remotes/
# origin/topic` v reálném repu = reálný HEAD dokazuje, že `$repo` (viz
# build_repo()) byl v jednom běhu PRÁZDNÝ ŘETĚZEC — `local repo="$1"` s
# prázdným (ne nenastaveným — to by `set -u` chytilo) `$1` mlčky přijme
# "". `git -C ""` git chápe jako "neměň adresář" — discovery běží z cwd
# volajícího procesu, a to bylo (tak byl skript spuštěn) skutečný worktree.
# Nešlo tedy o chybějící `-C`, ale o jeho prázdný argument — build_repo() teď
# na to má explicitní hlídku (`[[ -n "$repo" ]]` + kontrola prefixu
# $SANDBOX). Tripwire zde zůstává jako DRUHÁ, nezávislá vrstva obrany, co
# funguje i kdyby se stejná třída chyby objevila jinde, kudy hlídka
# neprochází:
#   1. GIT_CEILING_DIRECTORIES=$SANDBOX zavírá jeden odlišný, užší vektor
#      (climb-up z neinicializovaného podadresáře) — ponecháno jako
#      defense-in-depth, i když nebylo tím, co tento konkrétní incident
#      způsobilo.
#   2. Snapshot čtyř citlivých klíčů reálného repa PŘED sandboxem a přesná
#      shoda PO — na EXIT (i při chybě/early-exit), ne jen na konci běhu.
#      Selhání tripwire je FATAL, ne pouhé FAIL — sdílená kontaminace je
#      závažnější než jeden zkažený test a může postihnout i jiné souběžné
#      session.
# refs/remotes/origin/topic is a canary, not a real ref this project ever
# creates — it is the exact fixture branch name build_repo() uses. Its mere
# EXISTENCE in the real repo is itself proof of an escape (this is precisely
# how the 2026-08-14 incident was confirmed), independent of the four config
# keys, which a differently-shaped escape might leave untouched.
_real_repo_snapshot() {
    printf '%s|%s|%s|%s|%s' \
        "$(git -C "$PROJECT_ROOT" config --get remote.origin.url 2>/dev/null || true)" \
        "$(git -C "$PROJECT_ROOT" config --get core.bare 2>/dev/null || true)" \
        "$(git -C "$PROJECT_ROOT" config --get core.hooksPath 2>/dev/null || true)" \
        "$(git -C "$PROJECT_ROOT" config --get user.email 2>/dev/null || true)" \
        "$(git -C "$PROJECT_ROOT" rev-parse -q --verify refs/remotes/origin/topic 2>/dev/null || true)"
}
REAL_REPO_SNAPSHOT="$(_real_repo_snapshot)"
# Individual pre-run values, captured separately from the combined snapshot
# string above, so cleanup() can RESTORE each one precisely rather than only
# detect that "something" changed. Detect-only was not enough in practice:
# this incident recurred more than once even after the escape-prevention
# guards below were added (root cause still not fully pinned — observed
# recurring during the AI review gate's OWN independent verification pass,
# not only from directly running this file), and every recurrence corrupted
# shared state used by every worktree and every concurrently-running agent
# until someone noticed and repaired it by hand. Self-healing converts that
# from a standing incident into a non-event regardless of which exact code
# path causes the next one.
REAL_REPO_ORIGIN_URL="$(git -C "$PROJECT_ROOT" config --get remote.origin.url 2>/dev/null || true)"
REAL_REPO_CORE_BARE="$(git -C "$PROJECT_ROOT" config --get core.bare 2>/dev/null || true)"
REAL_REPO_HOOKS_PATH="$(git -C "$PROJECT_ROOT" config --get core.hooksPath 2>/dev/null || true)"
REAL_REPO_USER_EMAIL="$(git -C "$PROJECT_ROOT" config --get user.email 2>/dev/null || true)"

SANDBOX=""
cleanup() {
    if [[ -n "$SANDBOX" ]]; then
        local now
        now="$(_real_repo_snapshot)"
        if [[ "$now" != "$REAL_REPO_SNAPSHOT" ]]; then
            printf '\n🚨 TRIPWIRE: the real repository config changed during this test run.\n' >&2
            printf '   before: %s\n   after:  %s\n' "$REAL_REPO_SNAPSHOT" "$now" >&2
            printf '   A sandbox git call escaped its scope. This is a shared-state incident,\n' >&2
            printf '   not a test failure — every worktree sharing this repo may be affected.\n' >&2
            printf '   Self-healing: restoring the captured pre-run values now.\n' >&2
            if [[ -n "$REAL_REPO_ORIGIN_URL" ]]; then
                git -C "$PROJECT_ROOT" config remote.origin.url "$REAL_REPO_ORIGIN_URL" 2>/dev/null || true
            fi
            if [[ -n "$REAL_REPO_CORE_BARE" ]]; then
                git -C "$PROJECT_ROOT" config core.bare "$REAL_REPO_CORE_BARE" 2>/dev/null || true
            fi
            if [[ -n "$REAL_REPO_HOOKS_PATH" ]]; then
                git -C "$PROJECT_ROOT" config core.hooksPath "$REAL_REPO_HOOKS_PATH" 2>/dev/null || true
            else
                git -C "$PROJECT_ROOT" config --unset core.hooksPath 2>/dev/null || true
            fi
            if [[ -n "$REAL_REPO_USER_EMAIL" ]]; then
                git -C "$PROJECT_ROOT" config user.email "$REAL_REPO_USER_EMAIL" 2>/dev/null || true
            else
                git -C "$PROJECT_ROOT" config --unset user.email 2>/dev/null || true
            fi
            git -C "$PROJECT_ROOT" update-ref -d refs/remotes/origin/topic 2>/dev/null || true
            local healed
            healed="$(_real_repo_snapshot)"
            if [[ "$healed" == "$REAL_REPO_SNAPSHOT" ]]; then
                printf '   Self-heal verified: real repository config matches pre-run state again.\n' >&2
            else
                printf '   ⚠️  Self-heal INCOMPLETE — manual repair still required. now: %s\n' "$healed" >&2
            fi
            FAIL=$((FAIL + 1))
        fi
    fi
    [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"
    return 0
}
trap cleanup EXIT

SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/aiad-marker-scope.XXXXXX")"
[[ -n "$SANDBOX" && -d "$SANDBOX" ]] || { printf '❌ mktemp -d failed to produce a sandbox directory\n'; exit 1; }
export GIT_CEILING_DIRECTORIES="$SANDBOX"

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
    # 🇨🇿 ROOT CAUSE nalezený po incidentu: `local repo="$1"` s prázdným (ne
    # nenastaveným — `set -u` by to chytilo) `$1` nechá `$repo=""`. Každé
    # následující `git -C "$repo" ...` je pak EKVIVALENTNÍ `git -C ""`, což
    # git chápe jako "nic neměň" — discovery běží z aktuálního cwd volajícího
    # procesu. Když je tím cwd skutečný worktree (přesně tak byl tento soubor
    # spuštěn), KAŽDÝ příkaz níže — init, config user/hooksPath/remote,
    # update-ref refs/remotes/origin/{main,topic} — tiše zasáhne SDÍLENÝ
    # reálný repozitář místo sandboxu. Přesně to se stalo: `refs/remotes/
    # origin/topic` v reálném repu skončil roven reálnému HEAD. Tato hlídka
    # mění tichý únik na hlasité, okamžité selhání.
    [[ -n "$repo" ]] || { printf '❌ build_repo: repo path is empty — refusing to touch ambient cwd\n' >&2; exit 1; }
    [[ "$repo" == "$SANDBOX"/* ]] || { printf '❌ build_repo: repo path "%s" is not under SANDBOX — refusing\n' "$repo" >&2; exit 1; }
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
REPO="$SANDBOX/r6"
[[ -n "$REPO" && "$REPO" == "$SANDBOX"/* ]] || { printf '❌ r6: repo path not under SANDBOX — refusing\n' >&2; exit 1; }
rm -rf "$REPO"; mkdir -p "$REPO"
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

printf '\n== 7. gate_amnesty grants an exact-SHA exemption; a real block otherwise ==\n'
# 🇨🇿 Doplňuje sekce 1-6 o typovaný amnesty záznam (.aiad/audit/overrides.jsonl,
# type "gate_amnesty"): commit bez markeru a bez čistého merge musí projít,
# POKUD je jeho SHA v overrides.jsonl s typem gate_amnesty; jinak musí být
# blokován stejně jako v sekci 1. Odděleně od commit-gate-passed.jsonl podle
# návrhu — nesmí jít zaměnit za skutečný gate pass.
REPO="$SANDBOX/r7"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D, so only the merge scope matters
# Amnesty requires the granting entry to be COMMITTED, and requires real
# history between the amnestied sha and the commit that grants it — an
# uncommitted file or an immediate-next-commit self-grant both fail (see §9).
# Build that shape here: M (to amnesty) -> E (intervening, marked) ->
# G (adds overrides.jsonl granting M, marked).
printf 'unrelated\n' > "$REPO/e-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"dormant_gate_window","reason":"regression fixture","ref":"#0","branch":"topic","user":"t","hostname":"h"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-03T00:00:00Z' GIT_COMMITTER_DATE='2026-03-03T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty to M'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
# M is a CLEAN merge in this fixture, so it would pass via is_unmarkable_clean_merge
# regardless of amnesty. Force the amnesty path to be the ONLY thing that can save
# it by disabling the merge-clean exemption via a scoped mutation of HOOK_LIVE.
HOOK_AMNESTY_ONLY="$SANDBOX/hook-amnesty-only"
sed 's|^is_unmarkable_clean_merge() {$|is_unmarkable_clean_merge() { return 1; } # DISABLED for amnesty-only probe\nis_unmarkable_clean_merge__unused() {|' \
    "$HOOK_LIVE" > "$HOOK_AMNESTY_ONLY"
if ! grep -q '^is_unmarkable_clean_merge() { return 1; }' "$HOOK_AMNESTY_ONLY"; then
    printf '❌ amnesty-only surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_AMNESTY_ONLY" 2>/dev/null; then
    printf '❌ amnesty-only fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_AMNESTY_ONLY"
run_hook "$HOOK_AMNESTY_ONLY" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 0 ]] && grep -q 'amnestied' <<< "$OUT"; then
    pass "amnestied merge passes even with the clean-merge exemption disabled"
else
    fail "amnesty did not clear the push (rc=$RC)"; printf '%s\n' "$OUT"
fi
printf '   MUTATION (overrides.jsonl removed, amnesty path unreachable):\n'
# A COMMITTED removal, not a bare `rm -f`: has_gate_amnesty reads
# overrides.jsonl via `git show $push_tip:...` (as committed at the pushed
# sha), not the working tree, so a disk-only delete would no longer be
# visible to it at all — this mutation needs to actually change what's
# being pushed, the same way a real attacker or a real accidental deletion
# would have to.
git -C "$REPO" rm -q .aiad/audit/overrides.jsonl
GIT_AUTHOR_DATE='2026-03-04T00:00:00Z' GIT_COMMITTER_DATE='2026-03-04T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'remove overrides.jsonl (mutation)'
mark_commit "$REPO" '2026-03-04T00:00:00Z'
run_hook "$HOOK_AMNESTY_ONLY" "$REPO"; RC_NA=$?; OUT_NA="$(cat "$OUTFILE")"
if [[ "$RC_NA" -eq 16 ]] && grep -q "$M" <<< "$OUT_NA"; then
    pass "without overrides.jsonl the same commit blocks again — amnesty is load-bearing"
else
    fail "removing overrides.jsonl did not re-block; assertion 7 proves nothing (rc=$RC_NA)"
    printf '%s\n' "$OUT_NA"
fi

printf '\n== 8. a mismatched-type record for the same SHA grants NO amnesty ==\n'
# 🇨🇿 Amnesty vyžaduje PŘESNOU shodu typu na stejném řádku — SHA sama o sobě
# nestačí. Chrání proti záznamu jiného typu (např. budoucí "gate_denied"), který
# by omylem sdílel SHA a nechtěně otevřel amnesty.
REPO="$SANDBOX/r8"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_denied","sha":"%s","reason":"wrong type on purpose"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
run_hook "$HOOK_AMNESTY_ONLY" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT"; then
    pass "a same-SHA record of the wrong type is correctly rejected as amnesty"
else
    fail "wrong-type record was accepted as amnesty (rc=$RC) — type check is not exact"
    printf '%s\n' "$OUT"
fi

printf '\n== 9. self-amnesty (grant commit is the amnestied commit'"'"'s immediate child) is rejected ==\n'
# 🇨🇿 Toto je přesně P1 nález AI review gate: commituj špatný kód jako M, pak
# HNED dalším commitem sám sobě dopiš amnestii. `--is-ancestor A B` je
# reflexivní (A==B → true), takže bez explicitní nerovnosti by se
# grant_commit^ (== M samotné) přijalo jako "M je předkem M" — triviálně
# pravda, útok by prošel. Test staví PŘESNĚ tento tvar: G je bezprostřední
# potomek M a G zavádí overrides.jsonl amnestující M.
REPO="$SANDBOX/r9"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"dormant_gate_window","reason":"self-granted immediately after M"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G self-grants amnesty to its own parent M'
mark_commit "$REPO" '2026-03-02T00:00:00Z'   # marks G itself, so only M's amnesty status is tested
run_hook "$HOOK_AMNESTY_ONLY" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT"; then
    pass "immediate self-amnesty (grant commit's own parent) is rejected"
else
    fail "self-amnesty attack was accepted (rc=$RC) — strict-inequality check is not load-bearing"
    printf '%s\n' "$OUT"
fi
printf '   MUTATION (_amnesty_predates_grant always permissive, self-amnesty re-enabled):\n'
HOOK_NO_STRICT_AMNESTY="$SANDBOX/hook-no-strict-amnesty"
sed 's|^_amnesty_predates_grant() {$|_amnesty_predates_grant() { return 0; } # DISABLED for self-amnesty probe\n_amnesty_predates_grant__unused() {|' \
    "$HOOK_AMNESTY_ONLY" > "$HOOK_NO_STRICT_AMNESTY"
if ! grep -q '^_amnesty_predates_grant() { return 0; }' "$HOOK_NO_STRICT_AMNESTY"; then
    printf '❌ self-amnesty mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_NO_STRICT_AMNESTY" 2>/dev/null; then
    printf '❌ self-amnesty mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_NO_STRICT_AMNESTY"
run_hook "$HOOK_NO_STRICT_AMNESTY" "$REPO"; RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -eq 0 ]]; then
    pass "without the strict-inequality check, the same self-amnesty is (wrongly) accepted — the check is load-bearing"
else
    fail "self-amnesty mutation did not reproduce the vulnerability; assertion 9 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 10. evil_merge_reviewed diff_files must EXACTLY match the real diff-tree -c output ==\n'
# 🇨🇿 Přesně druhý AI review nález (P1): dřívější mechanická kontrola u
# evil_merge_reviewed ověřovala jen "2+ rodiče a nějaký neprázdný diff" — to
# platí u téměř každého skutečného merge a nic to neříká o konkrétním tvrzení
# v "reason". Teď záznam nese strukturované "diff_files" pole a hlídka
# vyžaduje PŘESNOU shodu s reálným `git diff-tree -c --name-only`.
REPO="$SANDBOX/r10"; build_repo "$REPO" evil   # M's diff-tree -c is exactly ["evil"]
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf 'unrelated\n' > "$REPO/e10-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"evil_merge_reviewed","diff_files":["evil"],"reason":"correct claim"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-03T00:00:00Z' GIT_COMMITTER_DATE='2026-03-03T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty to M, correct diff_files claim'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
run_hook "$HOOK_LIVE" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 0 ]] && grep -q 'amnestied' <<< "$OUT"; then
    pass "evil_merge_reviewed with a TRUE diff_files claim is accepted"
else
    fail "a correct diff_files claim was rejected (rc=$RC)"; printf '%s\n' "$OUT"
fi
printf '   MUTATION (diff_files claim does not match the real merge content):\n'
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"evil_merge_reviewed","diff_files":["totally-different-file.txt"],"reason":"false claim"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-04T00:00:00Z' GIT_COMMITTER_DATE='2026-03-04T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G2 grants amnesty to M, FALSE diff_files claim'
mark_commit "$REPO" '2026-03-04T00:00:00Z'
run_hook "$HOOK_LIVE" "$REPO"; RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -eq 16 ]] && grep -q "$M" <<< "$OUT_MUT"; then
    pass "a FALSE diff_files claim is rejected — the exact-match check is load-bearing"
else
    fail "a false diff_files claim was accepted; assertion 10 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 11. editing an ALREADY-AGED entry cannot inherit its old grant'"'"'s age ==\n'
# 🇨🇿 Třetí kolo AI review gate (P1): grant lookup byl vázán na podřetězec
# "sha":"X", ne na celý řádek. Pokud commit G1 udělí M poctivou amnestii
# (dormant_gate_window) a ZESTÁRNE, pak čerstvý commit G2 může TENTÝŽ řádek
# přepsat na evil_merge_reviewed s vymyšleným diff_files — počet výskytů
# podřetězce "sha":"M" se nezmění (pořád 1×), takže pickaxe na podřetězci
# stále najde STARÝ, už zestárlý G1, zatímco has_gate_amnesty čte ŽIVÝ
# (přepsaný) obsah řádku. Přepis tak zdědí cizí stáří zdarma. Oprava:
# pickaxe na CELÝ aktuální řádek — jakákoli změna bajtu kdekoli v řádku je
# nový grant s vlastními hodinami, ne mutace starého.
REPO="$SANDBOX/r11"; build_repo "$REPO" evil   # M's diff-tree -c is exactly ["evil"]
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
# G1 must NOT be M's immediate child — if it were, G1^ == M exactly, and
# assertion 9's self-amnesty inequality check (sha != grant_parent) would
# reject it for that unrelated reason regardless of which lookup found it,
# masking whether THIS fix (full-line vs substring pickaxe) is what's doing
# the work. An intervening commit E, exactly like assertion 7's fixture,
# keeps the two protections independently testable.
printf 'unrelated\n' > "$REPO/e11-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
# G1 is dated far in the FUTURE relative to M (9+ days) so it is properly
# aged on its own — this is what the OLD, vulnerable substring-only lookup
# would find and check. G2 (below) comes AFTER G1 in the commit graph but
# is deliberately given an EARLIER committer date, close to M's own —
# git does not enforce monotonic committer dates, and neither does this
# hook, so this is a legitimate (if adversarial) construction, not a test
# artifact. It is the only way to make G1-aged / G2-fresh coexist: if G2's
# date had to be >= G1's date, gap(M, G2) would always exceed gap(M, G1),
# and an unaged swap could never be constructed to test against an aged one.
printf '{"ts":"2026-03-10T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"dormant_gate_window","reason":"honest, ages normally"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-10T00:00:00Z' GIT_COMMITTER_DATE='2026-03-10T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G1 honest dormant_gate_window grant, 9+ days after M'
mark_commit "$REPO" '2026-03-10T00:00:00Z'
# G2 rewrites the SAME line to evil_merge_reviewed, only 3 HOURS after M
# (nowhere near AMNESTY_MIN_AGE_S) — with the diff_files claim set CORRECTLY
# ("evil", matching M's real diff-tree -c output). This is deliberate: it
# isolates the age-inheritance bug from the separate diff_files exact-match
# check (assertion 10) — a false diff_files claim would be rejected on its
# own merits regardless of this fix, proving nothing about age-inheritance
# specifically. With a TRUE claim, the only thing that can still block this
# swap is the grant commit being correctly identified as G2 (too fresh),
# not the stale, already-aged G1. 3 hours, not 30 minutes: a 30-minute gap
# coincidentally landed exactly on has_ledger_marker's own ±1800s window
# boundary and gave M a ledger marker by accident, unrelated to amnesty —
# caught only by tracing an unexpectedly-passing run; 3 hours clears that
# window with margin while staying far inside AMNESTY_MIN_AGE_S's 1-day bar.
printf '{"ts":"2026-03-01T21:00:00Z","type":"gate_amnesty","sha":"%s","category":"evil_merge_reviewed","diff_files":["evil"],"reason":"swapped, should NOT inherit G1'"'"'s age"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-01T21:00:00Z' GIT_COMMITTER_DATE='2026-03-01T21:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G2 swaps category (diff_files correct), backdated 3h after M'
mark_commit "$REPO" '2026-03-01T21:00:00Z'
run_hook "$HOOK_LIVE" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT"; then
    pass "the swapped entry is rejected — it does not inherit G1's already-elapsed age"
else
    fail "the swapped entry was accepted (rc=$RC) — the full-line pickaxe fix is not load-bearing"
    printf '%s\n' "$OUT"
fi
printf '   MUTATION (grant lookup reverted to sha-substring only):\n'
HOOK_SHA_SUBSTRING="$SANDBOX/hook-sha-substring-amnesty"
sed 's|grant_commit="\$(_amnesty_grant_commit "\$line" "\$push_tip")"|grant_commit="$(_amnesty_grant_commit "\\"sha\\":\\"${sha}\\"" "$push_tip")"|' \
    "$HOOK_LIVE" > "$HOOK_SHA_SUBSTRING"
if ! grep -qF '_amnesty_grant_commit "\"sha\":\"${sha}\"" "$push_tip"' "$HOOK_SHA_SUBSTRING"; then
    printf '❌ sha-substring mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_SHA_SUBSTRING" 2>/dev/null; then
    printf '❌ sha-substring mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_SHA_SUBSTRING"
run_hook "$HOOK_SHA_SUBSTRING" "$REPO"; RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -eq 0 ]]; then
    pass "with the substring-only lookup, the swap is (wrongly) accepted — the full-line fix is load-bearing"
else
    fail "sha-substring mutation did not reproduce the vulnerability; assertion 11 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 12. a correctly-typed record with an OUT-OF-ENUM category grants NO amnesty ==\n'
# 🇨🇿 Section 8 pokrývá špatný "type" (gate_denied vs gate_amnesty). Tohle je
# jiná mez stejného výčtu: type je správně "gate_amnesty", ale category je
# vymyšlená ("made_up"), mimo _AMNESTY_KNOWN_CATEGORIES — uzavřený výčet musí
# takový záznam odmítnout, ne ho tiše přijmout jako neznámou-ale-důvěryhodnou
# kategorii.
REPO="$SANDBOX/r12"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf 'unrelated\n' > "$REPO/e12-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
printf '{"ts":"2026-03-10T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"made_up","reason":"out-of-enum category on purpose"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-10T00:00:00Z' GIT_COMMITTER_DATE='2026-03-10T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty to M with a bogus category'
mark_commit "$REPO" '2026-03-10T00:00:00Z'
run_hook "$HOOK_AMNESTY_ONLY" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT"; then
    pass "a correctly-typed record with an unrecognized category is rejected"
else
    fail "an out-of-enum category was accepted as amnesty (rc=$RC) — the closed enum is not enforced"
    printf '%s\n' "$OUT"
fi
printf '   MUTATION (category allowlist check removed):\n'
HOOK_NO_CATEGORY_CHECK="$SANDBOX/hook-no-category-check"
sed 's#^    evil_merge_reviewed|dormant_gate_window|rebase_orphaned) ;;$#    evil_merge_reviewed|dormant_gate_window|rebase_orphaned|made_up) ;;#' \
    "$HOOK_AMNESTY_ONLY" > "$HOOK_NO_CATEGORY_CHECK"
if ! grep -qF 'evil_merge_reviewed|dormant_gate_window|rebase_orphaned|made_up) ;;' "$HOOK_NO_CATEGORY_CHECK"; then
    printf '❌ category-check mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_NO_CATEGORY_CHECK" 2>/dev/null; then
    printf '❌ category-check mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_NO_CATEGORY_CHECK"
run_hook "$HOOK_NO_CATEGORY_CHECK" "$REPO"; RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -eq 0 ]]; then
    pass "without the closed-enum check, the bogus category is (wrongly) accepted — the check is load-bearing"
else
    fail "category-check mutation did not reproduce the gap; assertion 12 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 13. a fake category/diff_files pair hidden inside "reason" is NOT honored ==\n'
# 🇨🇿 Desáté kolo AI review gate (P1): dřívější sed extrakce
# (`.*"category":"..."` s greedy `.*`) by přijala POSLEDNÍ field-shaped
# podřetězec KDEKOLI v řádku — včetně jednoho schovaného ve volném textu
# "reason". Pro dormant_gate_window/rebase_orphaned je lidský review
# overrides.jsonl JEDINÁ kontrola; parser, co vidí jinou kategorii než
# recenzent, tuto kontrolu tiše obchází. Reálná JSON hodnota category je
# "dormant_gate_window" (co recenzent vidí a schválí); reason obsahuje
# uniklý, needosazený text vypadající jako druhé "category" pole tvrdící
# "evil_merge_reviewed". Se skutečným JSON parserem (jq) je to jen obsah
# stringu, ne konkurenční shoda.
REPO="$SANDBOX/r13"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf 'unrelated\n' > "$REPO/e13-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
python3 -c "
import json
entry = {
    'ts': '2026-03-10T00:00:00Z',
    'type': 'gate_amnesty',
    'sha': '$M',
    'category': 'dormant_gate_window',
    'reason': 'looks innocent but embeds \"category\":\"evil_merge_reviewed\",\"diff_files\":[\"nonexistent.txt\"] as literal text, not a real field',
}
print(json.dumps(entry, separators=(',', ':')))
" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-10T00:00:00Z' GIT_COMMITTER_DATE='2026-03-10T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants dormant_gate_window with an adversarial reason string'
mark_commit "$REPO" '2026-03-10T00:00:00Z'
run_hook "$HOOK_AMNESTY_ONLY" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 0 ]] && grep -q 'amnestied' <<< "$OUT"; then
    pass "the entry is granted as its TRUE declared category (dormant_gate_window), not the injected fake one"
else
    fail "the injected/adversarial reason string changed the outcome (rc=$RC) — real JSON parsing is not load-bearing"
    printf '%s\n' "$OUT"
fi
printf '   MUTATION (JSON validity gate removed, trusting any well-formed-looking line):\n'
HOOK_NO_JSON_GATE="$SANDBOX/hook-no-json-gate"
sed 's@^  jq -e \. >/dev/null 2>&1 <<< "\$line" || return 1$@  true DISABLED_JSON_VALIDITY_GATE@' \
    "$HOOK_AMNESTY_ONLY" > "$HOOK_NO_JSON_GATE"
if ! grep -qF 'true DISABLED_JSON_VALIDITY_GATE' "$HOOK_NO_JSON_GATE"; then
    printf '❌ JSON-gate mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_NO_JSON_GATE" 2>/dev/null; then
    printf '❌ JSON-gate mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_NO_JSON_GATE"
run_hook "$HOOK_NO_JSON_GATE" "$REPO"; RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
# Removing the upfront jq -e gate alone does not reintroduce the injection
# vulnerability by itself (the per-field jq extraction calls are still real
# JSON parses) — this mutation instead proves the gate is redundant-but-safe
# defense-in-depth against a line that isn't valid JSON at all (rather than
# a structurally valid line with adversarial string content, which the main
# assertion above already covers). A parse failure downstream still denies
# amnesty (jq's extraction returns empty on unparseable input), so this is
# expected to still correctly block — recorded as a defense-in-depth check,
# not a vulnerability reproduction.
if [[ "$RC_MUT" -eq "$RC" ]]; then
    pass "removing the upfront JSON-validity gate alone does not change the outcome — the per-field jq parses are the real defense, this gate is redundant-but-safe depth"
else
    fail "removing the upfront JSON-validity gate changed the outcome unexpectedly (rc=$RC_MUT vs baseline rc=$RC)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 14. gate_amnesty grants NOTHING when the pushed branch is protected ==\n'
# 🇨🇿 AI review gate (P0), 5. kolo: has_gate_amnesty() vůbec nekontrolovala,
# na jakou větev se pushuje — na rozdíl od zdokumentované AIAD-Override-*/
# AIAD_ALLOW_COMMIT_OVERRIDE=1 cesty (CLAUDE.md: "subject to protected-branch
# and forbidden-scope checks"), amnestie fungovala stejně na main/master/
# release/prod jako kdekoli jinde. Test staví PŘESNĚ tu samou fixture jako
# assertion 7 (M je čistě amnestovaný merge, jinak by ho `is_unmarkable_clean_
# merge` propustil samo o sobě a assertion by nic nedokazovala), ale pushuje
# ho jako `refs/heads/main` místo `refs/heads/topic` — jediný rozdíl mezi
# assertion 7 (projde) a touto (musí selhat) je jméno pushované větve.
REPO="$SANDBOX/r14"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D, so only the merge scope matters
printf 'unrelated\n' > "$REPO/e14-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"dormant_gate_window","reason":"regression fixture"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-03T00:00:00Z' GIT_COMMITTER_DATE='2026-03-03T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty to M'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
git -C "$REPO" update-ref refs/remotes/origin/main "$C"
# Push refs/heads/main (the local `topic` branch's tip, renamed on the wire —
# pre-push only reads the ref NAME from stdin, not the local branch's real
# name, so this is a faithful simulation of "pushing this content to main").
printf 'refs/heads/main %s refs/heads/main %s\n' \
    "$(git -C "$REPO" rev-parse topic)" "$(git -C "$REPO" rev-parse refs/remotes/origin/main)" \
    | (cd "$REPO" && "$HOOK_AMNESTY_ONLY" origin 'file:///dev/null/fake-remote.git') > "$OUTFILE" 2>&1
RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT"; then
    pass "amnesty is denied when the pushed branch is main — protected-branch check is live"
else
    fail "amnesty was granted on a push to main (rc=$RC) — protected-branch check is missing or broken"
    printf '%s\n' "$OUT"
fi
printf '   MUTATION (protected-branch check removed):\n'
HOOK_NO_BRANCH_CHECK="$SANDBOX/hook-no-branch-check"
sed 's|^is_amnesty_protected_branch() {$|is_amnesty_protected_branch() { return 1; } # DISABLED for protected-branch probe\nis_amnesty_protected_branch__unused() {|' \
    "$HOOK_AMNESTY_ONLY" > "$HOOK_NO_BRANCH_CHECK"
if ! grep -q '^is_amnesty_protected_branch() { return 1; }' "$HOOK_NO_BRANCH_CHECK"; then
    printf '❌ protected-branch mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_NO_BRANCH_CHECK" 2>/dev/null; then
    printf '❌ protected-branch mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_NO_BRANCH_CHECK"
printf 'refs/heads/main %s refs/heads/main %s\n' \
    "$(git -C "$REPO" rev-parse topic)" "$(git -C "$REPO" rev-parse refs/remotes/origin/main)" \
    | (cd "$REPO" && "$HOOK_NO_BRANCH_CHECK" origin 'file:///dev/null/fake-remote.git') > "$OUTFILE" 2>&1
RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -eq 0 ]]; then
    pass "without the protected-branch check, the same push to main is (wrongly) allowed — the check is load-bearing"
else
    fail "protected-branch mutation did not reproduce the vulnerability; assertion 14 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 15. evil_merge_reviewed record missing diff_files denies amnesty for that ONE commit — does not crash the whole hook ==\n'
# 🇨🇿 Šesté kolo AI review gate (P0), a proč tenhle test tvrdí méně, než
# nález samotný: reviewer tvrdil, že nechráněné přiřazení
# `claimed="$(_amnesty_diff_files_claim "$line")"` pod `set -Eeuo pipefail`
# shodí CELÝ skript, kdykoli záznamu evil_merge_reviewed chybí diff_files —
# a jako důkaz uvedl izolovanou reprodukci mimo kontext volání
# (`bash -c 'set -Eeuo pipefail; f(){ return 1; }; x="$(f)"; echo after'`).
# Ta reprodukce je sama o sobě správná, ale NEODPOVÍDÁ skutečnému volání:
# `has_gate_amnesty` (která k tomuto kódu vede) se volá VÝHRADNĚ jako
# `if has_gate_amnesty ...; then` — a bash vyjímá CELÝ tranzitivní řetězec
# volání testovaného v if/while/until z `errexit`, ne jen samotný vnější
# příkaz. Ověřeno přímou reprodukcí ve stejném tvaru (funkce volá funkci,
# vnější použita jako podmínka if):
#   bash -c 'set -Eeuo pipefail
#   f(){ return 1; }; g(){ local x; x="$(f)"; echo reached; return 0; }
#   if g; then echo true; fi'
# vytiskne "reached" i "true" — žádný pád. Proto tento test netvrdí, že
# `|| true` je "load-bearing" (empiricky NENÍ — mutace níže to dokazuje):
# tvrdí jen (a) že diff_files-less záznam je dnes čistě zamítnut (rc=16),
# a (b) že totéž platí i BEZ gardu, což je samo o sobě užitečná
# charakterizační regrese — pokud by budoucí refaktor volacího místa mimo
# if-podmínku tento bezpečný stav rozbil, tenhle test by to chytil. Kód
# gard přesto ponechává jako explicitní, čitelnou obranu do hloubky —
# spoléhat na tuhle if-podmínkovou výjimku je křehké a neintuitivní (ošálila
# i samotného AI reviewera).
REPO="$SANDBOX/r15"; build_repo "$REPO" evil   # M's diff-tree -c is exactly ["evil"]
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf 'unrelated\n' > "$REPO/e15-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
# Record deliberately OMITS diff_files entirely — the exact malformed-but-not-
# malicious shape the AI review finding described (e.g. a hand-authored entry
# that forgot the field), not a contrived attack payload.
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"evil_merge_reviewed","reason":"forgot diff_files"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-03T00:00:00Z' GIT_COMMITTER_DATE='2026-03-03T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty to M, diff_files omitted'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
run_hook "$HOOK_LIVE" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT"; then
    pass "diff_files-less record denies amnesty for M with a clean per-commit block (rc=16) — the hook does not crash"
else
    fail "diff_files-less record did not produce a clean per-commit block (rc=$RC)"; printf '%s\n' "$OUT"
fi
printf '   CHARACTERIZATION (set -e guard removed — NOT expected to reproduce a crash, see comment above):\n'
HOOK_UNGUARDED_CLAIM="$SANDBOX/hook-unguarded-claim"
sed 's@^    claimed="\$(_amnesty_diff_files_claim "\$line")" || true$@    claimed="$(_amnesty_diff_files_claim "$line")"@' \
    "$HOOK_LIVE" > "$HOOK_UNGUARDED_CLAIM"
if ! grep -qF 'claimed="$(_amnesty_diff_files_claim "$line")"' "$HOOK_UNGUARDED_CLAIM" \
    || grep -qF 'claimed="$(_amnesty_diff_files_claim "$line")" || true' "$HOOK_UNGUARDED_CLAIM"; then
    printf '❌ unguarded-assignment mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_UNGUARDED_CLAIM" 2>/dev/null; then
    printf '❌ unguarded-assignment mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_UNGUARDED_CLAIM"
run_hook "$HOOK_UNGUARDED_CLAIM" "$REPO"; RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
# Unlike every other MUTATION in this file, rc=16 here is the PASSING
# outcome, not a proof of vulnerability: this call site's if-condition
# exemption (see comment above) means the unguarded form is empirically
# just as safe as the guarded one TODAY. A crash (rc!=16) would mean either
# the exemption stopped holding (a bash-version or call-site change worth
# investigating) or this characterization itself has drifted from the real
# code shape.
if [[ "$RC_MUT" -eq 16 ]] && grep -q "$M" <<< "$OUT_MUT"; then
    pass "without the guard, this call site is EMPIRICALLY still just a clean rc=16 block (if-condition set -e exemption confirmed) — matches the corrected review reasoning in the code comment"
else
    fail "unguarded form did not produce the expected rc=16 — either the if-condition exemption no longer holds here (investigate before trusting the code comment) or this fixture drifted (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 16. gate_amnesty protected-branch check keys off the REMOTE (destination) branch, not local ==\n'
# 🇨🇿 Šesté kolo AI review gate (P1): kontrola `is_amnesty_protected_branch`
# dostávala `local_branch` — jméno VĚTVE, ZE KTERÉ se pushuje — místo
# `remote_branch`, jména větve NA REMOTU, kam push skutečně míří. Push s
# explicitním refspec přejmenováním (`git push origin nejaka-topic:main`)
# nastaví local_ref na "nejaka-topic" (neprotected jméno) a remote_ref na
# "main" (protected) — s local_branch tahle kontrola u takového pushe vůbec
# nezareagovala, čímž porazila přesně tu ochranu, kterou předchozí kolo (P0)
# přidalo. Assertion 14 to nechytila, protože její fixture nastavuje local i
# remote ref na stejné "main" (žádný rozdíl mezi nimi k odhalení).
REPO="$SANDBOX/r16"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf 'unrelated\n' > "$REPO/e16-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"dormant_gate_window","reason":"regression fixture"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-03T00:00:00Z' GIT_COMMITTER_DATE='2026-03-03T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty to M'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
git -C "$REPO" update-ref refs/remotes/origin/main "$C"
# RENAMED push: local branch is "topic" (an unprotected name), but the
# refspec lands it on refs/heads/main on the remote — exactly the shape a
# real `git push origin topic:main` produces. Only the DESTINATION matters
# for the protected-branch contract.
printf 'refs/heads/topic %s refs/heads/main %s\n' \
    "$(git -C "$REPO" rev-parse topic)" "$(git -C "$REPO" rev-parse refs/remotes/origin/main)" \
    | (cd "$REPO" && "$HOOK_AMNESTY_ONLY" origin 'file:///dev/null/fake-remote.git') > "$OUTFILE" 2>&1
RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT"; then
    pass "amnesty is denied on a renamed push landing on main — the remote (destination) branch is what's checked"
else
    fail "amnesty was granted on a renamed push to main (rc=$RC) — remote-branch check is missing or broken"
    printf '%s\n' "$OUT"
fi
printf '   MUTATION (protected-branch check reverted to local_branch):\n'
HOOK_LOCAL_BRANCH_CHECK="$SANDBOX/hook-local-branch-check"
sed 's@has_gate_amnesty "\$sha" "\$remote_branch"@has_gate_amnesty "$sha" "$local_branch"@' \
    "$HOOK_AMNESTY_ONLY" > "$HOOK_LOCAL_BRANCH_CHECK"
if ! grep -qF 'has_gate_amnesty "$sha" "$local_branch"' "$HOOK_LOCAL_BRANCH_CHECK"; then
    printf '❌ local_branch-revert mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_LOCAL_BRANCH_CHECK" 2>/dev/null; then
    printf '❌ local_branch-revert mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_LOCAL_BRANCH_CHECK"
printf 'refs/heads/topic %s refs/heads/main %s\n' \
    "$(git -C "$REPO" rev-parse topic)" "$(git -C "$REPO" rev-parse refs/remotes/origin/main)" \
    | (cd "$REPO" && "$HOOK_LOCAL_BRANCH_CHECK" origin 'file:///dev/null/fake-remote.git') > "$OUTFILE" 2>&1
RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -eq 0 ]]; then
    pass "with local_branch, the same renamed push to main is (wrongly) allowed — the remote_branch fix is load-bearing"
else
    fail "local_branch-revert mutation did not reproduce the vulnerability; assertion 16 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 17. a duplicate "sha" key cannot redirect amnesty to an unreviewed commit ==\n'
# 🇨🇿 Šesté kolo AI review gate (P0): `line` se vybírá přes
# `grep -F "\"sha\":\"${sha}\""` — neструктурované porovnání podřetězce nad
# syrovými byty — a nic potom nepotvrdilo, že PARSOVANÉ pole `.sha` téhož
# řádku se skutečně rovná `$sha`. JSON syntakticky povoluje duplicitní klíče:
# jeden záznam může nést DVA páry "sha" — první odpovídá $sha (splní grep a
# udělí reálnou amnestii cílovému commitu), druhý, jiný sha, umístěný tak,
# aby `.sha` přes jq (nebo člověk prohlížející soubor) viděl "nevinně"
# vyhlížející, už zkontrolovaný commit, zatímco category/reason popisuje
# TENTO jiný commit — ne skutečný $sha, kterému se amnestie uděluje.
REPO="$SANDBOX/r17"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf 'unrelated\n' > "$REPO/e17-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
# Malicious record: duplicate "sha" key. The FIRST occurrence equals M (so
# the grep -F candidate-line selector picks this line up); the SECOND
# equals D, an already-marked, unremarkable commit — what jq's last-key-wins
# (and a human skimming the file) would read as "the sha this entry is
# about", even though M is the commit actually being amnestied.
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"dormant_gate_window","reason":"honest grant for D, not M","sha":"%s"}\n' \
    "$M" "$D" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-03T00:00:00Z' GIT_COMMITTER_DATE='2026-03-03T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty, duplicate sha key injection'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
run_hook "$HOOK_AMNESTY_ONLY" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT"; then
    pass "duplicate-sha-key injection is rejected — M is still blocked, not redirected amnesty"
else
    fail "duplicate-sha-key injection granted amnesty to M (rc=$RC)"; printf '%s\n' "$OUT"
fi
printf '   MUTATION (structural sha validation removed, grep-only match trusted):\n'
HOOK_NO_SHA_CHECK="$SANDBOX/hook-no-sha-check"
sed '/^  local sha_key_count record_sha$/,/^  \[\[ "\$record_sha" == "\$sha" \]\] || return 1$/d' \
    "$HOOK_AMNESTY_ONLY" > "$HOOK_NO_SHA_CHECK"
if grep -qF 'local sha_key_count record_sha' "$HOOK_NO_SHA_CHECK"; then
    printf '❌ sha-check-removal mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_NO_SHA_CHECK" 2>/dev/null; then
    printf '❌ sha-check-removal mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_NO_SHA_CHECK"
run_hook "$HOOK_NO_SHA_CHECK" "$REPO"; RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -eq 0 ]]; then
    pass "without the structural sha check, the duplicate-key injection is (wrongly) accepted — the check is load-bearing"
else
    fail "sha-check-removal mutation did not reproduce the vulnerability; assertion 17 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 18. a duplicate "type" key cannot pass a gate_amnesty record whose effective type is something else ==\n'
# 🇨🇿 Osmé kolo AI review gate (P0), přímý sourozenec assertion 13 (kde stejný
# trik na category selhal) — jen tentokrát na poli "type", které vůbec
# nebylo strukturálně ověřováno. Obě kontroly `grep -qF
# "\"type\":\"gate_amnesty\""` (na celý soubor, pak na kandidátní řádek) jsou
# syrové porovnání podřetězce; nic po nich nepotvrdilo PARSOVANÉ pole
# `.type`.
#
# 🇨🇿 POZNÁMKA K PŘESNOSTI NÁLEZU: reviewer navrhoval konkrétní fixture —
# záznam se skutečným `.type` "note", kde text `"type":"gate_amnesty"` je
# schovaný uvnitř volného textu "reason". Ověřeno empiricky (stejná
# disciplína jako u kola 6/set -e): tahle KONKRÉTNÍ varianta ve skutečnosti
# NEFUNGUJE jako platný útok, pokud "reason" zůstane validním JSON stringem
# — vložení `"` dovnitř JSON stringové hodnoty MUSÍ být escapované jako
# `\"` (jinak je celý řádek syntakticky neplatný a `jq -e .` ho zahodí dřív,
# než na typ vůbec dojde), a escapovaná forma `\"type\":\"gate_amnesty\"`
# NEOBSAHUJE jako souvislý podřetězec neescapovaný `"type":"gate_amnesty"`,
# který kandidátní `grep -F` hledá (zpětné lomítko rozbíjí hranici před
# první a za poslední uvozovkou). Assertion 13 dokládá totéž pro "category"
# — i tam je výsledek "nemá to žádný efekt", ne "je to zablokováno mým
# novým kódem" — ze stejného důvodu. Skutečně dosažitelný tvar útoku na
# "type" je stejný jako u "sha"/"category": DUPLICITNÍ top-level klíč
# "type", ne text schovaný v "reason". Fixture níže proto testuje tenhle
# skutečný, ne domnělý, vektor.
REPO="$SANDBOX/r18"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf 'unrelated\n' > "$REPO/e18-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
# Duplicate "type" key: FIRST occurrence is a genuine, unescaped
# "type":"gate_amnesty" pair (satisfies the candidate-selection grep),
# SECOND is "type":"note" — the value jq's last-key-wins actually resolves
# to. Without structural validation, the grep-selected candidate is trusted
# wholesale; with it, the duplicate key is rejected outright regardless of
# which value would win.
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"dormant_gate_window","reason":"first key says amnesty, second says note","type":"note"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-03T00:00:00Z' GIT_COMMITTER_DATE='2026-03-03T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty, duplicate type key injection'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
run_hook "$HOOK_AMNESTY_ONLY" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT"; then
    pass "duplicate-type-key injection is rejected — M is still blocked regardless of which type would win"
else
    fail "duplicate-type-key injection granted amnesty to M (rc=$RC)"; printf '%s\n' "$OUT"
fi
printf '   MUTATION (structural type validation removed, grep-only match trusted):\n'
HOOK_NO_TYPE_CHECK="$SANDBOX/hook-no-type-check"
sed '/^  local type_key_count record_type$/,/^  \[\[ "\$record_type" == "gate_amnesty" \]\] || return 1$/d' \
    "$HOOK_AMNESTY_ONLY" > "$HOOK_NO_TYPE_CHECK"
if grep -qF 'local type_key_count record_type' "$HOOK_NO_TYPE_CHECK"; then
    printf '❌ type-check-removal mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_NO_TYPE_CHECK" 2>/dev/null; then
    printf '❌ type-check-removal mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_NO_TYPE_CHECK"
run_hook "$HOOK_NO_TYPE_CHECK" "$REPO"; RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -eq 0 ]]; then
    pass "without the structural type check, the fake marker in reason is (wrongly) honored — the check is load-bearing"
else
    fail "type-check-removal mutation did not reproduce the vulnerability; assertion 18 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 19. a duplicate "category" key cannot present a strong category while a weak one actually applies ==\n'
# 🇨🇿 Osmé kolo AI review gate (P1), sourozenec assertion 17 na poli
# "category". Duplicitní klíč: PRVNÍ výskyt "category" je evil_merge_reviewed
# se SPRÁVNÝM diff_files tvrzením (vypadá to mechanicky ověřeně), DRUHÝ,
# skutečně platný přes jq last-key-wins, je dormant_gate_window -- kategorie,
# která podle vlastního návrhu tohoto souboru nevyžaduje ŽÁDNÉ mechanické
# ověření, jen důvěru v text "reason". Bez ochrany by tak útočník mohl
# předstírat silně ověřenou kategorii, zatímco fakticky platí ta nejslabší.
REPO="$SANDBOX/r19"; build_repo "$REPO" evil   # M's diff-tree -c is exactly ["evil"]
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf 'unrelated\n' > "$REPO/e19-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"evil_merge_reviewed","diff_files":["evil"],"reason":"looks mechanically verified via a TRUE diff_files claim","category":"dormant_gate_window"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-03T00:00:00Z' GIT_COMMITTER_DATE='2026-03-03T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty, duplicate category key injection'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
run_hook "$HOOK_LIVE" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT"; then
    pass "duplicate-category-key injection is rejected — M is still blocked regardless of which category would win"
else
    fail "duplicate-category-key injection granted amnesty to M (rc=$RC)"; printf '%s\n' "$OUT"
fi
printf '   MUTATION (category duplicate-key check removed, ***REMOVED*** kept as harmless dead code):\n'
HOOK_NO_CAT_DUP_CHECK="$SANDBOX/hook-no-cat-dup-check"
sed '/^  \[\[ "\${category_key_count:-0}" -eq 1 \]\] || return 1$/d' \
    "$HOOK_LIVE" > "$HOOK_NO_CAT_DUP_CHECK"
if grep -qF '[[ "${category_key_count:-0}" -eq 1 ]] || return 1' "$HOOK_NO_CAT_DUP_CHECK"; then
    printf '❌ category-dup-check-removal mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_NO_CAT_DUP_CHECK" 2>/dev/null; then
    printf '❌ category-dup-check-removal mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_NO_CAT_DUP_CHECK"
run_hook "$HOOK_NO_CAT_DUP_CHECK" "$REPO"; RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -eq 0 ]]; then
    pass "without the category duplicate-key check, the weak category wins via last-key-wins and is (wrongly) accepted — the check is load-bearing"
else
    fail "category-dup-check-removal mutation did not reproduce the vulnerability; assertion 19 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 20. a duplicate "diff_files" key cannot present a misleading claim while the real one is what actually verifies ==\n'
# 🇨🇿 Systematický audit celého schématu overrides.jsonl (branch, category,
# diff_files, hostname, reason, ref, sha, ts, type, user), navržený watchdog
# session poté, co si všimla vzorce napříč koly 3/4/7/8: stejná třída chyby
# (nestrukturovaný substring-match namísto strukturálního jq ověření a/nebo
# chybějící duplicate-key obrana) byla opravena postupně pole po poli, místo
# jedním průchodem. Výsledek auditu — zdokumentováno, ne jen odhad:
#   - sha, type, category: strukturální jq shoda + duplicate-key guard (kola
#     7-8, výše).
#   - diff_files: mělo strukturální jq extrakci (kolo 2) a EXAKTNÍ shodu
#     proti reálnému `git diff-tree -c`, ale ŽÁDNÝ duplicate-key guard —
#     stejná mezera jako u sha/category před jejich opravou. Uzavřeno tímto
#     testem + odpovídající opravou v _amnesty_diff_files_claim().
#   - reason, branch, ref, user, hostname, ts: PROVĚŘENO, NEVYUŽITELNÉ —
#     žádné z těchto polí kód nikdy neparsuje ani nečte (`grep -n "jq -r
#     '\.\|jq -e"` přes celý soubor ukazuje jen .diff_files/.sha/.type/
#     .category), takže duplicitní klíč v kterémkoli z nich nemá na
#     rozhodovací logiku žádný mechanický vliv. Timestampová komparace v
#     jiné funkci (has_ledger_marker, řádek ~85) parsuje "ts" ze SAMOSTATNÉHO
#     souboru commit-gate-passed.jsonl (ledger), ne z overrides.jsonl, a je
#     mimo rozsah tohoto gate_amnesty mechanismu -- sdílí stejnou třídu chyby
#     (sed-based extrakce), ale to je samostatný nález pro ten druhý
#     mechanismus, ne pro amnestii.
#   - grant_parent: NENÍ pole schématu -- je to lokální bash proměnná v
#     _amnesty_predates_grant(), odvozená přes `git rev-parse
#     "${grant_commit}^"`, ne čtená z JSON.
# Kolo 9 by tedy mělo buď nenastat, nebo najít něco jiného než pátou instanci
# stejné chyby.
REPO="$SANDBOX/r20"; build_repo "$REPO" evil   # M's diff-tree -c is exactly ["evil"]
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf 'unrelated\n' > "$REPO/e20-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
# Duplicate "diff_files" key: FIRST occurrence is a misleading, plausible-
# looking claim a human reviewer might approve on sight; SECOND (the one
# jq's last-key-wins actually resolves to) is the array that TRULY matches
# M's real `git diff-tree -c` output. Without the guard, the mechanical
# exact-match check below would pass on the winning (real) value regardless
# — proving the guard closes a human-review-trust gap, not a mechanical one.
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"evil_merge_reviewed","diff_files":["totally-different-and-misleading.txt"],"reason":"first claim looks plausible, second is what actually verifies","diff_files":["evil"]}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-03T00:00:00Z' GIT_COMMITTER_DATE='2026-03-03T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty, duplicate diff_files key injection'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
run_hook "$HOOK_LIVE" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 16 ]] && grep -q "$M" <<< "$OUT"; then
    pass "duplicate-diff_files-key injection is rejected — M is still blocked even though the winning value would have verified"
else
    fail "duplicate-diff_files-key injection granted amnesty to M (rc=$RC)"; printf '%s\n' "$OUT"
fi
printf '   MUTATION (diff_files duplicate-key check removed, ***REMOVED*** kept as harmless dead code):\n'
HOOK_NO_DF_DUP_CHECK="$SANDBOX/hook-no-df-dup-check"
sed '/^  \[\[ "\${key_count:-0}" -eq 1 \]\] || return 1$/d' \
    "$HOOK_LIVE" > "$HOOK_NO_DF_DUP_CHECK"
if grep -qF '[[ "${key_count:-0}" -eq 1 ]] || return 1' "$HOOK_NO_DF_DUP_CHECK"; then
    printf '❌ diff_files-dup-check-removal mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_NO_DF_DUP_CHECK" 2>/dev/null; then
    printf '❌ diff_files-dup-check-removal mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_NO_DF_DUP_CHECK"
run_hook "$HOOK_NO_DF_DUP_CHECK" "$REPO"; RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -eq 0 ]]; then
    pass "without the diff_files duplicate-key check, the real (winning) value verifies and amnesty is (wrongly) granted — the check is load-bearing"
else
    fail "diff_files-dup-check-removal mutation did not reproduce the vulnerability; assertion 20 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 21. an unrelated, disconnected ref sharing this repository cannot supply a false grant commit ==\n'
# 🇨🇿 Zjištěno naživo proti REÁLNÉMU repozitáři, ne v sandboxu — žádný
# sandboxovaný test to nikdy nereprodukoval, protože čerstvý `git init`
# fixture nemá žádné cizí refy, se kterými by mohl kolidovat.
# `_amnesty_grant_commit` používala `git log --all -S<needle> --reverse |
# head -n1` — prohledávala VŠECHNY refy v CELÉM repozitáři, ne jen historii
# aktuální větve, a s `--reverse` (první shoda vyhrává) mohla vrátit commit
# z ÚPLNĚ NESOUVISEJÍCÍ větve, který náhodou nese STEJNÝ (byte-identický)
# text. Reálně se to stalo: lokální, nikdy nepushnutá `refs/heads/main` v
# tomto repozitáři (potvrzeno přes `git ls-remote origin refs/heads/main`,
# že se liší od skutečného originu) nesla vlastní kopii stejných 33
# gate_amnesty záznamů — trosky z dřívějšího, samostatně opraveného
# sandbox-escape bugu v tomto testovacím souboru (build_repo() přijímající
# prázdné `$1`). `--all --reverse` ji našel dřív než skutečný grant commit
# na `topic`, takže `_amnesty_predates_grant` počítala ancestor/age proti
# commitu bez jakéhokoli skutečného vztahu k ověřovanému sha — amnestie
# tiše selhala pro VŠECH 33 záznamů, i po jejich reálném commitnutí na
# správné větvi. Fixture níže reprodukuje přesně tenhle tvar kolize.
REPO="$SANDBOX/r21"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf 'unrelated\n' > "$REPO/e21-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"dormant_gate_window","reason":"regression fixture"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-03T00:00:00Z' GIT_COMMITTER_DATE='2026-03-03T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty to M'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
# Capture the EXACT committed line — the same needle _amnesty_grant_commit
# pickaxes on — so the disconnected branch below can carry a byte-identical
# copy, matching the real-world collision precisely.
GRANT_LINE="$(git -C "$REPO" show HEAD:.aiad/audit/overrides.jsonl | tail -n1)"
# A completely disconnected orphan branch (no shared history with topic at
# all, not even A), dated BEFORE G, carrying the identical line. `--all
# --reverse` would return this commit instead of the real G. Built entirely
# via plumbing (hash-object/mktree/commit-tree), NOT `git checkout`: D's, E's
# and G's `mark_commit` ledger entries live ONLY as uncommitted working-tree
# appends to .aiad/audit/commit-gate-passed.jsonl (mark_commit never `git
# add`s), so any checkout away from topic and back would silently wipe them
# — a real trap this fixture fell into on its first draft, caught only
# because assertion 21's positive case failed for an unrelated reason
# (G's own ledger marker vanishing) and turned out to be this, not the
# amnesty logic under test.
STRAY_BLOB="$(printf '%s\n' "$GRANT_LINE" | git -C "$REPO" hash-object -w --stdin)"
STRAY_AUDIT_TREE="$(printf '100644 blob %s\toverrides.jsonl\n' "$STRAY_BLOB" | git -C "$REPO" mktree)"
STRAY_AIAD_TREE="$(printf '040000 tree %s\taudit\n' "$STRAY_AUDIT_TREE" | git -C "$REPO" mktree)"
STRAY_ROOT_TREE="$(printf '040000 tree %s\t.aiad\n' "$STRAY_AIAD_TREE" | git -C "$REPO" mktree)"
STRAY_COMMIT="$(GIT_AUTHOR_DATE='2026-01-01T00:00:00Z' GIT_COMMITTER_DATE='2026-01-01T00:00:00Z' \
    git -C "$REPO" commit-tree "$STRAY_ROOT_TREE" -m 'stray disconnected branch carrying the same line')"
git -C "$REPO" branch stray-noise "$STRAY_COMMIT"
# HOOK_AMNESTY_ONLY, not HOOK_LIVE: M is a CLEAN merge in this fixture, so
# it would pass via is_unmarkable_clean_merge regardless of whether amnesty
# resolution is correct — exactly the trap section 7 documents. Disabling
# the clean-merge exemption forces amnesty to be the only thing that can
# save M, so this test actually exercises the code path it claims to.
run_hook "$HOOK_AMNESTY_ONLY" "$REPO"; RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 0 ]] && grep -q 'amnestied' <<< "$OUT"; then
    pass "amnesty still resolves correctly against the pushed sha's own history despite the disconnected ref colliding on content"
else
    fail "the disconnected ref's colliding content broke amnesty resolution (rc=$RC)"; printf '%s\n' "$OUT"
fi
printf '   MUTATION (grant lookup reverted to --all):\n'
HOOK_ALL_REFS="$SANDBOX/hook-all-refs"
sed 's/^  git log "\$push_tip" --format=/  git log --all --format=/' "$HOOK_AMNESTY_ONLY" > "$HOOK_ALL_REFS"
if ! grep -qF "  git log --all --format=" "$HOOK_ALL_REFS"; then
    printf '❌ --all-revert mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_ALL_REFS" 2>/dev/null; then
    printf '❌ --all-revert mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_ALL_REFS"
run_hook "$HOOK_ALL_REFS" "$REPO"; RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -ne 0 ]]; then
    pass "with --all, the disconnected ref's colliding content wins the race and amnesty wrongly fails — the push-tip-scoping fix is load-bearing"
else
    fail "--all-revert mutation did not reproduce the bug; assertion 21 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

printf '\n== 22. amnesty resolves correctly when the pushed branch is NOT the one currently checked out ==\n'
# 🇨🇿 Jedenácté kolo AI review gate (P1) — sourozenec problému z desátého
# kola, na opačné straně: desáté kolo opravilo `--all` (příliš široké,
# koliduje s cizími refy) na `HEAD` (příliš úzké — předpokládá, že
# pushovaná větev JE ta checked-out). Hlavní smyčka tohoto souboru je ale
# výslovně navržená podporovat push větve, která checked-out NENÍ (`git
# push origin some-topic:main` spuštěný odkudkoli — viz `$local_sha` ve
# smyčce čtení stdin a oprava remote_branch vs local_branch z kola 7).
# `HEAD` na tenhle tvar tiše přestane fungovat a tiše zablokuje legitimní,
# správně commitnutou amnestii. Jediná hodnota, která je vždy správná bez
# ohledu na to, co je checked-out, je skutečné sha pushované větve —
# provlečeno teď jako `push_tip` z volajícího `has_gate_amnesty`.
REPO="$SANDBOX/r22"; build_repo "$REPO" clean
mark_commit "$REPO" '2026-03-01T12:00:00Z'   # marks D
printf 'unrelated\n' > "$REPO/e22-file"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-02T00:00:00Z' GIT_COMMITTER_DATE='2026-03-02T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'E intervening commit'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
printf '{"ts":"2026-08-14T00:00:00Z","type":"gate_amnesty","sha":"%s","category":"dormant_gate_window","reason":"regression fixture"}\n' \
    "$M" > "$REPO/.aiad/audit/overrides.jsonl"
git -C "$REPO" add -A
GIT_AUTHOR_DATE='2026-03-03T00:00:00Z' GIT_COMMITTER_DATE='2026-03-03T00:00:00Z' \
    git -C "$REPO" commit -q --no-verify -m 'G grants amnesty to M'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
TOPIC_SHA="$(git -C "$REPO" rev-parse topic)"
TOPIC_REMOTE_SHA="$(git -C "$REPO" rev-parse refs/remotes/origin/topic)"
# Switch the checked-out branch away from topic (to main) BEFORE invoking
# the hook — the exact shape `git push origin topic:topic` run from
# anywhere else produces. `git checkout` restores main's own (older, pre-D/
# E/G) working-tree content: this used to ALSO silently delete
# .aiad/audit/overrides.jsonl from disk (main's tree never carried it),
# which has_gate_amnesty now reads via `git show $push_tip:...` instead of
# the working tree specifically to make this checkout-independent — that
# half of the bug is what this assertion is actually testing. The ledger
# (commit-gate-passed.jsonl) is a DIFFERENT, deliberately host/session-local
# file (has_ledger_marker's own design), so its mark_commit appends are
# still working-tree-only and still get wiped by this checkout; re-applying
# them here keeps assertion 22 isolated to the grant-commit/overrides
# lookup, not an unrelated ledger-loss artifact. `-f`: mark_commit's
# uncommitted appends to the ledger are a local modification of a file
# tracked with different content on main, which a plain `checkout` refuses
# to silently discard — exactly the modification this fixture intends to
# leave behind, so force past it.
git -C "$REPO" checkout -q -f main
mark_commit "$REPO" '2026-03-01T12:00:00Z'
mark_commit "$REPO" '2026-03-02T00:00:00Z'
mark_commit "$REPO" '2026-03-03T00:00:00Z'
printf 'refs/heads/topic %s refs/heads/topic %s\n' "$TOPIC_SHA" "$TOPIC_REMOTE_SHA" \
    | (cd "$REPO" && "$HOOK_AMNESTY_ONLY" origin 'file:///dev/null/fake-remote.git') > "$OUTFILE" 2>&1
RC=$?; OUT="$(cat "$OUTFILE")"
if [[ "$RC" -eq 0 ]] && grep -q 'amnestied' <<< "$OUT"; then
    pass "amnesty resolves correctly even though 'main', not 'topic', is checked out"
else
    fail "amnesty broke when the pushed branch wasn't checked out (rc=$RC)"; printf '%s\n' "$OUT"
fi
printf '   MUTATION (grant lookup reverted to bare HEAD):\n'
HOOK_BARE_HEAD="$SANDBOX/hook-bare-head"
sed 's/^  git log "\$push_tip" --format=/  git log HEAD --format=/' "$HOOK_AMNESTY_ONLY" > "$HOOK_BARE_HEAD"
if ! grep -qF '  git log HEAD --format=' "$HOOK_BARE_HEAD"; then
    printf '❌ bare-HEAD-revert mutation surgery did not apply — test would prove nothing\n'; exit 1
fi
if ! bash -n "$HOOK_BARE_HEAD" 2>/dev/null; then
    printf '❌ bare-HEAD-revert mutation fixture does not parse — test would prove nothing\n'; exit 1
fi
chmod +x "$HOOK_BARE_HEAD"
printf 'refs/heads/topic %s refs/heads/topic %s\n' "$TOPIC_SHA" "$TOPIC_REMOTE_SHA" \
    | (cd "$REPO" && "$HOOK_BARE_HEAD" origin 'file:///dev/null/fake-remote.git') > "$OUTFILE" 2>&1
RC_MUT=$?; OUT_MUT="$(cat "$OUTFILE")"
if [[ "$RC_MUT" -ne 0 ]]; then
    pass "with bare HEAD, pushing a non-checked-out branch wrongly fails to find the grant — the push-tip-scoping fix is load-bearing"
else
    fail "bare-HEAD-revert mutation did not reproduce the bug; assertion 22 proves nothing (rc=$RC_MUT)"
    printf '%s\n' "$OUT_MUT"
fi

# --------------------------------------------------------------------------
# Section 23 arrives from 592ea71c08 (GC-1). It was authored as section 7 on a
# branch that did not carry the amnesty suite; this branch already owns 7..22,
# so it is renumbered here. Renumbering is the ONLY change made during the
# merge — the assertions are byte-identical to the source branch.
# --------------------------------------------------------------------------
printf '\n== 23. GC-1: a commit-message trailer must NOT authorize a push ==\n'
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
needle = 'is_marker_bearing() {\n  local sha="$1"\n  has_exact_ledger_marker "$sha" && return 0\n  has_ledger_marker "$sha" && return 0\n'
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
    '  has_exact_ledger_marker "$sha" && return 0\n'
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
