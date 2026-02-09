+++
title = "Risk Score"
weight = 9
[extra]
category = "security"
description = "Numeric assessment quantifying the security risk of individual assets or findings with confidence levels and evidence chains."
related_terms = ["security-rating", "easm", "attack-surface", "signal-plurality"]
+++

## Definition

A Risk Score is a numeric value quantifying the security risk associated with a specific asset, finding, or vulnerability. Unlike the aggregate Security Rating (which scores an organization), risk scores apply to individual items: a specific open port, a misconfigured service, an expired certificate. Each score includes a confidence level indicating how certain the assessment is, and an evidence chain linking the score to specific observable data.

Risk scores are computed using CVSS (Common Vulnerability Scoring System) principles adapted for external observation.

## Context in Prismatic

Risk scores are the building blocks of the Prismatic Perimeter's Security Rating system. Each discovered asset and finding receives an individual risk score computed from observable evidence. These scores are aggregated, weighted by asset criticality and finding severity, to produce the overall A-F Security Rating. The epistemic pipeline ensures each risk score satisfies Signal Plurality and Provenance Mandatory axioms before contributing to aggregate ratings.

## Key Characteristics

- **Per-Finding Granularity**: Individual scores for each discovered issue
- **Confidence Levels**: Each score includes certainty metadata (0-1 scale)
- **Evidence Chains**: Traceable back to specific scan data and sources
- **CVSS-Aligned**: Scoring methodology aligned with industry vulnerability standards

## Related Terms

- [Security Rating](@/glossary/security-rating.md) - Aggregate rating built from risk scores
- [EASM](@/glossary/easm.md) - Discovery process generating items to score
- [Attack Surface](@/glossary/attack-surface.md) - Assets being scored for risk
- [Signal Plurality](@/glossary/signal-plurality.md) - Axiom validating score evidence

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
