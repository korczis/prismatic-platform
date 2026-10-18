---
schema: knowledge/v1
id: check-ci-is-measured-not-passing
kind: knowledge
class: fact
title: mix check.ci does not pass on main, and its doctrine pillars do not block
description: A red check.ci or check.doctrines on a branch is not evidence that the branch broke anything; compare with main before concluding.
status: verified
epistemics: observed
date: 2026-10-09
tags:
  - ci
  - doctrine
  - quality-gates
provenance:
  origin: authored
  derived_from:
    - file:mix.exs
    - file:.gitlab-ci.yml
relations:
  - type: documents
    target: file:mix.exs
---

# mix check.ci is measured, not passing

`mix check.ci` is described in `mix.exs` as the full CI-equivalent check to run before a
merge request. On `main` it does not pass. Measured on origin/main 1f6dd5ed47 on
2026-10-09, each of its steps run on its own in an isolated worktree:

- `mix check.doctrines` with the seventeen pillars `check.ci` names: 5 passed, 12 failed,
  103,813 violations.
- `mix truth.validate --strict`, `mix prismatic.stats.validate` and `mix check.consistency`
  fail on hand-written counts in documentation (GitLab #1928).
- `mix deps.audit` and `mix hex.audit` fail on known advisories (GitLab #2085).
- `mix credo --mute-exit-status` reports thousands of findings and exits 0 by design;
  `mix health.score --min 60` passes narrowly.

In the merge-request pipelines the jobs that run the pillars (`quality:unified`, `dialyzer`,
`nmnd`, `warmup:*`) are `allow_failure`, so they report and do not refuse.

What this means for a worker: a failing `check.ci` or `check.doctrines` on a branch says
nothing about the branch until the same step is compared with `main`. The pre-push
differential run already does that comparison ("every failing step is already in main");
read its verdict, not the raw failure. Do not "fix" unrelated pillar violations inside an
unrelated change to make the alias green.

The remedy — per-pillar baselines that may only fall, made blocking in CI — is GitLab
#2097. When it lands, this note is superseded.
