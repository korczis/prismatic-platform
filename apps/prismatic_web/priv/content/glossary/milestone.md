+++
title = "Milestone"
description = "A milestone as an executable specification: intent, scope, decisions, risks, acceptance, evidence, doctrine applicability and an issue dependency DAG, projected into GitLab as the system of record"
weight = 50
template = "glossary/detail.html"

[extra]
author = "Tomas Korcak (korczis)"
category = "process"
difficulty = "intermediate"
related_terms = ["doctrine", "aiad", "doctrine-overview"]
see_also = ["3nl", "nmnd"]
last_enhanced = "2026-08-31"
+++

# Milestone

In Prismatic a **milestone** is not a due date with a list of issues attached. It is an **executable
specification** of an outcome: what must become true and why, what is explicitly in and out of
scope, which architectural decisions were made and which alternatives were rejected, what
assumptions and risks remain, what evidence proves completion, which doctrine pillars apply, and
how much autonomy an executor is allowed.

The specification lives in `.aiad/milestones/<key>.milestone.yaml` and is compiled by
`mix milestone.validate` into structured findings, an **issue dependency DAG** (cycle detection with
paths, topological levels, critical path), the set of **ready** versus **blocked** issues with their
reasons, and an **autonomy verdict** that always names what blocks it — there is no vanity score.

GitLab remains the **system of record**: `mix milestone.sync` projects the specification into a
GitLab milestone and dependency-linked issues idempotently (a correlation marker in every description
prevents duplicates and preserves human edits), and `mix milestone.inspect --remote` reconciles GitLab
state back into readiness.

Autonomy is bounded in levels: **L0** bookkeeping, **L1** tactical replanning, **L2** scope or
architecture change (escalate), **L3** intent change (human decision). An issue is only autonomously
executable when the spec has no errors, no unresolved decision it depends on, and every wired doctrine
pillar is either applicable or waived with a rationale.

See `docs/architecture/milestones/README.md`, the `/milestone` skill and ADR-0112.
