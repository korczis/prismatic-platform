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

## Context in Prismatic

Within the Prismatic Platform, Quality Gates are invoked via `mix quality.gates` and enforced at multiple integration points: pre-commit hooks, CI pipeline stages, and session lifecycle hooks. The pre-command phase runs `mix quality.gates.check --fast` before every operation. The platform's 100/100 quality score across all 13 domains is maintained by Quality Gates preventing any regression. Current state: 0 Dialyzer violations, 0 Credo violations, 0 compilation warnings, 0 quality debt points.

## Key Characteristics

- **Multi-Stage Pipeline**: Sequential gates for compilation, static analysis, type checking, testing, and custom checks
- **Blocking Enforcement**: Failure at any stage prevents the code change from proceeding
- **Multi-Point Integration**: Enforced at pre-commit hooks, CI pipelines, and session lifecycle boundaries
- **Zero Tolerance**: All 13 quality domains must pass with zero violations for gate clearance

## Related Terms

- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) - Autonomous monitoring of gate results
- [Pre-Commit Hooks](@/glossary/pre-commit-hooks.md) - First enforcement point invoking gates
- [Zero Warning Policy](@/glossary/zero-warning-policy.md) - Compilation gate requiring zero warnings
- [Regression Test](@/glossary/regression-test.md) - Testing gate requiring bug fix coverage
- [Quality Debt](@/glossary/quality-debt.md) - Debt points detected and blocked by gates

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
