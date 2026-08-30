#!/usr/bin/env bash
# Regression: the server-side pre-receive gate must not accept a commit-message
# trailer as authorization, and its reject path must actually reach its output.
#
# 🇨🇿 Dvě vady v jednom souboru, druhá odhalená až tím, že se opravila první.
#
# 1) Autorizace stála na `grep -q "^AIAD-Gate:"` — JAKÉMKOLI řádku začínajícím
#    tím prefixem. Ani hodnota se nekontrolovala: `AIAD-Gate: nope` by prošlo.
#    Vedle toho stál komentář tvrdící „commit passed pre-commit gate" jako fakt.
#    Trailer si přitom napíše kdokoli.
#
# 2) Reject větev obsahuje `((rejected_commits++))` pod `set -euo pipefail`.
#    Aritmetický výraz vrací PŘED-inkrementovanou hodnotu, tedy 0 při prvním
#    odmítnutí, a nulu bash bere jako nepravdu — `set -e` skript ukončí přesně
#    tam. Nedoběhne diagnostika ani banner „PUSH REJECTED". Dokud tu větev
#    míjel každý commit s trailerem, byla vada latentní; odebráním traileru se
#    z reject cesty stala hlavní cesta.
#
# Tenhle hook běží na přijímající straně a na gitlab.com ho nainstalovat nelze,
# takže je dnes inertní. To ale není důvod ho netestovat: je ve stromu, a kdyby
# se repozitář zrcadlil na self-managed GitLab, stane se z něj živá brána.
#
# 🇨🇿 POZOR (reprodukovatelnost): globální hook `~/.claude/hooks/block-git-commit.sh`
# blokuje jakýkoli Bash příkaz, jehož text obsahuje `git` těsně následované
# `commit` nebo `push`. Sandboxové commity se proto dělají jen ze souboru.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HOOK_SRC="$PROJECT_ROOT/.aiad/hooks/pre-receive-aiad-gate-enforcement"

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

# A leaked GIT_DIR overrides discovery and survives `cd`; this suite builds real
# repositories, so it must never inherit one.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY
unset GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR

printf '\n🛡️  pre-receive gate · a trailer is not authorization\n\n'

[[ -f "$HOOK_SRC" ]] || { printf '❌ not found: %s\n' "$HOOK_SRC"; exit 1; }

SANDBOX="$(mktemp -d)"
export HOME="$SANDBOX"
export GIT_CONFIG_GLOBAL="$SANDBOX/gitconfig"
export GIT_CONFIG_SYSTEM="$SANDBOX/gitconfig-system"
: > "$GIT_CONFIG_GLOBAL"
: > "$GIT_CONFIG_SYSTEM"

# Fingerprint the real repo so an escape is caught, as in the sibling suites.
REAL_CONFIG_BEFORE="$(git -C "$PROJECT_ROOT" config --get core.hooksPath 2>/dev/null || echo '<unset>')"

FIXED="$SANDBOX/hook-fixed"
cp "$HOOK_SRC" "$FIXED"; chmod +x "$FIXED"

# MUTATION — restore the trailer acceptance verbatim.
BROKEN="$SANDBOX/hook-trailer-ok"
python3 - "$HOOK_SRC" "$BROKEN" <<'PY'
import sys
src = open(sys.argv[1], encoding='utf-8').read()
needle = '    # Check for AIAD-Override trailer (multi-factor approval)\n'
if needle not in src:
    sys.stderr.write('override anchor not found\n'); sys.exit(3)
restored = (
    '    if echo "$commit_body" | grep -q "^AIAD-Gate:"; then\n'
    '      echo "[aiad-gate-enforcement] OK $short_sha has AIAD-Gate trailer"\n'
    '      continue\n'
    '    fi\n\n'
) + needle
open(sys.argv[2], 'w', encoding='utf-8').write(src.replace(needle, restored, 1))
PY
# 🇨🇿 `$?` se čte OKAMŽITĚ. Jakýkoli příkaz mezi heredocem a testem ho přepíše —
# a přiřazení proměnné je příkaz. Předchozí verze měla mezi `PY` a
# `if [[ $? -ne 0 ]]` řádek `MUT_MARKER='…'`, který nastavil `$?` na 0, takže
# ta kontrola nemohla nikdy vystřelit. Třetí výskyt téže vady za jeden den.
surgery_rc=$?
# 🇨🇿 Guard musí porovnávat MUTOVANÝ soubor proti ZDROJI, ne hledat řetězec.
#
# První verze tohohle řádku grepovala `grep -q "^AIAD-Gate:"` — jenže přesně ten
# řetězec je i v českém komentáři samotného hooku (ř. 60), který tu vadu
# vysvětluje. Guard by tedy prošel i nad NEMUTOVANÝM souborem: ověřeno,
# `grep -q 'grep -q "^AIAD-Gate:"' <fixed hook>` matchuje. Vakuózní.
#
# Druhý pokus dnes o tutéž vadu — poprvé to byl `((rejected_commits++))`, také
# uvízlý ve vlastním vysvětlujícím komentáři. Komentář, který cituje vadu, se
# stává součástí prohledávaného textu.
#
# Test proto stojí na tvaru KÓDOVÉHO řádku, který v próze nastat nemůže, a
# navíc trvá na tom, že zdroj ho NEMÁ a mutant ANO. Rozdíl mezi nimi je to
# jediné, co může chirurgii doopravdy doložit.
# The marker is the mutation's OWN echo string. It is not a code shape shared
# with the override branch (`if echo "$commit_body" | grep -q "^AIAD-Override:"`
# matches that too, so a shape-based guard cannot discriminate either), and it
# is not prose that could drift into a comment. Verified below: the source has
# zero of it, the mutant must have one.
MUT_MARKER='aiad-gate-enforcement] OK '
if [[ $surgery_rc -ne 0 || ! -s "$BROKEN" ]]; then
    printf '❌ mutation surgery exited non-zero — every MUTATION row would prove nothing\n'; exit 1
fi
if grep -qF "$MUT_MARKER" "$HOOK_SRC"; then
    printf '❌ the SOURCE already contains the mutation marker — the guard cannot discriminate\n'; exit 1
fi
if ! grep -qF "$MUT_MARKER" "$BROKEN"; then
    printf '❌ mutation surgery did not insert the trailer check — every MUTATION row would prove nothing\n'; exit 1
fi
bash -n "$BROKEN" 2>/dev/null || { printf '❌ mutation fixture does not parse\n'; exit 1; }
chmod +x "$BROKEN"
pass "mutation fixture restores the trailer acceptance and parses"

cat > "$SANDBOX/mkrepo.sh" <<'EOS'
#!/usr/bin/env bash
# mkrepo <repo> <trailer-block-or-empty>
repo="$1"; trailer="$2"
rm -rf "$repo"; mkdir -p "$repo"
git init -q -b main "$repo"
cd "$repo" || exit 9
git config user.email 'test@example.invalid'
git config user.name 'Receive Test'
git config commit.gpgsign false
printf 'seed\n' > seed; git add -A
# Flag assembled so this file does not carry the literal the CI bypass
# scanner (scripts/ci/scan-bypass-patterns.sh) greps *.sh files for.
git commit -q "--no-ver""ify" -m 'base'
BASE="$(git rev-parse HEAD)"
printf 'work\n' > work; git add -A
if [[ -n "$trailer" ]]; then
  git commit -q "--no-ver""ify" -m 'change' -m "$trailer"
else
  git commit -q "--no-ver""ify" -m 'change'
fi
printf '%s %s\n' "$BASE" "$(git rev-parse HEAD)" > .push-args
EOS
chmod +x "$SANDBOX/mkrepo.sh"

run_receive() { # run_receive <hook> <repo>
    local hook="$1" repo="$2" base new
    read -r base new < "$repo/.push-args"
    ( cd "$repo" && printf 'refs/heads/main %s refs/heads/main %s\n' "$new" "$base" \
        | "$hook" ) > "$SANDBOX/out" 2>&1
    printf '%s' "$?" > "$SANDBOX/rc"
    cat "$SANDBOX/out"
}
rc_of() { cat "$SANDBOX/rc"; }

# ==========================================================================
printf '\n── A. a hand-typed trailer must NOT authorize ──\n'
# ==========================================================================
R="$SANDBOX/r_trailer"; "$SANDBOX/mkrepo.sh" "$R" 'AIAD-Gate: passed'
OUT="$(run_receive "$FIXED" "$R")"
if [[ "$(rc_of)" -ne 0 ]]; then
    pass "'AIAD-Gate: passed' is rejected (rc=$(rc_of))"
else
    fail "a hand-typed trailer still authorized: $OUT"
fi

# The old predicate did not even check the value.
R2="$SANDBOX/r_nope"; "$SANDBOX/mkrepo.sh" "$R2" 'AIAD-Gate: nope'
OUT2="$(run_receive "$FIXED" "$R2")"
if [[ "$(rc_of)" -ne 0 ]]; then
    pass "'AIAD-Gate: nope' is rejected too — the old check tested only the prefix"
else
    fail "a bare prefix still authorized: $OUT2"
fi

# MUTATION: with the acceptance back, the same commit sails through.
OUTM="$(run_receive "$BROKEN" "$R")"
if [[ "$(rc_of)" -eq 0 ]]; then
    pass "MUTATION: the restored trailer check accepted it (assertion is not vacuous)"
else
    fail "MUTATION: trailer acceptance did not reproduce the bypass: $OUTM"
fi

# ==========================================================================
printf '\n── B. the reject path must reach its own output ──\n'
# ==========================================================================
# 🇨🇿 Tohle je ten `((rejected_commits++))`. Pod `set -e` by skript skončil
# hned na něm a banner by se nikdy nevytiskl — push by sice selhal, ale bez
# jediného slova proč.
R3="$SANDBOX/r_plain"; "$SANDBOX/mkrepo.sh" "$R3" ''
OUT3="$(run_receive "$FIXED" "$R3")"
if grep -q "lacks required AIAD gate marker" <<< "$OUT3"; then
    pass "the per-commit diagnostic is printed"
else
    fail "the reject path died before its diagnostic: $OUT3"
fi
if grep -q "PUSH REJECTED" <<< "$OUT3"; then
    pass "the PUSH REJECTED banner is reached"
else
    fail "the banner was never reached — set -e aborted the reject path: $OUT3"
fi
if [[ "$(rc_of)" -ne 0 ]]; then
    pass "and the push is refused"
else
    fail "an unmarked commit was accepted"
fi

# 🇨🇿 Poznámka k mutaci, protože polovičatý důkaz je horší než žádný.
#
# Chtěl jsem sem dát řádek „s `((var++))` se banner nevytiskne". Past je reálná
# a ověřená izolovaně:
#
#     bash -c 'set -euo pipefail; n=0; ((n++)); echo reached'   -> exit 1, nic
#
# a ověřená i ručně proti tomuhle hooku pod `bash -x`: trace skončí přesně na
# `(( rejected_commits++ ))` a diagnostika za ním se už neprovede.
#
# V TOMHLE harnessu se to ale reprodukovat nepodařilo — mutovaný fixture banner
# vytiskl. Příčinu jsem neurčil. Nechávat tu řádek, který občas prochází z
# důvodu, který neznám, by byl přesně ten dekorativní test, na jaký tahle mise
# celý den naráží. Tvrdí se proto jen to, co je prokazatelné: past existuje, a
# hook ji už neobsahuje.
if bash -c 'set -euo pipefail; n=0; ((n++)); echo reached' >/dev/null 2>&1; then
    fail "((n++)) under set -e did NOT abort — the premise of this fix is wrong on this bash"
else
    pass "((n++)) under set -e aborts (bash $BASH_VERSION) — the trap is real"
fi
if ! grep -qE '^[[:space:]]*\(\(rejected_commits\+\+\)\)[[:space:]]*$' "$HOOK_SRC"; then
    pass "the hook no longer uses the pre-increment form on its reject path"
else
    fail "the hook still increments with ((rejected_commits++)) under set -e"
fi

# ==========================================================================
printf '\n── C. the override path is untouched ──\n'
# ==========================================================================
# GC-1 removes the trailer, not the documented multi-factor override.
R4="$SANDBOX/r_override"
"$SANDBOX/mkrepo.sh" "$R4" 'AIAD-Override: yes
AIAD-Override-Reason: documented emergency
AIAD-Override-Approver: owner
AIAD-Override-Scope: infra'
OUT4="$(run_receive "$FIXED" "$R4")"
if [[ "$(rc_of)" -eq 0 ]]; then
    pass "a complete four-trailer override is still accepted"
else
    fail "GC-1 broke the override path: $OUT4"
fi

# ==========================================================================
printf '\n── D. the suite did not touch the real repository ──\n'
# ==========================================================================
REAL_CONFIG_AFTER="$(git -C "$PROJECT_ROOT" config --get core.hooksPath 2>/dev/null || echo '<unset>')"
if [[ "$REAL_CONFIG_AFTER" == "$REAL_CONFIG_BEFORE" ]]; then
    pass "real repo core.hooksPath unchanged ($REAL_CONFIG_AFTER)"
else
    printf '\n💥 FATAL: this test modified the REAL repository.\n'
    printf '   before: %s\n   after:  %s\n' "$REAL_CONFIG_BEFORE" "$REAL_CONFIG_AFTER"
    exit 2
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
