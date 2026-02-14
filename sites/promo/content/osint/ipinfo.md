+++
title = "IPinfo"
weight = 35
[extra]
icon = "server"
color = "cyan"
category = "global"
type = "ip"
module = "IpInfo"
source_type = "IP"
description = "IP address geolocation and ASN data - comprehensive IP intelligence with abuse contact information"
has_api = true
url = "https://ipinfo.io"
rate_limit = "Free: 50,000 req/mo, Basic: $99/mo, Standard: $249/mo"
capabilities = ["IP Geolocation", "ASN Lookup", "Company Detection", "Hosted Domains", "Privacy Detection", "Abuse Contacts"]
+++

## Overview

IPinfo is a leading IP address intelligence provider that serves over 40 billion API requests monthly. It provides accurate geolocation, ASN (Autonomous System Number) information, company attribution, hosted domain reverse lookups, and privacy detection (VPN, proxy, Tor, relay). IPinfo maintains its own proprietary [data pipeline](@/glossary/data-pipeline.md) combining multiple sources including regional internet registries (RIRs), BGP data, and active network probing.

For [OSINT](@/glossary/osint.md) investigations, IPinfo provides essential context for any IP-based analysis. It answers fundamental questions about where an IP is located, who owns it, what organization uses it, whether it is a hosting provider or end-user network, and whether it is associated with privacy or anonymization services.

## Key Features

- High-accuracy IP geolocation with city-level precision
- ASN and company attribution identifying the organization behind an IP
- Privacy detection for VPN, proxy, Tor exit nodes, and relay services
- Reverse IP to hosted domains lookup

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Geolocation** | Country, region, city, postal code, coordinates |
| **ASN Data** | AS number, AS name, organization, routing domain |
| **Company Info** | Company name, domain, type (ISP, business, education, hosting) |
| **Privacy Flags** | VPN, proxy, Tor, relay, hosting detection |
| **Abuse Contact** | Network abuse reporting contact information |
| **Hosted Domains** | Domains hosted on the queried IP address |

## API Access

IPinfo provides a [REST API](@/glossary/rest-api.md) at `https://ipinfo.io/{ip}` with JSON responses. The free tier supports 50,000 requests per month with basic geolocation and ASN data. Paid plans starting at $99/month add company, privacy detection, hosted domains, and abuse contact data. Authentication uses API token in query parameters or Authorization header. Client libraries are available for 10+ languages. Bulk lookup endpoints support up to 1,000 IPs per request.

## Use Cases

- Geolocation of suspicious IP addresses during [incident response](@/glossary/incident-response.md)
- Identifying whether traffic originates from VPN or proxy services
- Attributing IP addresses to specific organizations and ISPs
- Discovering all domains hosted on a specific server
- Building geographic profiles of network activity for threat analysis

## Integration

Prismatic Platform integrates IPinfo as the primary IP intelligence enrichment source. Every IP address encountered during scanning, log analysis, or threat investigation is automatically enriched with geolocation, ASN, and privacy data. IPinfo results feed into the [Prismatic Perimeter](@/glossary/prismatic-perimeter.md) [security rating](@/glossary/security-rating.md)s for geographic risk assessment and the [threat intelligence](@/glossary/threat-intelligence.md) pipeline for attribution analysis.

## Related Sources

- [Shodan](/osint/shodan/) - Service discovery on IP addresses
- [AbuseIPDB](/osint/abuseipdb/) - IP abuse reporting and reputation
- [GreyNoise](/osint/greynoise/) - Scanner identification for IP addresses
- [BinaryEdge](/osint/binaryedge/) - Internet scanning intelligence
- [Censys](/osint/censys/) - Certificate and service data for IPs
