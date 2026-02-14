+++
title = "FullHunt"
weight = 51
[extra]
category = "global"
type = "attack_surface"
module = "FullHunt"
description = "Attack surface intelligence platform for exposed assets and vulnerabilities"
has_api = true
url = "https://fullhunt.io"
rate_limit = "100 req/month (free), tiered plans"
capabilities = ["Attack Surface Discovery", "Subdomain Enumeration", "Port Scanning", "Technology Detection", "Vulnerability Detection", "API Integration"]
+++

## Overview

FullHunt is an [attack surface](@/glossary/attack-surface.md) intelligence platform that continuously discovers and monitors internet-exposed assets. It combines subdomain enumeration, port scanning, service identification, and vulnerability detection into a single platform focused on external attack surface management. FullHunt maintains a regularly updated database of internet assets, enabling rapid discovery without active scanning.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Subdomains** | Discovered subdomains with resolution status |
| **Open Ports** | Detected ports and running services |
| **Technologies** | Web frameworks, CMS, libraries detected |
| **Vulnerabilities** | Known CVEs affecting discovered services |
| **DNS Records** | Complete DNS record sets |
| **Cloud Assets** | Cloud provider identification and exposure |

## Use Cases

### External Attack Surface Management
- Discover all internet-facing assets for your domain
- Monitor for new subdomains and exposed services
- Detect unauthorized or shadow IT systems
- Track technology stack changes across assets

### Vulnerability Prioritization
- Identify vulnerable services based on version detection
- Correlate discovered assets with [CVE](@/glossary/cve.md) databases
- Prioritize remediation by exposure severity
- Monitor for newly disclosed vulnerabilities

### Competitive Analysis
- Map competitor technology stacks
- Identify infrastructure providers and architectures
- Track digital footprint expansion
- Benchmark security posture

## Integration

```elixir
# Discover attack surface
{:ok, surface} = FullHunt.domain("example.com")

# Get subdomain details
{:ok, subs} = FullHunt.subdomains("example.com")

# Search across the database
{:ok, results} = FullHunt.search("technology:nginx country:CZ")

# Get host details
{:ok, host} = FullHunt.host("sub.example.com")
```

## API Plans

| Plan | Queries | Features |
|------|---------|----------|
| Community | 100/month | Basic domain lookup |
| Pro | 10,000/month | Full API, export, monitoring |
| Enterprise | Custom | Dedicated scanning, priority data |

## Related Sources

- [Shodan](/osint/shodan/) - Internet device search engine
- [Censys](/osint/censys/) - Internet-wide scanning platform
- [SecurityTrails](/osint/securitytrails/) - DNS and domain history
- [BinaryEdge](/osint/binaryedge/) - Internet scanning and [threat intelligence](@/glossary/threat-intelligence.md)
- [ZoomEye](/osint/zoomeye/) - Cyberspace search engine
