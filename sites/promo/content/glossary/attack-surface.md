+++
title = "Attack Surface"
weight = 45
[extra]
category = "security"
description = "The sum of all points where an attacker can attempt to enter or extract data from a system, including exposed services, APIs, domains, certificates, and cloud resources."
related_terms = ["easm", "nis2", "color-teams", "censys", "risk-score"]
+++

## Definition

An attack surface is the total set of points (attack vectors) where an unauthorized user can attempt to enter data into or extract data from a system. It encompasses all exposed network services, API endpoints, web applications, domain names, SSL/TLS certificates, DNS records, cloud resources, email servers, and any other externally reachable infrastructure components.

Attack surface management is the discipline of continuously discovering, inventorying, classifying, and monitoring these exposure points. A smaller, well-monitored attack surface reduces security risk; an unknown or unmanaged surface represents uncontrolled risk.

## Context in Prismatic

The Prismatic Platform's [EASM](@/glossary/easm.md) (External Attack Surface Management) module, part of Prismatic Perimeter, automates attack surface discovery and monitoring. It scans domains, IP ranges, certificates, DNS records, and cloud resources to build a comprehensive inventory of an organization's external exposure. Each discovered asset is classified, risk-scored, and monitored for changes. The system competes with commercial tools like BitSight, Black Kite, and SecurityScorecard.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Discovery** | Automated enumeration of externally reachable assets |
| **Classification** | Categorizing assets by type, criticality, and ownership |
| **Risk Scoring** | Evidence-based scoring with confidence levels |
| **Monitoring** | Continuous tracking of changes to the attack surface |
| **Security Rating** | A-F grades with numeric scores (300-900) |

## Related Terms

- [EASM](@/glossary/easm.md) - External Attack Surface Management system
- [NIS2](@/glossary/nis2.md) - EU directive requiring attack surface management
- [Color Teams](@/glossary/color-teams.md) - Security teams analyzing attack surfaces

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
