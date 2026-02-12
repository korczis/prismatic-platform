+++
title = "Credo"
weight = 54
[extra]
category = "quality"
description = "Elixir static code analysis tool enforced in strict mode"
related_terms = ["quality-gates", "dialyzer", "zero-warning-policy", "clean-run", "typespec", "pre-commit-hooks"]
+++

## Definition

Credo is a static code analysis tool for Elixir that checks for code consistency, readability, and common anti-patterns. In strict mode (`mix credo --strict`), it enforces all categories: design, readability, refactoring opportunities, warnings, and consistency checks. Credo produces actionable suggestions with priority levels and file locations, enabling developers to maintain uniform code quality across large codebases. It analyzes source code without executing it, complementing Dialyzer's type-level analysis with style and pattern analysis.

## Context in Prismatic

Within the Prismatic Platform, Credo runs in strict mode as a mandatory Quality Gate with zero violations permitted -- the current count is 0 across all 6,652 Elixir source files in 89 umbrella applications. Credo checks are part of the pre-commit hook pipeline, CI stages in GitLab CI, and the `mix quality.gates` enforcement command. Common enforced checks include naming conventions (no Manager/Handler/Utils/Helper suffixes per Elixir best practices policy), function complexity limits, module documentation requirements, and consistent formatting. Credo complements Dialyzer's type analysis and compiler warnings to form the triple-layer static analysis defense.

## Key Characteristics

- **Strict Mode Mandatory**: All 5 check categories (design, readability, refactoring, warnings, consistency) enforced with zero tolerance
- **Zero Violations**: Current violation count is 0 across 6,652 Elixir source files, maintained through continuous enforcement
- **Naming Convention Enforcement**: Blocks forbidden naming patterns like Manager, Handler, Utils, and Helper suffixes
- **Triple-Layer Analysis**: Works alongside Dialyzer (types) and compiler (warnings) for comprehensive static analysis coverage

## Related Terms

- [Quality Gates](@/glossary/quality-gates.md) - Enforcement pipeline including Credo as a mandatory check
- [Dialyzer](@/glossary/dialyzer.md) - Complementary type analysis tool forming the second static analysis layer
- [Zero Warning Policy](@/glossary/zero-warning-policy.md) - Related compilation standard ensuring zero warnings
- [Clean Run](@/glossary/clean-run.md) - Overall quality runtime standard that Credo contributes to
- [Pre-Commit Hooks](@/glossary/pre-commit-hooks.md) - Local enforcement running Credo before commits
- [Typespec](@/glossary/typespec.md) - Type annotations that Credo checks for documentation completeness

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
