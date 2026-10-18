---
schema: knowledge/v1
id: wt-new-base-argument-stale-local-main
kind: knowledge
class: lesson
title: just wt-new bases on the local main branch by default, which can be far behind origin
description: Pass origin/main as the base argument, then confirm the new branch contains origin/main before editing.
status: verified
epistemics: observed
date: 2026-09-13
tags:
  - worktree
  - git
  - adr
provenance:
  origin: authored
  derived_from:
    - file:justfile
    - file:scripts/wt/operations.sh
    - file:docs/development/repository-operating-contract.md
relations:
  - type: documents
    target: file:scripts/wt/operations.sh
---

# wt-new bases on local main unless told otherwise

## What was observed

The recipe `wt-new agent purpose base="main"` passes `base` straight to `scripts/wt/wt new`,
which resolves it with `git rev-parse --verify` and never fetches. The default is therefore the
LOCAL `main` branch. In the primary checkout local `main` is rarely fast-forwarded. On
2026-09-13 it was 18 commits diverged from `origin/main`; a worktree built on it wrote an ADR
whose number was already taken on `origin/main`. The collision was found only by listing ADR
directories of other worktrees.

## Why it matters

A worktree silently inherits a stale base. Numbered artifacts (ADRs) collide, and the work must
later be rebased or re-cut.

## How to apply

```bash
git fetch origin main
just wt-new claude <purpose> origin/main
git merge-base --is-ancestor origin/main HEAD && echo up-to-date
git ls-tree --name-only origin/main docs/adrs/ | tail -3   # pick the next ADR number here
```

If the base is stale and the new branch has no commits of its own, move it to `origin/main`
before editing. Take new ADR numbers from `origin/main`, never from the local tree.

## Verified

2026-10-18: the recipe signature `wt-new agent purpose base="main"` in `justfile`, the
`base_branch="${3:-main}"` default with no fetch in `scripts/wt/operations.sh`, and the
documented `origin/main` invocation in the operating contract were read in the worktree. The
original divergence is recorded as observed on 2026-09-13.
