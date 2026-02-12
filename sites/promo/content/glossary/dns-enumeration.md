+++
title = "DNS Enumeration"
weight = 24
[extra]
category = "intelligence"
description = "Systematic discovery of DNS records to map an organization's infrastructure"
related_terms = ["easm", "osint", "attack-surface", "censys", "shodan", "penetration-testing"]
+++

## Definition

DNS enumeration is a reconnaissance technique that systematically queries the Domain Name System to discover an organization's infrastructure. It encompasses subdomain brute-forcing, zone transfer attempts, reverse DNS lookups, DNS record type enumeration (A, AAAA, CNAME, MX, TXT, NS, SRV, SOA), and passive DNS database queries. The technique reveals hostnames, mail servers, service endpoints, cloud provider usage, and security configurations (SPF, DKIM, DMARC) that collectively map an organization's digital footprint.

## Context in Prismatic

DNS enumeration is a core capability within Prismatic Perimeter's EASM asset discovery pipeline. The platform performs automated DNS record discovery across all standard record types, identifying subdomains, mail infrastructure, and service endpoints for target organizations. Results feed into the security rating engine, where DNS hygiene factors (DNSSEC, SPF/DKIM/DMARC configuration, dangling CNAMEs) contribute to the A-F grade calculation. The OSINT framework combines DNS enumeration with Certificate Transparency and Shodan data for comprehensive attack surface mapping.

## Key Characteristics

- **Record Type Coverage**: Queries A, AAAA, CNAME, MX, TXT, NS, SRV, and SOA records for complete infrastructure mapping
- **Subdomain Discovery**: Brute-force and passive techniques reveal hidden subdomains and development environments
- **Security Configuration**: TXT records expose SPF, DKIM, DMARC, and DNSSEC deployment status
- **Passive Intelligence**: Historical DNS databases provide infrastructure change tracking without active queries

## Related Terms

- [EASM](@/glossary/easm.md) - Attack surface management framework using DNS enumeration for discovery
- [OSINT](@/glossary/osint.md) - Open source intelligence discipline encompassing DNS reconnaissance
- [Attack Surface](@/glossary/attack-surface.md) - Total exposure area that DNS enumeration helps quantify
- [Shodan](@/glossary/shodan.md) - Internet scanner complementing DNS data with service fingerprinting
- [Censys](@/glossary/censys.md) - Certificate and host scanner enriching DNS discovery results

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
