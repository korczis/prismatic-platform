+++
title = "Typespec"
weight = 11
[extra]
category = "quality"
description = "Elixir type specification annotations (@spec, @type) that document function signatures and enable static analysis via Dialyzer."
related_terms = ["dialyzer", "qdp", "quality-gates", "no-mercy", "credo"]
+++

## Definition

Typespecs are Elixir's annotation system for declaring types and function signatures. The `@spec` attribute documents a function's parameter types and return type; `@type` and `@typep` define custom named types. While Elixir is dynamically typed at runtime, typespecs enable Dialyzer to perform static analysis, catching type mismatches at compile time without false positives.

Typespecs also serve as machine-readable documentation, enabling tools to generate API documentation with type information.

## Context in Prismatic

Typespec coverage is one of the 13 quality domains tracked to zero violations in the Prismatic Platform. The NO MERCY doctrine mandates `@spec` annotations on all public functions across all 90 apps. Missing typespecs are counted as QDP (Quality Debt Points) and blocked by quality gates. The platform's Dialyzer analysis depends on comprehensive typespecs for accurate cross-module type checking.

## Key Characteristics

- **@spec Annotations**: Declare function input/output types for static analysis
- **Custom Types**: `@type` defines reusable named type aliases
- **Dialyzer Integration**: Typespecs feed Dialyzer's success typing analysis
- **Documentation**: ExDoc renders typespecs in generated API documentation

## Related Terms

- [Dialyzer](@/glossary/dialyzer.md) - Static analysis tool consuming typespecs
- [QDP](@/glossary/qdp.md) - Quality metric tracking missing typespecs
- [Quality Gates](@/glossary/quality-gates.md) - Enforcement system requiring typespecs
- [NO MERCY](@/glossary/no-mercy.md) - Doctrine mandating 100% typespec coverage

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
