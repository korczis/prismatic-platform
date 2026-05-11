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
# Inputs (env):
#   AIAD_ALLOW_COMMIT_OVERRIDE   must be "1"
#   AIAD_OVERRIDE_TRAILERS_FROM  path to a file containing the commit message
#                                 trailers (default: $GIT_DIR/COMMIT_EDITMSG)
#   AIAD_OVERRIDE_BRANCH         override the detected branch (testing only)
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

# ---------------------------------------------------------------------------

reject() {
  local code="$1"; shift
  printf '[aiad-override-policy] REJECT (code=%d): %s\n' "$code" "$*" >&2
  exit "$code"
}

accept_log() {
  local id="$1" reason="$2" approver="$3" scope="$4" branch="$5"
  local ts user host
  ts="$(date -u +%FT%TZ)"
  user="${USER:-$(id -un 2>/dev/null || echo unknown)}"
  host="$(hostname 2>/dev/null || echo unknown)"
  # Escape JSON specials minimally
  local r="${reason//\\/\\\\}"; r="${r//\"/\\\"}"
  local a="${approver//\\/\\\\}"; a="${a//\"/\\\"}"
  printf '{"ts":"%s","type":"override_accepted","id":"%s","reason":"%s","approver":"%s","scope":"%s","branch":"%s","user":"%s","hostname":"%s"}\n' \
    "$ts" "$id" "$r" "$a" "$scope" "$branch" "$user" "$host" >> "$AUDIT_OVERRIDES"
}

# ---------------------------------------------------------------------------

# 1. Env gate
if [[ "${AIAD_ALLOW_COMMIT_OVERRIDE:-}" != "1" ]]; then
  reject "$EXIT_OVERRIDE_REJECTED" "AIAD_ALLOW_COMMIT_OVERRIDE=1 is required (contract §5.2)"
fi

# 2. Read trailers
trailers_file="${AIAD_OVERRIDE_TRAILERS_FROM:-}"
if [[ -z "$trailers_file" ]]; then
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
branch="${AIAD_OVERRIDE_BRANCH:-$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)}"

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

if is_protected_branch "$branch"; then
  reject "$EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN" "branch '$branch' is protected (contract §5.5)"
fi

# 4. Forbidden scope check
IFS=',' read -r -a scope_list <<< "$scope"
forbidden_scopes="${AIAD_FORBIDDEN_OVERRIDE_SCOPES:-$FORBIDDEN_OVERRIDE_SCOPES_DEFAULT}"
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
accept_log "$id" "$reason" "$approver" "$scope" "$branch"
printf '[aiad-override-policy] OVERRIDE_ACCEPTED: id=%s scope=%s branch=%s\n' "$id" "$scope" "$branch" >&2
exit "$EXIT_PASS"
