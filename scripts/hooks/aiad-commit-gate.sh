#!/usr/bin/env bash
#
# AIAD Commit Gate — canonical runner
# Contract: docs/ai-review/ENFORCEMENT_CONTRACT.md
#
# Job: PERMIT or BLOCK a commit before the commit object exists.
# Never creates, amends, resets, or mutates commits.
# Fails closed on every uncertain path. No `|| true`, no `set +e` around gates.
#
# Exit codes (see contract §3):
#    0  PASS
#   10  EXIT_AI_REVIEW_FAILED
#   11  EXIT_DOCTRINE_FAILED
#   12  EXIT_MISSING_ARTIFACT
#   13  EXIT_HOOK_INTERNAL_ERROR
#   14  EXIT_TIMEOUT
#   15  EXIT_OVERRIDE_REJECTED
#   16  EXIT_NO_VERIFY_SUSPECTED
#   17  EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN
#

set -Eeuo pipefail

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

readonly EXIT_PASS=0
readonly EXIT_AI_REVIEW_FAILED=10
readonly EXIT_DOCTRINE_FAILED=11
readonly EXIT_MISSING_ARTIFACT=12
readonly EXIT_HOOK_INTERNAL_ERROR=13
readonly EXIT_TIMEOUT=14
readonly EXIT_OVERRIDE_REJECTED=15
readonly EXIT_NO_VERIFY_SUSPECTED=16
readonly EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN=17

readonly GATE_VERSION="1.0.0"
readonly CONTRACT_PATH="docs/ai-review/ENFORCEMENT_CONTRACT.md"

# Time budgets (seconds). Configurable via env, fail-closed if unset would cause silent skip.
#
# Two distinct budgets, two distinct names.
#
# AIAD_GATE_AI_ATTEMPT_TIMEOUT bounds ONE reviewer call. AIAD_GATE_AI_TIMEOUT
# bounds the whole review, which is what its name has always suggested to anyone
# setting it. They were previously the same variable, silently multiplied by the
# attempt count — so an operator or CI job that set it to bound the entire review
# got a budget several times larger than intended, and there was no way to express
# "cap the whole thing at N seconds" at all.
#
# The per-attempt figure is sized from real commits, not a guess. The same staged
# diff was reviewed three times on 2026-07-28 in 154s, 229s and over 300s — the
# reviewer's latency varies by more than 2x on identical input, so the budget is
# set for the slow tail, not the median. The earlier 90s and 300s both left
# attempts killed mid-answer, which the gate reported as a TIMEOUT block: a gate
# that cannot pass a passing commit.
#
# ai_review.sh must be told the per-attempt figure (it defaults to its own cap
# otherwise) or the two disagree and the smaller one wins silently.
readonly AI_REVIEW_ATTEMPT_TIMEOUT="${AIAD_GATE_AI_ATTEMPT_TIMEOUT:-600}"
readonly AI_REVIEW_ATTEMPTS="${AI_REVIEW_MAX_ATTEMPTS:-2}"
# Whole-review budget. An explicit AIAD_GATE_AI_TIMEOUT is honoured verbatim —
# it means what it says, and an operator who caps the review at N seconds gets N.
# The derived default is the attempts plus a proportional margin: without the
# margin the outer timeout fires exactly as the last attempt would finish, so a
# run that used its full allowance is always reported as a gate TIMEOUT rather
# than on its merits. Proportional rather than a fixed constant, so it does not
# swamp the small budgets the retry tests configure.
#
# The derived ceiling (~22 min, plus the doctrine layer) is deliberate for the
# pre-commit path and does sit in tension with the FAST loop-speed pillar. It is
# kept because the alternative is worse and was tried twice: at 90s and again at
# 300s per attempt, every review on a normal-sized commit was cut off mid-answer
# and the gate blocked commits it had never actually judged. A gate that cannot
# pass a passing commit costs more loop speed than a slow one.
#
# What reaches the ceiling matters more than its size: a timeout ends the run
# immediately (ai_review.sh does not retry one), so a stalled reviewer costs one
# attempt, not all of them, and an unparseable answer comes back in roughly the
# time a normal review takes. Attempts are held at 2 for the same reason — a
# reviewer that ignores the schema twice is rarely persuaded by a third ask.
#
# Contexts that genuinely need a different shape set AIAD_GATE_AI_ATTEMPT_TIMEOUT
# (per call) or AIAD_GATE_AI_TIMEOUT (whole review); both are honoured verbatim.
readonly AI_REVIEW_TIMEOUT="${AIAD_GATE_AI_TIMEOUT:-$((AI_REVIEW_ATTEMPT_TIMEOUT * AI_REVIEW_ATTEMPTS * 11 / 10 + 5))}"

# A total smaller than a single attempt cannot produce a verdict: the outer
# timeout fires mid-answer every time and the commit is blocked as a gate TIMEOUT
# no matter what the reviewer would have said. Say so rather than failing that way
# repeatedly — the operator asked for something the two budgets cannot both honour.
#
# Written straight to stderr: the logging helpers are defined further down, and
# moving this check below them would put it after path resolution, which is
# already too late to be the first thing an operator sees.
if [[ "$AI_REVIEW_TIMEOUT" -lt "$AI_REVIEW_ATTEMPT_TIMEOUT" ]]; then
  printf '[aiad-commit-gate] [WARN] AIAD_GATE_AI_TIMEOUT=%ss is below the %ss per-attempt budget; every review will be cut off mid-answer. Lower AIAD_GATE_AI_ATTEMPT_TIMEOUT to match.\n' \
    "$AI_REVIEW_TIMEOUT" "$AI_REVIEW_ATTEMPT_TIMEOUT" >&2
fi
readonly DOCTRINE_TIMEOUT="${AIAD_GATE_DOCTRINE_TIMEOUT:-180}"

# ---------------------------------------------------------------------------
# Path resolution
# ---------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR

# Resolve project root: prefer git toplevel, fall back to script's grandparent.
# Use explicit if/else to avoid shell operator-precedence pitfalls with || / &&.
if PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" && [[ -n "$PROJECT_ROOT" ]]; then
  :
else
  PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
fi
readonly PROJECT_ROOT

readonly REPORT_DIR="$PROJECT_ROOT/.aiad/reports/commit-gate"
readonly REPORT_JSON="$REPORT_DIR/latest.json"
readonly REPORT_MD="$REPORT_DIR/latest.md"
readonly AUDIT_PASSED="$PROJECT_ROOT/.aiad/audit/commit-gate-passed.jsonl"
readonly OVERRIDE_POLICY="$SCRIPT_DIR/aiad-override-policy.sh"
# AIAD_REVIEWER_BIN overrides the reviewer location for tests only; the default
# is the canonical script. This is NOT a bypass: whatever binary sits here still
# has to produce a verdict, and its identity is part of the cache key below.
readonly AI_REVIEW_SCRIPT="${AIAD_REVIEWER_BIN:-$PROJECT_ROOT/scripts/ai_review.sh}"

# ---------------------------------------------------------------------------
# Verdict cache (EPIC 7 §56 — reuse a PASS for an identical staged diff)
# ---------------------------------------------------------------------------
#
# The review is a pure function of (staged diff, prompt, model): ai_review.sh
# calls the reviewer with --tools "" so it sees exactly the diff, the file list
# derived from that diff, and a constant subject line (regression-locked by
# test/scripts/test_ai_review_invocation.sh). Re-reviewing byte-identical input
# re-buys the same verdict at 154–300s a call (measured 2026-07-28, three runs
# on one unchanged diff in a single day).
#
# Cache key: sha256 of the staged diff bytes + sha256 of the prompt inputs
# (reviewer script + prompt template file) + the reviewer's model id. All three
# must match. tree_sha (git write-tree of the index) is RECORDED for audit and
# pre-push correlation but is deliberately NOT part of the reuse condition:
# the reviewer never sees the tree — its verdict cannot depend on parts of the
# index that produce identical diff bytes — so requiring tree equality would
# only defeat the cache without adding any information the reviewer had.
#
# Only PASS verdicts are ever reused. A FAIL is recorded for diagnostics and
# always re-reviewed — a stale block must never outlive its fix, and a fresh
# FAIL is cheap relative to a wrong one. Records expire after
# AIAD_REVIEW_CACHE_TTL_S (default 86400s). AIAD_REVIEW_NO_CACHE=1 forces a
# fresh review; it is a cache bypass, never a gate bypass — the reviewer still
# runs and still decides.
readonly REVIEW_VERDICT_CACHE_DIR="$PROJECT_ROOT/.aiad/cache/ai-review"
readonly REVIEW_VERDICT_CACHE_TTL="${AIAD_REVIEW_CACHE_TTL_S:-86400}"

# Identity of the review about to run; filled by compute_review_identity.
DIFF_SHA=""
TREE_SHA=""
PROMPT_SHA=""
MODEL_ID=""
CACHE_ELIGIBLE=0
CACHE_HIT_TS=""
REUSED_FROM=""

# ---------------------------------------------------------------------------
# Colors (only when stderr is a tty)
# ---------------------------------------------------------------------------

if [[ -t 2 ]]; then
  RED=$'\033[0;31m'
  GREEN=$'\033[0;32m'
  YELLOW=$'\033[1;33m'
  BLUE=$'\033[0;34m'
  NC=$'\033[0m'
else
  RED=''; GREEN=''; YELLOW=''; BLUE=''; NC=''
fi

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------

_log() {
  local level="$1"; shift
  printf '[%s] [aiad-commit-gate] [%s] %s\n' \
    "$(date -u +%FT%TZ)" "$level" "$*" >&2
}
info()  { _log INFO  "$@"; }
warn()  { _log WARN  "$@"; }
error() { _log ERROR "$@"; }

# Run a command under a deadline, without relying on `timeout`.
#
# 🇨🇿 GNU `timeout` staví na SIGALRM, a ten se v tomhle řetězu git hooků nedoručí:
# 2026-07-28 běžel `timeout -k 15 600 claude -p` 45 minut, zatímco ručně poslaný
# TERM potomka zabil okamžitě — budík tedy nikdy nevystřelil a rozpočet nikdy
# neplatil. `-k` to neřeší, protože vychází ze stejného budíku. Blokovaný SIGALRM
# se dědí v masce signálů a instalace handleru ho neodblokuje.
#
# Combined stdout+stderr goes to $1. Returns the command's exit code, or 124 on
# expiry — the same code `timeout` uses, so callers keep their contract.
#
# Signalling only the direct child is not enough. ai_review.sh runs a reviewer of
# its own, and killing the wrapper leaves that grandchild alive holding the
# inherited stdout — the gate returns TIMEOUT while the hook that called it waits
# on a pipe nobody will close, so the commit stays open anyway. Observed
# 2026-07-28: the gate reported TIMEOUT and reviewer processes were still running
# 20 minutes later. Descendants are therefore killed depth-first.
_kill_tree() {
  local pid="$1" sig="${2:-TERM}" child
  for child in $(pgrep -P "$pid" 2>/dev/null); do
    _kill_tree "$child" "$sig"
  done
  kill "-${sig}" "$pid" 2>/dev/null || true
}

_run_with_deadline() {
  local out_file="$1" seconds="$2"
  shift 2

  "$@" > "$out_file" 2>&1 &
  local child=$!

  local waited=0
  while kill -0 "$child" 2>/dev/null; do
    if [[ $waited -ge $seconds ]]; then
      _kill_tree "$child" TERM

      # Grace, then force. KILL cannot be caught, so this terminates even a
      # child that ignores TERM — the case `timeout` alone cannot handle.
      local grace=0
      while kill -0 "$child" 2>/dev/null && [[ $grace -lt 15 ]]; do
        sleep 1
        grace=$((grace + 1))
      done
      _kill_tree "$child" KILL

      wait "$child" 2>/dev/null || true
      return 124
    fi

    sleep 2
    waited=$((waited + 2))
  done

  local child_rc=0
  wait "$child" || child_rc=$?
  return $child_rc
}

# Hard-fail wrapper. Used inside the gate to fail closed on any unexpected error.
on_err() {
  local exit_code=$?
  local line_no=$1
  error "internal error at line $line_no (exit=$exit_code)"
  _write_report "ERROR" "$EXIT_HOOK_INTERNAL_ERROR" "internal hook error at line $line_no (exit=$exit_code)" ""
  exit "$EXIT_HOOK_INTERNAL_ERROR"
}
trap 'on_err $LINENO' ERR

# ---------------------------------------------------------------------------
# Report writers
# ---------------------------------------------------------------------------

mkdir -p "$REPORT_DIR" "$(dirname "$AUDIT_PASSED")"

_write_report() {
  local verdict="$1"
  local exit_code="$2"
  local summary="$3"
  local details_json="${4:-}"

  local branch commit_to user host
  branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")"
  commit_to="$(git rev-parse HEAD 2>/dev/null || echo "pre-initial")"
  user="${USER:-$(id -un 2>/dev/null || echo unknown)}"
  host="$(hostname 2>/dev/null || echo unknown)"

  local ts
  ts="$(date -u +%FT%TZ)"

  # Build details fragment (default to empty object if not provided)
  local details
  if [[ -z "$details_json" ]]; then
    details='{}'
  else
    details="$details_json"
  fi

  # JSON (single-line)
  printf '{"version":"%s","ts":"%s","verdict":"%s","exit_code":%d,"summary":%s,"branch":"%s","commit_at_invocation":"%s","user":"%s","hostname":"%s","details":%s}\n' \
    "$GATE_VERSION" "$ts" "$verdict" "$exit_code" "$(_json_string "$summary")" \
    "$branch" "$commit_to" "$user" "$host" "$details" > "$REPORT_JSON"

  # Markdown (human). Format strings that begin with `-` need `printf --` to
  # avoid having `-` parsed as an option flag.
  {
    printf '# AIAD Commit Gate — %s\n\n' "$verdict"
    printf -- '- **Timestamp**: `%s`\n' "$ts"
    printf -- '- **Branch**: `%s`\n' "$branch"
    printf -- '- **User**: `%s@%s`\n' "$user" "$host"
    printf -- '- **Exit code**: `%d`\n' "$exit_code"
    printf -- '- **Contract**: [%s](../../%s)\n\n' "$CONTRACT_PATH" "$CONTRACT_PATH"
    printf '## Summary\n\n%s\n\n' "$summary"
    if [[ -n "$details_json" && "$details_json" != '{}' ]]; then
      printf '## Details (raw)\n\n```json\n%s\n```\n' "$details_json"
    fi
  } > "$REPORT_MD"
}

# Minimal JSON string escaper (handles backslash, quote, newline, tab)
_json_string() {
  local s="${1:-}"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\n'/\\n}"
  s="${s//$'\t'/\\t}"
  s="${s//$'\r'/\\r}"
  printf '"%s"' "$s"
}

# ---------------------------------------------------------------------------
# Verdict-cache helpers
# ---------------------------------------------------------------------------

# Portable sha256 over stdin (macOS ships shasum, Linux sha256sum).
_sha256() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 | awk '{print $1}'
  else
    sha256sum | awk '{print $1}'
  fi
}

# ---------------------------------------------------------------------------
# Verdict-cache authentication (proof-of-execution HMAC)
# ---------------------------------------------------------------------------
#
# SECURITY: the cache record used to be trusted on content match alone
# (diff_sha/prompt_sha/model_id), and every one of those fields is public and
# offline-computable by anyone with read access to the working tree — sha256
# of `git diff --cached`, sha256 of the reviewer script, and the constant
# string `--print-model` prints. That means anyone with local write access to
# `.aiad/cache/ai-review/` could hand-craft a `{"verdict":"PASS",...}` record
# for any diff of their choosing WITHOUT the reviewer ever running, and the
# gate would accept it. Reproduced live against the unmodified gate; see the
# EPIC 7 §4.6 security review. The fix: every record must additionally carry
# an HMAC-SHA256 that only the gate itself can produce, keyed by a secret
# that never lives in the repository tree and is never derivable from repo
# contents.
#
# Key storage: $AIAD_REVIEW_HMAC_KEY_FILE, defaulting to
# ${XDG_CACHE_HOME:-$HOME/.cache}/prismatic/ai-review-hmac-key — outside any
# git worktree, so "write access to the repo" (the attacker's actual
# capability per the threat model) does not confer "read access to the key".
# Generated on first use with `openssl rand -hex 32` (0600), matching this
# repo's existing convention (`openssl rand -base64 N` throughout
# scripts/production-secrets.template.sh, scripts/security/day1-critical-
# hardening.sh, etc.) rather than inventing a second RNG idiom. The gate must
# never fail merely because the key hasn't been created yet — first use
# creates it.
#
# Rejected alternatives (documented per the security review's request):
#   - Key derived from the reviewer's own API credentials (e.g. a hash of
#     ANTHROPIC_API_KEY): ties the HMAC to network reviewer access and breaks
#     the mock/local reviewer test path entirely (AIAD_REVIEWER_BIN stubs,
#     used by this very test suite, have no API key at all) — a dedicated
#     local secret works uniformly for the real reviewer and every stub.
#   - OS file permissions on the cache directory (0700/rely on UID): raises
#     the bar from "any local write access" to "write access as the exact
#     same OS user", which is weaker than a secret an attacker cannot read
#     even as a co-located process running as a different mechanism (e.g. a
#     malicious postinstall script or mix task running as the SAME user the
#     gate runs as would still pass this bar) — an HMAC key is authentication,
#     permissions are only access control on the container.
readonly AIAD_REVIEW_HMAC_KEY_FILE="${AIAD_REVIEW_HMAC_KEY_FILE:-${XDG_CACHE_HOME:-$HOME/.cache}/prismatic/ai-review-hmac-key}"

# Return 0 with the key on stdout. Creates the key file (0600) on first use.
# Fails closed: if the key cannot be read OR generated, prints nothing and
# returns 1 — every caller must treat "no key" as "cannot authenticate",
# never as "trust the record anyway".
_hmac_key() {
  local key_file="$AIAD_REVIEW_HMAC_KEY_FILE"

  if [[ -f "$key_file" ]]; then
    cat "$key_file" 2>/dev/null || return 1
    return 0
  fi

  # First use: generate. mkdir -p + a private temp file + atomic rename, so a
  # concurrent gate invocation never observes a torn or empty key file, and a
  # crash mid-write cannot leave a zero-byte key that would make every HMAC
  # trivially forgeable.
  local key_dir tmp
  key_dir="$(dirname "$key_file")"
  mkdir -p "$key_dir" 2>/dev/null || return 1

  local secret=""
  if command -v openssl >/dev/null 2>&1; then
    secret="$(openssl rand -hex 32 2>/dev/null || true)"
  fi
  if [[ -z "$secret" ]]; then
    # openssl absent or failed — fall back to /dev/urandom, still 32 bytes
    # of entropy, hex-encoded via the portable _sha256/od path already used
    # elsewhere in this repo's scripts for machines without openssl.
    secret="$(head -c 32 /dev/urandom 2>/dev/null | od -An -tx1 | tr -d ' \n' || true)"
  fi
  [[ -n "$secret" ]] || return 1

  tmp="$(mktemp "$key_dir/.tmp.XXXXXX")" || return 1
  chmod 0600 "$tmp" 2>/dev/null || true
  printf '%s' "$secret" > "$tmp" || { rm -f "$tmp"; return 1; }
  chmod 0600 "$tmp" 2>/dev/null || true
  if ! mv -f "$tmp" "$key_file" 2>/dev/null; then
    rm -f "$tmp"
    return 1
  fi
  chmod 0600 "$key_file" 2>/dev/null || true

  cat "$key_file" 2>/dev/null || return 1
}

# HMAC-SHA256 over the record's binding fields. Order and delimiter are
# fixed and must never change without a cache-format bump (schema field) —
# a delimiter-free concatenation would let a value boundary shift produce
# the same bytes for two different tuples; the "|" separator is safe here
# because every input field's charset is restricted (hex shas, a model id
# with no "|" by construction, PASS/FAIL, and a decimal epoch — see
# _cache_field's own comment on the same charset assumption).
#
# Verdict is bound too: an attacker who reuses a legitimately-signed FAIL
# record's diff_sha/prompt_sha/model_id/created_epoch but edits only the
# verdict string to PASS must not be able to reuse that record's HMAC.
#
# Requires openssl. openssl is already a hard dependency of this repo's
# secret-generation convention (scripts/production-secrets.template.sh,
# scripts/security/day1-critical-hardening.sh, etc.) and ships on every
# platform this gate runs on (macOS LibreSSL-based /usr/bin/openssl,
# Linux OpenSSL). Hand-rolling HMAC in bash to support a hypothetical
# openssl-less host would trade a well-reviewed primitive for untested
# bespoke crypto — a strictly worse trade for a security control. Absence
# of openssl is therefore a hard failure here (return 1), which callers
# must treat as "cannot authenticate" — never as "trust the record".
_hmac_sign() {
  local diff_sha="$1" prompt_sha="$2" model_id="$3" verdict="$4" created="$5"
  command -v openssl >/dev/null 2>&1 || return 1

  local key
  key="$(_hmac_key)" || return 1
  [[ -n "$key" ]] || return 1

  local msg="${diff_sha}|${prompt_sha}|${model_id}|${verdict}|${created}"
  printf '%s' "$msg" | openssl dgst -sha256 -hmac "$key" 2>/dev/null \
    | awk '{print $NF}'
}

# Extract one string field from a single-line JSON record WE wrote ourselves.
# Pure text extraction — the value is compared, never evaluated. Only fields
# with a known safe charset (hex shas, model ids, ISO timestamps) go through
# here, and a value containing a quote simply fails the comparison.
_cache_field() {
  local file="$1" key="$2"
  sed -n "s/.*\"${key}\":\"\([^\"]*\)\".*/\1/p" "$file" 2>/dev/null | head -1
}

_cache_field_num() {
  local file="$1" key="$2"
  sed -n "s/.*\"${key}\":\([0-9][0-9]*\).*/\1/p" "$file" 2>/dev/null | head -1
}

# Fill DIFF_SHA / TREE_SHA / PROMPT_SHA / MODEL_ID / CACHE_ELIGIBLE.
# Never blocks and never fails the gate: identity that cannot be computed
# only disables the cache (fail closed toward a fresh review) and leaves the
# corresponding ledger fields empty.
compute_review_identity() {
  DIFF_SHA=""
  TREE_SHA=""
  PROMPT_SHA=""
  MODEL_ID=""
  CACHE_ELIGIBLE=0

  local diff_bytes=""
  if [[ "${GATE_MODE:-pre-commit}" == "pre-commit" ]]; then
    diff_bytes="$(git diff --cached --binary --no-color --no-ext-diff 2>/dev/null || true)"
  else
    diff_bytes="$(git show --format="" --binary --no-color --no-ext-diff HEAD 2>/dev/null || true)"
  fi
  if [[ -n "$diff_bytes" ]]; then
    DIFF_SHA="$(printf '%s' "$diff_bytes" | _sha256 || true)"
  fi

  # The tree of what was reviewed. Pre-commit reviews the staged index, so it
  # is `git write-tree` (git exports GIT_INDEX_FILE to hooks, so `commit -a`
  # and `commit <path>` give the tree of the commit about to be made). Every
  # other mode reviews HEAD's own diff, so it is HEAD's tree: write-tree there
  # would record whatever happens to be staged, which the review never saw.
  if [[ "${GATE_MODE:-pre-commit}" == "pre-commit" ]]; then
    TREE_SHA="$(git write-tree 2>/dev/null || true)"
  else
    TREE_SHA="$(git rev-parse --verify -q 'HEAD^{tree}' 2>/dev/null || true)"
  fi

  local prompt_file="${AI_REVIEW_PROMPT_FILE:-$PROJECT_ROOT/.claude/prompts/codex_review.md}"
  if [[ -f "$AI_REVIEW_SCRIPT" ]]; then
    if [[ -f "$prompt_file" ]]; then
      PROMPT_SHA="$(cat "$AI_REVIEW_SCRIPT" "$prompt_file" 2>/dev/null | _sha256 || true)"
    else
      PROMPT_SHA="$(_sha256 < "$AI_REVIEW_SCRIPT" || true)"
    fi
  fi

  if [[ -x "$AI_REVIEW_SCRIPT" ]]; then
    MODEL_ID="$("$AI_REVIEW_SCRIPT" --print-model 2>/dev/null | head -1 || true)"
  fi

  # Reuse is only ever considered for the staged index (the pre-commit phase),
  # with every key component known. Anything unknown means a fresh review.
  if [[ "${GATE_MODE:-pre-commit}" == "pre-commit" \
        && -n "$DIFF_SHA" && -n "$TREE_SHA" && -n "$PROMPT_SHA" && -n "$MODEL_ID" ]]; then
    CACHE_ELIGIBLE=1
  fi
}

# Look up a reusable PASS for the current identity. Returns 0 and sets
# CACHE_HIT_TS on a usable record; returns 1 otherwise. Reuse requires ALL of:
# same diff_sha, same prompt_sha, same model_id, verdict PASS, a VALID HMAC
# over those fields (proving the gate itself wrote this record — see the
# HMAC block above for the full threat model), and age < TTL with the
# created_epoch not in the future.
#
# The HMAC check happens BEFORE any field is trusted for a decision. An
# unsigned or badly-signed record is treated exactly like "no cache entry
# exists" — never logged-and-ignored-but-partially-trusted, and never a
# distinct code path that a future edit could accidentally loosen. This is
# the direct fix for the forgery reproduced in the EPIC 7 §4.6 security
# review: a hand-crafted record with correct diff_sha/prompt_sha/model_id
# but no HMAC (or an HMAC computed with a guessed/wrong key) now fails here,
# at the very first content-independent check, and falls through to a real
# review.
cache_lookup() {
  CACHE_HIT_TS=""
  [[ $CACHE_ELIGIBLE -eq 1 ]] || return 1
  local rec="$REVIEW_VERDICT_CACHE_DIR/$DIFF_SHA.json"
  [[ -f "$rec" ]] || return 1

  local verdict rec_diff rec_prompt rec_model created rec_hmac now expected_hmac
  verdict="$(_cache_field "$rec" verdict)"
  rec_diff="$(_cache_field "$rec" diff_sha)"
  rec_prompt="$(_cache_field "$rec" prompt_sha)"
  rec_model="$(_cache_field "$rec" model_id)"
  created="$(_cache_field_num "$rec" created_epoch)"
  rec_hmac="$(_cache_field "$rec" hmac)"

  [[ "$verdict" == "PASS" ]] || return 1
  [[ "$rec_diff" == "$DIFF_SHA" ]] || return 1
  [[ "$rec_prompt" == "$PROMPT_SHA" ]] || return 1
  [[ "$rec_model" == "$MODEL_ID" ]] || return 1
  [[ "$created" =~ ^[0-9]+$ ]] || return 1
  [[ -n "$rec_hmac" ]] || return 1

  # Authenticate BEFORE trusting the TTL fields computed from this record.
  # A record whose HMAC does not match — including one signed with a
  # different (guessed/absent) key, or one where any bound field was edited
  # after signing — is indistinguishable from "no cache entry" from here on.
  expected_hmac="$(_hmac_sign "$rec_diff" "$rec_prompt" "$rec_model" "$verdict" "$created")" || return 1
  [[ -n "$expected_hmac" ]] || return 1
  # Bash string equality after two fixed-length (64 hex char) SHA-256 HMAC
  # outputs. Not a true constant-time compare — `[[ == ]]` on bash strings
  # can short-circuit on the first mismatching byte — but both operands are
  # fixed-length hashes (never attacker-controlled length) computed via a
  # subshell+awk pipeline whose own timing jitter already swamps any
  # per-byte signal, so a realistic remote/local timing side-channel here
  # is negligible. A byte-wise constant-time comparator was considered and
  # rejected as over-engineering for a local git hook whose only I/O is the
  # working tree, not a network-facing verifier.
  [[ "$rec_hmac" == "$expected_hmac" ]] || return 1

  now="$(date +%s)"
  # Reject records created in the future beyond a small clock-jitter
  # tolerance. Fixes the TTL clock-skew bug: previously `now - created` could
  # go negative for a future created_epoch, which is always < TTL, so the
  # record never expired regardless of TTL. A tolerance (not a hard >now
  # rejection) absorbs legitimate multi-process clock jitter (NTP drift
  # between the instant cache_write() call()s `date +%s` and this lookup
  # running moments later); anything beyond that tolerance is treated as
  # invalid, not merely "not yet due for the TTL check".
  local skew_tolerance=60
  if (( created > now + skew_tolerance )); then
    return 1
  fi
  if (( now - created >= REVIEW_VERDICT_CACHE_TTL )); then
    return 1
  fi

  CACHE_HIT_TS="$(_cache_field "$rec" ts)"
  [[ -n "$CACHE_HIT_TS" ]] || return 1
  return 0
}

# Record a fresh verdict for the current identity. Atomic (tmp + mv) so a
# concurrent gate never reads a torn record. A failure to write only loses the
# cache benefit — it never changes the gate's verdict, so errors are warned,
# not fatal. Callers invoke this with `|| true`-style guarding via the `if`.
#
# Every record is signed with the proof-of-execution HMAC (see the block
# above `_hmac_sign`) BEFORE it is written. If the HMAC cannot be computed
# (e.g. openssl missing, key file unwritable), the record is NOT written at
# all — an unsigned record on disk would be indistinguishable from an
# attacker's forgery to a future cache_lookup, so "cannot sign" degrades to
# "no cache benefit this run", never to "write something anyway".
cache_write() {
  local verdict="$1"
  [[ $CACHE_ELIGIBLE -eq 1 ]] || return 0
  local ts epoch branch reused_flag tmp hmac
  ts="$(date -u +%FT%TZ)"
  epoch="$(date +%s)"
  branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
  reused_flag="false"

  hmac="$(_hmac_sign "$DIFF_SHA" "$PROMPT_SHA" "$MODEL_ID" "$verdict" "$epoch")" || {
    warn "verdict cache HMAC signing unavailable — skipping cache write (review result unaffected)"
    return 0
  }
  [[ -n "$hmac" ]] || { warn "verdict cache HMAC signing produced no output — skipping cache write"; return 0; }

  mkdir -p "$REVIEW_VERDICT_CACHE_DIR" || { warn "verdict cache dir not writable"; return 0; }
  tmp="$(mktemp "$REVIEW_VERDICT_CACHE_DIR/.tmp.XXXXXX")" || { warn "verdict cache not writable"; return 0; }
  printf '{"schema":2,"ts":"%s","created_epoch":%s,"verdict":"%s","diff_sha":"%s","tree_sha":"%s","prompt_sha":"%s","model_id":"%s","gate_version":"%s","branch":"%s","reused":%s,"hmac":"%s"}\n' \
    "$ts" "$epoch" "$verdict" "$DIFF_SHA" "$TREE_SHA" "$PROMPT_SHA" "$MODEL_ID" \
    "$GATE_VERSION" "$branch" "$reused_flag" "$hmac" > "$tmp" || { rm -f "$tmp"; warn "verdict cache write failed"; return 0; }
  mv -f "$tmp" "$REVIEW_VERDICT_CACHE_DIR/$DIFF_SHA.json" || { rm -f "$tmp"; warn "verdict cache write failed"; return 0; }
}


# ---------------------------------------------------------------------------
# Gate-pass records (#2099)
# ---------------------------------------------------------------------------
#
# A pre-commit pass is not yet a gated commit. Later pre-commit layers (BURL,
# CDUP, SCTX, SIGN) and commit-msg (subject length, GITL linkage) can still
# refuse the commit after this gate has passed, and the SHA of the commit is
# unknowable here: it depends on the message and timestamps, which are not
# final until `git commit` writes the object.
#
# Until #2099 the pass went straight into the tracked ledger as
# `"resulting_commit":"pending"`. Every refused attempt therefore left a row
# behind and dirtied the tree, the post-commit resolver gave up as soon as two
# such rows were fresh, and the pre-push sentinel accepted any row within
# ±30 min, so an abandoned attempt could authorise a different commit.
#
# Now a pre-commit pass is STAGED in a per-worktree, untracked file inside the
# git directory (`git rev-parse --git-path aiad/gate-pending.jsonl`; the same
# expression is used by .githooks/post-commit-ai-review and
# .githooks/pre-push-aiad-gate-marker). post-commit promotes the record whose
# tree_sha equals the new commit's tree and whose parent_at_gate_time binds to
# the commit's parent into the tracked ledger with the real SHA. A record that
# no commit claims never reaches the ledger and is swept after a fixed TTL.
#
# Every other mode (`mix aiad.commit_gate --phase pre-push`) reviews HEAD's
# own diff (`git show HEAD`), so the reviewed commit is known exactly. Those
# passes go straight to the ledger with resulting_commit=HEAD, tree_sha =
# HEAD^{tree} and the real parent: nothing is pending, so nothing is staged.
#
# Record schema (unchanged keys, so pending rows written before #2099 and
# staged records are matched by the same code):
#   ts, type=gate_passed, parent_at_gate_time, resulting_commit,
#   staged_for_commit (legacy alias of the parent), branch, user, hostname,
#   diff_sha, tree_sha, and reused_from on a cache-hit PASS.
# The override path labels the parent "<sha>-override"; consumers strip the
# suffix before comparing parents.

# Absolute path of this worktree's staged-pass file, or return 1.
_gate_pending_file() {
  local p
  p="$(git rev-parse --path-format=absolute --git-path aiad/gate-pending.jsonl 2>/dev/null)" \
    || return 1
  [[ -n "$p" ]] || return 1
  printf '%s' "$p"
}

# Bounded mkdir lock shared with post-commit-ai-review (same directory name:
# "<pending file>.lock"). post-commit rewrites the staged file with tmp + mv;
# an append landing between its read and its mv would be lost, so the append
# below takes the same lock. Stale locks (> 60s) are reclaimed, as in
# post-commit-ai-review.
_gate_pending_lock_acquire() {
  local lock="$1" waited_ms=0 reclaims=0 age
  while ! mkdir "$lock" 2>/dev/null; do
    if [[ -d "$lock" ]]; then
      age=$(( $(date -u +%s) - $(stat -c '%Y' "$lock" 2>/dev/null \
        || stat -f '%m' "$lock" 2>/dev/null || date -u +%s) ))
      if (( age > 60 )); then
        rmdir "$lock" 2>/dev/null || true
        reclaims=$(( reclaims + 1 ))
        (( reclaims >= 50 )) && return 1
        continue
      fi
    fi
    (( waited_ms >= 5000 )) && return 1
    sleep 0.1
    waited_ms=$(( waited_ms + 100 ))
  done
  return 0
}

# Record a pass. $1 = reused_from (cache-hit timestamp, may be empty),
# $2 = 1 when the pass is an accepted override.
#
# Fails closed: a pass that cannot be recorded, or that has no tree to match
# its commit by, blocks the commit here with a reason. Letting it through
# would only move the failure to pre-push, where the push is refused for a
# missing marker with no hint that the gate itself could not write one.
_record_pass() {
  local reused_from="${1:-}" override="${2:-0}"
  local branch user host ts extra parent resulting dest suffix=""
  # symbolic-ref first: before the first commit `git rev-parse --abbrev-ref
  # HEAD` prints "HEAD" AND fails, so an `|| echo` fallback appended a second
  # line and split the record in two. The record is one JSONL line; anything
  # outside the refname charset is replaced.
  branch="$(git symbolic-ref --short -q HEAD 2>/dev/null)" \
    || branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null)" \
    || branch="unknown"
  branch="${branch//[^A-Za-z0-9._\/-]/_}"
  user="${USER:-$(id -un 2>/dev/null || echo unknown)}"
  host="$(hostname 2>/dev/null || echo unknown)"
  user="${user//[^A-Za-z0-9._@-]/_}"
  host="${host//[^A-Za-z0-9._-]/_}"
  reused_from="${reused_from//[^0-9A-Za-z:._-]/_}"
  ts="$(date -u +%FT%TZ)"
  extra=""
  if [[ -n "$reused_from" ]]; then
    extra=",\"reused_from\":\"$reused_from\""
  fi
  [[ "$override" == "1" ]] && suffix="-override"

  if [[ ! "${TREE_SHA:-}" =~ ^[0-9a-f]{40}$ ]]; then
    block "$EXIT_HOOK_INTERNAL_ERROR" "ERROR" \
      "gate passed but the reviewed tree is unknown (write-tree/HEAD^{tree} failed); a pass without a tree cannot be matched to its commit" \
      '{"record":"no_tree_sha"}'
  fi

  if [[ "${GATE_MODE:-pre-commit}" == "pre-commit" ]]; then
    # Pre-commit: HEAD is the parent of the commit about to be made (or the
    # commit being amended); the commit itself does not exist yet.
    parent="$(git rev-parse --verify -q HEAD 2>/dev/null || echo pre-initial)"
    resulting="pending"
    dest="$(_gate_pending_file)" || block "$EXIT_HOOK_INTERNAL_ERROR" "ERROR" \
      "gate passed but the staged-pass file path could not be resolved (git rev-parse --git-path aiad/gate-pending.jsonl)" \
      '{"record":"no_pending_path"}'
  else
    # HEAD-reviewed mode: the reviewed commit is HEAD itself.
    resulting="$(git rev-parse --verify -q HEAD 2>/dev/null || true)"
    if [[ ! "$resulting" =~ ^[0-9a-f]{40}$ ]]; then
      block "$EXIT_HOOK_INTERNAL_ERROR" "ERROR" \
        "gate passed in ${GATE_MODE} mode but HEAD does not resolve to a commit" \
        '{"record":"no_head"}'
    fi
    parent="$(git rev-parse --verify -q 'HEAD^1' 2>/dev/null || echo pre-initial)"
    # A merge's review saw only its combined diff (empty for a clean merge),
    # never HEAD^1 -> HEAD^{tree}. Its row names the merge exactly, but the
    # parent label binds to no commit, so it can never authorise a
    # single-parent commit that happens to have the same tree and parent.
    if [[ "$(git rev-parse --verify -q 'HEAD^2' 2>/dev/null || true)" =~ ^[0-9a-f]{40}$ ]]; then
      parent="merge-commit"
    fi
    dest="$AUDIT_PASSED"
  fi
  parent="${parent}${suffix}"

  local line
  line="$(printf '{"ts":"%s","type":"gate_passed","parent_at_gate_time":"%s","resulting_commit":"%s","staged_for_commit":"%s","branch":"%s","user":"%s","hostname":"%s","diff_sha":"%s","tree_sha":"%s"%s}' \
    "$ts" "$parent" "$resulting" "$parent" "$branch" "$user" "$host" "${DIFF_SHA:-}" "$TREE_SHA" "$extra")"

  if ! mkdir -p "$(dirname "$dest")" 2>/dev/null; then
    block "$EXIT_HOOK_INTERNAL_ERROR" "ERROR" \
      "gate passed but $(dirname "$dest") could not be created to record it" \
      '{"record":"mkdir_failed"}'
  fi

  local locked=0
  if [[ "$dest" != "$AUDIT_PASSED" ]]; then
    if _gate_pending_lock_acquire "${dest}.lock"; then
      locked=1
    else
      # A busy lock only risks this one line racing post-commit's rewrite;
      # refusing a commit that already passed review over it would be worse.
      warn "staged-pass lock ${dest}.lock busy for 5s; appending without it"
    fi
  fi
  local write_rc=0
  printf '%s\n' "$line" >> "$dest" || write_rc=$?
  (( locked == 1 )) && { rmdir "${dest}.lock" 2>/dev/null || true; }
  if (( write_rc != 0 )); then
    block "$EXIT_HOOK_INTERNAL_ERROR" "ERROR" \
      "gate passed but its record could not be written to $dest" \
      '{"record":"write_failed"}'
  fi
}

# ---------------------------------------------------------------------------
# Block helper (uniform stderr message + report write + exit)
# ---------------------------------------------------------------------------

block() {
  local exit_code="$1"
  local verdict="$2"
  local summary="$3"
  local details_json="${4:-}"

  _write_report "$verdict" "$exit_code" "$summary" "$details_json"

  printf '\n%s════════════════════════════════════════════════════════════%s\n' "$RED" "$NC" >&2
  printf '%sCOMMIT BLOCKED.%s\n' "$RED" "$NC" >&2
  printf '%sReason: %s%s\n' "$RED" "$summary" "$NC" >&2
  printf '%sReport: %s%s\n' "$YELLOW" "$REPORT_MD" "$NC" >&2
  printf '%sContract: %s%s\n' "$YELLOW" "$PROJECT_ROOT/$CONTRACT_PATH" "$NC" >&2
  printf '%sFix the violation, then retry the commit.%s\n' "$RED" "$NC" >&2
  printf '%s════════════════════════════════════════════════════════════%s\n\n' "$RED" "$NC" >&2

  exit "$exit_code"
}

# ---------------------------------------------------------------------------
# Subgates
# ---------------------------------------------------------------------------

# Detect prior `--no-verify` use in this invocation chain (best-effort).
# Looks for sentinel files or env markers left by the wrapper.
detect_no_verify() {
  if [[ "${GIT_REFLOG_ACTION:-}" == *"--no-verify"* ]]; then
    return 0
  fi
  if [[ -n "${AIAD_NO_VERIFY_SUSPECTED:-}" ]]; then
    return 0
  fi
  return 1
}

# Run the AI review (scripts/ai_review.sh) against staged diff or HEAD.
# Fails closed: missing script -> MISSING; timeout -> TIMEOUT; non-zero -> FAIL.
run_ai_review() {
  if [[ ! -x "$AI_REVIEW_SCRIPT" ]]; then
    block "$EXIT_MISSING_ARTIFACT" "MISSING" \
      "ai_review.sh not found or not executable at $AI_REVIEW_SCRIPT" \
      "{\"missing\":\"$AI_REVIEW_SCRIPT\"}"
  fi

  # Verdict cache: reuse a prior PASS only when the review input is
  # byte-identical (diff + prompt + model — see the cache-key comment above).
  # AIAD_REVIEW_NO_CACHE=1 forces a fresh review; the reviewer still decides.
  REUSED_FROM=""
  compute_review_identity
  if [[ "${AIAD_REVIEW_NO_CACHE:-}" != "1" ]] && cache_lookup; then
    REUSED_FROM="$CACHE_HIT_TS"
    info "AI review: REUSED verdict from ${CACHE_HIT_TS} for identical staged diff (${DIFF_SHA:0:12})"
    return 0
  fi

  info "running AI review (timeout ${AI_REVIEW_TIMEOUT}s)…"

  # Capture exit code without firing ERR trap. We disable errtrace before the
  # call and restore both options after — `set +e` alone is not enough because
  # `set -E` propagates ERR into command substitutions in some bash versions.
  local rc=0
  trap - ERR
  set +e
  local out
  # No --preserve-status: we WANT timeout's distinct exit 124 to detect
  # timeouts, and we WANT to convert that into a deterministic TIMEOUT verdict.
  # Pre-commit has no commit object yet. Reviewing HEAD there inspected the
  # PREVIOUS commit, so a finding on it blocked every later commit — including
  # the one that fixed the finding. Review the staged index instead: that is what
  # is actually about to become a commit (contract §4.1).
  local review_target=(--commit HEAD)
  [[ "${GATE_MODE:-pre-commit}" == "pre-commit" ]] && review_target=(--staged)

  # Hand the inner script the same per-attempt figure. ai_review.sh otherwise
  # applies its own default, and if that is smaller every attempt is killed
  # early while the outer budget still has time left — the gate then blocks a
  # commit that the reviewer never actually got to judge.
  #
  # `env` rather than a `VAR=… cmd` prefix: AI_REVIEW_TIMEOUT is readonly in
  # this shell (it names the OUTER budget here), so the prefix form aborts the
  # assignment with "readonly variable" and the child silently keeps its own
  # default. That failure is invisible — the review still runs, just not on the
  # budget the gate believes it set.
  local deadline_out
  deadline_out="$(mktemp)"

  _run_with_deadline "$deadline_out" "$AI_REVIEW_TIMEOUT" \
    env \
      AI_REVIEW_TIMEOUT="${AI_REVIEW_ATTEMPT_TIMEOUT}" \
      AI_REVIEW_MAX_ATTEMPTS="${AI_REVIEW_ATTEMPTS}" \
      "$AI_REVIEW_SCRIPT" "${review_target[@]}" || rc=$?

  out="$(cat "$deadline_out" 2>/dev/null || true)"
  rm -f "$deadline_out"
  set -e
  trap 'on_err $LINENO' ERR

  if [[ $rc -eq 124 || $rc -eq 137 ]]; then
    block "$EXIT_TIMEOUT" "TIMEOUT" \
      "AI review exceeded ${AI_REVIEW_TIMEOUT}s budget" \
      "{\"timeout_s\":${AI_REVIEW_TIMEOUT}}"
  fi

  case "$rc" in
    0)
      info "AI review PASS"
      cache_write "PASS"
      return 0
      ;;
    1|2)
      # Recorded for diagnostics only. cache_lookup refuses non-PASS verdicts,
      # so a FAIL is never reused — the next attempt always re-reviews.
      cache_write "FAIL"
      block "$EXIT_AI_REVIEW_FAILED" "FAIL" \
        "AI review reported blocking issues (exit=$rc)" \
        "{\"ai_review_exit\":$rc}"
      ;;
    3)
      # The reviewer was never reached: transport, auth, a missing CLI, or a call
      # that exceeded its per-attempt budget. Contract §3 says fail closed.
      #
      # Deliberately NOT called a configuration error. Exit 3 covers timeouts and
      # unreachable reviewers as well as genuine misconfiguration, and labelling
      # all of them "configuration" reproduces one level up the exact misdiagnosis
      # the retry work removed inside ai_review.sh — people go hunting for broken
      # config while the reviewer was simply slow or unreachable.
      block "$EXIT_MISSING_ARTIFACT" "ERROR" \
        "AI review could not be completed (exit=3): the reviewer was unreachable or exceeded its ${AI_REVIEW_ATTEMPT_TIMEOUT}s per-attempt budget — see .cache/ai_review/review.log and claude_stderr.log" \
        "{\"ai_review_exit\":3,\"attempt_timeout_s\":${AI_REVIEW_ATTEMPT_TIMEOUT}}"
      ;;
    4)
      # The reviewer answered, but never in the required schema — after retries.
      # Still fail closed (an unparseable answer is not a verdict), but say so
      # plainly: reporting this as a configuration error sent people looking for
      # broken config while the real cause sat in the response itself.
      block "$EXIT_AI_REVIEW_FAILED" "ERROR" \
        "AI review produced no parseable verdict after retries (exit=4); the reviewer did not follow the response schema — see .cache/ai_review/last_raw_response.*.txt" \
        "{\"ai_review_exit\":4}"
      ;;
    *)
      block "$EXIT_AI_REVIEW_FAILED" "ERROR" \
        "AI review returned unexpected exit code $rc" \
        "{\"ai_review_exit\":$rc}"
      ;;
  esac
}

# Doctrine / quality gate — uses `mix check.precommit` when available, but in
# the canonical-runner we only return a verdict; we DO NOT re-execute the full
# mix chain here (the existing `.githooks/pre-commit` already does that). This
# function exists as the integration seam; if AIAD_GATE_DOCTRINE=mix is set,
# we execute the mix layer explicitly.
run_doctrine_check() {
  if [[ "${AIAD_GATE_DOCTRINE:-}" != "mix" ]]; then
    info "doctrine layer delegated to existing pre-commit chain (mix check.precommit)"
    return 0
  fi

  if ! command -v mix >/dev/null 2>&1; then
    block "$EXIT_MISSING_ARTIFACT" "MISSING" \
      "mix binary not on PATH but AIAD_GATE_DOCTRINE=mix requested" \
      "{\"missing\":\"mix\"}"
  fi

  info "running doctrine layer (timeout ${DOCTRINE_TIMEOUT}s)…"

  local rc=0
  trap - ERR
  set +e
  local out doctrine_out
  doctrine_out="$(mktemp)"
  # Same deadline mechanism as the AI layer, and for the same reason: a bare
  # `timeout` here never fired either, which is how a 180s doctrine budget turned
  # into a `mix check.precommit` that sat for half an hour.
  _run_with_deadline "$doctrine_out" "$DOCTRINE_TIMEOUT" mix check.precommit
  rc=$?
  out="$(cat "$doctrine_out" 2>/dev/null || true)"
  rm -f "$doctrine_out"
  set -e
  trap 'on_err $LINENO' ERR

  if [[ $rc -eq 124 || $rc -eq 137 ]]; then
    block "$EXIT_TIMEOUT" "TIMEOUT" \
      "doctrine check exceeded ${DOCTRINE_TIMEOUT}s budget" \
      "{\"timeout_s\":${DOCTRINE_TIMEOUT}}"
  fi

  if [[ $rc -ne 0 ]]; then
    block "$EXIT_DOCTRINE_FAILED" "FAIL" \
      "mix check.precommit failed (exit=$rc)" \
      "{\"mix_exit\":$rc}"
  fi

  info "doctrine layer PASS"
}

# Run the override policy if override metadata is present.
# Returns:
#   0 = no override requested
#   2 = OVERRIDE_ACCEPTED (caller should set $OVERRIDE_ACCEPTED=1)
# Exits via block() on rejection.
run_override_policy() {
  if [[ -z "${AIAD_ALLOW_COMMIT_OVERRIDE:-}" ]]; then
    return 0
  fi

  if [[ ! -x "$OVERRIDE_POLICY" ]]; then
    block "$EXIT_MISSING_ARTIFACT" "MISSING" \
      "override policy script not executable at $OVERRIDE_POLICY but AIAD_ALLOW_COMMIT_OVERRIDE=1 set" \
      "{\"missing\":\"$OVERRIDE_POLICY\"}"
  fi

  info "override requested — invoking policy validator"

  local rc=0
  trap - ERR
  set +e
  "$OVERRIDE_POLICY" --context=pre-commit
  rc=$?

  # NOTE: do NOT re-enable `set -e`/the ERR trap before the `case` below.
  # `return 2` on the accepted path is an intentional non-zero signal to the
  # caller (main(), which is itself invoking this function as a bare
  # statement under `set +e`) — but `set -e`/`set +e` are global shell
  # flags, not function-scoped, so turning errexit back on here would make
  # that `return 2` trip errexit immediately, aborting the whole script
  # before main() ever sees the return value (and before it can run
  # _record_pass for the accepted override). main() already restores both
  # `set -e` and the ERR trap itself right after capturing this function's
  # return code, so it's redundant (and actively harmful) to do it here too.
  # The `block()` calls below exit directly and don't depend on this state.

  case "$rc" in
    0)
      info "OVERRIDE_ACCEPTED"
      return 2
      ;;
    "$EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN")
      block "$EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN" "OVERRIDE_REJECTED" \
        "override attempted on protected branch (forbidden by contract §5.5)" \
        "{\"override_rc\":$rc}"
      ;;
    *)
      block "$EXIT_OVERRIDE_REJECTED" "OVERRIDE_REJECTED" \
        "override policy rejected the override (rc=$rc)" \
        "{\"override_rc\":$rc}"
      ;;
  esac
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
  local mode="${1:-pre-commit}"
  # Exported for run_ai_review, which picks the review target from the phase.
  GATE_MODE="$mode"

  cd "$PROJECT_ROOT"

  # Identity of what is about to be reviewed. Computed up front so every ledger
  # row this run writes — including the override path, which never reaches
  # run_ai_review — carries diff_sha/tree_sha. Never blocks: unknown identity
  # only disables the verdict cache.
  compute_review_identity

  printf '%s🛡  AIAD Commit Gate v%s%s — %s\n' "$BLUE" "$GATE_VERSION" "$NC" "$mode" >&2

  # 1. No-verify sentinel (best-effort)
  if detect_no_verify; then
    block "$EXIT_NO_VERIFY_SUSPECTED" "FAIL" \
      "--no-verify use detected (contract §6.1)" \
      '{"detection":"env_or_reflog"}'
  fi

  # 2. Override policy (short-circuits if accepted)
  local override_accepted=0
  local override_rc=0
  trap - ERR
  set +e
  run_override_policy
  override_rc=$?
  set -e
  trap 'on_err $LINENO' ERR
  if [[ $override_rc -eq 2 ]]; then
    override_accepted=1
  fi

  if [[ $override_accepted -eq 1 ]]; then
    info "override accepted — skipping gate execution per policy"
    _write_report "OVERRIDE_ACCEPTED" 0 \
      "override accepted; gates bypassed per policy §5" \
      '{"override":"accepted"}'
    _record_pass "" 1
    printf '%s✅ OVERRIDE ACCEPTED — commit may proceed.%s\n' "$GREEN" "$NC" >&2
    exit "$EXIT_PASS"
  fi

  # 3. AI review
  run_ai_review

  # 4. Doctrine (optional, opt-in)
  run_doctrine_check

  # 5. PASS
  _write_report "PASS" 0 "all required gates passed" '{}'
  _record_pass "$REUSED_FROM" 0
  printf '%s✅ AIAD Commit Gate: PASS%s\n' "$GREEN" "$NC" >&2
  exit "$EXIT_PASS"
}

main "$@"
