#!/usr/bin/env bash
# Regression: .githooks/pre-push-ai-review must fail CLOSED on every non-PASS
# exit code from the reviewer.
#
# 🇨🇿 **Proč**: přímo nad `case $review_exit_code` stálo „every non-PASS exit code
# MUST block. No fail-open paths." — a hned pod tím byly dvě fail-open větve:
# `AI_REVIEW_ALLOW_CONFIG_ERROR=1` vrátilo 0 a push prošel bez review. Ta
# proměnná navíc nebyla nikde dokumentovaná: contract §5.4 vyjmenovává zastaralé
# bypassy (SKIP_AI_REVIEW, AI_REVIEW_BYPASS, EMERGENCY_PUSH, [skip-ai-review]) a
# schválenou cestu přes AIAD-Override-* trailery. Tahle ne byla ani v jednom
# seznamu — prostě tiše fungovala.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HOOK="$PROJECT_ROOT/.githooks/pre-push-ai-review"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

printf '\n🔒 pre-push AI review — fail-closed\n\n'

if [[ ! -f "$HOOK" ]]; then
  fail "hook not found at $HOOK"
  printf '\n  passed: %s   failed: %s\n\n' "$PASS" "$FAIL"
  exit 1
fi

# 1. The escape hatch is gone from the CODE. Comments may name it — explaining
# why it was removed is worth keeping — so only non-comment lines count.
if grep -v '^\s*#' "$HOOK" | grep -q 'AI_REVIEW_ALLOW_CONFIG_ERROR'; then
  printf '     %s\n' "$(grep -vn '^\s*#' "$HOOK" | grep 'AI_REVIEW_ALLOW_CONFIG_ERROR' | head -3)"
  fail "AI_REVIEW_ALLOW_CONFIG_ERROR still reachable — an undocumented fail-open remains"
else
  pass "AI_REVIEW_ALLOW_CONFIG_ERROR is gone from the code"
fi

# 2. No `return 0` anywhere in review_commit's non-zero branches.
#
# Extract the function body and check that the only `return 0` is the one under
# exit code 0. A fail-open reintroduced under any other code would add another.
body="$(awk '/^review_commit\(\)/,/^}/' "$HOOK")"
# Counting `return 0` is not the assertion — some are legitimate (the PASS
# branch, and the audited override in each non-PASS branch, each verified
# structurally below). What must not exist is an UNGUARDED success outside the
# PASS branch, which is what the deleted env var and the missing-reviewer path
# both were.
unguarded="$(printf '%s' "$body" | awk '
  /^[[:space:]]*#/            { next }
  /authorised_override/       { guarded = 1 }
  /^[[:space:]]*0\)/          { in_pass = 1 }
  /^[[:space:]]*;;[[:space:]]*$/ { guarded = 0; in_pass = 0 }
  /return 0/                  { if (!guarded && !in_pass) print NR": "$0 }
')"

if [[ -z "$unguarded" ]]; then
  pass "every success path is either the PASS branch or an audited override"
else
  printf '     %s\n' "$unguarded"
  fail "review_commit has a success path that is neither PASS nor an audited override"
fi

# 2b. A missing reviewer must block.
if printf '%s' "$body" | grep -A14 '! -x' | grep -q 'return 1'; then
  pass "a missing or non-executable reviewer blocks"
else
  fail "a missing reviewer does not block — deleting the script disables the gate"
fi

# 3. Both non-PASS branches end in `return 1`, checked structurally.
#
# An earlier version of this test grepped for the raw substring "3)" with a
# 4-line window. That matched the "(exit=3)" inside an error string a few lines
# below the real return, so the assertion passed for the wrong reason and would
# have kept passing if the case label itself had gone back to returning 0.
# awk walks from the case LABEL (anchored to start-of-line whitespace) to the
# `;;` that closes that branch, and the whole branch is inspected.
check_branch_blocks() {
  local label="$1" human="$2" branch
  branch="$(printf '%s' "$body" | awk -v lbl="$label" '
    $0 ~ "^[[:space:]]*" lbl "[[:space:]]*$" { inb = 1 }
    inb { print }
    inb && /^[[:space:]]*;;[[:space:]]*$/ { exit }
  ')"

  if [[ -z "$branch" ]]; then
    fail "no ${human} branch found — the case label is gone"
    return
  fi

  if printf '%s' "$branch" | grep -q 'return 1'; then
    pass "${human} branch blocks"
  else
    fail "${human} branch does not block"
  fi

  # The only permitted escape is the audited trailer path.
  if printf '%s' "$branch" | grep -q 'return 0'; then
    if printf '%s' "$branch" | grep -q 'authorised_override'; then
      pass "${human} branch's only success path is the audited override"
    else
      fail "${human} branch can return 0 without an audited override"
    fi
  fi
}

check_branch_blocks '3)' 'exit-3'
check_branch_blocks '\\*)' 'catch-all'

# 3b. The override is judged against the DESTINATION branch, not the local one.
#
# The policy defaults to `git rev-parse --abbrev-ref HEAD` when
# AIAD_OVERRIDE_BRANCH is unset, which names the locally checked-out branch.
# Publishing a feature branch onto refs/heads/main under a different local name
# would then be judged against the feature branch's name and skip the
# protected-branch rule entirely.
override_fn="$(awk '/^authorised_override\(\)/,/^}/' "$HOOK")"

if printf '%s' "$override_fn" | grep -q 'AIAD_OVERRIDE_BRANCH'; then
  pass "override passes a branch to the policy rather than letting it guess"
else
  fail "override does not set AIAD_OVERRIDE_BRANCH — protected-branch check reads the LOCAL branch"
fi

if printf '%s' "$override_fn" | grep -q 'remote_ref#refs/heads/'; then
  pass "the branch it passes is derived from the destination ref"
else
  fail "the branch passed to the policy is not derived from the push destination"
fi

# The destination has to reach the function at all.
if printf '%s' "$body" | grep -q 'authorised_override "\$commit_hash" "\$remote_ref"'; then
  pass "review_commit threads the destination ref into the override check"
else
  fail "review_commit does not pass the destination ref to authorised_override"
fi

if grep -q 'review_commit "\$commit" "\$remote_ref"' "$HOOK"; then
  pass "the push loop threads the destination ref into review_commit"
else
  fail "the push loop does not pass the destination ref to review_commit"
fi

# 3c. Counting must not abort the hook.
#
# `((var++))` returns exit status 1 when the expression evaluates to 0, and
# post-increment from 0 evaluates to 0 — so under `set -euo pipefail` the hook
# died at the FIRST commit it counted, before reviewing anything. This is the
# third place in the repository with the same defect (scripts/emergency/*.sh and
# the prismatic-dx plugin were the others).
if grep -qE '\(\([a-zA-Z_]+\+\+\)\)' "$HOOK"; then
  printf '     %s\n' "$(grep -nE '\(\([a-zA-Z_]+\+\+\)\)' "$HOOK" | head -3)"
  fail "bare ((var++)) present — aborts under set -e at the first count"
else
  pass "no bare ((var++)) increments"
fi

# 3d. A non-branch destination must not be handed to the policy as a "branch".
if printf '%s' "$override_fn" | grep -q 'refs/heads/\*'; then
  pass "non-branch refs are not passed off as branch names"
else
  fail "any ref is passed as a branch — a tag ref matches no protected pattern"
fi

# 4. The audited override is wired to the contract's validator, not re-invented.
if grep -q 'aiad-override-policy.sh' "$HOOK" && grep -q 'AIAD_ALLOW_COMMIT_OVERRIDE' "$HOOK"; then
  pass "override delegates to the contract's validator"
else
  fail "override does not delegate to scripts/hooks/aiad-override-policy.sh"
fi

# 4. The hook still parses.
if bash -n "$HOOK" 2>/dev/null; then
  pass "hook parses"
else
  fail "hook has a syntax error"
fi

# --- 5. BEHAVIOURAL: run the real function against stubs ----------------------
#
# Everything above reads the hook's source. That is how the first version of the
# destination-branch fix shipped broken: it *mentioned* AIAD_OVERRIDE_BRANCH, so
# every static assertion passed, while
# `${dest_branch:+AIAD_OVERRIDE_BRANCH=...}` expanded into an ordinary argument
# rather than an env assignment, and the variable never reached the policy.
#
# PROJECT_ROOT is readonly in the hook and derived from its own location, so the
# hook is copied into a sandbox whose scripts/hooks/ holds a recording stub.
SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

mkdir -p "$SANDBOX/.githooks" "$SANDBOX/scripts/hooks"
# Strip the `main "$@"` entrypoint: sourcing the hook otherwise runs it, and it
# exits on missing arguments before any function can be called.
sed 's/^main "\$@"$/: # entrypoint removed for sourcing/' "$HOOK" \
  > "$SANDBOX/.githooks/pre-push-ai-review"

mark="$SANDBOX/seen_branch"

cat > "$SANDBOX/scripts/hooks/aiad-override-policy.sh" <<STUB
#!/usr/bin/env bash
printf '%s\\n' "\${AIAD_OVERRIDE_BRANCH:-<UNSET>}" > "$mark"
exit 0
STUB
chmod +x "$SANDBOX/scripts/hooks/aiad-override-policy.sh"

# Positional args are set before sourcing: the hook validates $# at top level,
# not only inside main, and exits before defining anything otherwise.
AIAD_ALLOW_COMMIT_OVERRIDE=1 bash -c "
  set -- origin https://example.invalid/repo.git
  source '$SANDBOX/.githooks/pre-push-ai-review' >/dev/null 2>&1 || true
  authorised_override HEAD 'refs/heads/main' >/dev/null 2>&1 || true
" >/dev/null 2>&1

observed="$(cat "$mark" 2>/dev/null || true)"

case "$observed" in
  main)
    pass "the policy actually receives the destination branch (main)"
    ;;
  '<UNSET>')
    fail "AIAD_OVERRIDE_BRANCH never reached the policy — the assignment is not lexical"
    ;;
  '')
    fail "the policy was never invoked — override wiring is broken"
    ;;
  *)
    fail "policy saw the wrong branch: '$observed' (expected the push destination)"
    ;;
esac

printf '\n  passed: %s   failed: %s\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
