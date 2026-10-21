#!/usr/bin/env bash
# Regression (#2132): `just validate-push-gate` is the one entry point for the
# push-gate shell suites, and a suite it does not list protects nothing.
# test/hooks/aiad_commit_gate_test.sh ran in no recipe (its T16 and T18 failed
# on origin/main), and `just validate-set-e-assignment` with its 13 suites ran
# in no hook, CI job or aggregate (#2109).
#
# What this pins, against a COPY of the live justfile in a sandbox:
#   W1  PUSH_GATE_RECIPES lists validate-aiad-commit-gate,
#       validate-set-e-assignment and validate-push-gate-wiring, and each is a
#       recipe that exists;
#   W2  the wiring guard at the top of validate-push-gate fails on a recipe
#       that runs a push-gate suite but is not listed, including one that runs
#       a test/hooks/*_test.sh suite, names the new entries when they are
#       dropped from the list, and ignores a suite named only in a comment;
#   W3  validate-set-e-assignment fails on a failing suite and on finding no
#       suite at all, and passes on a passing one;
#   W4  validate-push-gate runs every listed recipe and fails when the
#       set -e assignment suite fails: every other suite the listed recipes
#       call is a passing stub, so the verdict is attributable to that one.
# No mix, no network: every justfile run happens in a mktemp directory.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
JUSTFILE_SRC="$PROJECT_ROOT/justfile"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

if ! command -v just >/dev/null 2>&1; then
    echo "test_push_gate_wiring: just is required and was not found on PATH" >&2
    exit 1
fi

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

printf '\n🧷 validate-push-gate wiring (#2132)\n\n'

# The PUSH_GATE_RECIPES entries of a justfile, one per line.
listed_recipes() {
    awk '
        /^validate-push-gate:/ { in_recipe = 1; next }
        in_recipe && /^[^ \t]/ { exit }
        in_recipe && /PUSH_GATE_RECIPES=\(/ { in_list = 1; next }
        in_list && /^[ \t]*\)/ { exit }
        in_list { print $1 }
    ' "$1"
}

# Body of recipe $2 in justfile $1 (lines after the header, up to the next
# line that starts in column 0).
recipe_body() {
    awk -v head="$2:" '
        index($0, head) == 1 { on = 1; next }
        on && /^[^ \t]/ { exit }
        on { print }
    ' "$1"
}

# A sandbox holding a copy of the live justfile.
new_sandbox() {
    local d="$SANDBOX/$1"
    mkdir -p "$d/test/scripts" "$d/test/hooks" "$d/scripts"
    cp "$JUSTFILE_SRC" "$d/justfile"
    printf '%s' "$d"
}

run_just() { # <dir> <recipe> -> output in $OUT, status in $RC
    OUT="$(cd "$1" && just --justfile "$1/justfile" --working-directory "$1" "$2" 2>&1)"
    RC=$?
}

# Every script a listed recipe calls becomes a passing stub, so the aggregate
# runs in seconds and its verdict depends only on the planted set -e suite.
stub_listed_suites() { # <dir>
    local d="$1" r p
    while IFS= read -r r; do
        [[ -n "$r" ]] || continue
        while IFS= read -r p; do
            [[ -n "$p" ]] || continue
            mkdir -p "$d/$(dirname "$p")"
            printf '#!/usr/bin/env bash\nexit 0\n' > "$d/$p"
            chmod +x "$d/$p"
        done < <(recipe_body "$d/justfile" "$r" | grep -oE '(\./)?(test|scripts)/[A-Za-z0-9_./-]+\.sh' \
                 | grep -v '\*' | sed 's#^\./##' | sort -u)
    done <<< "$(listed_recipes "$d/justfile")"
    # validate-set-e-assignment globs its suites; it fails on finding none.
    printf '#!/usr/bin/env bash\nexit 0\n' > "$d/test/scripts/test_set_e_assignment_stub.sh"
}

# --------------------------------------------------------------------------
echo "── W1 the suites are listed ──"
LISTED="$(listed_recipes "$JUSTFILE_SRC")"
for r in validate-aiad-commit-gate validate-set-e-assignment validate-push-gate-wiring; do
    if grep -qx -- "$r" <<< "$LISTED"; then
        pass "W1 PUSH_GATE_RECIPES lists $r"
    else
        fail "W1 PUSH_GATE_RECIPES does not list $r"
    fi
done
missing_defs=""
while IFS= read -r r; do
    [[ -n "$r" ]] || continue
    grep -q "^$r:" "$JUSTFILE_SRC" || missing_defs="$missing_defs $r"
done <<< "$LISTED"
if [[ -n "$LISTED" && -z "$missing_defs" ]]; then
    pass "W1 every listed name is a recipe in the justfile ($(grep -c . <<< "$LISTED") listed)"
else
    fail "W1 listed but not defined:${missing_defs:- (no list parsed)}"
fi
if recipe_body "$JUSTFILE_SRC" validate-aiad-commit-gate | grep -q 'test/hooks/aiad_commit_gate_test.sh'; then
    pass "W1 validate-aiad-commit-gate runs test/hooks/aiad_commit_gate_test.sh"
else
    fail "W1 validate-aiad-commit-gate does not run test/hooks/aiad_commit_gate_test.sh"
fi

# --------------------------------------------------------------------------
echo "── W2 the wiring guard refuses an unlisted suite ──"
# The guard runs before any suite, so a planted unlisted recipe must stop
# validate-push-gate at once with its name.
for planted in 'test/scripts/test_pre_push_planted_unlisted.sh' 'test/hooks/planted_unlisted_test.sh'; do
    D="$(new_sandbox "guard-$(basename "$planted" .sh)")"
    printf '\nvalidate-planted-unlisted:\n    ./%s\n' "$planted" >> "$D/justfile"
    run_just "$D" validate-push-gate
    if [[ "$RC" -ne 0 ]] && grep -q 'not listed here: validate-planted-unlisted' <<< "$OUT"; then
        pass "W2 an unlisted recipe running $planted fails the aggregate by name"
    else
        fail "W2 an unlisted recipe running $planted was not refused (rc=$RC): $(tail -n 3 <<< "$OUT")"
    fi
done
# A suite named only in a comment runs nothing and must not count as wired.
D="$(new_sandbox guard-comment)"
stub_listed_suites "$D"
printf '\n# validate-commented-out used to run ./test/scripts/test_pre_push_commented.sh\nvalidate-commented-out:\n    @echo nothing\n' \
    >> "$D/justfile"
run_just "$D" validate-push-gate
if [[ "$RC" -eq 0 ]] && ! grep -q 'not listed here' <<< "$OUT"; then
    pass "W2 a suite named only in a comment does not count as wired"
else
    fail "W2 a commented suite tripped the guard (rc=$RC): $(grep -E 'not listed|suites,' <<< "$OUT" | tr '\n' ' ')"
fi
# Dropping the new entries from the list must trip the guard by name: the
# guard's regex covers the set -e and test/hooks suites, so they cannot be
# unlisted silently.
D="$(new_sandbox guard-unlisted-new)"
if grep -qx '      validate-aiad-commit-gate' "$D/justfile" && grep -qx '      validate-set-e-assignment' "$D/justfile"; then
    grep -vx -e '      validate-aiad-commit-gate' -e '      validate-set-e-assignment' "$D/justfile" > "$D/justfile.new"
    mv "$D/justfile.new" "$D/justfile"
    run_just "$D" validate-push-gate
    if [[ "$RC" -ne 0 ]] && grep -q 'not listed here:.*validate-aiad-commit-gate' <<< "$OUT" \
        && grep -q 'not listed here:.*validate-set-e-assignment' <<< "$OUT"; then
        pass "W2 unlisting validate-aiad-commit-gate and validate-set-e-assignment fails the guard by name"
    else
        fail "W2 unlisting the new suites went unnoticed (rc=$RC): $(tail -n 2 <<< "$OUT")"
    fi
else
    fail "W2 surgery: the list entries this row removes are not in the justfile"
fi

# --------------------------------------------------------------------------
echo "── W3 validate-set-e-assignment can fail ──"
D="$(new_sandbox sete-fail)"
printf '#!/usr/bin/env bash\necho planted failing suite\nexit 1\n' > "$D/test/scripts/test_set_e_assignment_planted.sh"
run_just "$D" validate-set-e-assignment
if [[ "$RC" -ne 0 ]] && grep -q '1 suites, 1 failed' <<< "$OUT"; then
    pass "W3 a failing suite fails the recipe (rc=$RC)"
else
    fail "W3 a failing suite did not fail the recipe (rc=$RC): $(tail -n 3 <<< "$OUT")"
fi
D="$(new_sandbox sete-none)"
run_just "$D" validate-set-e-assignment
if [[ "$RC" -ne 0 ]] && grep -q 'no test/scripts/test_set_e_assignment_\*.sh found' <<< "$OUT"; then
    pass "W3 finding no suite fails the recipe (rc=$RC)"
else
    fail "W3 finding no suite did not fail the recipe (rc=$RC): $(tail -n 3 <<< "$OUT")"
fi
D="$(new_sandbox sete-pass)"
printf '#!/usr/bin/env bash\nexit 0\n' > "$D/test/scripts/test_set_e_assignment_planted.sh"
run_just "$D" validate-set-e-assignment
if [[ "$RC" -eq 0 ]] && grep -q '1 suites, 0 failed' <<< "$OUT"; then
    pass "W3 positive control: a passing suite passes the recipe"
else
    fail "W3 positive control: a passing suite failed the recipe (rc=$RC): $(tail -n 3 <<< "$OUT")"
fi

# --------------------------------------------------------------------------
echo "── W4 validate-push-gate runs the listed suites and fails on one ──"
D="$(new_sandbox aggregate-fail)"
stub_listed_suites "$D"
printf '#!/usr/bin/env bash\necho planted failing suite\nexit 1\n' > "$D/test/scripts/test_set_e_assignment_planted.sh"
run_just "$D" validate-push-gate
N_LISTED="$(grep -c . <<< "$LISTED")"
if [[ "$RC" -ne 0 ]] && grep -q '^FAIL validate-set-e-assignment$' <<< "$OUT" \
    && grep -q "validate-push-gate: $N_LISTED suites, 1 failed" <<< "$OUT"; then
    pass "W4 a failing set -e assignment suite fails validate-push-gate, and only it"
else
    fail "W4 validate-push-gate did not fail on the set -e suite alone (rc=$RC): $(grep -E '^FAIL|suites,' <<< "$OUT" | tr '\n' ' ')"
fi
if grep -q '^PASS validate-aiad-commit-gate$' <<< "$OUT"; then
    pass "W4 validate-push-gate ran validate-aiad-commit-gate"
else
    fail "W4 validate-push-gate did not run validate-aiad-commit-gate"
fi
D="$(new_sandbox aggregate-pass)"
stub_listed_suites "$D"
printf '#!/usr/bin/env bash\nexit 0\n' > "$D/test/scripts/test_set_e_assignment_planted.sh"
run_just "$D" validate-push-gate
if [[ "$RC" -eq 0 ]] && grep -q "validate-push-gate: $N_LISTED suites, 0 failed" <<< "$OUT"; then
    pass "W4 positive control: with every suite passing, validate-push-gate passes"
else
    fail "W4 positive control failed (rc=$RC): $(grep -E '^FAIL|suites,' <<< "$OUT" | tr '\n' ' ')"
fi

printf '\npush gate wiring: %d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
