+++
title = "Quality Debt"
weight = 53
[extra]
description = "Quality Debt Points tracked, measured, and systematically eliminated"
category = "quality"
abbreviation = "QDP"
related_terms = ["quality-gates", "quality-floor-guardian", "quality-dna", "cascade-pattern", "zero-warning-policy"]
+++

## Definition

Quality Debt (measured in Quality Debt Points, QDP) quantifies deviations from platform quality standards. Each QDP represents a specific quality violation -- a missing typespec, a Credo warning, a Dialyzer error, an anti-pattern usage, or a missing test. QDP are systematically tracked, prioritized, and eliminated through automated and manual remediation. The goal is zero QDP at all times with no tolerance for accumulation.

## Context in Prismatic

Within the Prismatic Platform, Quality Debt has been completely eliminated: 0 QDP across all domains. This was achieved through systematic elimination of 905 QDP using CASCADE patterns (Type Mismatch, Dead Code, Empty Check, Timer Replacement, Nuclear Cache). Pre-commit hooks block any commit that introduces new QDP. The auto-commit pipeline runs `mix quality.gates` and QDP scanning before every commit, ensuring zero debt is maintained perpetually.

## Key Characteristics

- **Quantified Violations**: Each quality deviation is measured as discrete QDP for precise tracking
- **Complete Elimination**: Platform maintains 0 QDP across all 13 quality domains
- **CASCADE Remediation**: Bulk fix patterns (Type Mismatch, Dead Code, Empty Check) eliminate QDP at scale
- **Prevention-First**: Pre-commit hooks block new QDP introduction rather than allowing debt accumulation

## Related Terms

- [CASCADE Pattern](@/glossary/cascade-pattern.md) - Bulk fix patterns used for mass QDP elimination
- [Quality Gates](@/glossary/quality-gates.md) - Pipeline preventing new QDP introduction
- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) - Autonomous monitoring for QDP regression
- [Quality DNA](@/glossary/quality-dna.md) - Historical QDP tracking across sessions
- [Zero Warning Policy](@/glossary/zero-warning-policy.md) - Compilation standard preventing warning-type QDP

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
