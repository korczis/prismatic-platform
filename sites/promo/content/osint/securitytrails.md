+++
title = "SecurityTrails"
weight = 31
[extra]
icon = "globe"
color = "cyan"
category = "global"
type = "domain"
module = "SecurityTrails"
source_type = "domain"
description = "DNS and domain intelligence - comprehensive historical DNS records, WHOIS, and subdomain data"
has_api = true
url = "https://securitytrails.com"
rate_limit = "Free: 50 req/mo, API plans from $50/mo"
capabilities = ["DNS History", "Subdomain Enumeration", "WHOIS History", "Reverse DNS", "IP Neighbors", "Associated Domains"]
+++

## Overview

SecurityTrails is a comprehensive DNS and domain intelligence platform that maintains one of the largest databases of historical DNS records, [WHOIS](@/glossary/whois.md) data, and domain intelligence. It continuously monitors DNS changes across the internet and maintains years of historical records, enabling analysts to track infrastructure changes, discover related domains, and map the complete digital footprint of organizations.

For [OSINT](@/glossary/osint.md) investigations, SecurityTrails is essential for discovering the full domain and subdomain landscape of a target, identifying infrastructure relationships through shared IP addresses or nameservers, and tracing the historical evolution of an organization's online presence.

## Key Features

- Historical DNS records dating back years with change tracking
- Automated subdomain enumeration and discovery
- Reverse DNS and IP-based infrastructure mapping
- WHOIS history with registrant change detection

## Data Points

| Data Type | Description |
|-----------|-------------|
| **DNS Records** | A, AAAA, MX, NS, SOA, TXT, CNAME with full history |
| **Subdomains** | All discovered subdomains for any domain |
| **WHOIS Data** | Current and historical registration information |
| **IP Neighbors** | Other domains hosted on the same IP address |
| **Associated Domains** | Domains sharing infrastructure or registrant data |
| **Hosting History** | IP address changes and hosting provider migrations |

## API Access

SecurityTrails provides a [REST API](@/glossary/rest-api.md) at `https://api.securitytrails.com/v1/` with JSON responses. Authentication uses API key in headers. The free tier includes 50 API queries per month. Paid plans start at $50/month with higher quotas and access to advanced features like bulk lookups, DSL queries, and feeds. Enterprise plans include SLA guarantees and dedicated support.

## Use Cases

- Mapping the complete [attack surface](@/glossary/attack-surface.md) of a target through subdomain enumeration
- Discovering shadow IT and forgotten infrastructure through DNS history
- Identifying related organizations through shared hosting infrastructure
- Tracking domain ownership changes that may indicate asset transfers
- Infrastructure attribution through historical IP and nameserver correlations

## Integration

Prismatic Platform integrates SecurityTrails as the primary DNS intelligence source for attack surface discovery. Domain and subdomain data feeds into the [Prismatic Perimeter](@/glossary/prismatic-perimeter.md) [EASM](@/glossary/easm.md) module, where it is correlated with [Shodan](@/glossary/shodan.md), [Censys](@/glossary/censys.md), and [certificate transparency](@/glossary/certificate-transparency.md) data to build comprehensive infrastructure maps. The adapter supports bulk domain processing and maintains a local cache of DNS history for temporal analysis.

## Related Sources

- [Censys](/osint/censys/) - Internet-wide scanning with certificate intelligence
- [Shodan](/osint/shodan/) - Device and service discovery for discovered IPs
- [DNSdumpster](/osint/dnsdumpster/) - Additional DNS reconnaissance
- [crt.sh](/osint/crtsh/) - Certificate transparency for subdomain discovery
- [BuiltWith](/osint/builtwith/) - Technology stack identification for domains
