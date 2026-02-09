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

External Attack Surface Management (EASM) is a security discipline focused on discovering, analyzing, and monitoring an organization's externally visible digital assets. This includes domains, IP addresses, certificates, cloud resources, and services that are exposed to the internet and could be targeted by adversaries.

## Context

The Prismatic Platform implements EASM through the Prismatic Perimeter application (MVP complete, Milestone M46). The system performs automated asset discovery, assigns security ratings (A-F, 300-900 score), and assesses compliance against NIS2 and ZKB frameworks. The EASM dashboard is accessible at `/perimeter/easm` via Phoenix LiveView, with additional routes at `/perimeter/assets` for asset inventory and `/perimeter/compliance` for compliance assessment.

## See Also

- [Security Rating](/glossary/security-rating/) - A-F grading produced by EASM
- [NIS2 Directive](/glossary/nis2/) - EU compliance framework assessed
- [ZKB](/glossary/zkb/) - Czech compliance framework assessed
- [HAWKEYE](/glossary/hawkeye/) - Visitor intelligence complementing EASM
