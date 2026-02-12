+++
title = "EASM"
weight = 25
[extra]
description = "External Attack Surface Management for continuous security posture monitoring"
category = "security"
abbreviation = "EASM"
related_app = "prismatic-perimeter"
related_terms = ["security-rating", "nis2", "zkb", "color-teams", "risk-score", "attack-surface", "censys", "hawkeye", "liveview", "osint", "sanctions-screening", "shodan", "threat-intelligence", "timescaledb"]
+++

## Definition

External Attack Surface Management (EASM) is a security discipline focused on discovering, analyzing, and monitoring an organization's externally visible digital assets. This includes domains, IP addresses, certificates, cloud resources, and services that are exposed to the internet and could be targeted by adversaries. EASM provides continuous visibility into the external security posture through automated scanning and analysis.

## Context in Prismatic

The Prismatic Platform implements EASM through the Prismatic Perimeter application (MVP complete, Milestone M46). The system performs automated asset discovery, assigns security ratings (A-F, 300-900 score), and assesses compliance against NIS2 and ZKB frameworks. The EASM dashboard is accessible at `/perimeter/easm` via Phoenix LiveView, with additional routes at `/perimeter/assets` for asset inventory and `/perimeter/compliance` for compliance assessment.

## Key Characteristics

- **Continuous Discovery**: Automated scanning of domains, IPs, certificates, and cloud resources for complete attack surface visibility
- **Security Ratings**: A-F letter grades with 300-900 numeric scores providing quantified security posture assessment
- **Compliance Integration**: Built-in assessment against NIS2 (EU) and ZKB (Czech) regulatory frameworks
- **OSINT-Powered**: Leverages open source intelligence sources for comprehensive external asset enumeration

## Related Terms

- [Security Rating](@/glossary/security-rating.md) - A-F grading system produced by EASM analysis
- [NIS2 Directive](@/glossary/nis2.md) - EU compliance framework assessed by the platform
- [ZKB](@/glossary/zkb.md) - Czech compliance framework assessed alongside NIS2
- [HAWKEYE](@/glossary/hawkeye.md) - Visitor intelligence system complementing external EASM
- [OSINT](@/glossary/osint.md) - Intelligence methodology powering asset discovery
- [Threat Intelligence](@/glossary/threat-intelligence.md) - Structured threat data enriching EASM findings

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
