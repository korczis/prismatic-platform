#!/usr/bin/env bash
# scripts/worktree-env.sh — Source this to activate a worktree's isolated env.
#
# Usage (from the worktree directory):
#   source scripts/worktree-env.sh
#
# This file is a FACADE: it runs `wt env --export`, which delegates to the
# canonical substrate (`mix dev.env`, apps/prismatic_dev, via
# scripts/dev/prismatic-dev). Nothing is computed here.
#
# What it sets:
#   PRISMATIC_WORKTREE_ID         — canonical id (agent-purpose-timestamp)
#   PRISMATIC_WORKTREE_PATH       — absolute worktree path
#   PRISMATIC_WORKTREE_BRANCH     — wt/agent/purpose/timestamp
#   PRISMATIC_LOG_DIR             — tmp/worktrees/<id>/logs
#   PRISMATIC_TMP_DIR             — tmp/worktrees/<id>
#   PRISMATIC_CACHE_DIR           — tmp/worktrees/<id>/cache
#   PRISMATIC_TEST_DB_SUFFIX      — _<id-sanitized>  (test DB isolation, informational)
#   MIX_TEST_PARTITION            — same value, the variable config/test.exs actually
#                                    reads (database: "..._test#{MIX_TEST_PARTITION}")
#   MIX_BUILD_ROOT                — tmp/worktrees/<id>/_build  (BEAM build isolation;
#                                    Mix builds into <root>/dev and <root>/test)
#   PORT, PHX_PORT                — deterministic, 4100..4899
#   LIVE_RELOAD_PORT              — deterministic, 5100..5899
#
# What it UNSETS:
#   MIX_BUILD_PATH                — Mix uses it as the final build dir without the
#                                    env segment, so dev and test shared one tree
#                                    (#2077), and it overrides MIX_BUILD_ROOT. Shells
#                                    that sourced an older copy of this file carry it.
#
# What it deliberately does NOT set:
#   MIX_HOME / HEX_HOME           — kept shared; isolating them re-downloads deps
#                                   (5+ min) for every worktree (anti-pattern).
#                                   For full isolation export by hand:
#                                   export MIX_HOME=$PRISMATIC_TMP_DIR/.mix
#
# Safety:
#   - Outside a registered worktree the script prints an error and exports nothing.
#   - If the substrate cannot answer, the script fails with the cause — there is
#     no bash fallback (see EPIC 4 of the tooling consolidation program).
#   - Use `wt env` for the raw listing (e.g. for a sub-shell).

# Detect: are we being sourced or executed?
(return 0 2>/dev/null) || {
  printf '\033[0;31m[err]\033[0m worktree-env.sh must be SOURCED, not executed.\n' >&2
  printf 'Use: source scripts/worktree-env.sh\n' >&2
  exit 1
}

_worktree_env_repo_root() {
  git rev-parse --show-toplevel 2>/dev/null
}

_worktree_env_main_root() {
  local common_dir
  common_dir="$(git rev-parse --git-common-dir 2>/dev/null)" || return 1
  if [[ "$common_dir" == /* ]]; then
    dirname "$common_dir"
  else
    (cd "$(_worktree_env_repo_root)" && cd "$common_dir" && cd .. && pwd)
  fi
}

_wts_main_root="$(_worktree_env_main_root)" || true
_wts_top="$(_worktree_env_repo_root)" || true

if [[ -z "$_wts_main_root" || -z "$_wts_top" ]]; then
  printf '\033[0;31m[err]\033[0m not in a git repository\n' >&2
  unset _wts_main_root _wts_top
  return 1
fi

if [[ "$_wts_top" == "$_wts_main_root" ]]; then
  printf '\033[1;33m[warn]\033[0m you are in the MAIN repo root, not a worktree.\n' >&2
  printf 'No env was set. Run from a worktree directory.\n' >&2
  unset _wts_main_root _wts_top
  return 1
fi

# Use the wt CLI to get the env vars: this checkout's copy first (it ships
# with its own launcher), the main repository's otherwise.
_wts_wt="$_wts_top/scripts/wt/wt"
[[ -x "$_wts_wt" ]] || _wts_wt="$_wts_main_root/scripts/wt/wt"
if [[ ! -x "$_wts_wt" ]]; then
  printf '\033[0;31m[err]\033[0m %s not found or not executable\n' "$_wts_wt" >&2
  unset _wts_main_root _wts_top _wts_wt
  return 1
fi

if ! _wts_env_output="$("$_wts_wt" env --export 2>&1)"; then
  printf '\033[0;31m[err]\033[0m wt env failed (substrate could not resolve the env; no fallback):\n%s\n' "$_wts_env_output" >&2
  unset _wts_main_root _wts_top _wts_wt _wts_env_output
  return 1
fi

# eval the export lines.
eval "$_wts_env_output"
# The substrate never exports MIX_BUILD_PATH; drop one this shell inherited,
# or Mix would keep building into the old flat tree and ignore MIX_BUILD_ROOT.
unset MIX_BUILD_PATH

# Create directories.
mkdir -p "$PRISMATIC_LOG_DIR" "$PRISMATIC_TMP_DIR" "$PRISMATIC_CACHE_DIR" "$MIX_BUILD_ROOT" 2>/dev/null || true

printf '\033[0;36m[wt-env]\033[0m active worktree: %s\n' "$PRISMATIC_WORKTREE_ID" >&2
printf '\033[0;36m[wt-env]\033[0m branch:         %s\n' "$PRISMATIC_WORKTREE_BRANCH" >&2
printf '\033[0;36m[wt-env]\033[0m PHX_PORT:       %s\n' "$PHX_PORT" >&2
printf '\033[0;36m[wt-env]\033[0m MIX_BUILD_ROOT: %s\n' "$MIX_BUILD_ROOT" >&2

unset _wts_main_root _wts_top _wts_wt _wts_env_output
