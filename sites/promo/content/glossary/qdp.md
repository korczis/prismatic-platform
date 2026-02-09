+++
title = "QDP"
weight = 11
[extra]
category = "quality"
description = "Quality Debt Points - metric tracking code quality issues where each violation counts as debt. Current platform total: 0 QDP (complete elimination)."
acronym = "QDP"
related_terms = ["cascade", "no-mercy", "seadf", "trinity-gate", "code-coverage", "exunit", "property-based-testing", "typespec"]
+++

## Definition

QDP (Quality Debt Points) is the Prismatic Platform's quantitative metric for tracking code quality debt. Each quality violation -- a missing typespec, an unsafe map access, a `length() > 0` anti-pattern, a missing `@impl` annotation -- counts as one or more QDP depending on severity. The metric provides a single numeric score representing the total accumulated quality debt in the codebase.

The platform's current QDP count is 0, representing complete elimination of all tracked quality debt categories.

## Context in Prismatic

QDP tracking is central to the platform's quality infrastructure. The Quality DNA system persists QDP state across sessions, the Quality Floor Guardian monitors QDP trends in real-time, and pre-commit hooks block commits that would increase the QDP count.

The elimination of 905 QDP through CASCADE patterns represents one of the platform's signature achievements, transforming the codebase from significant accumulated debt to zero debt across all 13 quality domains.

## Quality Domains (All at 0 Violations)

| Domain | What It Tracks |
|--------|----------------|
| Dialyzer | Type system violations |
| Credo | Code style and complexity |
| Compilation | Compiler warnings |
| DateTime Precision | Incorrect time handling |
| Guard Functions | Missing or incorrect guards |
| @impl Coverage | Missing implementation annotations |
| Memory Safety | Potential memory leaks |
| Performance | O(n) where O(1) is possible |
| Regression Prevention | Missing regression tests |
| Timing Patterns | `Process.sleep` anti-patterns |
| TODO Management | Outstanding TODOs/FIXMEs |
| Typespec Coverage | Missing @spec annotations |
| Unsafe Map Access | `map.key` instead of `Map.get` |

## Enforcement

QDP is enforced at multiple levels:

- **Pre-commit hooks** block commits that would increase QDP
- **CI/CD pipelines** reject merges with QDP > 0
- **Quality Floor Guardian** triggers auto-healing when QDP rises
- **Session protocols** require QDP quota elimination per session
- **Quality gates** (`mix quality.gates`) run comprehensive checks

## Related Terms

- [CASCADE](@/glossary/cascade.md) - Methodology that eliminated 905 QDP
- [NO MERCY](@/glossary/no-mercy.md) - Doctrine demanding zero QDP
- [SEADF](@/glossary/seadf.md) - Framework preventing QDP regression
- [Trinity Gate](@/glossary/trinity-gate.md) - Verification system for quality claims

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Doctrine](@/capabilities/_index.md) - Quality doctrine
