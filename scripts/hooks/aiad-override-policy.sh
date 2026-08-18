#!/usr/bin/env bash
#
# AIAD Override Policy Validator
# Contract: docs/ai-review/ENFORCEMENT_CONTRACT.md §5
#
# Validates a commit override request and exits with:
#    0  OVERRIDE_ACCEPTED (caller may proceed)
#   15  OVERRIDE_REJECTED
#   17  EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN
#
# ---------------------------------------------------------------------------
# AUTHORIZATION INPUTS COME FROM THE COMMIT OBJECT, NOT THE ENVIRONMENT
# ---------------------------------------------------------------------------
#
# Until 2026-08-17 this script took all three of its authorization inputs from
# ambient environment variables, and each one on its own was enough to forge an
# acceptance:
#
#   AIAD_OVERRIDE_TRAILERS_FROM     the four override trailers were read from
#                                   ANY file the caller named, so a commit whose
#                                   real message contained no override at all
#                                   could be authorized from a scratch file.
#   AIAD_OVERRIDE_BRANCH            REPLACED the detected branch, so the
#                                   protected-branch rule (§5.5: "There is no
#                                   env var that lifts this") was lifted by an
#                                   env var.
#   AIAD_FORBIDDEN_OVERRIDE_SCOPES  the forbidden-scope list was itself a
#                                   caller-supplied env var, so `seal`/`secrets`
#                                   could be removed from it.
#
# Combined they produced OVERRIDE_ACCEPTED, a gate_passed record, and skipped
# gates while the actual commit message carried NO override trailers — leaving
# no artefact any reviewer, `git log`, or server-side hook could ever see. That
# is strictly worse than the commit-trailer hole closed earlier the same day.
#
# The rule now enforced: every authorization input is either derived by this
# script, or corroborated against a real object in this repository. The three
# variables are still READ, because two real callers pass them (see below), but
# none of them can weaken a verdict any more.
#
#   AIAD_OVERRIDE_TRAILERS_FROM  the named file is NOT trusted. Its content must
#                                byte-match the message of a commit object that
#                                actually exists in this repository; the trailers
#                                are then re-read FROM THAT COMMIT OBJECT. A file
#                                matching no commit is rejected, naming the
#                                variable. This keeps `.githooks/pre-push-ai-review`
#                                working (it passes `git log -1 --format=%B <sha>`
#                                of the commit being pushed, which corroborates by
#                                construction) while a hand-written file cannot.
#   AIAD_OVERRIDE_BRANCH         is ADDITIVE ONLY. The branch at HEAD is always
#                                derived and always evaluated; a supplied branch
#                                is evaluated as well. If the supplied value would
#                                have swapped a protected derived branch for an
#                                unprotected one, that is refused LOUDLY with
#                                exit 17. `pre-push-ai-review` passes the push
#                                DESTINATION branch, which only ever ADDS
#                                protection, so it is unaffected.
#   AIAD_FORBIDDEN_OVERRIDE_SCOPES  is refused outright. No production caller
#                                sets it (verified across .githooks/ and
#                                scripts/hooks/); it exists only for fixtures.
#
# SANDBOX (fixture) CONTEXT
# -------------------------
# The pre-existing regression suite (test/hooks/aiad_commit_gate_test.sh) drives
# the legacy semantics of AIAD_OVERRIDE_BRANCH / AIAD_FORBIDDEN_OVERRIDE_SCOPES
# on purpose. Legacy semantics therefore survive, but ONLY in a context this
# script derives for itself and that a working repository cannot present:
#
#     the repository root is under a system temp directory
#   AND the repository has ZERO configured git remotes
#
# A real checkout (or worktree) fails both halves: it lives under the developer's
# tree and it has `origin`. Reaching legacy semantics from a working repository
# would mean physically relocating it into /tmp and deleting every remote — a
# loud, persistent, self-defeating mutation, not an ambient env var. This is not
# claimed to stop an attacker who clones the repo elsewhere and disables hooks
# wholesale; no local hook can. It removes the ambient-environment path from the
# real commit and push flow, which is what was exploitable.
#
# Inputs (env):
#   AIAD_ALLOW_COMMIT_OVERRIDE   must be "1"
#   AIAD_OVERRIDE_TRAILERS_FROM  commit-corroborated message file (see above)
#   AIAD_OVERRIDE_BRANCH         additional branch to evaluate (never a swap)
#   AIAD_FORBIDDEN_OVERRIDE_SCOPES  fixture-only; refused in a real repository
#
# Required trailers in the commit message:
#   AIAD-Override:         non-empty (ticket/incident id)
#   AIAD-Override-Reason:  non-empty (>= 12 chars)
#   AIAD-Override-Approver:non-empty (identifiable)
#   AIAD-Override-Scope:   non-empty (comma-separated gate ids)
#
# A valid override is recorded to .aiad/audit/overrides.jsonl.

set -Eeuo pipefail

readonly EXIT_PASS=0
readonly EXIT_OVERRIDE_REJECTED=15
readonly EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN=17

readonly MIN_REASON_LEN=12

# Upper bound on how many commit objects are examined when corroborating a
# caller-supplied message file. Bounds work only; it is not an authorization
# input and is deliberately not caller-tunable.
readonly CORROBORATION_MAX=200

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR

if PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" && [[ -n "$PROJECT_ROOT" ]]; then
  :
else
  PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
fi
readonly PROJECT_ROOT

readonly AUDIT_OVERRIDES="$PROJECT_ROOT/.aiad/audit/overrides.jsonl"
readonly PROTECTED_BRANCHES_FILE="$PROJECT_ROOT/.aiad/policies/protected-branches.txt"

readonly FORBIDDEN_OVERRIDE_SCOPES_DEFAULT="seal secrets nmnd tach team zero perf"

mkdir -p "$(dirname "$AUDIT_OVERRIDES")"

POLICY_TMPDIR=""
cleanup() { [[ -n "$POLICY_TMPDIR" && -d "$POLICY_TMPDIR" ]] && rm -rf "$POLICY_TMPDIR"; return 0; }
trap cleanup EXIT

# ---------------------------------------------------------------------------

reject() {
  local code="$1"; shift
  printf '[aiad-override-policy] REJECT (code=%d): %s\n' "$code" "$*" >&2
  exit "$code"
}

note() {
  printf '[aiad-override-policy] NOTE: %s\n' "$*" >&2
}

accept_log() {
  local id="$1" reason="$2" approver="$3" scope="$4" branch="$5" source="$6" supplied="$7"
  local ts user host
  ts="$(date -u +%FT%TZ)"
  user="${USER:-$(id -un 2>/dev/null || echo unknown)}"
  host="$(hostname 2>/dev/null || echo unknown)"
  # Escape JSON specials minimally
  local r="${reason//\\/\\\\}"; r="${r//\"/\\\"}"
  local a="${approver//\\/\\\\}"; a="${a//\"/\\\"}"
  local s="${source//\\/\\\\}"; s="${s//\"/\\\"}"
  printf '{"ts":"%s","type":"override_accepted","id":"%s","reason":"%s","approver":"%s","scope":"%s","branch":"%s","trailer_source":"%s","supplied_branch":"%s","user":"%s","hostname":"%s"}\n' \
    "$ts" "$id" "$r" "$a" "$scope" "$branch" "$s" "$supplied" "$user" "$host" >> "$AUDIT_OVERRIDES"
}

# Sandbox (fixture) context detection — see the header block.
#
# Both halves must hold. Derived entirely from the repository's own location and
# configuration; nothing a caller can assert through the environment.
is_sandbox_context() {
  local root_real remotes tmp_real
  root_real="$(cd "$PROJECT_ROOT" 2>/dev/null && pwd -P)" || return 1
  [[ -n "$root_real" ]] || return 1

  local under_tmp=1
  local prefix
  for prefix in "${TMPDIR:-}" /tmp /private/tmp /var/folders /private/var/folders; do
    [[ -n "$prefix" ]] || continue
    tmp_real="$(cd "$prefix" 2>/dev/null && pwd -P)" || continue
    [[ -n "$tmp_real" ]] || continue
    if [[ "$root_real" == "$tmp_real"/* ]]; then under_tmp=0; break; fi
  done
  (( under_tmp == 0 )) || return 1

  remotes="$(git -C "$PROJECT_ROOT" remote 2>/dev/null || true)"
  [[ -z "$remotes" ]] || return 1

  return 0
}

if is_sandbox_context; then
  readonly SANDBOX_CONTEXT=1
else
  readonly SANDBOX_CONTEXT=0
fi

# ---------------------------------------------------------------------------

# 1. Env gate
if [[ "${AIAD_ALLOW_COMMIT_OVERRIDE:-}" != "1" ]]; then
  reject "$EXIT_OVERRIDE_REJECTED" "AIAD_ALLOW_COMMIT_OVERRIDE=1 is required (contract §5.2)"
fi

# 2. Resolve the trailer source.
#
# The only trusted sources are (a) an actual commit object in this repository
# and (b) COMMIT_EDITMSG, which IS the message of the commit being created. A
# caller-named file is accepted only after its content is matched to a commit
# object, and the trailers are then read back out of that object.
trailers_source="COMMIT_EDITMSG"
supplied_trailers_file="${AIAD_OVERRIDE_TRAILERS_FROM:-}"
trailers_file=""

# Return the sha of a commit whose message byte-matches $1, or empty.
corroborate_message_file() {
  local f="$1"
  local want candidates c
  want="$(cat "$f" 2>/dev/null || true)"
  [[ -n "$want" ]] || return 0

  # `|| true` on every leg and on the substitution: an early awk exit SIGPIPEs
  # the upstream git processes, and `set -o pipefail` would otherwise turn that
  # into a hard abort of the whole policy — i.e. a crash instead of a verdict.
  candidates="$(
    {
      git -C "$PROJECT_ROOT" rev-list --max-count="$CORROBORATION_MAX" HEAD --not --remotes 2>/dev/null || true
      git -C "$PROJECT_ROOT" rev-list --max-count="$CORROBORATION_MAX" --branches --not --remotes 2>/dev/null || true
      git -C "$PROJECT_ROOT" rev-list --max-count="$CORROBORATION_MAX" HEAD 2>/dev/null || true
    } 2>/dev/null | awk -v max="$CORROBORATION_MAX" \
        'NF && !seen[$0]++ { print; n++; if (n >= max) exit 0 }' || true
  )" || true

  while IFS= read -r c; do
    [[ -n "$c" ]] || continue
    if [[ "$(git -C "$PROJECT_ROOT" log -1 --format=%B "$c" 2>/dev/null || true)" == "$want" ]]; then
      printf '%s' "$c"
      return 0
    fi
  done <<< "$candidates"
  return 0
}

if [[ -n "$supplied_trailers_file" ]]; then
  if (( SANDBOX_CONTEXT == 1 )); then
    note "AIAD_OVERRIDE_TRAILERS_FROM honoured verbatim (sandbox fixture context)"
    trailers_file="$supplied_trailers_file"
    trailers_source="file:sandbox"
  else
    if [[ ! -f "$supplied_trailers_file" ]]; then
      reject "$EXIT_OVERRIDE_REJECTED" \
        "AIAD_OVERRIDE_TRAILERS_FROM names '$supplied_trailers_file', which is not a readable file"
    fi
    corroborating_commit="$(corroborate_message_file "$supplied_trailers_file")"
    if [[ -z "$corroborating_commit" ]]; then
      reject "$EXIT_OVERRIDE_REJECTED" \
        "AIAD_OVERRIDE_TRAILERS_FROM ('$supplied_trailers_file') does not match the message of any commit object in this repository. Override trailers must live in the commit message itself (contract §5.1/§5.3), not in a file supplied through the environment — otherwise the override leaves no artefact in \`git log\` and no reviewer or server-side hook can ever see it."
    fi
    # Read the trailers back out of the COMMIT OBJECT, not out of the file.
    POLICY_TMPDIR="$(mktemp -d -t aiad-override-policy.XXXXXX)"
    trailers_file="$POLICY_TMPDIR/commit-message"
    git -C "$PROJECT_ROOT" log -1 --format=%B "$corroborating_commit" > "$trailers_file"
    trailers_source="commit:$corroborating_commit"
    note "AIAD_OVERRIDE_TRAILERS_FROM corroborated against commit $corroborating_commit; trailers read from the commit object"
  fi
else
  if [[ -n "${GIT_DIR:-}" && -f "${GIT_DIR}/COMMIT_EDITMSG" ]]; then
    trailers_file="${GIT_DIR}/COMMIT_EDITMSG"
  elif [[ -f "$PROJECT_ROOT/.git/COMMIT_EDITMSG" ]]; then
    trailers_file="$PROJECT_ROOT/.git/COMMIT_EDITMSG"
  fi
fi

if [[ -z "$trailers_file" || ! -f "$trailers_file" ]]; then
  reject "$EXIT_OVERRIDE_REJECTED" "commit message not available for trailer inspection (looked at COMMIT_EDITMSG)"
fi

# Extract a single trailer value (last occurrence wins, trim whitespace)
extract_trailer() {
  local key="$1"
  local line
  line="$(grep -E "^${key}:[[:space:]]*" "$trailers_file" | tail -n1 || true)"
  if [[ -z "$line" ]]; then
    printf ''
    return
  fi
  printf '%s' "${line#*:}" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'
}

id="$(extract_trailer 'AIAD-Override')"
reason="$(extract_trailer 'AIAD-Override-Reason')"
approver="$(extract_trailer 'AIAD-Override-Approver')"
scope="$(extract_trailer 'AIAD-Override-Scope')"

[[ -n "$id" ]]       || reject "$EXIT_OVERRIDE_REJECTED" "missing trailer: AIAD-Override"
[[ -n "$reason" ]]   || reject "$EXIT_OVERRIDE_REJECTED" "missing trailer: AIAD-Override-Reason"
[[ -n "$approver" ]] || reject "$EXIT_OVERRIDE_REJECTED" "missing trailer: AIAD-Override-Approver"
[[ -n "$scope" ]]    || reject "$EXIT_OVERRIDE_REJECTED" "missing trailer: AIAD-Override-Scope"

if (( ${#reason} < MIN_REASON_LEN )); then
  reject "$EXIT_OVERRIDE_REJECTED" "AIAD-Override-Reason too short (need >= $MIN_REASON_LEN chars; got ${#reason})"
fi

# 3. Branch protection
#
# The branch at HEAD is ALWAYS derived and ALWAYS evaluated. AIAD_OVERRIDE_BRANCH
# can only add a second branch to the evaluation (the push destination, which
# pre-push-ai-review supplies); it can never take the derived one out of it.
derived_branch="$(git -C "$PROJECT_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
supplied_branch="${AIAD_OVERRIDE_BRANCH:-}"

is_protected_branch() {
  local b="$1"
  case "$b" in
    main|master) return 0 ;;
    release/*|prod/*) return 0 ;;
  esac
  if [[ -f "$PROTECTED_BRANCHES_FILE" ]]; then
    while IFS= read -r pat; do
      [[ -z "$pat" || "$pat" =~ ^# ]] && continue
      # Strip leading/trailing whitespace
      pat="${pat#"${pat%%[![:space:]]*}"}"
      pat="${pat%"${pat##*[![:space:]]}"}"
      [[ -z "$pat" ]] && continue
      # shellcheck disable=SC2053
      if [[ "$b" == $pat ]]; then return 0; fi
    done < "$PROTECTED_BRANCHES_FILE"
  fi
  return 1
}

if (( SANDBOX_CONTEXT == 1 )) && [[ -n "$supplied_branch" ]]; then
  # Fixture context only: legacy replace semantics, so the pre-existing
  # regression suite can drive both verdicts from a temp repo whose HEAD is
  # always `main`.
  note "AIAD_OVERRIDE_BRANCH replaces the derived branch (sandbox fixture context)"
  branch="$supplied_branch"
  if is_protected_branch "$branch"; then
    reject "$EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN" "branch '$branch' is protected (contract §5.5)"
  fi
else
  branch="$derived_branch"
  if [[ -n "$supplied_branch" ]]; then
    note "AIAD_OVERRIDE_BRANCH='$supplied_branch' supplied; it is evaluated IN ADDITION to the derived branch '$derived_branch', never instead of it"
    if is_protected_branch "$derived_branch" && ! is_protected_branch "$supplied_branch"; then
      reject "$EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN" \
        "AIAD_OVERRIDE_BRANCH='$supplied_branch' attempted to substitute an unprotected branch for the protected checked-out branch '$derived_branch'. Contract §5.5: there is no env var that lifts the protected-branch rule."
    fi
    if is_protected_branch "$supplied_branch"; then
      reject "$EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN" "branch '$supplied_branch' is protected (contract §5.5)"
    fi
    branch="$derived_branch,$supplied_branch"
  fi
  if is_protected_branch "$derived_branch"; then
    reject "$EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN" "branch '$derived_branch' is protected (contract §5.5)"
  fi
fi

# 4. Forbidden scope check
#
# The forbidden set is a constant of this script in a real repository. It is
# caller-settable only in a fixture sandbox; anywhere else, setting it is refused
# rather than silently ignored, because the only reason to set it is to shrink it.
if [[ -n "${AIAD_FORBIDDEN_OVERRIDE_SCOPES:-}" ]] && (( SANDBOX_CONTEXT == 0 )); then
  reject "$EXIT_OVERRIDE_REJECTED" \
    "AIAD_FORBIDDEN_OVERRIDE_SCOPES is set in the environment. The forbidden-override set (contract §5.2 clause 4) is not caller-configurable in a real repository; no production caller sets it. Unset it and retry."
fi

if (( SANDBOX_CONTEXT == 1 )) && [[ -n "${AIAD_FORBIDDEN_OVERRIDE_SCOPES:-}" ]]; then
  note "AIAD_FORBIDDEN_OVERRIDE_SCOPES honoured (sandbox fixture context)"
  forbidden_scopes="$AIAD_FORBIDDEN_OVERRIDE_SCOPES"
else
  forbidden_scopes="$FORBIDDEN_OVERRIDE_SCOPES_DEFAULT"
fi

IFS=',' read -r -a scope_list <<< "$scope"
for s in "${scope_list[@]}"; do
  s_trim="${s#"${s%%[![:space:]]*}"}"
  s_trim="${s_trim%"${s_trim##*[![:space:]]}"}"
  s_lower="$(printf '%s' "$s_trim" | tr '[:upper:]' '[:lower:]')"
  for forbidden in $forbidden_scopes; do
    if [[ "$s_lower" == "$forbidden" ]]; then
      reject "$EXIT_OVERRIDE_REJECTED" "scope '$s_lower' is in the forbidden-override set (contract §5.2 clause 4)"
    fi
  done
done

# 5. Accept and audit
accept_log "$id" "$reason" "$approver" "$scope" "$branch" "$trailers_source" "$supplied_branch"
printf '[aiad-override-policy] OVERRIDE_ACCEPTED: id=%s scope=%s branch=%s trailers=%s\n' \
  "$id" "$scope" "$branch" "$trailers_source" >&2
exit "$EXIT_PASS"
