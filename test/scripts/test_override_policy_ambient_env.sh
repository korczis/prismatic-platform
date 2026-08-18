#!/usr/bin/env bash
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_ALTERNATE_OBJECT_DIRECTORIES 2>/dev/null || true
#
# test/scripts/test_override_policy_ambient_env.sh
#
# Regression suite for the ambient-environment authorization hole in
# scripts/hooks/aiad-override-policy.sh (P0, closed 2026-08-17).
#
# The hole: all three of the policy's authorization inputs were taken from
# ambient environment variables.
#
#   AIAD_OVERRIDE_TRAILERS_FROM     trailers read from ANY file the caller named
#   AIAD_OVERRIDE_BRANCH            REPLACED the detected branch, lifting §5.5
#   AIAD_FORBIDDEN_OVERRIDE_SCOPES  the forbidden set was itself caller-supplied
#
# Together they produced OVERRIDE_ACCEPTED, a gate_passed record, and skipped
# gates while the real commit message carried NO override trailers — an override
# with no artefact in `git log` for any reviewer or server-side hook to find.
#
# What this suite asserts:
#   R1  a commit with no override trailers cannot be authorized by pointing
#       AIAD_OVERRIDE_TRAILERS_FROM at a file that contains them
#   R2  AIAD_OVERRIDE_BRANCH cannot defeat the protected-branch rule
#   R3  AIAD_FORBIDDEN_OVERRIDE_SCOPES cannot shrink the forbidden list
#   R4  the real working repository is never classified as a fixture sandbox
#   P1  the legitimate .githooks/pre-push-ai-review shape still works
#   L*  the pre-existing fixture semantics (test/hooks/aiad_commit_gate_test.sh
#       T8-T12) still hold, replicated here rather than by executing that suite
#   M1-M3  MUTATION rows: each guard is reverted to its pre-fix behaviour in a
#       temp copy of the policy and the bypass is demonstrated, proving the
#       guard load-bearing rather than decorative
#
# Every fixture repository is created under mktemp. Nothing in this file writes
# to, or runs a mutating git command against, the working repository; the
# containment block at the end proves it.
#
# Exit code: 0 if all rows pass, 1 otherwise.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
POLICY="$REPO_ROOT/scripts/hooks/aiad-override-policy.sh"

# The shared repository whose integrity is asserted after the run. A fixture
# escaped and corrupted this repo on 2026-08-16; the check below is mandatory.
REAL_REPO="/Users/korczis/dev/prismatic-platform"

GIT=/usr/bin/git
[[ -x "$GIT" ]] || GIT="$(command -v git)"

if [[ -t 1 ]]; then
  RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; YELLOW=$'\033[1;33m'; NC=$'\033[0m'
else
  RED=''; GREEN=''; YELLOW=''; NC=''
fi

passed=0
failed=0
fail_log=()

pass() { passed=$((passed + 1)); printf '  %s✓%s %s\n' "$GREEN" "$NC" "$1"; }
fail() { failed=$((failed + 1)); fail_log+=("$1"); printf '  %s✗%s %s\n' "$RED" "$NC" "$1"; }
hdr()  { printf '\n%s%s%s\n' "$YELLOW" "$1" "$NC"; }

[[ -x "$POLICY" ]] || { printf '%sFATAL%s: policy not executable at %s\n' "$RED" "$NC" "$POLICY" >&2; exit 2; }

# ---------------------------------------------------------------------------
# Containment: read-only snapshot of the shared repository, taken BEFORE any
# fixture exists so a later escape cannot be mistaken for a pre-existing state.
# ---------------------------------------------------------------------------

# Read an ini key without invoking `git config` — this suite must not run a
# single mutating-capable git command against the shared repo.
read_ini() { # file section key
  [[ -f "$1" ]] || return 0
  awk -v want_sec="$2" -v want_key="$3" '
    /^[[:space:]]*\[/ { s = $0; gsub(/[][" \t]/, "", s); cur = tolower(s); next }
    {
      line = $0
      sub(/^[[:space:]]+/, "", line)
      if (line ~ /^[#;]/) next
      n = index(line, "=")
      if (n == 0) next
      k = substr(line, 1, n - 1); v = substr(line, n + 1)
      gsub(/[[:space:]]+$/, "", k); gsub(/^[[:space:]]+/, "", v); gsub(/[[:space:]]+$/, "", v)
      if (cur == tolower(want_sec) && tolower(k) == tolower(want_key)) print v
    }
  ' "$1"
}

sha_of() { [[ -f "$1" ]] && shasum -a 256 "$1" 2>/dev/null | awk '{print $1}' || printf 'ABSENT'; }

snapshot_real_repo() {
  local cfg="$REAL_REPO/.git/config"
  local gcfg="$HOME/.gitconfig"
  local email
  email="$(read_ini "$cfg" user email)"
  [[ -n "$email" ]] || email="$(read_ini "$gcfg" user email)"
  printf 'core.bare=%s\n'         "$(read_ini "$cfg" core bare)"
  printf 'core.hooksPath=%s\n'    "$(read_ini "$cfg" core hooksPath)"
  printf 'user.email=%s\n'        "$email"
  printf 'remote.origin.url=%s\n' "$(read_ini "$cfg" remoteorigin url)"
  printf 'is_bare=%s\n'           "$("$GIT" -C "$REAL_REPO" rev-parse --is-bare-repository 2>/dev/null || echo ERR)"
  printf 'refs/remotes/origin/topic=%s\n' \
    "$("$GIT" -C "$REAL_REPO" rev-parse --verify --quiet refs/remotes/origin/topic 2>/dev/null || echo ABSENT)"
  printf 'config_sha=%s\n'        "$(sha_of "$cfg")"
  printf 'gitconfig_sha=%s\n'     "$(sha_of "$gcfg")"
}

if [[ ! -d "$REAL_REPO/.git" ]]; then
  printf '%sFATAL%s: shared repo not found at %s — refusing to run without a containment baseline\n' \
    "$RED" "$NC" "$REAL_REPO" >&2
  exit 2
fi

SNAP_BEFORE="$(snapshot_real_repo)"

# ---------------------------------------------------------------------------
# Fixture helpers — mktemp only, with a hard guard before any git call
# ---------------------------------------------------------------------------

SANDBOXES=()
cleanup() {
  local d
  for d in "${SANDBOXES[@]:-}"; do
    [[ -n "$d" && -d "$d" ]] && assert_temp_path "$d" && rm -rf "$d"
  done
  return 0
}
trap cleanup EXIT

assert_temp_path() {
  local p="$1" real prefix tmp_real
  real="$(cd "$p" 2>/dev/null && pwd -P)" || return 1
  [[ -n "$real" ]] || return 1
  # Never anywhere near the shared repo or this worktree.
  case "$real" in
    "$REAL_REPO"|"$REAL_REPO"/*|"$REPO_ROOT"|"$REPO_ROOT"/*) return 1 ;;
  esac
  for prefix in "${TMPDIR:-}" /tmp /private/tmp /var/folders /private/var/folders; do
    [[ -n "$prefix" ]] || continue
    tmp_real="$(cd "$prefix" 2>/dev/null && pwd -P)" || continue
    [[ "$real" == "$tmp_real"/* ]] && return 0
  done
  return 1
}

# make_sandbox <name> <with_remote:0|1> [branch]
# Prints the work-tree path. Commits use plumbing so no `git commit`, no
# `git config`, and no `git checkout` is ever executed.
make_sandbox() {
  local name="$1" with_remote="$2" branch="${3:-main}"
  local root work
  root="$(mktemp -d -t "aiad-ovr-${name}.XXXXXX")"
  SANDBOXES+=("$root")
  assert_temp_path "$root" || { printf 'FATAL: sandbox %s is not under a temp dir\n' "$root" >&2; exit 2; }

  work="$root/work"
  mkdir -p "$work"
  (
    cd "$work"
    "$GIT" init -q -b main
    mkdir -p .aiad/audit
    printf 'hello\n' > a.txt
    "$GIT" add a.txt
    local tree commit
    tree="$("$GIT" write-tree)"
    commit="$(printf 'init\n' |
      GIT_AUTHOR_NAME=Tester GIT_AUTHOR_EMAIL=tester@example.invalid \
      GIT_COMMITTER_NAME=Tester GIT_COMMITTER_EMAIL=tester@example.invalid \
      "$GIT" commit-tree "$tree")"
    "$GIT" update-ref "refs/heads/$branch" "$commit"
    # symbolic-ref, not checkout: HEAD is repointed without touching the index.
    "$GIT" symbolic-ref HEAD "refs/heads/$branch"
  )

  if [[ "$with_remote" == "1" ]]; then
    # Written as plain text, not via `git remote add`. A configured remote is
    # half of what makes the policy treat a repo as real rather than a fixture.
    cat >> "$work/.git/config" <<'CFG'
[remote "origin"]
	url = /nonexistent/aiad-override-policy-test-remote.git
	fetch = +refs/heads/*:refs/remotes/origin/*
CFG
  fi

  printf '%s' "$work"
}

# add_commit <work> <message>  → prints the new sha, moves the current branch
add_commit() {
  local work="$1" msg="$2"
  (
    cd "$work"
    printf '%s\n' "$RANDOM$RANDOM" >> a.txt
    "$GIT" add a.txt
    local tree parent commit
    tree="$("$GIT" write-tree)"
    parent="$("$GIT" rev-parse HEAD 2>/dev/null || true)"
    commit="$(printf '%s\n' "$msg" |
      GIT_AUTHOR_NAME=Tester GIT_AUTHOR_EMAIL=tester@example.invalid \
      GIT_COMMITTER_NAME=Tester GIT_COMMITTER_EMAIL=tester@example.invalid \
      "$GIT" commit-tree "$tree" ${parent:+-p "$parent"})"
    "$GIT" update-ref HEAD "$commit"
    printf '%s' "$commit"
  )
}

VALID_TRAILERS_AI_REVIEW='AIAD-Override: INC-4242
AIAD-Override-Reason: documented incident reason exceeding min length
AIAD-Override-Approver: korczis <korczis@example.com>
AIAD-Override-Scope: ai-review'

VALID_TRAILERS_SEAL='AIAD-Override: INC-4242
AIAD-Override-Reason: documented incident reason exceeding min length
AIAD-Override-Approver: korczis <korczis@example.com>
AIAD-Override-Scope: seal'

# run_policy <work> <policy> [env assignments...] → sets RC and OUT
RC=0
OUT=""
run_policy() {
  local work="$1"; shift
  local policy="$1"; shift
  set +e
  OUT="$(cd "$work" && env "$@" "$policy" --context=pre-commit 2>&1)"
  RC=$?
  set -e
}

# ---------------------------------------------------------------------------
# R1 — a file cannot supply trailers the commit does not have
# ---------------------------------------------------------------------------

hdr "R: real-repository context (temp fixture WITH a configured remote)"

r1() {
  local work forged
  work="$(make_sandbox r1 1 feature/x)"
  printf 'fix: bug\n' > "$work/.git/COMMIT_EDITMSG"
  add_commit "$work" "fix: a commit whose message carries no override at all" >/dev/null

  forged="$(dirname "$work")/forged-trailers.txt"
  printf 'fix: forged\n\n%s\n' "$VALID_TRAILERS_AI_REVIEW" > "$forged"

  run_policy "$work" "$POLICY" \
    AIAD_ALLOW_COMMIT_OVERRIDE=1 \
    AIAD_OVERRIDE_TRAILERS_FROM="$forged"

  if [[ "$RC" -eq 15 ]] && grep -q 'AIAD_OVERRIDE_TRAILERS_FROM' <<< "$OUT"; then
    pass "R1: forged trailer file rejected (rc=15) and the variable is named in the failure"
  else
    fail "R1: expected rc=15 naming AIAD_OVERRIDE_TRAILERS_FROM; got rc=$RC out=<<$OUT>>"
  fi

  if [[ -s "$work/.aiad/audit/overrides.jsonl" ]]; then
    fail "R1: an override was written to the audit ledger despite rejection"
  else
    pass "R1: no override_accepted record written"
  fi
}

# ---------------------------------------------------------------------------
# P1 — the legitimate pre-push caller shape still works
# ---------------------------------------------------------------------------

p1() {
  local work sha msg
  work="$(make_sandbox p1 1 feature/x)"
  sha="$(add_commit "$work" "fix: real override

$VALID_TRAILERS_AI_REVIEW")"

  # Exactly what .githooks/pre-push-ai-review does: materialise the commit
  # object's own message into a temp file and hand the path to the policy.
  msg="$(dirname "$work")/msg.txt"
  (cd "$work" && "$GIT" log -1 --format=%B "$sha") > "$msg"

  run_policy "$work" "$POLICY" \
    AIAD_ALLOW_COMMIT_OVERRIDE=1 \
    AIAD_OVERRIDE_TRAILERS_FROM="$msg" \
    AIAD_OVERRIDE_BRANCH=feature/x

  if [[ "$RC" -eq 0 ]]; then
    pass "P1: pre-push-ai-review shape (commit-object message + destination branch) still accepted"
  else
    fail "P1: legitimate pre-push caller broken; expected rc=0, got rc=$RC out=<<$OUT>>"
  fi

  if grep -q "\"trailer_source\":\"commit:$sha\"" "$work/.aiad/audit/overrides.jsonl" 2>/dev/null; then
    pass "P1: audit record attributes the trailers to commit $(printf '%.12s' "$sha")"
  else
    fail "P1: audit record does not name the corroborating commit; ledger=<<$(cat "$work/.aiad/audit/overrides.jsonl" 2>/dev/null)>>"
  fi
}

# ---------------------------------------------------------------------------
# P2 — the scripts/hooks/aiad-commit-gate.sh production shape still works:
#      COMMIT_EDITMSG, no ambient variables at all, real repository.
# ---------------------------------------------------------------------------

p2() {
  local work
  work="$(make_sandbox p2 1 feature/x)"
  printf 'fix: thing\n\n%s\n' "$VALID_TRAILERS_AI_REVIEW" > "$work/.git/COMMIT_EDITMSG"

  run_policy "$work" "$POLICY" AIAD_ALLOW_COMMIT_OVERRIDE=1

  if [[ "$RC" -eq 0 ]] && grep -q '"trailer_source":"COMMIT_EDITMSG"' "$work/.aiad/audit/overrides.jsonl" 2>/dev/null; then
    pass "P2: commit-gate shape (COMMIT_EDITMSG, zero ambient vars) still accepted and audited"
  else
    fail "P2: commit-gate production path broken; expected rc=0, got rc=$RC out=<<$OUT>>"
  fi
}

# ---------------------------------------------------------------------------
# R2 — AIAD_OVERRIDE_BRANCH cannot defeat the protected-branch rule
# ---------------------------------------------------------------------------

r2() {
  local work
  work="$(make_sandbox r2 1 main)"
  printf 'fix: thing\n\n%s\n' "$VALID_TRAILERS_AI_REVIEW" > "$work/.git/COMMIT_EDITMSG"

  run_policy "$work" "$POLICY" \
    AIAD_ALLOW_COMMIT_OVERRIDE=1 \
    AIAD_OVERRIDE_BRANCH=feature/x

  if [[ "$RC" -eq 17 ]] && grep -q 'AIAD_OVERRIDE_BRANCH' <<< "$OUT"; then
    pass "R2: HEAD on protected 'main' + AIAD_OVERRIDE_BRANCH=feature/x → rc=17, variable named"
  else
    fail "R2: expected rc=17 naming AIAD_OVERRIDE_BRANCH; got rc=$RC out=<<$OUT>>"
  fi

  # The supplied branch must still be able to ADD protection (the pre-push
  # destination-branch case), otherwise the guard would have traded one hole
  # for another.
  local work2
  work2="$(make_sandbox r2b 1 feature/x)"
  printf 'fix: thing\n\n%s\n' "$VALID_TRAILERS_AI_REVIEW" > "$work2/.git/COMMIT_EDITMSG"
  run_policy "$work2" "$POLICY" \
    AIAD_ALLOW_COMMIT_OVERRIDE=1 \
    AIAD_OVERRIDE_BRANCH=main
  if [[ "$RC" -eq 17 ]]; then
    pass "R2b: unprotected HEAD + protected destination 'main' → still rc=17 (supplied branch adds protection)"
  else
    fail "R2b: expected rc=17 for protected destination; got rc=$RC out=<<$OUT>>"
  fi
}

# ---------------------------------------------------------------------------
# R3 — AIAD_FORBIDDEN_OVERRIDE_SCOPES cannot shrink the forbidden list
# ---------------------------------------------------------------------------

r3() {
  local work
  work="$(make_sandbox r3 1 feature/x)"
  printf 'fix: thing\n\n%s\n' "$VALID_TRAILERS_SEAL" > "$work/.git/COMMIT_EDITMSG"

  run_policy "$work" "$POLICY" \
    AIAD_ALLOW_COMMIT_OVERRIDE=1 \
    AIAD_FORBIDDEN_OVERRIDE_SCOPES="nothing-is-forbidden"

  if [[ "$RC" -eq 15 ]] && grep -q 'AIAD_FORBIDDEN_OVERRIDE_SCOPES' <<< "$OUT"; then
    pass "R3: shrunken forbidden set rejected (rc=15) and the variable is named"
  else
    fail "R3: expected rc=15 naming AIAD_FORBIDDEN_OVERRIDE_SCOPES; got rc=$RC out=<<$OUT>>"
  fi

  # And the built-in set is still enforced once the variable is gone.
  run_policy "$work" "$POLICY" AIAD_ALLOW_COMMIT_OVERRIDE=1
  if [[ "$RC" -eq 15 ]] && grep -q "forbidden-override set" <<< "$OUT"; then
    pass "R3b: scope 'seal' still rejected from the built-in forbidden set"
  else
    fail "R3b: expected rc=15 for scope seal; got rc=$RC out=<<$OUT>>"
  fi
}

# ---------------------------------------------------------------------------
# R4 — the real working repository is never a fixture sandbox
# ---------------------------------------------------------------------------

r4() {
  # Read-only probe: a non-existent trailer file. In real context the policy
  # rejects and names the variable; in fixture context it would take the path
  # verbatim and fail later with a different, variable-free message. Nothing is
  # written on either path.
  set +e
  local out rc
  out="$(cd "$REPO_ROOT" && env AIAD_ALLOW_COMMIT_OVERRIDE=1 \
    AIAD_OVERRIDE_TRAILERS_FROM=/nonexistent/aiad-override-forged \
    "$POLICY" --context=pre-commit 2>&1)"
  rc=$?
  set -e
  if [[ "$rc" -eq 15 ]] && grep -q 'AIAD_OVERRIDE_TRAILERS_FROM names' <<< "$out"; then
    pass "R4: the live worktree is classified as a real repository, not a fixture sandbox"
  else
    fail "R4: live worktree misclassified; rc=$rc out=<<$out>>"
  fi
}

# ---------------------------------------------------------------------------
# L — fixture semantics relied on by test/hooks/aiad_commit_gate_test.sh
# (temp dir + zero remotes). Replicated here; that suite is not executed.
# ---------------------------------------------------------------------------

legacy_fixture_rows() {
  hdr "L: fixture-context compatibility (temp fixture WITHOUT remotes — mirrors aiad_commit_gate_test.sh T8-T12)"

  local work
  # T8: env var, no trailers → 15
  work="$(make_sandbox l8 0 main)"
  printf 'fix: bug\n' > "$work/.git/COMMIT_EDITMSG"
  run_policy "$work" "$POLICY" AIAD_ALLOW_COMMIT_OVERRIDE=1
  [[ "$RC" -eq 15 ]] && pass "L/T8: no trailers → rc=15" || fail "L/T8: expected 15, got $RC"

  # T9: AIAD_OVERRIDE_BRANCH=main → 17
  work="$(make_sandbox l9 0 main)"
  printf 'fix: thing\n\n%s\n' "$VALID_TRAILERS_AI_REVIEW" > "$work/.git/COMMIT_EDITMSG"
  run_policy "$work" "$POLICY" AIAD_ALLOW_COMMIT_OVERRIDE=1 AIAD_OVERRIDE_BRANCH=main
  [[ "$RC" -eq 17 ]] && pass "L/T9: protected branch → rc=17" || fail "L/T9: expected 17, got $RC"

  # T10: AIAD_OVERRIDE_BRANCH=feature/x, scope seal → 15
  work="$(make_sandbox l10 0 main)"
  printf 'fix: thing\n\n%s\n' "$VALID_TRAILERS_SEAL" > "$work/.git/COMMIT_EDITMSG"
  run_policy "$work" "$POLICY" AIAD_ALLOW_COMMIT_OVERRIDE=1 AIAD_OVERRIDE_BRANCH=feature/x
  [[ "$RC" -eq 15 ]] && pass "L/T10: forbidden scope → rc=15" || fail "L/T10: expected 15, got $RC"

  # T11: AIAD_OVERRIDE_BRANCH=feature/x, scope ai-review → 0 + ledger
  work="$(make_sandbox l11 0 main)"
  printf 'fix: thing\n\n%s\n' "$VALID_TRAILERS_AI_REVIEW" > "$work/.git/COMMIT_EDITMSG"
  run_policy "$work" "$POLICY" AIAD_ALLOW_COMMIT_OVERRIDE=1 AIAD_OVERRIDE_BRANCH=feature/x
  if [[ "$RC" -eq 0 && -s "$work/.aiad/audit/overrides.jsonl" ]]; then
    pass "L/T11: valid fixture override accepted (rc=0) and ledger written"
  else
    fail "L/T11: expected rc=0 + ledger; got rc=$RC out=<<$OUT>>"
  fi

  # T12: short reason → 15
  work="$(make_sandbox l12 0 main)"
  cat > "$work/.git/COMMIT_EDITMSG" <<'EOF'
fix: thing

AIAD-Override: INC-1
AIAD-Override-Reason: too short
AIAD-Override-Approver: korczis <korczis@example.com>
AIAD-Override-Scope: ai-review
EOF
  run_policy "$work" "$POLICY" AIAD_ALLOW_COMMIT_OVERRIDE=1 AIAD_OVERRIDE_BRANCH=feature/x
  [[ "$RC" -eq 15 ]] && pass "L/T12: short reason → rc=15" || fail "L/T12: expected 15, got $RC"
}

# ---------------------------------------------------------------------------
# M — mutation rows. Each guard is reverted to its pre-fix behaviour in a temp
# copy of the policy and the bypass is demonstrated. A guard whose removal does
# not restore the bypass was never load-bearing.
# ---------------------------------------------------------------------------

# mutate <outfile> <needle> <replacement> [<needle2> <replacement2> ...]
# Uses literal bash substitution, not sed, so no regex escaping can silently
# turn a mutation into a no-op. Verifies the anchor exists and is unique.
mutate() {
  local out="$1"; shift
  local content
  content="$(cat "$POLICY")"
  while (( $# >= 2 )); do
    local needle="$1" repl="$2"; shift 2
    local n
    n="$(grep -c -F -- "$needle" "$POLICY" || true)"
    if [[ "$n" != "1" ]]; then
      printf 'FATAL: mutation anchor matched %s times (want 1): %s\n' "$n" "$needle" >&2
      return 1
    fi
    content="${content//"$needle"/"$repl"}"
  done
  printf '%s\n' "$content" > "$out"
  chmod +x "$out"
  if cmp -s "$POLICY" "$out"; then
    printf 'FATAL: mutation produced an identical file — the row would prove nothing\n' >&2
    return 1
  fi
  return 0
}

mutation_rows() {
  hdr "M: mutation rows — revert each guard, show the bypass returns"

  local mroot
  mroot="$(mktemp -d -t aiad-ovr-mutants.XXXXXX)"
  SANDBOXES+=("$mroot")

  # --- M1: AIAD_OVERRIDE_TRAILERS_FROM trusted verbatim (pre-fix behaviour) ---
  local m1="$mroot/policy-m1.sh"
  if mutate "$m1" \
      'if (( SANDBOX_CONTEXT == 1 )); then' \
      'if true; then'; then
    local work forged
    work="$(make_sandbox m1 1 feature/x)"
    printf 'fix: bug\n' > "$work/.git/COMMIT_EDITMSG"
    add_commit "$work" "fix: a commit whose message carries no override at all" >/dev/null
    forged="$(dirname "$work")/forged-trailers.txt"
    printf 'fix: forged\n\n%s\n' "$VALID_TRAILERS_AI_REVIEW" > "$forged"
    run_policy "$work" "$m1" \
      AIAD_ALLOW_COMMIT_OVERRIDE=1 AIAD_OVERRIDE_TRAILERS_FROM="$forged"
    if [[ "$RC" -eq 0 ]]; then
      pass "M1: guard removed → forged trailer file ACCEPTED (rc=0). Guard is load-bearing."
    else
      fail "M1: guard removed but bypass did not return (rc=$RC) — R1 may be passing for the wrong reason"
    fi
  else
    fail "M1: could not construct the mutant"
  fi

  # --- M2: AIAD_OVERRIDE_BRANCH replaces the derived branch (pre-fix) ---
  local m2="$mroot/policy-m2.sh"
  if mutate "$m2" \
      'if (( SANDBOX_CONTEXT == 1 )) && [[ -n "$supplied_branch" ]]; then' \
      'if [[ -n "$supplied_branch" ]]; then'; then
    local work
    work="$(make_sandbox m2 1 main)"
    printf 'fix: thing\n\n%s\n' "$VALID_TRAILERS_AI_REVIEW" > "$work/.git/COMMIT_EDITMSG"
    run_policy "$work" "$m2" \
      AIAD_ALLOW_COMMIT_OVERRIDE=1 AIAD_OVERRIDE_BRANCH=feature/x
    if [[ "$RC" -eq 0 ]]; then
      pass "M2: guard removed → override on protected 'main' ACCEPTED (rc=0). Guard is load-bearing."
    else
      fail "M2: guard removed but bypass did not return (rc=$RC) — R2 may be passing for the wrong reason"
    fi
  else
    fail "M2: could not construct the mutant"
  fi

  # --- M3: AIAD_FORBIDDEN_OVERRIDE_SCOPES honoured verbatim (pre-fix) ---
  local m3="$mroot/policy-m3.sh"
  if mutate "$m3" \
      'if [[ -n "${AIAD_FORBIDDEN_OVERRIDE_SCOPES:-}" ]] && (( SANDBOX_CONTEXT == 0 )); then' \
      'if false; then' \
      'if (( SANDBOX_CONTEXT == 1 )) && [[ -n "${AIAD_FORBIDDEN_OVERRIDE_SCOPES:-}" ]]; then' \
      'if [[ -n "${AIAD_FORBIDDEN_OVERRIDE_SCOPES:-}" ]]; then'; then
    local work
    work="$(make_sandbox m3 1 feature/x)"
    printf 'fix: thing\n\n%s\n' "$VALID_TRAILERS_SEAL" > "$work/.git/COMMIT_EDITMSG"
    run_policy "$work" "$m3" \
      AIAD_ALLOW_COMMIT_OVERRIDE=1 AIAD_FORBIDDEN_OVERRIDE_SCOPES="nothing-is-forbidden"
    if [[ "$RC" -eq 0 ]]; then
      pass "M3: guard removed → scope 'seal' ACCEPTED (rc=0). Guard is load-bearing."
    else
      fail "M3: guard removed but bypass did not return (rc=$RC) — R3 may be passing for the wrong reason"
    fi
  else
    fail "M3: could not construct the mutant"
  fi
}

# ---------------------------------------------------------------------------

r1
p1
p2
r2
r3
r4
legacy_fixture_rows
mutation_rows

# ---------------------------------------------------------------------------
# Containment: the shared repository must be byte-identical to the baseline.
# ---------------------------------------------------------------------------

hdr "C: containment — shared repository at $REAL_REPO"

SNAP_AFTER="$(snapshot_real_repo)"

if [[ "$SNAP_BEFORE" == "$SNAP_AFTER" ]]; then
  pass "C1: core.bare, core.hooksPath, user.email, remote.origin.url, is-bare and both config checksums unchanged"
  printf '%s\n' "$SNAP_AFTER" | sed 's/^/      /'
else
  fail "C1: SHARED REPO MUTATED BY THIS RUN"
  printf '  --- before ---\n%s\n  --- after ---\n%s\n' "$SNAP_BEFORE" "$SNAP_AFTER" >&2
fi

if "$GIT" -C "$REAL_REPO" rev-parse --verify --quiet refs/remotes/origin/topic >/dev/null 2>&1; then
  fail "C2: refs/remotes/origin/topic EXISTS in the shared repo — a fixture escaped"
else
  pass "C2: refs/remotes/origin/topic does not exist"
fi

# ---------------------------------------------------------------------------

printf '\n%s─────────────────────────────────────────%s\n' "$YELLOW" "$NC"
printf 'passed: %d   failed: %d\n' "$passed" "$failed"
if (( failed > 0 )); then
  printf '%sFAILURES:%s\n' "$RED" "$NC"
  printf '  - %s\n' "${fail_log[@]}"
  exit 1
fi
printf '%sALL ROWS PASSED%s\n' "$GREEN" "$NC"
exit 0
