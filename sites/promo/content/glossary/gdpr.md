+++
title = "GDPR"
weight = 60
[extra]
category = "security"
description = "EU General Data Protection Regulation governing personal data processing and privacy rights"
related_terms = ["compliance-framework", "encryption-at-rest", "tls", "nis2", "security-rating"]
+++

## Definition

The General Data Protection Regulation (GDPR, EU 2016/679) is the European Union's comprehensive data protection law governing how organizations collect, process, store, and transfer personal data of EU residents. GDPR establishes data subject rights (access, erasure, portability), requires lawful bases for processing, mandates data protection by design and default, and imposes significant penalties for non-compliance (up to 4% of global turnover or 20M EUR).

## Context in Prismatic

The Prismatic Platform implements GDPR compliance at multiple levels. Data handling in OSINT operations respects personal data boundaries -- intelligence gathering processes only publicly available information. The Prismatic Perimeter's compliance assessment evaluates whether discovered organizations demonstrate GDPR-aligned data protection practices. Platform-internal data management follows GDPR principles with data minimization, purpose limitation, and encryption at rest for any stored personal data.

## Key Characteristics

- **Data Protection by Design**: Privacy considerations are embedded in platform architecture from the ground up
- **Data Minimization**: Only data necessary for the specific processing purpose is collected and retained
- **Compliance Assessment**: Prismatic Perimeter evaluates third-party GDPR posture as part of security ratings

## Related Terms

- [Compliance Framework](@/glossary/compliance-framework.md) - Regulatory framework category including GDPR
- [Encryption at Rest](@/glossary/encryption-at-rest.md) - Technical control satisfying GDPR data protection requirements
- [NIS2](@/glossary/nis2.md) - Complementary EU directive for network and information security
- [TLS](@/glossary/tls.md) - Transport encryption protecting personal data in transit

## See Also

- [Security](@/glossary/rbac.md) - Data protection patterns
- [Architecture](@/architecture/_index.md) - Privacy architecture
