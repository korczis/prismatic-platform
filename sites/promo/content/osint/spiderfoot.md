+++
title = "SpiderFoot"
weight = 46
[extra]
category = "global"
type = "osint"
module = "SpiderFoot"
description = "Automated OSINT collection and reconnaissance framework"
has_api = true
url = "https://spiderfoot.net"
rate_limit = "Self-hosted (unlimited), HX cloud (plan-dependent)"
capabilities = ["Automated Recon", "200+ Data Sources", "Attack Surface Mapping", "Dark Web Scanning", "Data Breach Detection", "Correlation Engine"]
+++

## Overview

SpiderFoot is an open-source intelligence automation framework that queries over 200 data sources to gather intelligence on IP addresses, domains, email addresses, names, and other entities. It automates the tedious process of collecting [OSINT](@/glossary/osint.md) by chaining queries across multiple sources and correlating results into a unified investigation view. Available as both open-source (self-hosted) and a commercial cloud service (SpiderFoot HX).

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Network Intelligence** | IPs, ports, services, BGP, AS numbers |
| **Domain Intelligence** | [WHOIS](@/glossary/whois.md), DNS, subdomains, certificates |
| **Email Intelligence** | Validation, breach status, associated accounts |
| **Person Intelligence** | Social profiles, public records, mentions |
| **Dark Web Data** | Mentions, leaked credentials, forum posts |
| **Threat Data** | Malware, botnet, blocklist associations |

## Use Cases

### Automated Reconnaissance
- Full-scope recon on any entity type with a single scan
- Parallel querying of 200+ data sources
- Automatic correlation between discovered entities
- Exportable reports for stakeholders

### Attack Surface Discovery
- Map complete external [attack surface](@/glossary/attack-surface.md) automatically
- Discover shadow IT and forgotten assets
- Identify exposed credentials and sensitive data
- Monitor for new exposure continuously

### Threat Intelligence
- Enrich IOCs with context from multiple sources
- Check entities against threat feeds and blocklists
- Identify infrastructure overlap with known threats
- Track changes in adversary infrastructure

## Module Categories

| Category | Examples |
|----------|----------|
| **DNS** | DNSDumpster, SecurityTrails, RiskIQ |
| **WHOIS** | WhoisXML, DomainTools, ARIN |
| **Threat** | VirusTotal, AlienVault OTX, ThreatFox |
| **Dark Web** | Tor, I2P, .onion scanning |
| **Social** | Twitter, LinkedIn, GitHub |
| **Breach** | HIBP, IntelX, DeHashed |
| **GeoIP** | MaxMind, IPInfo, IPGeolocation |

## Integration

```elixir
# Start an automated scan
{:ok, scan} = SpiderFoot.scan("example.com", modules: :all)

# Check scan status
{:ok, status} = SpiderFoot.status(scan.id)

# Get results
{:ok, results} = SpiderFoot.results(scan.id, type: :domain)

# Export findings
{:ok, report} = SpiderFoot.export(scan.id, format: :json)
```

## Deployment Options

| Option | Cost | Features |
|--------|------|----------|
| Open Source | Free | Self-hosted, CLI + web UI, community modules |
| SpiderFoot HX | Paid | Cloud-hosted, collaboration, scheduling, API |

## Related Sources

- [Maltego](/osint/maltego/) - Visual link analysis and graph intelligence
- [Shodan](/osint/shodan/) - Internet device search engine
- [Censys](/osint/censys/) - Internet-wide scanning platform
- [SecurityTrails](/osint/securitytrails/) - DNS and domain intelligence
- [VirusTotal](/osint/virustotal/) - Multi-engine threat analysis
