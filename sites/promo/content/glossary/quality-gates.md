+++
title = "Quality Gates"
weight = 50
[extra]
description = "Automated enforcement pipeline: compile, lint, test, analyze, verify"
category = "quality"
related_terms = ["quality-floor-guardian", "credo", "dialyzer", "zero-warning-policy", "regression-test", "sparkline", "autoheal", "cascade-pattern", "clean-run", "code-coverage", "fitness-score", "git-trees", "gitlab-ci", "mix", "mix-task", "pre-commit-hooks", "quality-debt", "quality-dna", "session-discipline", "typespec", "violation-protocol"]
+++

## Definition

Quality Gates are an automated enforcement pipeline that every code change must pass before being accepted. The pipeline includes compilation with `--warnings-as-errors`, Credo static analysis in strict mode, Dialyzer type checking, full test suite execution with coverage measurement, and custom quality checks. Gates are blocking -- failure at any stage prevents the change from proceeding.

## Context

Within the Prismatic Platform, Quality Gates are invoked via `mix quality.gates` and enforced at multiple integration points: pre-commit hooks, CI pipeline stages, and session lifecycle hooks. The pre-command phase runs `mix quality.gates.check --fast` before every operation. The platform's 100/100 quality score across all 13 domains is maintained by Quality Gates preventing any regression. Current state: 0 Dialyzer violations, 0 Credo violations, 0 compilation warnings, 0 quality debt points.

## See Also

- [Quality Floor Guardian](/glossary/quality-floor-guardian/) - Autonomous monitoring system
- [Credo](/glossary/credo/) - Static analysis gate
- [Dialyzer](/glossary/dialyzer/) - Type analysis gate
- [Zero Warning Policy](/glossary/zero-warning-policy/) - Compilation gate
