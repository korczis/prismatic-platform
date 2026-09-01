#!/bin/sh
# log-user-prompt.sh — Claude Code UserPromptSubmit adapter for the .ai/
# prompt-provenance protocol.
#
# Reads the hook JSON payload from stdin, extracts the raw prompt bytes with
# jq, and stores them via scripts/prompt-log. Fail-open by design: every
# failure path prints one generic diagnostic to stderr and exits 0 so the
# prompt is never blocked. Never writes to stdout (Claude Code injects hook
# stdout into context) and never echoes the prompt or payload.
#
# Trust boundary: CLAUDE_PROJECT_DIR is supplied by Claude Code itself from
# the project's own .claude/settings.json registration — the same trust level
# as the hook config that decides to run this script at all. Anyone able to
# forge it could already run arbitrary hook commands, so it is treated as
# trusted here and only sanity-checked via git rev-parse inside prompt-log.
set -u

payload_file=
prompt_file=
# shellcheck disable=SC2329 # invoked indirectly via the trap below
cleanup() {
  if [ -n "$payload_file" ]; then rm -f "$payload_file"; fi
  if [ -n "$prompt_file" ]; then rm -f "$prompt_file"; fi
}
trap cleanup EXIT HUP INT TERM

bail() {
  echo "prompt-provenance hook: prompt was not recorded" >&2
  exit 0
}

is_identifier() {
  case $1 in
    '' | [!A-Za-z0-9]*) return 1 ;;
  esac
  case $1 in
    *[!A-Za-z0-9._-]*) return 1 ;;
  esac
  return 0
}

# shellcheck disable=SC1007 # CDPATH= is a deliberate empty assignment scoped to cd
script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd) || script_dir=

repository=${CLAUDE_PROJECT_DIR:-}
if [ -z "$repository" ] && [ -n "$script_dir" ]; then
  # shellcheck disable=SC1007 # CDPATH= is a deliberate empty assignment scoped to cd
  repository=$(CDPATH= cd -- "$script_dir/../.." && pwd) || repository=
fi
[ -n "$repository" ] || bail

command -v jq >/dev/null 2>&1 || bail

# Temp files live outside the repository so raw prompt bytes never appear in
# the worktree except as the final published record.
payload_file=$(mktemp "${TMPDIR:-/tmp}/claude-hook-payload.XXXXXX") || bail
prompt_file=$(mktemp "${TMPDIR:-/tmp}/claude-hook-prompt.XXXXXX") || bail

cat > "$payload_file" 2>/dev/null || bail

verdict=$(jq -r '
    if type != "object" then "bad"
    elif .hook_event_name != "UserPromptSubmit" then "bad"
    elif (.prompt | type) != "string" then "bad"
    else "ok" end
  ' < "$payload_file" 2>/dev/null) || bail
[ "$verdict" = ok ] || bail

jq -j '.prompt' < "$payload_file" > "$prompt_file" 2>/dev/null || bail

session_id=$(jq -r '
    if (.session_id | type) == "string" then .session_id else "" end
  ' < "$payload_file" 2>/dev/null) || session_id=
if [ -n "$session_id" ] && ! is_identifier "$session_id"; then
  session_id=
fi

if [ -n "$session_id" ]; then
  "$repository"/scripts/prompt-log \
    --client claude-code \
    --session-id "$session_id" \
    --repository "$repository" \
    < "$prompt_file" > /dev/null 2>&1 || bail
else
  "$repository"/scripts/prompt-log \
    --client claude-code \
    --repository "$repository" \
    < "$prompt_file" > /dev/null 2>&1 || bail
fi

exit 0
