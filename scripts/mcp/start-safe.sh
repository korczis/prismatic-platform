#!/usr/bin/env bash
#
# scripts/mcp/start-safe.sh — Safe MCP server startup wrapper.
#
# Runs preflight first; only emits the start commands for servers that PASS.
# SKIPped servers print a one-line reason and are not started. Forbidden
# packages cause a hard exit.
#
# This wrapper does NOT directly spawn long-lived processes — it prints the
# concrete `npx ...` / `mix mcp.stdio` commands for the supervisor to consume,
# OR (with --exec) launches them itself in the foreground (one server only).
#
# Flags:
#   --dry-run     Print what would be started; never call npx/npm/mix.
#   --exec NAME   Launch a single server NAME in the foreground (foreground
#                 lifetime managed by caller; stdin/stdout proxied via stdio).
#   --json        Print a JSON plan instead of a shell-friendly list.
#   --quiet       Suppress preflight prose; print only the start plan.
#
# Exit codes:
#   0  — preflight passed; plan emitted (or --exec server exited cleanly).
#   1  — preflight FAIL (forbidden package or unresolvable npm pkg).
#   2  — bad flags or env (jq/npm missing, --exec NAME not in plan, etc.).

set -uo pipefail

readonly ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
readonly CONFIG_FILE="${ROOT}/.claude/mcp-servers.json"
readonly PREFLIGHT="${ROOT}/scripts/mcp/preflight.sh"

DRY_RUN=0
EMIT_JSON=0
QUIET=0
EXEC_TARGET=""

usage() {
  cat <<'EOF'
Usage: scripts/mcp/start-safe.sh [--dry-run] [--exec NAME] [--json] [--quiet]

  --dry-run     Print what would be started; never invoke npx/npm/mix.
  --exec NAME   Launch a single MCP server NAME in the foreground.
  --json        Emit JSON start plan instead of shell-friendly list.
  --quiet       Suppress preflight prose; print only the plan/exec result.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --json) EMIT_JSON=1; shift ;;
    --quiet) QUIET=1; shift ;;
    --exec) EXEC_TARGET="${2:-}"; shift 2 || { usage >&2; exit 2; } ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'Unknown flag: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

if [[ ! -x "${PREFLIGHT}" ]]; then
  printf 'Preflight script not found or not executable: %s\n' "${PREFLIGHT}" >&2
  exit 2
fi

# Run preflight in --dry-run when caller is also dry-running (avoid network).
PREFLIGHT_FLAGS=()
[[ "${DRY_RUN}" -eq 1 ]] && PREFLIGHT_FLAGS+=("--dry-run")
[[ "${QUIET}" -eq 1 ]] && PREFLIGHT_FLAGS+=("--quiet")

if ! "${PREFLIGHT}" "${PREFLIGHT_FLAGS[@]}"; then
  printf '\nstart-safe: preflight FAILED — refusing to start any server.\n' >&2
  exit 1
fi

# Build start plan from servers that are enabled, type=stdio, and have all
# required env vars. HTTP servers are not "started" by this wrapper — the
# Phoenix endpoint owns those.
declare -a PLAN_LINES=()
declare -a PLAN_JSON=()

while IFS= read -r entry; do
  name=$(jq -r '.name' <<<"${entry}")
  enabled=$(jq -r '.enabled // true' <<<"${entry}")
  type=$(jq -r '.type // "stdio"' <<<"${entry}")
  command=$(jq -r '.command // empty' <<<"${entry}")
  args=$(jq -r '.args[]? // empty' <<<"${entry}" | tr '\n' ' ')
  skip_envs=$(jq -r '.skipIfMissingEnv[]? // empty' <<<"${entry}")

  if [[ "${enabled}" == "false" ]]; then
    [[ "${QUIET}" -eq 1 ]] || printf '  skip %-32s disabled\n' "${name}" >&2
    continue
  fi
  if [[ "${type}" == "http" ]]; then
    [[ "${QUIET}" -eq 1 ]] || printf '  skip %-32s http (Phoenix-owned)\n' "${name}" >&2
    continue
  fi

  missing=()
  while IFS= read -r v; do
    [[ -z "${v}" ]] && continue
    [[ -z "${!v:-}" ]] && missing+=("${v}")
  done <<<"${skip_envs}"

  if [[ "${#missing[@]}" -gt 0 ]]; then
    [[ "${QUIET}" -eq 1 ]] || printf '  skip %-32s missing env: %s\n' "${name}" "${missing[*]}" >&2
    continue
  fi

  PLAN_LINES+=("${name}|${command} ${args}")
  PLAN_JSON+=("$(jq -nc --arg n "${name}" --arg c "${command}" --arg a "${args}" '{server:$n,command:$c,args:$a}')")
done < <(jq -c '.mcpServers | to_entries[] | {name: .key} + .value' "${CONFIG_FILE}")

# --exec single-server foreground launcher.
if [[ -n "${EXEC_TARGET}" ]]; then
  for line in "${PLAN_LINES[@]}"; do
    name="${line%%|*}"
    cmdline="${line#*|}"
    if [[ "${name}" == "${EXEC_TARGET}" ]]; then
      if [[ "${DRY_RUN}" -eq 1 ]]; then
        printf 'would-exec: %s\n' "${cmdline}"
        exit 0
      fi
      printf 'exec %s: %s\n' "${name}" "${cmdline}" >&2
      exec ${cmdline}
    fi
  done
  printf 'start-safe: --exec target not in plan: %s\n' "${EXEC_TARGET}" >&2
  exit 2
fi

# Print the start plan.
if [[ "${EMIT_JSON}" -eq 1 ]]; then
  printf '{"plan":[%s]}\n' "$(IFS=,; printf '%s' "${PLAN_JSON[*]}")"
else
  printf '\nstart plan (%d servers):\n' "${#PLAN_LINES[@]}"
  for line in "${PLAN_LINES[@]}"; do
    name="${line%%|*}"
    cmdline="${line#*|}"
    printf '  %-32s %s\n' "${name}" "${cmdline}"
  done
fi

exit 0
