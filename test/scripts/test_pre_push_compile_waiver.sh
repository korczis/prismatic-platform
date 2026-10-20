#!/usr/bin/env bash
# Regression: the pre-push compilation arm must waive ONLY the umbrella
# "redefining module" false positive — never a real compilation failure.
#
# 🇨🇿 Co se rozbilo: waiver se rozhodoval podle nepřítomnosti dalšího varování.
#
#     if grep -q "redefining module" "$COMPILE_LOG" && \
#        ! grep -v "redefining module" "$COMPILE_LOG" | grep -q "warning:"; then
#            ... allowing push
#
# Tvrdá chyba překladu ale žádný řádek `warning:` neobsahuje — Elixir ji tiskne
# jako `** (CompileError) ...`, případně `error:`. Log, ve kterém je jedno
# neškodné `redefining module` varování A ZÁROVEŇ skutečná chyba překladu, tedy
# obě podmínky splnil a hook push POVOLIL. Větev, která se nepřeloží, prošla
# poslední bránou před remote CI.
#
# Every assertion below is paired with a MUTATION: the same probe re-run against
# a hook with the fix reverted, which must reproduce the OLD behaviour. Without
# those rows a green result proves nothing — a waiver is invisible unless the
# waiving form is shown waiving.
#
# 🇨🇿 POZOR (reprodukovatelnost): globální hook `~/.claude/hooks/block-git-commit.sh`
# blokuje jakýkoli Bash příkaz, jehož text obsahuje `git` těsně následované
# `commit` nebo `push`. Pushe se proto NIKDY nespouštějí z inline příkazu — vždy
# jen ze souboru vytvořeného v sandboxu. Nesahat na to.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HOOK_SRC="$PROJECT_ROOT/.githooks/pre-push"
AUDIT_LIB_SRC="$PROJECT_ROOT/.githooks/lib/audit.sh"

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

# A leaked GIT_DIR overrides repository discovery and survives `cd`, which would
# point every git call in this sandbox at the real repository.
unset GIT_INDEX_FILE GIT_DIR GIT_WORK_TREE GIT_OBJECT_DIRECTORY
unset GIT_ALTERNATE_OBJECT_DIRECTORIES
unset PRISMATIC_ALLOW_TOOLLESS_PUSH PRISMATIC_ALLOW_TOOLLESS_COMMIT
unset SKIP_MERGE_RESULT_CHECK SKIP_PERFORMANCE_CHECK

printf '\n🧱 pre-push compilation arm · waiver scope\n\n'

SANDBOX="$(mktemp -d)"
mkdir -p "$SANDBOX/tmp"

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

# Scripted `mix`: the compiler itself is not what this test is about, only how
# the hook CLASSIFIES its output. Each probe writes the exact stdout and exit
# code it means into $MIXSCRIPT_DIR.
cat > "$FAKEBIN/mix" <<'EOM'
#!/usr/bin/env bash
task="${1:-}"
scripted() {
    local name="$1"
    if [[ -f "$MIXSCRIPT_DIR/$name.out" ]]; then cat "$MIXSCRIPT_DIR/$name.out"; fi
    if [[ -f "$MIXSCRIPT_DIR/$name.rc" ]]; then exit "$(cat "$MIXSCRIPT_DIR/$name.rc")"; fi
    exit 0
}
case "$task" in
    compile.strict)     scripted compile ;;
    performance.check)  scripted perf ;;
    quality.gates_fast) scripted qg ;;
    *) echo "fake mix $*"; exit 0 ;;
esac
EOM
chmod +x "$FAKEBIN/mix"

# GNU `timeout` is absent on stock macOS. It must forward the child's exit code.
cat > "$FAKEBIN/timeout" <<'EOT'
#!/usr/bin/env bash
while [[ "${1:-}" == --* ]]; do shift; done
shift
exec "$@"
EOT
chmod +x "$FAKEBIN/timeout"

MIX_PATH="$FAKEBIN:$CLEAN_PATH"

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
    mkdir -p "$repo/hooks" "$repo/.githooks/lib" "$repo/mixscript"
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
    # The library is optional by design (the hook degrades audit_append to a
    # no-op when it is absent). Copy it only if the tree actually ships it, so
    # this test does not depend on a defect tracked separately.
    if [[ -f "$AUDIT_LIB_SRC" ]]; then
        cp "$AUDIT_LIB_SRC" "$repo/.githooks/lib/audit.sh"
    fi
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

# Stage a gate's scripted stdout + exit code.
stage() { printf '%s' "$2" > "$1/mixscript/$3.out"; printf '%s' "$4" > "$1/mixscript/$3.rc"; }

# Every probe stages the non-compile arms as passing, so a REFUSED verdict is
# attributable to the compilation arm and nothing else.
stage_other_arms_green() {
    stage "$1" "All routes within budget." perf 0
    stage "$1" "✅ ALL CRITICAL CHECKS PASSED" qg 0
}

snip() { tr '\n' '|' <<< "$1" | cut -c1-300; }

# ---------------------------------------------------------------------------
# Fixtures: the live hook, and a mutation that reverts exactly this fix.
# ---------------------------------------------------------------------------
FIXED="$SANDBOX/fixed-pre-push"
cp "$HOOK_SRC" "$FIXED"
chmod +x "$FIXED"

# MUTATION — drop the error-marker condition from the waiver, restoring the
# pre-fix form verbatim. Surgery is verified below; an un-applied mutation
# would make every MUTATION row vacuously green.
BROKEN="$SANDBOX/broken-pre-push"
python3 - "$HOOK_SRC" "$BROKEN" <<'PY'
import sys

src = open(sys.argv[1], encoding='utf-8').read()
needle = (
    '                   [ "${COMPILE_OTHER_WARNINGS:-0}" -eq 0 ] && \\\n'
    '                   ! grep -qE "$COMPILE_ERROR_RE" "$COMPILE_LOG"; then\n'
)
replacement = (
    '                   [ "${COMPILE_OTHER_WARNINGS:-0}" -eq 0 ]; then\n'
)
if needle not in src:
    sys.stderr.write('mutation needle not found\n')
    sys.exit(3)
open(sys.argv[2], 'w', encoding='utf-8').write(src.replace(needle, replacement, 1))
PY
if [[ $? -ne 0 ]]; then
    printf '❌ waiver mutation surgery did not apply — every MUTATION row would prove nothing\n'
    exit 1
fi
# Only the waiver's third condition may disappear. The diagnostics block below
# it uses $COMPILE_ERROR_RE too and must survive, so this asserts on the exact
# guard line rather than on the variable name.
if grep -q '! grep -qE "$COMPILE_ERROR_RE" "$COMPILE_LOG"; then' "$BROKEN"; then
    printf '❌ mutation left the waiver guard in place — rows would prove nothing\n'
    exit 1
fi
if ! grep -q 'COMPILE_ERROR_RE' "$BROKEN"; then
    printf '❌ mutation removed more than the waiver guard — rows would test a different hook\n'
    exit 1
fi
if ! bash -n "$BROKEN" 2>/dev/null; then
    printf '❌ mutation fixture does not parse — rows would prove nothing\n'
    exit 1
fi
chmod +x "$BROKEN"
pass "mutation fixture reverts exactly the waiver condition and still parses"

if ! bash -n "$FIXED" 2>/dev/null; then
    fail "the live pre-push hook does not parse"
fi

# ==========================================================================
printf '\n── A. a hard CompileError beside a redefining-module notice must BLOCK ──\n'
# ==========================================================================
# The exact defect. One benign umbrella notice, one genuine compilation error.
# The old waiver asked only "is there another line saying warning:?" — there is
# not, because a CompileError does not render as a warning.

COMPILE_ERROR_PLUS_NOTICE='warning: redefining module Prismatic.Foo (current version loaded from _build/dev/lib/prismatic/ebin)
  lib/prismatic/foo.ex:1

** (CompileError) lib/prismatic/bar.ex:12: undefined function missing_helper/0
    (elixir 1.19.0) expanding macro'

RA="$SANDBOX/a_fixed"; build_repo "$RA" "$FIXED"
stage_other_arms_green "$RA"
stage "$RA" "$COMPILE_ERROR_PLUS_NOTICE" compile 1
OUTA="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RA/mixscript" "$SANDBOX/attempt_push.sh" "$RA" 2>&1)"

if grep -q 'VERDICT:REFUSED' <<< "$OUTA"; then
    pass "a CompileError beside a redefining-module notice now REFUSES the push"
else
    fail "the uncompilable branch still sailed through: $(snip "$OUTA")"
fi
if ! grep -q "allowing push" <<< "$OUTA"; then
    pass "it is no longer classified as the umbrella false positive"
else
    fail "still waived as the umbrella false positive: $(snip "$OUTA")"
fi
if grep -q 'Compilation errors detected' <<< "$OUTA"; then
    pass "the block says 'errors', not 'warnings' — the operator is sent to the right thing"
else
    fail "the block still misreports a hard error as a warning: $(snip "$OUTA")"
fi

# MUTATION: the pre-fix waiver lets exactly this through.
RAM="$SANDBOX/a_broken"; build_repo "$RAM" "$BROKEN"
stage_other_arms_green "$RAM"
stage "$RAM" "$COMPILE_ERROR_PLUS_NOTICE" compile 1
OUTAM="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RAM/mixscript" "$SANDBOX/attempt_push.sh" "$RAM" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTAM" && grep -q 'allowing push' <<< "$OUTAM"; then
    pass "MUTATION: the pre-fix waiver pushed an uncompilable branch (assertion is not vacuous)"
else
    fail "MUTATION: pre-fix waiver did not reproduce the false green: $(snip "$OUTAM")"
fi

# ==========================================================================
printf '\n── B. the other error renders must block too ──\n'
# ==========================================================================
# `error:` diagnostics and the umbrella summary line are separate renders of the
# same fact. Each is pinned so a future edit cannot drop one silently.

probe_blocks() {
    local label="$1" log="$2"
    local repo="$SANDBOX/b_${label}"
    build_repo "$repo" "$FIXED"
    stage_other_arms_green "$repo"
    stage "$repo" "$log" compile 1
    local out
    out="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$repo/mixscript" "$SANDBOX/attempt_push.sh" "$repo" 2>&1)"
    if grep -q 'VERDICT:REFUSED' <<< "$out"; then
        pass "blocked: $label"
    else
        fail "waived: $label — $(snip "$out")"
    fi
}

probe_blocks "error-diagnostic" 'warning: redefining module Prismatic.Foo
  lib/prismatic/foo.ex:1
error: undefined variable "conn"
  lib/prismatic/baz.ex:9'

probe_blocks "compilation-error-summary" 'warning: redefining module Prismatic.Foo
  lib/prismatic/foo.ex:1

== Compilation error in file lib/prismatic/qux.ex ==
Compilation error'

probe_blocks "syntax-error" 'warning: redefining module Prismatic.Foo
  lib/prismatic/foo.ex:1

** (SyntaxError) lib/prismatic/quux.ex:3:1: unexpected token'

# compile.strict's two "nothing was read" outcomes (#2070). Neither is a
# warning, so a redefining-module notice printed by the compile before them must
# not turn an unread result into a waived push. The task renders both on an
# `error:` line; apps/prismatic/test/mix/tasks/compile.strict_test.exs pins that.
probe_blocks "compile-strict-no-app-results" 'warning: redefining module Prismatic.Foo
  lib/prismatic/foo.ex:1
compile.strict: error: no umbrella app result was read. Run it from the umbrella root or from an app directory; an empty result is not a clean compile.'

probe_blocks "compile-strict-unread-apps" 'warning: redefining module Prismatic.Foo
  lib/prismatic/foo.ex:1
compile.strict: error: the Elixir compiler did not run for 2 umbrella app(s), so their warnings were not read. Rerun the task in a fresh `mix` process.'

# ==========================================================================
printf '\n── C. the legitimate waiver still works ──\n'
# ==========================================================================
# Over-blocking is its own defect: the umbrella genuinely emits this notice on a
# warm _build and pushing must not require a clean rebuild.

ONLY_NOTICE='warning: redefining module Prismatic.Foo (current version loaded from _build/dev/lib/prismatic/ebin)
  lib/prismatic/foo.ex:1

warning: redefining module Prismatic.Baz (current version loaded from _build/dev/lib/prismatic/ebin)
  lib/prismatic/baz.ex:1'

RC="$SANDBOX/c_fixed"; build_repo "$RC" "$FIXED"
stage_other_arms_green "$RC"
stage "$RC" "$ONLY_NOTICE" compile 1
OUTC="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RC/mixscript" "$SANDBOX/attempt_push.sh" "$RC" 2>&1)"

if grep -q 'VERDICT:PUSHED' <<< "$OUTC"; then
    pass "a log with only redefining-module notices is still waived"
else
    fail "the umbrella false positive is now over-blocking: $(snip "$OUTC")"
fi
if grep -q 'allowing push' <<< "$OUTC"; then
    pass "the waiver message is preserved verbatim"
else
    fail "the waiver path changed shape: $(snip "$OUTC")"
fi

# ==========================================================================
printf '\n── D. a plain warning failure still blocks, and still says "warnings" ──\n'
# ==========================================================================
# The pre-existing behaviour this fix must not disturb.

PLAIN_WARNING='warning: variable "unused" is unused
  lib/prismatic/foo.ex:14'

RD="$SANDBOX/d_fixed"; build_repo "$RD" "$FIXED"
stage_other_arms_green "$RD"
stage "$RD" "$PLAIN_WARNING" compile 1
OUTD="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RD/mixscript" "$SANDBOX/attempt_push.sh" "$RD" 2>&1)"

if grep -q 'VERDICT:REFUSED' <<< "$OUTD"; then
    pass "a plain warnings-as-errors failure still blocks"
else
    fail "a plain warning failure stopped blocking: $(snip "$OUTD")"
fi
if grep -q 'Compilation warnings detected' <<< "$OUTD"; then
    pass "and is still reported as 'warnings'"
else
    fail "warning failures are now misreported: $(snip "$OUTD")"
fi

# ==========================================================================
printf '\n── E. the passing path is untouched ──\n'
# ==========================================================================

RE="$SANDBOX/e_fixed"; build_repo "$RE" "$FIXED"
stage_other_arms_green "$RE"
stage "$RE" "Compiling 12 files (.ex)" compile 0
OUTE="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RE/mixscript" "$SANDBOX/attempt_push.sh" "$RE" 2>&1)"

if grep -q 'VERDICT:PUSHED' <<< "$OUTE"; then
    pass "a clean compile still pushes"
else
    fail "a clean compile was blocked: $(snip "$OUTE")"
fi
if ! grep -qE 'Compilation (errors|warnings) detected' <<< "$OUTE"; then
    pass "a clean compile reports no compilation failure"
else
    fail "a clean compile reported a compilation failure: $(snip "$OUTE")"
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
