#!/usr/bin/env bash
# scripts/worktree-env.sh — Source this to activate a worktree's isolated env.
#
# 🇨🇿 Použití (ze worktree adresáře):
#   source scripts/worktree-env.sh
#
# Co nastavuje:
#   PRISMATIC_WORKTREE_ID         — kanonické id (agent-purpose-timestamp)
#   PRISMATIC_WORKTREE_PATH       — absolutní cesta k worktree
#   PRISMATIC_WORKTREE_BRANCH     — wt/agent/purpose/timestamp
#   PRISMATIC_LOG_DIR             — tmp/worktrees/<id>/logs
#   PRISMATIC_TMP_DIR             — tmp/worktrees/<id>
#   PRISMATIC_CACHE_DIR           — tmp/worktrees/<id>/cache
#   PRISMATIC_TEST_DB_SUFFIX      — _<id-sanitized>  (pro test DB izolaci)
#   MIX_BUILD_PATH                — tmp/worktrees/<id>/_build  (BEAM build izolace)
#   PORT, PHX_PORT                — deterministicky odvozené 4100..4899
#   LIVE_RELOAD_PORT              — deterministicky odvozené 5100..5899
#
# Co NEnastavuje (záměrně):
#   MIX_HOME / HEX_HOME           — ponechané sdílené, jinak deps re-download
#                                   za 5+ min při každém worktree (anti-pattern).
#                                   Pokud potřebujete plnou izolaci, exportujte
#                                   ručně: export MIX_HOME=$PRISMATIC_TMP_DIR/.mix
#
# Bezpečnostní pojistky:
#   - Pokud nejsi v zaregistrovaném worktree, script vypíše chybu a NEvyexportuje nic.
#   - Použij `wt env` pro raw výpis (např. pro shell session sub-shell).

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

# Use the wt CLI to get the env vars.
_wts_wt="$_wts_main_root/scripts/wt/wt"
if [[ ! -x "$_wts_wt" ]]; then
  printf '\033[0;31m[err]\033[0m %s not found or not executable\n' "$_wts_wt" >&2
  unset _wts_main_root _wts_top _wts_wt
  return 1
fi

if ! _wts_env_output="$("$_wts_wt" env --export 2>&1)"; then
  printf '\033[0;31m[err]\033[0m wt env failed: %s\n' "$_wts_env_output" >&2
  unset _wts_main_root _wts_top _wts_wt _wts_env_output
  return 1
fi

# eval the export lines.
eval "$_wts_env_output"

# Create directories.
mkdir -p "$PRISMATIC_LOG_DIR" "$PRISMATIC_TMP_DIR" "$PRISMATIC_CACHE_DIR" "$MIX_BUILD_PATH" 2>/dev/null || true

printf '\033[0;36m[wt-env]\033[0m active worktree: %s\n' "$PRISMATIC_WORKTREE_ID" >&2
printf '\033[0;36m[wt-env]\033[0m branch:         %s\n' "$PRISMATIC_WORKTREE_BRANCH" >&2
printf '\033[0;36m[wt-env]\033[0m PHX_PORT:       %s\n' "$PHX_PORT" >&2
printf '\033[0;36m[wt-env]\033[0m MIX_BUILD_PATH: %s\n' "$MIX_BUILD_PATH" >&2

unset _wts_main_root _wts_top _wts_wt _wts_env_output
