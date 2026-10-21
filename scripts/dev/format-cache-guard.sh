#!/usr/bin/env bash
# format-cache-guard.sh — run before `mix format --check-formatted` at the
# umbrella root (#2072).
#
# `mix format` caches the evaluated apps/* formatters in
# <root build dir>/.mix/cached_dot_formatter. Mix 1.19 stores the
# subdirectories as ABSOLUTE paths (lib/mix/tasks/format.ex:541-545) and reuses
# the file on mtime alone, never comparing the cwd (format.ex:495-499). When
# two checkouts share a build directory, the second one checks the first one's
# files and skips its own: a false block on a sibling's unformatted file, or a
# false pass on its own.
#
# What this does:
#   1. Fails fast (exit 2) when the build directory Mix would use belongs to
#      another checkout: under <main>/tmp/worktrees/<id> for an id that is not
#      this checkout's, under the main checkout when this is a linked worktree,
#      or under another registered worktree. The cause is an inherited
#      MIX_BUILD_PATH or MIX_BUILD_ROOT; purging and continuing would only
#      make the two checkouts overwrite each other's cache in turn.
#   2. Warns when MIX_BUILD_PATH is set at all (#2131): even when it is this
#      checkout's own, Mix builds every env into it, so dev and test share one
#      tree (#2077).
#   3. Deletes the cache file unconditionally in every env directory of this
#      checkout's build root (or in MIX_BUILD_PATH itself when that is set).
#      Mix rebuilds it on the next run.
#
# --purge-only skips steps 1 and 2. It is for callers that legitimately run in a
# checkout other than the one owning the build directory: the merge-result
# gate's temporary worktree inherits the pushing worktree's MIX_BUILD_ROOT, and
# the mix aliases and `mix dev.validate` run inside that gate. Purging before
# every format check means no run ever reads a cache another cwd wrote.
#
# Usage: scripts/dev/format-cache-guard.sh [--purge-only]
#        (from anywhere inside the checkout)
# Exit:  0 ok, 2 foreign build directory, 1 not in a git checkout, 64 usage.
set -euo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR

say() { printf 'format-cache-guard: %s\n' "$*" >&2; }

purge_only=0
case "${1:-}" in
  "") ;;
  --purge-only) purge_only=1 ;;
  *) say "usage: format-cache-guard.sh [--purge-only]"; exit 64 ;;
esac

# Canonical absolute path, also for paths that do not exist yet.
canon() {
  local p="$1"
  [[ "$p" == /* ]] || p="$PWD/$p"
  if [[ -d "$p" ]]; then
    (cd "$p" && pwd -P)
  else
    local parent
    parent="$(canon "$(dirname "$p")")"
    printf '%s/%s\n' "${parent%/}" "$(basename "$p")"
  fi
}

under() { [[ "$1" == "$2" || "$1" == "$2"/* ]]; }

# Every cache this checkout's format check could read, given the build
# directory variables: MIX_BUILD_PATH itself, else each env dir of the build
# root (MIX_BUILD_ROOT, else <checkout>/_build).
purge() { # <build_root or empty> <build>
  local c
  local -a caches=()
  if [[ -n "$1" ]]; then
    for c in "$1"/*/.mix/cached_dot_formatter; do
      [[ -e "$c" ]] && caches+=("$c")
    done
  elif [[ -e "$2/.mix/cached_dot_formatter" ]]; then
    caches+=("$2/.mix/cached_dot_formatter")
  fi
  for c in "${caches[@]+"${caches[@]}"}"; do
    rm -f -- "$c"
    say "removed $c"
  done
}

if ! root="$(git rev-parse --show-toplevel 2>/dev/null)"; then
  if [[ "$purge_only" -eq 1 && -n "${MIX_BUILD_PATH:-}" ]]; then
    purge "" "$MIX_BUILD_PATH"
    exit 0
  elif [[ "$purge_only" -eq 1 && -n "${MIX_BUILD_ROOT:-}" ]]; then
    purge "$MIX_BUILD_ROOT" ""
    exit 0
  fi
  say "not inside a git checkout"
  exit 1
fi
# Absolute: a relative --git-common-dir is relative to the cwd, not to the
# toplevel (see Prismatic.Dev.Env.resolve/1), so a run from a subdirectory
# would otherwise resolve the main checkout to the wrong place.
common="$(git rev-parse --path-format=absolute --git-common-dir)"
main="$(dirname "$common")"
root="$(canon "$root")"
main="$(canon "$main")"

# This checkout's worktree id: the launcher's rule (registry entry whose path
# is this checkout, else the directory basename). Empty in the main checkout.
id=""
registered=()
for meta in "$main"/.claude/worktrees/active/*.json; do
  [[ -f "$meta" ]] || continue
  p="$(sed -n 's/^[[:space:]]*"path":[[:space:]]*"\(.*\)",\{0,1\}$/\1/p' "$meta" | head -1)"
  [[ -n "$p" && -d "$p" ]] || continue
  p="$(canon "$p")"
  if [[ "$p" == "$root" ]]; then
    id="$(sed -n 's/^[[:space:]]*"id":[[:space:]]*"\(.*\)",\{0,1\}$/\1/p' "$meta" | head -1)"
  else
    registered+=("$p")
  fi
done
if [[ "$root" != "$main" && -z "$id" ]]; then
  id="$(basename "$root")"
fi

# The root build directory Mix would use (Mix.Project.build_path/1).
mix_env="${MIX_ENV:-dev}"
target_prefix=""
[[ -n "${MIX_TARGET:-}" && "${MIX_TARGET}" != "host" ]] && target_prefix="${MIX_TARGET}_"
if [[ -n "${MIX_BUILD_PATH:-}" ]]; then
  source_var="MIX_BUILD_PATH"
  build_root=""
  build="$(canon "$MIX_BUILD_PATH")"
else
  if [[ -n "${MIX_BUILD_ROOT:-}" ]]; then
    source_var="MIX_BUILD_ROOT"
    build_root="$(canon "$MIX_BUILD_ROOT")"
  else
    source_var=""
    build_root="$root/_build"
  fi
  build="$build_root/${target_prefix}${mix_env}"
fi

# Ownership, most specific first: worktree-private builds under the main
# checkout's tmp/, then other registered worktrees, then this checkout, then
# the main checkout. Anywhere else (a CI cache, a path outside every
# checkout) is not attributable to a sibling and is only purged.
foreign=""
if under "$build" "$main/tmp/worktrees"; then
  rest="${build#"$main/tmp/worktrees/"}"
  owner="${rest%%/*}"
  [[ -n "$id" && "$owner" == "$id" ]] || foreign="the private build of worktree '$owner'"
else
  for p in "${registered[@]+"${registered[@]}"}"; do
    if under "$build" "$p"; then
      foreign="the worktree $p"
      break
    fi
  done
  if [[ -z "$foreign" ]] && ! under "$build" "$root" && under "$build" "$main"; then
    foreign="the main checkout $main"
  fi
fi

if [[ -n "$foreign" && "$purge_only" -eq 0 ]]; then
  say "BLOCKED: mix would build into $build, which belongs to $foreign, not to this checkout ($root)."
  say "  cause: ${source_var:-the build configuration} is inherited from another checkout's shell."
  say "  fix:   unset MIX_BUILD_PATH MIX_BUILD_ROOT, then 'source scripts/worktree-env.sh' in a linked worktree."
  exit 2
fi

# An own-checkout MIX_BUILD_PATH passes the ownership check, but Mix uses it as
# the final build directory for EVERY env, so dev and test share one tree
# (#2077). Only the caller's shell can drop it (.githooks/pre-commit and
# scripts/dev/prismatic-dev do), so this names it instead of passing silently
# (#2131).
if [[ "$source_var" == "MIX_BUILD_PATH" && "$purge_only" -eq 0 ]]; then
  say "warning: MIX_BUILD_PATH=$MIX_BUILD_PATH is set: Mix builds dev and test into that one directory (#2077)."
  say "  fix:   unset MIX_BUILD_PATH, then 'source scripts/worktree-env.sh' (it exports MIX_BUILD_ROOT)."
fi

purge "$build_root" "$build"
exit 0
