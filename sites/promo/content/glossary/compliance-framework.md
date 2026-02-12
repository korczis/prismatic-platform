+++
title = "Compliance Framework"
weight = 59
[extra]
category = "security"
description = "Structured set of regulatory requirements and controls organizations must satisfy"
related_terms = ["gdpr", "nis2", "zkb", "iso-27001", "security-rating"]
+++

## Definition

A compliance framework is a structured set of guidelines, regulations, and controls that organizations must implement to meet legal, regulatory, or industry requirements. Frameworks define what security controls are needed, how they should be implemented, and how compliance is assessed. Common frameworks include GDPR (data privacy), NIS2 (network security), ISO 27001 (information security management), and SOC 2 (service organization controls).

## Context in Prismatic

The Prismatic Perimeter implements compliance assessment for NIS2 Directive (EU 2022/2555) and ZKB 264/2025 Sb. (Czech national regulation). The compliance engine evaluates discovered assets against framework requirements, mapping technical findings to regulatory controls. Security ratings (A-F) are contextualized against specific compliance frameworks, enabling organizations to understand their regulatory posture alongside their technical security posture.

## Key Characteristics

- **Multi-Framework Assessment**: Simultaneous evaluation against NIS2, ZKB, and other regulatory requirements
- **Control Mapping**: Technical findings are mapped to specific regulatory controls and requirements
- **Gap Analysis**: Assessment identifies which controls are satisfied and which require remediation

## Related Terms

- [GDPR](@/glossary/gdpr.md) - EU data protection regulation assessed by the platform
- [NIS2](@/glossary/nis2.md) - EU network and information security directive
- [ZKB](@/glossary/zkb.md) - Czech cybersecurity regulation
- [Security Rating](@/glossary/security-rating.md) - Technical score contextualized against compliance frameworks

## See Also

- [Security](@/glossary/rbac.md) - Compliance enforcement
- [Architecture](@/architecture/_index.md) - Compliance assessment architecture
