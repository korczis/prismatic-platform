+++
title = "Prismatic Perimeter"
weight = 48
[extra]
category = "security"
description = "External Attack Surface Management application with security ratings and compliance"
related_terms = ["easm", "security-rating", "nis2", "zkb", "attack-surface", "risk-score"]
+++

## Definition

Prismatic Perimeter (`prismatic_perimeter`) is the platform's External Attack Surface Management application, competing with BitSight, Black Kite, and SecurityScorecard. It performs automated asset discovery (domains, IPs, certificates, cloud resources, services), assigns security ratings (A-F grades with numeric scores 300-900), and assesses compliance against NIS2 Directive (EU 2022/2555) and ZKB 264/2025 Sb. (Czech). The MVP was completed in Milestone M46, providing a LiveView dashboard for real-time security posture monitoring.

## Context in Prismatic

Within the Prismatic Platform's 89-app umbrella, prismatic_perimeter is a flagship application driving the security intelligence mission. Its discovery pipeline combines DNS enumeration, Certificate Transparency log queries, WHOIS lookups, and Shodan/Censys integration to map external attack surfaces. Security ratings factor in vulnerability exposure, certificate hygiene, DNS security, and configuration posture. The LiveView dashboard at `/perimeter` provides real-time monitoring with routes for assets (`/perimeter/assets`), compliance (`/perimeter/compliance`), and advanced EASM (`/perimeter/easm`).

## Key Characteristics

- **Security Ratings**: A-F grades with 300-900 numeric scores and industry percentile ranking
- **Multi-Source Discovery**: DNS, certificates, WHOIS, Shodan, and Censys data fusion for comprehensive mapping
- **Dual Compliance**: NIS2 (EU) and ZKB (Czech) compliance assessment with gap analysis
- **LiveView Dashboard**: Real-time security posture monitoring with interactive filtering and drill-down

## Related Terms

- [EASM](@/glossary/easm.md) - Security discipline that Prismatic Perimeter implements
- [Security Rating](@/glossary/security-rating.md) - A-F grading system produced by the perimeter engine
- [NIS2](@/glossary/nis2.md) - EU cybersecurity directive assessed by the compliance module
- [ZKB](@/glossary/zkb.md) - Czech cybersecurity regulation assessed alongside NIS2
- [Attack Surface](@/glossary/attack-surface.md) - External exposure area that Prismatic Perimeter maps

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
