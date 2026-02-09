+++
title = "CASCADE"
weight = 7
[extra]
category = "quality"
description = "Quality pattern elimination methodology that identified and removed 905 Quality Debt Points through systematic detection of common anti-patterns."
acronym = "CASCADE"
related_terms = ["qdp", "no-mercy", "genserver", "supervision-tree", "self-healing"]
+++

## Definition

CASCADE is the Prismatic Platform's quality pattern elimination methodology. It identifies recurring categories of quality debt and eliminates them systematically at scale. The methodology achieved the elimination of 905 Quality Debt Points (QDP), bringing the platform from significant accumulated debt to a perfect 0 QDP score.

CASCADE operates by detecting common anti-patterns across the entire codebase, categorizing them into named pattern types, and then applying automated or semi-automated fixes with corresponding regression tests.

## Context in Prismatic

CASCADE was developed as the primary mechanism for achieving and maintaining the platform's 100/100 quality score. Rather than fixing quality issues one at a time, CASCADE identifies structural patterns that produce debt and eliminates entire categories of issues simultaneously.

The methodology integrates with the platform's pre-commit hooks, CI/CD quality gates, and the Quality Floor Guardian to prevent the re-introduction of eliminated patterns.

## The Five CASCADE Patterns

| Pattern | Description | Impact |
|---------|-------------|--------|
| **Type Mismatch** | Inconsistencies between `@spec` annotations and actual function signatures or return values | Dialyzer violations, runtime type errors |
| **Dead Code** | Unused functions, modules, imports, and unreachable code paths | Codebase bloat, maintenance overhead |
| **Empty Check** | Using `length() > 0` instead of `!= []` for list emptiness checks (O(n) vs O(1)) | Performance degradation on large lists |
| **Timer Replacement** | Using `Process.sleep` or `:timer.sleep` instead of proper OTP patterns like `Process.send_after` | Blocking processes, non-deterministic behavior |
| **Nuclear Cache** | Stale compilation artifacts in `_build` causing phantom Dialyzer errors | False positive static analysis failures |

## Nuclear Cache Fix

When Dialyzer produces phantom errors that do not correspond to actual code issues, the Nuclear Cache pattern is applied:

```bash
rm -rf _build/dev/lib/prismatic_claude/ebin && rm -rf priv/plts/dialyzer.plt
```

This removes stale BEAM files and forces a clean rebuild of the Dialyzer PLT (Persistent Lookup Table).

## Related Terms

- [QDP](@/glossary/qdp.md) - Quality Debt Points eliminated by CASCADE
- [NO MERCY](@/glossary/no-mercy.md) - Doctrine requiring CASCADE-level quality
- [GenServer](@/glossary/genserver.md) - OTP behavior affected by Timer Replacement pattern
- [Supervision Tree](@/glossary/supervision-tree.md) - Architecture affected by process patterns

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
