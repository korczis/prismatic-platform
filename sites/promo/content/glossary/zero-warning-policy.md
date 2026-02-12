+++
title = "Zero Warning Policy"
weight = 57
[extra]
description = "All code must compile with --warnings-as-errors producing zero warnings"
category = "quality"
related_terms = ["clean-run", "quality-gates", "credo", "dialyzer", "no-mercy"]
+++

## Definition

The Zero Warning Policy mandates that all Elixir code in the platform must compile successfully with the `--warnings-as-errors` flag, meaning any compiler warning is treated as a compilation failure. This includes unused variables, deprecated function calls, missing return values, and all other compiler diagnostics. No warnings are acceptable at any severity level, ensuring that genuine issues are never buried under noise.

## Context in Prismatic

Within the Prismatic Platform, the Zero Warning Policy is enforced via `mix compile --warnings-as-errors --force` in Quality Gates, pre-commit hooks, and CI pipelines. With 6,652 Elixir source files across 90 applications, maintaining zero warnings requires disciplined coding practices. The policy ensures that genuine warnings about potential bugs are never buried under a noise floor of acceptable warnings. Current status: 0 compilation warnings across the entire codebase.

## Key Characteristics

- **Warnings-as-Errors**: The `--warnings-as-errors` flag treats every warning as a compilation failure
- **Zero Tolerance**: No warnings accepted at any severity level -- every diagnostic must be resolved
- **Multi-Point Enforcement**: Enforced in Quality Gates, pre-commit hooks, and CI pipelines simultaneously
- **6,652 Files Clean**: All source files across 90 applications compile with zero warnings

## Related Terms

- [Quality Gates](@/glossary/quality-gates.md) - Enforcement pipeline including zero-warning compilation
- [Pre-Commit Hooks](@/glossary/pre-commit-hooks.md) - Local enforcement of zero-warning compilation
- [NO MERCY](@/glossary/no-mercy.md) - Doctrine mandating zero tolerance for quality violations
- [Mix Task](@/glossary/mix-task.md) - Build tool providing the `--warnings-as-errors` compilation flag
- [Quality Debt](@/glossary/quality-debt.md) - Warnings tracked as QDP before elimination

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
