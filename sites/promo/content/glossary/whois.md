+++
title = "WHOIS"
weight = 56
[extra]
category = "intelligence"
description = "Domain registration lookup protocol for ownership and infrastructure data"
related_terms = ["osint", "easm", "attack-surface", "dns-enumeration", "censys", "gdpr"]
+++

## Definition

WHOIS is a query-response protocol (RFC 3912) used to look up registration data for domain names, IP address blocks, and autonomous systems. WHOIS records contain registrant contact information, registration and expiration dates, name server delegations, and registrar details. While GDPR and privacy regulations have reduced the availability of personal data in WHOIS records, the protocol remains a valuable OSINT source for infrastructure mapping, domain age analysis, registrar patterns, and expiration monitoring.

## Context in Prismatic

The Prismatic Platform integrates WHOIS lookups within Prismatic Perimeter's EASM asset discovery and intelligence gathering pipeline. Domain registration data feeds into security rating calculations, where factors like domain age, registrar reputation, WHOIS privacy usage, and approaching expiration dates contribute to the overall security grade. The OSINT framework correlates WHOIS registrant patterns across related domains to identify organizational infrastructure boundaries. WHOIS data combined with DNS enumeration and Certificate Transparency provides comprehensive domain intelligence.

## Key Characteristics

- **Registration Metadata**: Exposes domain creation, update, and expiration dates for lifecycle tracking
- **Name Server Intelligence**: Reveals DNS hosting providers and infrastructure dependencies
- **Registrar Patterns**: Registrar and reseller information indicates organizational purchasing patterns
- **Privacy Impact**: GDPR-driven redaction requires supplementary data sources for complete intelligence

## Related Terms

- [OSINT](@/glossary/osint.md) - Intelligence discipline that uses WHOIS as a primary data source
- [EASM](@/glossary/easm.md) - Attack surface management consuming WHOIS data for asset discovery
- [DNS Enumeration](@/glossary/dns-enumeration.md) - Complementary technique mapping domain infrastructure
- [Attack Surface](@/glossary/attack-surface.md) - Exposure area that WHOIS data helps map and attribute
- [GDPR](@/glossary/gdpr.md) - Privacy regulation impacting WHOIS data availability

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
