+++
title = "Credo"
weight = 54
[extra]
description = "Elixir static code analysis tool enforced in strict mode"
category = "quality"
related_terms = ["quality-gates", "dialyzer", "zero-warning-policy", "clean-run", "typespec"]
+++

## Definition

Credo is a static code analysis tool for Elixir that checks for code consistency, readability, and common anti-patterns. In strict mode (`mix credo --strict`), it enforces all categories: design, readability, refactoring opportunities, warnings, and consistency checks. Credo produces actionable suggestions with priority levels and file locations.

## Context

Within the Prismatic Platform, Credo runs in strict mode as a mandatory Quality Gate. Zero Credo violations are permitted -- the current count is 0 across all 6,652 Elixir source files. Credo checks are part of the pre-commit hook pipeline and CI stages. Common checks enforce naming conventions (no Manager/Handler/Utils/Helper suffixes), function complexity limits, module documentation, and consistent formatting. Credo complements Dialyzer's type analysis with style and pattern analysis.

## See Also

- [Quality Gates](/glossary/quality-gates/) - Pipeline including Credo checks
- [Dialyzer](/glossary/dialyzer/) - Complementary type analysis tool
- [Zero Warning Policy](/glossary/zero-warning-policy/) - Related compilation standard
- [Clean Run](/glossary/clean-run/) - Overall quality runtime standard
