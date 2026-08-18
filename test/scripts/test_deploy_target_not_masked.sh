#!/usr/bin/env bash
# Regression: a deploy recipe must not print one target and ship to another.
#
# 🇨🇿 Co se stalo: `deploy-validate target="staging"` interpolovalo {{target}}
# do banneru, do obou volání `./scripts/validate-production.sh` i do závěrečné
# hlášky — ale samotný deploy měl natvrdo:
#
#     flyctl deploy --app prismatic-prod --strategy rolling
#
# `just deploy-validate staging` tedy na každém řádku napsalo "staging",
# nasadilo PRODUKCI a pak validovalo staging. Vada je tichá právě proto, že
# text souhlasí sám se sebou; jediné místo, kde se rozchází, je ten jeden
# neinterpolovaný řádek.
#
# Co tenhle test dělá: čte justfile jako TEXT. Nespouští `just`, `flyctl` ani
# `fly` — a neběží to na dobré slovo: stubby těch tří binárek jsou předřazeny
# na PATH a poslední tvrzení kontroluje, že je nikdo nezavolal.
#
# Invariant: pokud recept bere parametr `target`, vypisuje ho do banneru a
# obsahuje deploy příkaz, pak MUSÍ na target větvit (`case "{{target}}"`)
# nebo mít deploy řádek odvozený z targetu. Recept s literálním `--app` a bez
# jakéhokoli větvení je přesně ta vada, kvůli které tenhle soubor existuje.
#
# Každé tvrzení má MUTAČNÍ protějšek: stejná sonda proti kopii justfile
# s vráceným původním tělem receptu, která musí selhat. Test, který projde jen
# na opravěném souboru, nedokazuje nic.

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_ALTERNATE_OBJECT_DIRECTORIES 2>/dev/null || true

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

printf '\n🚢 deploy recipes · the target printed is the target deployed\n\n'

[[ -f "$JUSTFILE_SRC" ]] || {
    printf '❌ %s not found — this test is about that file\n' "$JUSTFILE_SRC"
    exit 1
}

SANDBOX="$(mktemp -d)"
FAKEBIN="$SANDBOX/fakebin"
mkdir -p "$FAKEBIN"
export DEPLOY_CALL_LOG="$SANDBOX/deploy-calls.log"
: > "$DEPLOY_CALL_LOG"

# 🇨🇿 Stub, ne komentář: tvrzení "tenhle test nikdy nenasazuje" má být měřené.
for tool in flyctl fly just; do
    cat > "$FAKEBIN/$tool" <<EOSTUB
#!/usr/bin/env bash
printf '%s %s\n' "$tool" "\$*" >> "\$DEPLOY_CALL_LOG"
exit 97
EOSTUB
    chmod +x "$FAKEBIN/$tool"
done
export PATH="$FAKEBIN:$PATH"

# ==========================================================================
# justfile text probes
# ==========================================================================

# Body of a recipe: every line after its header, up to the next column-0
# non-blank line. Blank lines stay inside the body.
recipe_body() {
    awk -v want="$2" '
        /^[A-Za-z_][A-Za-z0-9_.@-]*([ \t][^:]*)?:/ {
            name = $0; sub(/[ \t:].*$/, "", name)
            inrec = (name == want) ? 1 : 0
            next
        }
        /^[^ \t]/ { inrec = 0 }
        inrec { print }
    ' "$1"
}

recipe_header() {
    awk -v want="$2" '
        /^[A-Za-z_][A-Za-z0-9_.@-]*([ \t][^:]*)?:/ {
            name = $0; sub(/[ \t:].*$/, "", name)
            if (name == want) { print; exit }
        }
    ' "$1"
}

# The family this invariant covers: every recipe whose NAME mentions deploy,
# plus every recipe whose BODY runs a deploy command.
#
# 🇨🇿 Ta druhá půlka není kosmetika. `production-recover` volá
# `flyctl deploy --app prismatic-prod` a v názvu slovo "deploy" nemá — výběr
# podle jména by ho minul, a přesně tak vzniká gate, který se dívá jinam, než
# kde se nasazuje.
deploy_recipe_names() {
    awk '
        /^[A-Za-z_][A-Za-z0-9_.@-]*([ \t][^:]*)?:/ {
            name = $0; sub(/[ \t:].*$/, "", name)
            cur = name
            # `validate-*` are doctrine gates by convention here, not deploys;
            # if one ever runs a deploy command the body rule below still takes it.
            if (name ~ /deploy/ && name !~ /^validate-/ && !seen[name]++) { order[++n] = name }
            next
        }
        /^[^ \t]/ { cur = "" }
        cur != "" && /(^|[ \t])(flyctl|fly)[ \t]+deploy([ \t]|$)/ {
            if (!seen[cur]++) order[++n] = cur
        }
        END { for (i = 1; i <= n; i++) print order[i] }
    ' "$1"
}

# Body of one arm of the `case "{{target}}"` dispatch, up to its `;;`.
case_arm_body() {
    recipe_body "$1" "$2" | awk -v arm="$3" '
        $0 ~ "^[[:space:]]*\"?" arm "\"?\\)[[:space:]]*$" { inarm = 1; next }
        inarm && /^[[:space:]]*;;[[:space:]]*$/ { inarm = 0 }
        inarm { print }
    '
}

TARGET_TOKEN='\{\{[[:space:]]*target[[:space:]]*\}\}'

# The scan. Prints one line per offending recipe; silence means clean.
scan_masked_targets() {
    local file="$1" name header body deploy_lines
    while IFS= read -r name; do
        [[ -n "$name" ]] || continue
        header="$(recipe_header "$file" "$name")"
        # Only recipes that actually accept a target can mask one.
        grep -qE "[[:space:]]target([=:[:space:]]|\$)" <<< "$header" || continue

        body="$(recipe_body "$file" "$name")"
        deploy_lines="$(grep -E '(^|[[:space:]])(flyctl|fly)[[:space:]]+deploy([[:space:]]|$)' <<< "$body")"
        [[ -n "$deploy_lines" ]] || continue

        # The banner claim: the recipe tells the operator where it is going.
        grep -E 'echo' <<< "$body" | grep -qE "$TARGET_TOKEN" || continue

        # Acceptable: the recipe branches on the target, so the literals in
        # each arm are target-selected (this is what `just deploy` does)...
        if grep -qE "(case|if|\[\[)[^\n]*$TARGET_TOKEN" <<< "$body"; then
            continue
        fi
        # ...or the deploy line itself is derived from the target.
        if grep -qE "\\\$|$TARGET_TOKEN" <<< "$deploy_lines"; then
            continue
        fi
        printf '%s\n' "$name"
    done < <(deploy_recipe_names "$file")
}

# ==========================================================================
printf '── A. the probes see the real file (a blind scan passes trivially) ──\n'
# ==========================================================================

DEPLOY_NAMES="$(deploy_recipe_names "$JUSTFILE_SRC")"
if [[ "$(grep -c . <<< "$DEPLOY_NAMES")" -ge 5 ]]; then
    pass "found $(grep -c . <<< "$DEPLOY_NAMES") deploy recipes: ${DEPLOY_NAMES//$'\n'/, }"
else
    fail "recipe enumeration found ${DEPLOY_NAMES:-nothing} — the parser is broken, not the file"
fi

if grep -qE 'flyctl[[:space:]]+deploy' <<< "$(recipe_body "$JUSTFILE_SRC" deploy-validate)"; then
    pass "deploy-validate body extracted and contains its deploy command"
else
    fail "deploy-validate body did not extract — every later assertion would be vacuous"
fi

# ==========================================================================
printf '\n── B. no deploy recipe prints one target and ships to another ──\n'
# ==========================================================================

MASKED="$(scan_masked_targets "$JUSTFILE_SRC")"
if [[ -z "$MASKED" ]]; then
    pass "no masked-target deploy recipe in justfile"
else
    fail "masked-target deploy recipes: ${MASKED//$'\n'/, }"
fi

# ==========================================================================
printf '\n── C. deploy-validate maps each target to its own app ──\n'
# ==========================================================================

STAGING_ARM="$(case_arm_body "$JUSTFILE_SRC" deploy-validate staging)"
PROD_ARM="$(case_arm_body "$JUSTFILE_SRC" deploy-validate production)"

if grep -q 'prismatic-staging' <<< "$STAGING_ARM"; then
    pass "staging target resolves to prismatic-staging"
else
    fail "staging arm never names prismatic-staging"
fi

# 🇨🇿 Tohle je ta původní vada vyjádřená jako tvrzení, ne jako popis.
if ! grep -q 'prismatic-prod' <<< "$STAGING_ARM"; then
    pass "staging target cannot reach prismatic-prod"
else
    fail "staging arm still names prismatic-prod"
fi

if grep -q 'prismatic-prod' <<< "$PROD_ARM"; then
    pass "production target resolves to prismatic-prod"
else
    fail "production arm never names prismatic-prod"
fi

# An unknown target must fail loudly, never fall through to a guessed app.
DV_BODY="$(recipe_body "$JUSTFILE_SRC" deploy-validate)"
if grep -A3 -E '^\s*\*\)' <<< "$DV_BODY" | grep -qE 'exit[[:space:]]+[1-9]'; then
    pass "unknown target is refused with a non-zero exit"
else
    fail "unknown target is not refused — a typo picks some app silently"
fi

# ==========================================================================
printf '\n── D. MUTATION: reinstate the hardcoded form; the probes must fail ──\n'
# ==========================================================================

# 🇨🇿 Historické tělo receptu, přesně jak stálo v justfile.
cat > "$SANDBOX/broken-recipe.txt" <<'EOBROKEN'
deploy-validate target="staging":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{PURPLE}}DEPLOY + VALIDATE PIPELINE ({{target}}){{NC}}"
    echo ""

    echo -e "{{BLUE}}Phase 1: Pre-deploy validation...{{NC}}"
    ./scripts/validate-production.sh pre --target={{target}}
    echo ""

    echo -e "{{BLUE}}Phase 2: Deploying to {{target}}...{{NC}}"
    flyctl deploy --app prismatic-prod --strategy rolling
    echo ""

    echo -e "{{BLUE}}Phase 3: Post-deploy validation...{{NC}}"
    sleep 15
    ./scripts/validate-production.sh post --target={{target}}
    echo ""

    echo -e "{{GREEN}}DEPLOY + VALIDATE COMPLETE ({{target}}){{NC}}"
EOBROKEN

MUTANT="$SANDBOX/justfile.mutant"
awk -v REPL="$SANDBOX/broken-recipe.txt" '
    BEGIN { while ((getline line < REPL) > 0) repl = repl line "\n"; close(REPL) }
    /^deploy-validate[ \t:]/ { inrec = 1; printf "%s", repl; next }
    inrec && /^[^ \t]/ { inrec = 0 }
    inrec { next }
    { print }
' "$JUSTFILE_SRC" > "$MUTANT"

if grep -qE '^\s*flyctl deploy --app prismatic-prod --strategy rolling$' "$MUTANT"; then
    pass "mutant carries the hardcoded deploy line"
else
    fail "mutant construction failed — the mutation row proves nothing"
fi

MUTANT_MASKED="$(scan_masked_targets "$MUTANT")"
if grep -qx 'deploy-validate' <<< "$MUTANT_MASKED"; then
    pass "scan FAILS on the mutant, naming deploy-validate"
else
    fail "scan passed the mutant — the invariant in B is unenforced"
fi

MUTANT_STAGING_ARM="$(case_arm_body "$MUTANT" deploy-validate staging)"
if ! grep -q 'prismatic-staging' <<< "$MUTANT_STAGING_ARM"; then
    pass "the staging→app mapping assertion FAILS on the mutant"
else
    fail "mutant still satisfied the staging mapping assertion"
fi

MUTANT_DV_BODY="$(recipe_body "$MUTANT" deploy-validate)"
if ! grep -A3 -E '^\s*\*\)' <<< "$MUTANT_DV_BODY" | grep -qE 'exit[[:space:]]+[1-9]'; then
    pass "the unknown-target refusal assertion FAILS on the mutant"
else
    fail "mutant still satisfied the refusal assertion"
fi

# 🇨🇿 Kontrola v opačném směru: mutace se nesmí dotknout ostatních receptů,
# jinak by "scan našel deploy-validate" mohlo být důsledkem rozbitého souboru.
if [[ "$(deploy_recipe_names "$MUTANT" | grep -c .)" == "$(grep -c . <<< "$DEPLOY_NAMES")" ]]; then
    pass "mutation is local — the other deploy recipes are untouched"
else
    fail "mutation disturbed the rest of the file"
fi

# ==========================================================================
printf '\n── E. this test never deployed anything ──\n'
# ==========================================================================

if [[ ! -s "$DEPLOY_CALL_LOG" ]]; then
    pass "flyctl/fly/just were on PATH as stubs and never invoked"
else
    fail "a deploy command ran: $(tr '\n' '; ' < "$DEPLOY_CALL_LOG")"
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
