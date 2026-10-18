---
schema: knowledge/v1
id: hook-owned-audit-files
kind: knowledge
class: constraint
title: The commit hook writes .aiad/audit/commit-gate-passed.jsonl, so a task that commits must have it in scope
description: Why a Majordomus push is refused for a file the worker never edited, and how the file is handled.
status: verified
epistemics: observed
date: 2026-10-09
tags:
  - hooks
  - scope
  - majordomus
provenance:
  origin: authored
  derived_from:
    - file:.githooks/pre-push-aiad-gate-marker
relations:
  - type: documents
    target: file:.githooks/pre-push-aiad-gate-marker
---

# Hook-owned audit files

The pre-commit gate appends a `gate_passed` record to the tracked file
`.aiad/audit/commit-gate-passed.jsonl` on every attempt that passes it, and
`.githooks/pre-push-aiad-gate-marker` reads that file to allow a push. The file is
therefore part of every commit's working tree, whether or not the worker edited it, and
merged changes on `main` routinely include it.

Under Majordomus the pre-push hook also runs the finish contract, which compares every
changed file with the active task's scope. A task whose scope names only the files the
worker meant to change is refused at push with
`FAIL scope .aiad/audit/commit-gate-passed.jsonl — outside claimed scope`.

How to handle it:

- Name `.aiad/audit/commit-gate-passed.jsonl` in the scope of any task that will commit
  (`majordomus start "<task>" --scope <paths>,.aiad/audit/commit-gate-passed.jsonl`). A
  scope cannot be widened on a running task; close it (`majordomus finish --outcome blocked`
  with a note) and start it again with the file named.
- Do not delete or rewrite the file's lines to get a push through: the push gate depends
  on them.
- A `gate_passed` line whose `resulting_commit` stays `pending` belongs to an attempt that
  `commit-msg` refused afterwards; it is a known defect of the audit trail (GitLab #2099),
  not a sign of a lost commit.

## Verified

2026-10-18, on four commits landed from linked worktrees (6d11fc4951, 8528fe416f, d8fd1fbd65,
f99f8ae611): after each one `git status` showed `.aiad/audit/commit-gate-passed.jsonl`
modified and nothing else, and each task had named `.aiad/audit` in its scope, so
`majordomus finish` and the pre-push finish check passed. Widening a scope was done with
`majordomus handover --derive --close` followed by a new `majordomus start`, which keeps the
task's record instead of marking it blocked.
