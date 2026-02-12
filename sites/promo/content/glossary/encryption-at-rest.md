+++
title = "Encryption at Rest"
weight = 45
[extra]
category = "security"
description = "Protecting stored data by encrypting it on disk so unauthorized access yields only ciphertext"
related_terms = ["tls", "postgresql", "compliance-framework", "gdpr", "security-rating"]
+++

## Definition

Encryption at rest protects stored data by encrypting it before writing to persistent storage (databases, file systems, backups). Even if an attacker gains physical access to storage media or database files, they obtain only ciphertext without the decryption keys. Encryption at rest is a fundamental security control required by most compliance frameworks including GDPR, ISO 27001, NIS2, and SOC 2.

## Context in Prismatic

The Prismatic Platform implements encryption at rest for sensitive data in PostgreSQL using column-level encryption for credentials and API keys. Database backups are encrypted before storage. The Prismatic Perimeter EASM module assesses whether discovered assets implement encryption at rest as part of compliance scoring, particularly for NIS2 and ZKB compliance frameworks that mandate data protection controls.

## Key Characteristics

- **Transparent Operation**: Application logic operates on decrypted data; encryption/decryption is handled at the storage layer
- **Key Management**: Encryption keys are stored separately from encrypted data with rotation policies
- **Compliance Requirement**: Mandatory control for GDPR, NIS2, ZKB, and ISO 27001 compliance

## Related Terms

- [TLS](@/glossary/tls.md) - Complementary encryption for data in transit
- [Compliance Framework](@/glossary/compliance-framework.md) - Regulatory frameworks requiring encryption at rest
- [GDPR](@/glossary/gdpr.md) - EU regulation mandating data protection controls
- [PostgreSQL](@/glossary/postgresql.md) - Primary data store implementing column-level encryption

## See Also

- [Security](@/glossary/rbac.md) - Data protection patterns
- [Architecture](@/architecture/_index.md) - Storage security architecture
