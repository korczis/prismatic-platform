+++
title = "ONYPHE"
weight = 52
[extra]
category = "global"
type = "ip"
module = "Onyphe"
description = "French cyber defense search engine for internet-connected assets"
has_api = true
url = "https://onyphe.io"
rate_limit = "API key required, tiered plans"
capabilities = ["IP Intelligence", "Domain Discovery", "Vulnerability Detection", "Geolocation", "Threat Detection", "Passive DNS"]
+++

## Overview

ONYPHE is a French cyber defense search engine that collects and indexes data from the internet by scanning IP addresses, crawling URLs, and aggregating [threat intelligence](@/glossary/threat-intelligence.md) feeds. It provides a comprehensive view of the [attack surface](@/glossary/attack-surface.md) through active scanning, passive DNS collection, certificate monitoring, and threat feed integration. ONYPHE differentiates itself with strong [GDPR](@/glossary/gdpr.md) compliance and European data sovereignty.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **IP Scanning** | Open ports, services, banners, OS detection |
| **Passive DNS** | Historical DNS resolution data |
| **Certificates** | SSL/[TLS](@/glossary/tls.md) certificate intelligence |
| **Geolocation** | IP geolocation with organization data |
| **Threat Lists** | Blocklists, botnet, scanner identification |
| **Data Leaks** | Exposed database detection |
| **Vulnerabilities** | [CVE](@/glossary/cve.md)-mapped vulnerability detection |

## Use Cases

### Attack Surface Monitoring
- Continuous monitoring of external assets with European data residency
- Detection of exposed services and misconfigurations
- Certificate expiration and anomaly alerts
- Technology stack tracking

### Threat Intelligence
- IP reputation assessment from multiple threat feeds
- Botnet and malware infrastructure detection
- Scanner and crawler identification
- Geopolitical threat context

### Compliance
- GDPR-compliant threat intelligence (EU data storage)
- [NIS2](@/glossary/nis2.md) attack surface assessment
- Asset inventory for compliance reporting
- European regulatory alignment

## Integration

```elixir
# IP intelligence lookup
{:ok, intel} = Onyphe.ip("1.2.3.4")

# Domain search
{:ok, results} = Onyphe.domain("example.com")

# Vulnerability search
{:ok, vulns} = Onyphe.vulnscan("example.com")

# Passive DNS
{:ok, dns} = Onyphe.passive_dns("example.com")
```

## Related Sources

- [Shodan](/osint/shodan/) - Global internet scanning
- [Censys](/osint/censys/) - Internet-wide asset discovery
- [BinaryEdge](/osint/binaryedge/) - Threat intelligence platform
- [GreyNoise](/osint/greynoise/) - Scanner and noise identification
- [FullHunt](/osint/fullhunt/) - Attack surface intelligence
