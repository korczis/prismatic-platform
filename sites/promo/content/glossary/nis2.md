+++
title = "NIS2 Directive"
weight = 65
[extra]
description = "EU cybersecurity directive (2022/2555) for network and information security"
category = "security"
abbreviation = "NIS2"
related_terms = ["zkb", "easm", "security-rating", "sanctions-screening", "attack-surface", "compliance-framework"]
+++

## Definition

The NIS2 Directive (EU 2022/2555) is the European Union's updated cybersecurity legislation that establishes a high common level of cybersecurity across member states. It expands the scope of the original NIS Directive to cover more sectors, imposes stricter requirements for risk management and incident reporting, and introduces significant penalties for non-compliance. NIS2 applies to essential and important entities across energy, transport, health, digital infrastructure, and other sectors.

## Context in Prismatic

Within the Prismatic Platform, NIS2 compliance assessment is a core feature of Prismatic Perimeter. The EASM system evaluates organizations against NIS2 requirements and incorporates compliance posture into Security Ratings. The compliance dashboard at `/perimeter/compliance` provides detailed NIS2 assessment alongside ZKB (Czech regulation). NIS2 compliance factors directly influence the A-F security grade and 300-900 numeric score.

## Key Characteristics

- **Expanded Scope**: Covers more sectors and entity types than the original NIS Directive
- **Strict Incident Reporting**: Mandates rapid notification timelines for significant cybersecurity incidents
- **Supply Chain Security**: Requires assessment of third-party and supply chain cybersecurity risks
- **Significant Penalties**: Introduces substantial fines for non-compliance proportional to organization revenue

## Related Terms

- [ZKB](@/glossary/zkb.md) - Czech cybersecurity regulation complementing NIS2 at national level
- [EASM](@/glossary/easm.md) - System performing NIS2 compliance assessment
- [Security Rating](@/glossary/security-rating.md) - Score incorporating NIS2 compliance posture
- [Sanctions Screening](@/glossary/sanctions-screening.md) - Related regulatory compliance capability
- [HAWKEYE](@/glossary/hawkeye.md) - Visitor intelligence supporting NIS2 incident detection

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
