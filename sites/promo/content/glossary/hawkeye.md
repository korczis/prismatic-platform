+++
title = "HAWKEYE"
weight = 72
[extra]
description = "Visitor Intelligence system with behavioral analysis and threat detection"
category = "security"
related_app = "prismatic-visitor-intelligence"
related_terms = ["easm", "osint", "threat-intelligence", "color-teams", "blue-team", "security-rating"]
+++

## Definition

HAWKEYE is the platform's Visitor Intelligence system that performs behavioral analysis of web visitors, correlates visitor patterns with threat intelligence, and provides real-time security posture awareness. It combines technical fingerprinting, behavioral profiling, and OSINT enrichment to classify visitors and detect potential threats before they can exploit vulnerabilities.

## Context in Prismatic

Within the Prismatic Platform, HAWKEYE is implemented in the `prismatic_visitor_intelligence` application. It complements Prismatic Perimeter's external-facing EASM with internal visitor-facing intelligence. HAWKEYE's behavioral analysis feeds into the platform's broader security ecosystem, providing visitor-level signals that Blue Team's `blue-signal-aggregator` can correlate with external threat intelligence. The system includes OWASP compliance, GDPR-aware data handling, and role-based access control.

## Key Characteristics

- **Behavioral Profiling**: Real-time visitor pattern analysis combining technical fingerprints with behavioral signals
- **OSINT Enrichment**: Visitor data enhanced with open source intelligence for comprehensive threat classification
- **GDPR Compliance**: Privacy-by-design architecture with data minimization and retention controls
- **Security Integration**: Findings feed directly into Color Team operations and platform-wide security posture

## Related Terms

- [EASM](@/glossary/easm.md) - External attack surface management complementing HAWKEYE's visitor focus
- [OSINT](@/glossary/osint.md) - Intelligence methodology used for visitor data enrichment
- [Threat Intelligence](@/glossary/threat-intelligence.md) - Structured threat data providing visitor classification context
- [Blue Team](@/glossary/blue-team.md) - Defensive team consuming HAWKEYE's visitor signals
- [Security Rating](@/glossary/security-rating.md) - Overall security posture score incorporating visitor intelligence

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
