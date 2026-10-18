---
schema: knowledge/v1
id: fresh-worktree-prep-before-first-commit
kind: knowledge
class: convention
title: Prepare a fresh worktree before its first commit, or the gate fails on the wrong thing
description: deps.get, verifying the fetch, keeping mix.lock out, load check, and issue creation without the mangling recipe.
status: verified
epistemics: observed
date: 2026-08-19
tags:
  - worktree
  - hooks
  - dependencies
provenance:
  origin: authored
  derived_from:
    - file:.formatter.exs
    - file:scripts/gitl-create-issue.sh
    - file:docs/development/repository-operating-contract.md
relations:
  - type: relates_to
    target: file:docs/development/repository-operating-contract.md
---

# Fresh worktree prep

## What was observed

A worktree from `just wt-new` has no `deps/`. Each item below cost one wasted 15-25 minute
gate cycle:

1. Without `mix deps.get` the gate dies on `Unknown dependency :phoenix given to :import_deps`
   (the formatter imports deps). It reads like a doctrine violation but means no check ran.
2. `deps.get` can leave a package directory empty. Repair with `mix deps.clean <dep> && mix
   deps.get <dep>` (`deps.clean <dep> --force` is invalid and does nothing). Confirm by testing
   for the missing file, never by exit code.
3. `deps.get` modifies `mix.lock`; do not let it ride along: `git checkout -- mix.lock`.
4. Check `uptime` first; gates and tests at load around 19 starve each other.
5. The commit hook requires an issue reference. Search with `glab issue list --search "..."`
   (no `--state` flag on that glab build). `just gitl-create-issue` mangled quoted titles with
   parentheses; call `bash scripts/gitl-create-issue.sh -t "..."` directly.
6. Verify what landed from the ref, not the worktree: `git show '<sha>:path' | grep -c <marker>`.

## Verified

2026-10-18: `.formatter.exs` uses `import_deps`, `scripts/gitl-create-issue.sh` exists, and the
worktree currently has no `deps/` directory. The glab and recipe quoting behaviour is not
re-checkable here; recorded as observed on 2026-08-19.
