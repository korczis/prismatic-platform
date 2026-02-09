+++
title = "Dialyzer"
weight = 55
[extra]
description = "Erlang/Elixir type analysis via success typing for type safety verification"
category = "quality"
related_terms = ["quality-gates", "credo", "zero-warning-policy", "behaviour", "typespec"]
+++

## Definition

Dialyzer (DIscrepancy AnalYZer for ERlang) is a static analysis tool that identifies type errors, unreachable code, and contract violations in Erlang and Elixir code through success typing. Unlike traditional type systems, Dialyzer infers types from code patterns and `@spec` annotations, reporting only definite type mismatches rather than requiring complete type annotations.

## Context

Within the Prismatic Platform, Dialyzer runs as a mandatory Quality Gate with zero violations permitted (current: 0). PLT (Persistent Lookup Table) files are maintained in `priv/plts/` for incremental analysis. The nuclear cache fix (`rm -rf _build/dev/lib/prismatic_claude/ebin && rm -rf priv/plts/dialyzer.plt`) resolves rare PLT corruption issues. Dialyzer validates that all 709+ `@impl` annotations are correct and that `@spec` annotations match actual function behavior across the entire codebase.

## See Also

- [Quality Gates](/glossary/quality-gates/) - Pipeline including Dialyzer checks
- [Credo](/glossary/credo/) - Complementary static analysis tool
- [Behaviour](/glossary/behaviour/) - Callback contracts validated by Dialyzer
- [Zero Warning Policy](/glossary/zero-warning-policy/) - Related compilation standard
