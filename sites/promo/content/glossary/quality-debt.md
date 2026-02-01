+++
title = "Quality Debt"
weight = 53
[extra]
description = "Quality Debt Points tracked, measured, and systematically eliminated"
category = "quality"
abbreviation = "QDP"
related_terms = ["quality-gates", "quality-floor-guardian", "quality-dna", "cascade-pattern"]
+++

## Definition

Quality Debt (measured in Quality Debt Points, QDP) quantifies deviations from platform quality standards. Each QDP represents a specific quality violation -- a missing typespec, a Credo warning, a Dialyzer error, an anti-pattern usage, or a missing test. QDP are systematically tracked, prioritized, and eliminated through automated and manual remediation. The goal is zero QDP at all times.

## Context

Within the Prismatic Platform, Quality Debt has been completely eliminated: 0 QDP across all domains. This was achieved through systematic elimination of 905 QDP using CASCADE patterns (Type Mismatch, Dead Code, Empty Check, Timer Replacement, Nuclear Cache). Pre-commit hooks block any commit that introduces new QDP. The auto-commit pipeline runs `mix quality.gates` and QDP scanning before every commit, ensuring zero debt is maintained perpetually.

## See Also

- [CASCADE Pattern](/glossary/cascade-pattern/) - Patterns used for bulk QDP elimination
- [Quality Gates](/glossary/quality-gates/) - Pipeline preventing new QDP introduction
- [Quality Floor Guardian](/glossary/quality-floor-guardian/) - Monitoring for QDP regression
- [Quality DNA](/glossary/quality-dna/) - Historical QDP tracking
