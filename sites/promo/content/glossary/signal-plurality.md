+++
title = "Signal Plurality"
weight = 33
[extra]
description = "NABLA axiom requiring minimum 2 independent signals for any belief"
category = "epistemic"
related_terms = ["nabla-infinity", "intelligence-fusion", "blue-team", "confidence-threshold", "provenance-mandatory", "censys", "risk-score", "trinity-gate"]
+++

## Definition

Signal Plurality is a hard-enforced NABLA Infinity axiom requiring a minimum of two independent signals before any belief can be formed or any claim accepted. Single-source claims are insufficient regardless of source credibility. This axiom prevents single points of epistemic failure and ensures all platform knowledge has corroborating evidence from independent origins.

## Context in Prismatic

Within the Prismatic Platform, Signal Plurality is enforced across all systems. Blue Team's `blue-signal-aggregator` specifically implements cross-domain signal correlation with plurality enforcement. Intelligence Fusion requires at least two independent OSINT sources before producing any assessment. EASM Security Ratings aggregate multiple evidence streams (DNS, certificates, vulnerability scans) rather than relying on any single signal. Violations trigger E2 enforcement (block and rejection).

## Key Characteristics

- **Hard Enforcement**: Cannot be bypassed or overridden regardless of source credibility or urgency
- **Minimum 2 Signals**: Every belief requires at least two independent corroborating signals
- **Source Independence**: Signals must originate from genuinely independent sources to count as plural
- **E2 Violation Response**: Single-source claims trigger immediate block and rejection enforcement

## Related Terms

- [NABLA Infinity](@/glossary/nabla-infinity.md) - Parent epistemic framework defining this axiom
- [Intelligence Fusion](@/glossary/intelligence-fusion.md) - Multi-source correlation requiring signal plurality
- [Blue Team](@/glossary/blue-team.md) - Signal aggregation with plurality enforcement
- [Trinity Gate](@/glossary/trinity-gate.md) - Verification gate complementing plurality requirements
- [Confidence Threshold](@/glossary/confidence-threshold.md) - Scoring system for evaluating plural signals

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
