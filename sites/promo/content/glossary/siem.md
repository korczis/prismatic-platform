+++
title = "SIEM"
weight = 52
[extra]
category = "security"
description = "Security Information and Event Management for centralized threat detection"
related_terms = ["observability", "structured-logging", "threat-intelligence", "incident-response", "telemetry", "osint"]
+++

## Definition

SIEM (Security Information and Event Management) is a security technology that aggregates, correlates, and analyzes log data and security events from across an organization's infrastructure to detect threats, anomalies, and compliance violations in real time. SIEM systems combine Security Information Management (log collection and storage) with Security Event Management (real-time correlation and alerting). They provide a centralized view of security posture through dashboards, automated rules, and forensic investigation capabilities.

## Context in Prismatic

The Prismatic Platform generates structured telemetry events across all 89 umbrella applications that integrate with external SIEM systems. The platform's structured logging (JSON format) and telemetry events follow consistent schemas for SIEM ingestion. Prismatic Perimeter's EASM findings feed into SIEM correlation rules for security rating changes and compliance drift detection. The Color-Team security operations produce audit logs designed for SIEM consumption, with the Blue Team's signal aggregator performing SIEM-like cross-domain correlation internally.

## Key Characteristics

- **Log Aggregation**: Centralizes log data from network devices, servers, applications, and security tools
- **Real-Time Correlation**: Applies rules and machine learning to detect multi-step attack patterns
- **Compliance Reporting**: Generates audit-ready reports for NIS2, SOC2, ISO 27001, and other frameworks
- **Incident Investigation**: Provides forensic search and timeline reconstruction for security incidents

## Related Terms

- [Observability](@/glossary/observability.md) - Broader monitoring practice that SIEM specializes for security
- [Structured Logging](@/glossary/structured-logging.md) - JSON log format enabling SIEM ingestion and parsing
- [Threat Intelligence](@/glossary/threat-intelligence.md) - External feeds enriching SIEM correlation rules
- [Incident Response](@/glossary/incident-response.md) - Workflow triggered by SIEM alerts and detections
- [Telemetry](@/glossary/telemetry.md) - Event system producing data consumed by SIEM platforms

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
