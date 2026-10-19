#!/usr/bin/env bash
# scripts/test/wt/fixture.sh — disposable git repo that mirrors the Worktree OS
# AND the developer substrate (apps/prismatic_dev + scripts/dev/prismatic-dev),
# so `wt env` / `wt status` / `wt doctor` can be exercised end to end without
# touching any real worktree or the real registry.
#
# Source it, then call `wt_fixture_setup <tmp_root> <orig_repo>`. Exports:
#   TMP_REPO, TMP_WT_PARENT, WT (the mirrored CLI), WT_PARENT_ROOT, WT_ASSUME_YES,
#   and leaves the shell chdir'd INTO $TMP_REPO (wt resolves the registry from cwd),
#   MIX_BUILD_ROOT (a warm, test-only build root shared across runs so the
#   substrate is not compiled cold for every test; override WT_TEST_BUILD_ROOT).
#   MIX_BUILD_PATH is unset: it would merge every Mix env into one tree (#2077).
#
# The fixture repo gets: scripts/wt/*, scripts/dev/prismatic-dev,
# scripts/worktree-env.sh, apps/prismatic_dev (sources only), a minimal
# config/config.exs, mix.lock, .tool-versions and a `deps` symlink to the real
# deps directory — everything the launcher needs, nothing else.

wt_fixture_setup() {
  local root="$1" orig="$2"
  # Canonical (pwd -P) so paths compare equal with what git and the substrate
  # report (macOS: /var/folders → /private/var/folders).
  root="$(cd "$root" && pwd -P)"
  TMP_REPO="$root/repo"
  TMP_WT_PARENT="$root/worktrees"

  git init -q -b main "$TMP_REPO"
  git -C "$TMP_REPO" config user.email "test@example.com"
  git -C "$TMP_REPO" config user.name "Test"

  mkdir -p "$TMP_REPO/scripts/wt" "$TMP_REPO/scripts/dev" "$TMP_REPO/apps" "$TMP_REPO/config"
  cp "$orig/scripts/wt/lib.sh"        "$TMP_REPO/scripts/wt/lib.sh"
  cp "$orig/scripts/wt/operations.sh" "$TMP_REPO/scripts/wt/operations.sh"
  cp "$orig/scripts/wt/lifecycle.sh"  "$TMP_REPO/scripts/wt/lifecycle.sh"
  cp "$orig/scripts/wt/wt"            "$TMP_REPO/scripts/wt/wt"
  cp "$orig/scripts/worktree-env.sh"  "$TMP_REPO/scripts/worktree-env.sh"
  cp "$orig/scripts/dev/prismatic-dev" "$TMP_REPO/scripts/dev/prismatic-dev"
  chmod +x "$TMP_REPO/scripts/wt/wt" "$TMP_REPO/scripts/dev/prismatic-dev"

  # Substrate sources only (no _build, no tmp).
  mkdir -p "$TMP_REPO/apps/prismatic_dev"
  cp "$orig/apps/prismatic_dev/mix.exs" "$TMP_REPO/apps/prismatic_dev/mix.exs"
  cp -R "$orig/apps/prismatic_dev/lib"  "$TMP_REPO/apps/prismatic_dev/lib"
  [[ -f "$orig/apps/prismatic_dev/.formatter.exs" ]] \
    && cp "$orig/apps/prismatic_dev/.formatter.exs" "$TMP_REPO/apps/prismatic_dev/.formatter.exs"

  # The umbrella config imports dozens of files; the substrate needs none of them.
  printf 'import Config\n' > "$TMP_REPO/config/config.exs"
  cp "$orig/mix.lock" "$TMP_REPO/mix.lock"
  [[ -f "$orig/.tool-versions" ]] && cp "$orig/.tool-versions" "$TMP_REPO/.tool-versions"
  # Absolute symlink so linked worktrees (which check it out) resolve it too.
  ln -s "$(cd "$orig/deps" && pwd -P)" "$TMP_REPO/deps"

  printf '/_build/\n/tmp/\n' > "$TMP_REPO/.gitignore"
  echo "# test repo" > "$TMP_REPO/README.md"
  git -C "$TMP_REPO" add -A
  git -C "$TMP_REPO" commit -q -m "initial"

  WT="$TMP_REPO/scripts/wt/wt"
  export WT_PARENT_ROOT="$TMP_WT_PARENT"
  export WT_ASSUME_YES=1

  # Warm, test-only build root: the launcher honours an inherited
  # MIX_BUILD_ROOT as the place to compile the substrate (the env it REPORTS
  # stays derived) and drops any MIX_BUILD_PATH (#2077).
  local orig_main
  orig_main="$(_wt_fixture_main_root "$orig")"
  unset MIX_BUILD_PATH
  export MIX_BUILD_ROOT="${WT_TEST_BUILD_ROOT:-$orig_main/tmp/wt-test-build-root}"
  mkdir -p "$MIX_BUILD_ROOT"

  # Never let a caller's override leak into the fixture.
  unset PRISMATIC_DEV_LAUNCHER GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

  # `wt` resolves the registry from the CURRENT directory's git repo. Every
  # call must therefore run from inside the fixture; running it from the real
  # checkout would register disposable worktrees in the real registry.
  cd "$TMP_REPO" || return 1
  if [[ "$(git rev-parse --show-toplevel)" != "$(cd "$TMP_REPO" && pwd -P)" ]]; then
    echo "fixture: not inside the disposable repo — refusing to continue" >&2
    return 1
  fi
}

_wt_fixture_main_root() {
  local repo="$1" common
  common="$(git -C "$repo" rev-parse --git-common-dir)"
  case "$common" in
    /*) dirname "$common" ;;
    *) (cd "$repo/$common/.." && pwd -P) ;;
  esac
}

# Resolve the active metadata file whose id matches a grep pattern.
wt_fixture_meta() {
  local pattern="$1"
  grep -l "\"id\": *\"$pattern" "$TMP_REPO/.claude/worktrees/active/"*.json 2>/dev/null | head -1
}
