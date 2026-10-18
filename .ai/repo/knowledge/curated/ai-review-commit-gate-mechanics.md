---
schema: knowledge/v1
id: ai-review-commit-gate-mechanics
kind: knowledge
class: lesson
title: The AI review is per commit, truncates the diff, and the gate hides its findings
description: How to read a blocked commit, why merge commits cannot be pushed, and what to do with large diffs and URL pushes.
status: verified
epistemics: observed
date: 2026-08-29
tags:
  - ai-review
  - hooks
  - gates
  - git
provenance:
  origin: authored
  derived_from:
    - file:scripts/ai_review.sh
    - file:scripts/hooks/aiad-commit-gate.sh
    - file:.githooks/pre-commit
    - file:.githooks/commit-msg
    - file:.githooks/pre-push-aiad-gate-marker
relations:
  - type: documents
    target: file:scripts/ai_review.sh
---

# AI review and commit gate mechanics

## What was observed

- `scripts/ai_review.sh` cuts the diff with `head -c "$AI_REVIEW_MAX_DIFF_SIZE"`, default
  `102400`. Paths come in alphabetical order, so on a large change the reviewer sees only the
  first slice and blocks with "cannot verify" findings about files it never reached
  (2026-08-29: 0.35 percent of a 29.5 MB diff). The variable is a documented knob in
  `--help`, not a bypass; it gives the gate more to inspect. Raise it above the diff size.
- The review judges each commit's own diff. A P0 on commit A is not cleared by a fix in commit
  B. Squash (`git reset --soft origin/main`, one commit; compare `git write-tree` before and
  after; keep a safety ref). The reviewer is stochastic: the same diff passed twice and then
  failed twice.
- Merge commits cannot be pushed: `.githooks/pre-commit` skips merges, so no gate marker is
  written and `.githooks/pre-push-aiad-gate-marker` refuses the push. Fix: re-cut as one gated
  commit on current main (`git merge --squash`) on a new branch.
- `scripts/hooks/aiad-commit-gate.sh` keeps only the verdict and prints a `Reason:` line. The
  findings are discarded; reproduce them with `scripts/ai_review.sh --staged` (the index
  stays staged after a refused commit).
- "COMMIT BLOCKED" is not always the AI review: several consecutive blocks were `mix format`.
- A staged subset that cannot compile alone is flagged P1; commit a dependency cycle together.
- `commit-msg` refuses `fix(`, `bugfix(` and `hotfix(` subjects without a staged test file.
  Relabelling the type to dodge it is a bypass; write the test.
- A push by URL creates no `refs/remotes/origin/<branch>`. A second branch stacked on it is
  treated as new by the gate-marker sentinel. Fetch the pushed branch into a tracking ref
  (`git fetch <url> "+refs/heads/${B}:refs/remotes/origin/${B}"`, with braces for zsh) and
  push again.

## How to apply

Before pushing: `git log --merges origin/main..HEAD` must be empty. On a block: read the
`Reason:` line first, then `scripts/ai_review.sh --staged`, fix every named P1 with a test.

## Verified

2026-10-18: in the worktree, `AI_REVIEW_MAX_DIFF_SIZE` default `102400` and the `head -c` cut
are in `scripts/ai_review.sh` (lines 42, 308, help text 1100); `Reason:` is printed by
`scripts/hooks/aiad-commit-gate.sh`; the merge skip is in `.githooks/pre-commit`; the fix-type
test requirement is in `.githooks/commit-msg`; `.githooks/pre-push-aiad-gate-marker` scopes the
excluded refs to the remote's namespace. Reviewer non-determinism is recorded as observed on
2026-10-09.
