+++
title = "SOC 2"
weight = 53
[extra]
category = "security"
description = "Service Organization Control Type 2 audit framework for trust services"
related_terms = ["compliance-framework", "iso-27001", "gdpr", "nis2", "rbac", "encryption-at-rest"]
+++

## Definition

SOC 2 (Service Organization Control Type 2) is an auditing framework developed by the AICPA that evaluates an organization's controls over five trust service criteria: security, availability, processing integrity, confidentiality, and privacy. Unlike SOC 1 which focuses on financial reporting, SOC 2 assesses operational controls relevant to technology companies handling customer data. A Type 2 report covers a period of time (typically 6-12 months), demonstrating that controls are not just designed but are operating effectively over the audit window.

## Context in Prismatic

The Prismatic Platform's architecture aligns with SOC 2 trust service criteria through multiple mechanisms. The quality gates system enforces processing integrity with mandatory test coverage and zero-warning compilation. RBAC and JWT authentication address security criteria. Structured logging and telemetry across all 89 applications provide the audit trail required for SOC 2 evidence. Prismatic Perimeter's compliance assessment engine includes SOC 2 control mapping alongside NIS2 and ZKB frameworks for security rating calculations.

## Key Characteristics

- **Five Trust Criteria**: Security, availability, processing integrity, confidentiality, and privacy
- **Type 2 Duration**: Evaluates control effectiveness over a sustained period, not just design
- **Evidence-Based**: Requires documented policies, procedures, and operational logs as audit evidence
- **Industry Standard**: Required by enterprise customers for SaaS and cloud service provider trust

## Related Terms

- [Compliance Framework](@/glossary/compliance-framework.md) - Broader category of regulatory and audit frameworks
- [ISO 27001](@/glossary/iso-27001.md) - International security management standard complementing SOC 2
- [GDPR](@/glossary/gdpr.md) - Privacy regulation addressing SOC 2's privacy trust criterion
- [NIS2](@/glossary/nis2.md) - EU cybersecurity directive with overlapping security requirements
- [RBAC](@/glossary/rbac.md) - Access control implementing SOC 2 security criteria

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
