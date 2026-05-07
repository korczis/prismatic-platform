#!/usr/bin/env bash
#
# scripts/mcp/preflight.sh — MCP server preflight validator.
#
# Reads .claude/mcp.allowlist.json + .claude/mcp-servers.json. For each enabled
# stdio server: verifies the npm package exists (`npm view <pkg> version`).
# Verifies required env vars are present. Prints a PASS/SKIP/FAIL table.
#
# Exit codes:
#   0  — all enabled servers PASS or SKIP (e.g., missing env). No invalid pkgs.
#   1  — at least one enabled stdio server has an invalid/missing npm package
#        (FAIL); or a forbidden package leaked into mcp-servers.json.
#   2  — preconditions not met (jq/npm missing, config files unreadable).
#
# Flags:
#   --dry-run  Skip `npm view` network calls; only validate forbidden-package
#              constraint and required env-var presence.
#   --json     Emit machine-readable JSON summary in addition to the table.
#   --quiet    Suppress per-server prose; print only the final summary line.
#
# Conventions:
#   * Disabled servers ("enabled": false) are reported as SKIP and never cause
#     a non-zero exit.
#   * Servers with a "skipIfMissingEnv" array are SKIPPED when any listed env
#     var is empty/unset.
#   * "type": "http" servers do not require npm; their preflight only checks
#     that any "tokenEnv" is reachable (informational SKIP if missing).
#

set -uo pipefail

readonly ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
readonly CONFIG_FILE="${ROOT}/.claude/mcp-servers.json"
readonly ALLOWLIST_FILE="${ROOT}/.claude/mcp.allowlist.json"

DRY_RUN=0
EMIT_JSON=0
QUIET=0
EXIT_CODE=0
PASS_COUNT=0
SKIP_COUNT=0
FAIL_COUNT=0

declare -a JSON_ROWS=()

color() {
  if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    printf '\033[%sm%s\033[0m' "$1" "$2"
  else
    printf '%s' "$2"
  fi
}

log_pass() {
  PASS_COUNT=$((PASS_COUNT + 1))
  [[ "${QUIET}" -eq 1 ]] && return 0
  printf '  %s  %-32s %s\n' "$(color '32' 'PASS')" "$1" "${2:-}"
}

log_skip() {
  SKIP_COUNT=$((SKIP_COUNT + 1))
  [[ "${QUIET}" -eq 1 ]] && return 0
  printf '  %s  %-32s %s\n' "$(color '33' 'SKIP')" "$1" "${2:-}"
}

log_fail() {
  FAIL_COUNT=$((FAIL_COUNT + 1))
  EXIT_CODE=1
  printf '  %s  %-32s %s\n' "$(color '31' 'FAIL')" "$1" "${2:-}"
}

usage() {
  cat <<'EOF'
Usage: scripts/mcp/preflight.sh [--dry-run] [--json] [--quiet]

  --dry-run  Skip `npm view` network calls; only validate forbidden-package
             constraint and required env-var presence.
  --json     Emit machine-readable JSON summary on stdout (in addition to the
             human-readable table on stderr).
  --quiet    Suppress per-server prose; print only the final summary line.
EOF
}

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --json)    EMIT_JSON=1 ;;
    --quiet)   QUIET=1 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'Unknown flag: %s\n' "$arg" >&2; usage >&2; exit 2 ;;
  esac
done

require_tool() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf 'Required tool not found: %s\n' "$1" >&2
    exit 2
  fi
}

require_tool jq
[[ "${DRY_RUN}" -eq 0 ]] && require_tool npm

if [[ ! -r "${CONFIG_FILE}" ]]; then
  printf 'Config file not readable: %s\n' "${CONFIG_FILE}" >&2
  exit 2
fi
if [[ ! -r "${ALLOWLIST_FILE}" ]]; then
  printf 'Allowlist file not readable: %s\n' "${ALLOWLIST_FILE}" >&2
  exit 2
fi

[[ "${QUIET}" -eq 1 ]] || printf '\nMCP Preflight Validator\n  config:    %s\n  allowlist: %s\n  dry_run:   %s\n\n' \
  "${CONFIG_FILE}" "${ALLOWLIST_FILE}" "${DRY_RUN}"

# 1) Forbidden-package gate. If any forbidden package appears in mcp-servers.json
# under args[], that's a hard FAIL regardless of `enabled`.
mapfile -t FORBIDDEN < <(jq -r '.forbidden_packages[]' "${ALLOWLIST_FILE}")

LEAKED=()
for pkg in "${FORBIDDEN[@]}"; do
  if grep -qF "\"${pkg}\"" "${CONFIG_FILE}"; then
    LEAKED+=("${pkg}")
  fi
done

if [[ "${#LEAKED[@]}" -gt 0 ]]; then
  printf '%s Forbidden packages leaked into mcp-servers.json:\n' "$(color '31' 'FAIL')"
  for pkg in "${LEAKED[@]}"; do
    printf '   - %s\n' "${pkg}"
  done
  EXIT_CODE=1
  FAIL_COUNT=$((FAIL_COUNT + ${#LEAKED[@]}))
fi

# 2) Per-server validation.
[[ "${QUIET}" -eq 1 ]] || printf '\n  %-6s %-32s %s\n' "STATE" "SERVER" "DETAIL"
[[ "${QUIET}" -eq 1 ]] || printf '  %-6s %-32s %s\n' "------" "------" "------"

# Helper: check whether all listed env vars are non-empty.
all_env_set() {
  for var in "$@"; do
    [[ -z "${!var:-}" ]] && return 1
  done
  return 0
}

# Iterate via `jq -c` so each server is one JSON line.
while IFS= read -r entry; do
  name=$(jq -r '.name' <<<"${entry}")
  enabled=$(jq -r '.enabled // true' <<<"${entry}")
  type=$(jq -r '.type // "stdio"' <<<"${entry}")
  command=$(jq -r '.command // empty' <<<"${entry}")
  pkg=$(jq -r '.args[]? | select(test("^@?[a-zA-Z][a-zA-Z0-9_/.-]*$"))' <<<"${entry}" \
        | grep -vE '^-y$' | head -n1)
  skip_envs=$(jq -r '.skipIfMissingEnv[]? // empty' <<<"${entry}")

  if [[ "${enabled}" == "false" ]]; then
    log_skip "${name}" "disabled in config"
    JSON_ROWS+=("$(jq -nc --arg n "${name}" --arg s "skip" --arg r "disabled" '{server:$n,state:$s,reason:$r}')")
    continue
  fi

  if [[ "${type}" == "http" ]]; then
    token_env=$(jq -r '.auth.tokenEnv // empty' <<<"${entry}")
    if [[ -n "${token_env}" ]] && ! all_env_set "${token_env}"; then
      log_skip "${name}" "http server: ${token_env} unset"
      JSON_ROWS+=("$(jq -nc --arg n "${name}" --arg s "skip" --arg r "missing_${token_env}" '{server:$n,state:$s,reason:$r}')")
    else
      log_pass "${name}" "http transport"
      JSON_ROWS+=("$(jq -nc --arg n "${name}" --arg s "pass" --arg r "http" '{server:$n,state:$s,reason:$r}')")
    fi
    continue
  fi

  # stdio path
  if [[ -n "${skip_envs}" ]]; then
    missing=()
    while IFS= read -r v; do
      [[ -z "${v}" ]] && continue
      [[ -z "${!v:-}" ]] && missing+=("${v}")
    done <<<"${skip_envs}"
    if [[ "${#missing[@]}" -gt 0 ]]; then
      log_skip "${name}" "missing env: ${missing[*]}"
      JSON_ROWS+=("$(jq -nc --arg n "${name}" --arg s "skip" --arg r "missing_env:${missing[*]}" '{server:$n,state:$s,reason:$r}')")
      continue
    fi
  fi

  if [[ "${command}" == "mix" ]]; then
    log_pass "${name}" "in-tree mix task"
    JSON_ROWS+=("$(jq -nc --arg n "${name}" --arg s "pass" --arg r "mix" '{server:$n,state:$s,reason:$r}')")
    continue
  fi

  if [[ -z "${pkg}" ]]; then
    log_fail "${name}" "no resolvable npm package in args"
    JSON_ROWS+=("$(jq -nc --arg n "${name}" --arg s "fail" --arg r "no_package" '{server:$n,state:$s,reason:$r}')")
    continue
  fi

  # Cross-check: must NOT be on forbidden list.
  for forbidden in "${FORBIDDEN[@]}"; do
    if [[ "${pkg}" == "${forbidden}" ]]; then
      log_fail "${name}" "forbidden package: ${pkg}"
      JSON_ROWS+=("$(jq -nc --arg n "${name}" --arg s "fail" --arg r "forbidden:${pkg}" '{server:$n,state:$s,reason:$r}')")
      continue 2
    fi
  done

  if [[ "${DRY_RUN}" -eq 1 ]]; then
    log_pass "${name}" "dry-run: ${pkg}"
    JSON_ROWS+=("$(jq -nc --arg n "${name}" --arg s "pass" --arg r "dry_run:${pkg}" '{server:$n,state:$s,reason:$r}')")
    continue
  fi

  # Real npm view. 10s timeout to avoid hanging the whole pipeline.
  if version=$(timeout 10 npm view "${pkg}" version 2>/dev/null) && [[ -n "${version}" ]]; then
    log_pass "${name}" "${pkg}@${version}"
    JSON_ROWS+=("$(jq -nc --arg n "${name}" --arg s "pass" --arg r "${pkg}@${version}" '{server:$n,state:$s,reason:$r}')")
  else
    log_fail "${name}" "npm package not resolvable: ${pkg}"
    JSON_ROWS+=("$(jq -nc --arg n "${name}" --arg s "fail" --arg r "unresolvable:${pkg}" '{server:$n,state:$s,reason:$r}')")
  fi
done < <(jq -c '.mcpServers | to_entries[] | {name: .key} + .value' "${CONFIG_FILE}")

# 3) Summary.
SUMMARY=$(printf 'preflight: pass=%d skip=%d fail=%d' \
  "${PASS_COUNT}" "${SKIP_COUNT}" "${FAIL_COUNT}")

if [[ "${EXIT_CODE}" -eq 0 ]]; then
  printf '\n%s %s\n' "$(color '32' 'OK')" "${SUMMARY}"
else
  printf '\n%s %s\n' "$(color '31' 'FAIL')" "${SUMMARY}"
fi

if [[ "${EMIT_JSON}" -eq 1 ]]; then
  printf '{"summary":"%s","exit_code":%d,"servers":[%s]}\n' \
    "${SUMMARY}" "${EXIT_CODE}" \
    "$(IFS=,; printf '%s' "${JSON_ROWS[*]}")"
fi

exit "${EXIT_CODE}"
