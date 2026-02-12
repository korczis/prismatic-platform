+++
title = "Cyber Threat Intelligence"
weight = 56
[extra]
category = "intelligence"
description = "Evidence-based knowledge about threats enabling informed defensive decisions"
related_terms = ["threat-intelligence", "osint", "vulnerability-assessment", "easm", "red-team"]
+++

## Definition

Cyber Threat Intelligence (CTI) is evidence-based knowledge about existing or emerging threats to information systems, including context about threat actors, their capabilities, motivations, indicators of compromise (IOCs), and tactics, techniques, and procedures (TTPs). CTI transforms raw security data into actionable intelligence that enables informed defensive decisions, proactive threat hunting, and strategic risk management.

## Context in Prismatic

The Prismatic Platform integrates CTI through its multi-source intelligence fusion architecture. OSINT providers (Shodan, Censys, GreyNoise) feed raw threat data into Broadway pipelines where it is enriched, correlated, and scored. The Prismatic Perimeter uses CTI to contextualize discovered assets against known threat landscapes. The color team security operations (Red, Blue, Purple) simulate and defend against CTI-derived threat scenarios.

## Key Characteristics

- **Multi-Source Correlation**: Intelligence from diverse providers is fused for comprehensive threat understanding
- **Actionable Output**: Raw data is transformed into prioritized, contextualized intelligence for decision-making
- **Adversarial Simulation**: Red Team uses CTI to create realistic attack scenarios for defensive validation

## Related Terms

- [Threat Intelligence](@/glossary/threat-intelligence.md) - Broader intelligence discipline including CTI
- [OSINT](@/glossary/osint.md) - Open-source intelligence feeding CTI analysis
- [Vulnerability Assessment](@/glossary/vulnerability-assessment.md) - CTI-informed evaluation of system weaknesses
- [EASM](@/glossary/easm.md) - External attack surface mapped against CTI threat data

## See Also

- [Architecture](@/architecture/_index.md) - Intelligence architecture
- [Technologies](@/technologies/_index.md) - Intelligence processing stack
