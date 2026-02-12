+++
title = "Clean Run"
weight = 5
[extra]
category = "doctrine"
description = "Zero runtime warnings, zero info/debug logs, --warnings-as-errors compilation"
related_terms = ["nm-nd", "zero-warning-policy", "quality-gates", "credo", "no-mercy", "dialyzer", "pre-commit-hooks"]
+++

## Definition

A Clean Run is a mandatory compilation and runtime standard requiring zero warnings, zero extraneous info/debug log output, and successful compilation with the `--warnings-as-errors` flag. No runtime warnings, no informational log noise, and no compiler warnings are permitted in any code that enters the platform. This standard ensures that genuine warnings indicating real problems are never buried under noise, maintaining high signal-to-noise ratio across the entire codebase.

## Context in Prismatic

Within the Prismatic Platform, Clean Run is enforced at multiple levels: the compiler via `mix compile --warnings-as-errors --force`, static analysis via `mix credo --strict`, type checking via Dialyzer with zero violations, and pre-commit hooks that block commits with any warning output. This standard ensures that genuine warnings are never buried under noise, maintaining signal clarity across 89 applications and over 6,652 Elixir source files. The Quality Floor Guardian monitors for Clean Run violations, triggering AutoHeal interventions when regressions are detected.

## Key Characteristics

- **Compiler Enforcement**: `--warnings-as-errors` flag converts all compiler warnings to errors, blocking compilation of non-compliant code
- **Runtime Silence**: No extraneous info/debug log output permitted; logging must be intentional and appropriately leveled
- **Multi-Tool Validation**: Clean Run is verified by compiler, Credo, Dialyzer, and pre-commit hooks in concert
- **Platform-Wide Scope**: Applied uniformly across all 89 umbrella applications and 6,652+ Elixir source files

## Related Terms

- [Zero Warning Policy](@/glossary/zero-warning-policy.md) - The formal policy definition mandating zero warnings
- [Quality Gates](@/glossary/quality-gates.md) - Automated enforcement pipeline including Clean Run checks
- [Credo](@/glossary/credo.md) - Static analysis tool enforcing code quality and consistency
- [Dialyzer](@/glossary/dialyzer.md) - Type analysis tool contributing to zero-violation standard
- [Pre-Commit Hooks](@/glossary/pre-commit-hooks.md) - Local enforcement blocking non-clean commits
- [NM/ND Doctrine](@/glossary/nm-nd.md) - Governing framework mandating Clean Run compliance

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
