---
id: project.tests-leave-the-tree-clean
version: 1
kind: rule
title: A test run leaves the working tree as it found it
description: No test writes to a tracked file; whatever a test produces goes to a temporary location the test owns.
statement: After running any test suite of this repository, git status shows no change to a tracked file that the run made.
status: active
class: advisory
depends_on:
  - majordomus.one-worker-one-scope@1
tags: [testing, hygiene, scope]
---

# Rationale

A test that writes into the repository it tests makes its own run a change. The next
commit carries data nobody authored, a reader of the written file takes test fixtures for
measurements, and under Majordomus the file falls outside every task's scope, so `finish`
and the pre-push scope check refuse a push for a file the worker never touched.

This happened: `apps/prismatic/test/prismatic/nclb/incident_loop_test.exs` appends records
with a fixture `health_score` to the tracked `docs/reports/reality_gaps.jsonl` on every run,
through the module attribute `@gaps_file` in `apps/prismatic/lib/prismatic/nclb/incident_loop.ex`
(GitLab #2098).

# Required behaviour

A test that exercises code which writes files points that code at a temporary directory it
creates and removes (`System.tmp_dir!/0` with a unique name, or ExUnit's `@tag :tmp_dir`).
Code that writes a report takes its path as configuration or an option, so a test can
redirect it; a path fixed in a module attribute is not testable without writing the real
file.

A test may read tracked files. It does not create, append to, or rewrite them.

# Failure behaviour

Nothing refuses a violation at test time yet: the consequence shows later, as an
unexplained change in `git status`, a commit that carries generated lines, or a Majordomus
scope refusal at push. Until a check exists the rule is kept by the author and by review.

# Verification

Run a test file or suite on a clean checkout and read `git status --porcelain` afterwards;
any tracked path it lists was written by the run. A check that does exactly this after the
test job — and fails when the list is not empty — would make the rule blocking.
