+++
title = "Threat Intelligence"
weight = 30
[extra]
description = "Structured information about cyber threats, threat actors, and attack patterns"
category = "osint"
related_terms = ["osint", "intelligence-fusion", "easm", "color-teams", "hawkeye", "nabla-infinity"]
+++

## Definition

Threat Intelligence is evidence-based knowledge about existing or emerging cyber threats, including information about threat actors, their tactics, techniques, and procedures (TTPs), indicators of compromise (IOCs), and attack infrastructure. It transforms raw threat data into structured, actionable intelligence that informs defensive decisions and proactive security measures.

## Context in Prismatic

Within the Prismatic Platform, Threat Intelligence feeds into multiple systems. The Color Teams use threat intelligence to inform Red Team adversarial scenarios and Blue Team defensive postures. Prismatic Perimeter incorporates threat intelligence into EASM assessments and Security Ratings. The NABLA Infinity framework governs how threat intelligence is evaluated -- requiring source independence, provenance tracking, and time decay awareness for all threat indicators.

## Key Characteristics

- **Structured TTPs**: Threat actors classified by tactics, techniques, and procedures for systematic analysis
- **IOC Tracking**: Indicators of compromise tracked with time decay and confidence scoring
- **Multi-System Integration**: Feeds into Color Teams, EASM, Security Ratings, and visitor intelligence
- **NABLA-Governed**: All threat intelligence subject to signal plurality and provenance requirements

## Related Terms

- [OSINT](@/glossary/osint.md) - Collection methodology for publicly available threat data
- [Intelligence Fusion](@/glossary/intelligence-fusion.md) - Processing raw threat data into actionable intelligence
- [EASM](@/glossary/easm.md) - Attack surface management enriched with threat intelligence
- [Red Team](@/glossary/red-team.md) - Uses threat intelligence for adversarial scenario generation
- [HAWKEYE](@/glossary/hawkeye.md) - Visitor intelligence correlating with threat indicators

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
