+++
title = "Certificate Transparency"
weight = 20
[extra]
category = "security"
description = "Public logging framework for TLS certificate issuance accountability"
related_terms = ["tls", "easm", "attack-surface", "security-rating", "osint", "censys"]
+++

## Definition

Certificate Transparency (CT) is an open framework for publicly logging, monitoring, and auditing TLS/SSL certificates issued by Certificate Authorities. CT logs are append-only, cryptographically verifiable records of every certificate issued for a domain, enabling domain owners and security researchers to detect misissued or unauthorized certificates. Browsers like Chrome require CT compliance for trusted certificates. CT logs serve as a rich OSINT data source for discovering subdomains, infrastructure changes, and organizational certificate practices.

## Context in Prismatic

The Prismatic Platform leverages Certificate Transparency logs as a primary data source within Prismatic Perimeter's EASM asset discovery pipeline. CT log queries reveal subdomains, wildcard patterns, and certificate lifecycle data for target organizations. The platform's OSINT capabilities use CT data alongside DNS enumeration and Shodan/Censys queries to build comprehensive attack surface maps. Security rating calculations factor in certificate hygiene metrics derived from CT log analysis, including expiration monitoring, key strength, and CA diversity.

## Key Characteristics

- **Append-Only Logs**: Cryptographically signed Merkle trees ensure log integrity and non-repudiation
- **Domain Discovery**: CT logs reveal subdomains and infrastructure that DNS alone may not expose
- **Mis-issuance Detection**: Domain owners monitor logs to catch unauthorized certificate issuance
- **OSINT Value**: Historical certificate data provides organizational infrastructure intelligence over time

## Related Terms

- [TLS](@/glossary/tls.md) - Transport security protocol whose certificates CT logs monitor
- [EASM](@/glossary/easm.md) - Attack surface management consuming CT log data for asset discovery
- [Attack Surface](@/glossary/attack-surface.md) - Total exposure area that CT data helps map
- [Censys](@/glossary/censys.md) - Internet scanner that indexes CT log data for certificate search
- [OSINT](@/glossary/osint.md) - Intelligence discipline that uses CT logs as a data source

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
