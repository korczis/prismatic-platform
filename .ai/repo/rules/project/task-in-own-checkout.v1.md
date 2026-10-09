---
id: project.task-in-own-checkout
version: 1
kind: rule
title: Open a task only in a checkout whose changes are yours
description: A task is started in a checkout only when every uncommitted change in it belongs to that task's worker; otherwise the work moves to a worktree of its own or runs without a task.
statement: Before starting a task, read the checkout's working-tree status; if it carries changes that are not yours, do not start the task there.
status: active
class: advisory
depends_on:
  - majordomus.one-worker-one-scope@1
tags: [worktree, scope, lifecycle]
---

# Rationale

The finish contract compares every touched file in the checkout with the task's scope. In a
checkout that already holds another worker's uncommitted changes, a narrowly scoped task can
never finish: every foreign file is outside its scope, and widening the scope to cover them
would claim work that is not the task's. The task then stays active, and because pushes are
gated on the finish contract, it blocks the other worker's push as well. This repository's
primary checkout is routinely in that state, since several sessions share it while each
writes in its own worktree, and directories ignored by version control (case files, local
evidence) invite starting a task there.

# Required behaviour

Before `majordomus start`, read `git status` for the checkout. Start the task there only when
the working tree is clean or every change in it is the worker's own.

Work that needs a task goes to a worktree created with `just wt-new <agent> <purpose>`. Work
that only touches paths ignored by version control may run without a task; it then records
its outcome where the work lives and claims nothing through the lifecycle.

A task that was nevertheless opened in a shared checkout and cannot finish is released with
`majordomus handover --close`, with a note that states the refusal and its cause. The scope
is not widened and the refusal is not worked around.

# Failure behaviour

The tool reports the consequence, not the cause: `majordomus finish` refuses on
`majordomus.scope-integrity` with one finding per foreign file. Nothing warns at `start`, so
the rule is kept by the worker and checked by a reviewer.

# Verification

`git status --porcelain` in the checkout, read before `majordomus start`, shows whether the
rule is met. After the fact, a refused finish whose findings all name files the task never
touched is the signature of a violation.
