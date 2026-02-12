+++
title = "Dialyzer"
weight = 55
[extra]
category = "quality"
description = "Erlang/Elixir type analysis via success typing for type safety verification"
related_terms = ["quality-gates", "credo", "zero-warning-policy", "behaviour", "typespec", "clean-run"]
+++

## Definition

Dialyzer (DIscrepancy AnalYZer for ERlang) is a static analysis tool that identifies type errors, unreachable code, and contract violations in Erlang and Elixir code through success typing. Unlike traditional type systems that require complete annotations, Dialyzer infers types from code patterns and `@spec` annotations, reporting only definite type mismatches rather than possible ones. It uses Persistent Lookup Tables (PLTs) to cache analysis results for incremental checking, making repeated analysis efficient across large codebases.

## Context in Prismatic

Within the Prismatic Platform, Dialyzer runs as a mandatory Quality Gate with zero violations permitted (current: 0 across 6,652 Elixir files). PLT files are maintained in `priv/plts/` for incremental analysis. The nuclear cache fix (`rm -rf _build/dev/lib/prismatic_claude/ebin && rm -rf priv/plts/dialyzer.plt`) resolves rare PLT corruption issues. Dialyzer validates that all 709+ `@impl` annotations are correct and that `@spec` annotations match actual function behavior across the entire codebase. It forms the second layer of the platform's triple-layer static analysis defense alongside Credo and compiler warnings.

## Key Characteristics

- **Success Typing**: Reports only definite type mismatches, avoiding false positives that plague traditional type systems
- **PLT Caching**: Persistent Lookup Tables enable incremental analysis, caching results for fast re-analysis of changed code
- **@impl Validation**: Verifies all 709+ `@impl` annotations match their behaviour callback specifications
- **Nuclear Cache Fix**: Known PLT corruption recovery via `rm -rf _build/dev/lib/*/ebin && rm -rf priv/plts/dialyzer.plt`

## Related Terms

- [Quality Gates](@/glossary/quality-gates.md) - Enforcement pipeline including Dialyzer as a mandatory check
- [Credo](@/glossary/credo.md) - Complementary static analysis tool for style and pattern checking
- [Behaviour](@/glossary/behaviour.md) - Callback contracts whose compliance Dialyzer verifies
- [Typespec](@/glossary/typespec.md) - Type annotations that Dialyzer validates against actual code
- [Zero Warning Policy](@/glossary/zero-warning-policy.md) - Related compilation standard mandating zero violations
- [Clean Run](@/glossary/clean-run.md) - Overall quality standard that Dialyzer contributes to

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
