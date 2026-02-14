+++
title = "RiskIQ / Microsoft Defender TI"
weight = 50
[extra]
category = "global"
type = "threat"
module = "RiskIQ"
description = "Internet intelligence and attack surface management with passive DNS and web crawling"
has_api = true
url = "https://community.riskiq.com"
rate_limit = "API key required, tiered access"
capabilities = ["Passive DNS", "Web Crawling", "SSL Intelligence", "Host Pairs", "WHOIS History", "Attack Surface Management"]
+++

## Overview

RiskIQ (now Microsoft Defender [Threat Intelligence](@/glossary/threat-intelligence.md)) provides internet-scale data collection and threat intelligence. It continuously maps the internet through passive DNS collection, web crawling, SSL certificate monitoring, and host pair analysis. The platform maintains one of the largest passive DNS databases globally, making it invaluable for infrastructure investigation and [attack surface](@/glossary/attack-surface.md) management.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Passive DNS** | Historical DNS resolution data (billions of records) |
| **Host Pairs** | Parent-child relationships between hosts |
| **SSL Certificates** | Certificate history and chain analysis |
| **[WHOIS](@/glossary/whois.md)** | Current and historical registration data |
| **Web Components** | Technology detection and tracking |
| **Trackers** | Analytics IDs, ad network codes linking sites |
| **Cookies** | Cookie names linking related infrastructure |

## Use Cases

### Infrastructure Investigation
- Trace domain ownership and hosting changes over time
- Identify related infrastructure through shared resources
- Map adversary C2 infrastructure using passive DNS pivots
- Discover shadow IT through web component analysis

### Attack Surface Management
- Continuous discovery of internet-facing assets
- Monitor for unauthorized changes to DNS and hosting
- Detect phishing infrastructure targeting your brand
- Track certificate issuance and expiration

### Threat Intelligence
- Pivot from IOCs to discover related infrastructure
- Use host pairs to map content delivery relationships
- Track threat actors through unique tracking codes
- Build infrastructure timelines for attribution

## Pivot Techniques

```
Domain → Passive DNS → IP → Reverse DNS → Related Domains
   ↓                         ↓
Host Pairs              SSL Certs → Subject Alt Names
   ↓                         ↓
Web Components          WHOIS → Registrant → Other Domains
   ↓
Trackers → Linked Sites
```

## Integration

```elixir
# Passive DNS lookup
{:ok, dns} = RiskIQ.passive_dns("example.com")

# Get host pairs
{:ok, pairs} = RiskIQ.host_pairs("example.com", direction: :children)

# SSL certificate history
{:ok, certs} = RiskIQ.ssl_certificates("example.com")

# Web components
{:ok, components} = RiskIQ.components("example.com")
```

## API Access

| Tier | Queries/Day | Features |
|------|-------------|----------|
| Community | 15 | Basic queries, limited history |
| Enterprise | Unlimited | Full history, API, bulk export |
| MDTI | Unlimited | Microsoft 365 integration, automation |

## Related Sources

- [SecurityTrails](/osint/securitytrails/) - DNS and domain intelligence
- [Censys](/osint/censys/) - Internet-wide scanning and certificate data
- [Shodan](/osint/shodan/) - Internet device discovery
- [crt.sh](/osint/crtsh/) - [Certificate transparency](@/glossary/certificate-transparency.md) logs
- [WhoisXML API](/osint/whoisxml/) - WHOIS and DNS intelligence
