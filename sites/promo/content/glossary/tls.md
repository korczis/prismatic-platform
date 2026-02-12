+++
title = "TLS"
weight = 44
[extra]
category = "security"
description = "Transport Layer Security protocol encrypting data in transit between client and server"
related_terms = ["encryption-at-rest", "oauth2", "jwt", "easm", "security-rating"]
+++

## Definition

Transport Layer Security (TLS) is a cryptographic protocol that provides privacy and data integrity between communicating applications over a network. TLS encrypts data in transit, authenticates the server (and optionally the client) via X.509 certificates, and ensures message integrity through cryptographic hashes. TLS 1.3, the current version, reduces handshake latency and eliminates insecure cipher suites.

## Context in Prismatic

The Prismatic Platform enforces TLS across all external communication. Production deployments on Fly.io terminate TLS at the edge with automatic certificate management. The Prismatic Perimeter EASM module actively assesses TLS configurations of discovered assets, factoring certificate validity, protocol versions, and cipher suite strength into security ratings. Weak or expired TLS is flagged as a critical finding in compliance assessments.

## Key Characteristics

- **Data-in-Transit Encryption**: All network communication between clients and the platform is encrypted
- **Certificate Validation**: X.509 certificates authenticate server identity and prevent man-in-the-middle attacks
- **EASM Assessment**: Prismatic Perimeter evaluates TLS posture as a key component of security ratings

## Related Terms

- [Encryption at Rest](@/glossary/encryption-at-rest.md) - Complementary protection for stored data
- [EASM](@/glossary/easm.md) - External attack surface management assessing TLS configurations
- [Security Rating](@/glossary/security-rating.md) - Score incorporating TLS posture assessment
- [OAuth2](@/glossary/oauth2.md) - Authorization protocol requiring TLS for secure token exchange

## See Also

- [Security](@/glossary/rbac.md) - Transport security patterns
- [Architecture](@/architecture/_index.md) - Network security architecture
