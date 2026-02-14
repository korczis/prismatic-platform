+++
title = "Shodan"
weight = 1
[extra]
category = "global"
type = "ip"
module = "Shodan"
description = "The search engine for Internet-connected devices"
has_api = true
url = "https://shodan.io"
rate_limit = "1 req/sec (free), 10 req/sec (paid)"
capabilities = ["IP Lookup", "Port Scanning", "Banner Grabbing", "Vulnerability Detection", "SSL Certificate Analysis", "Historical Data"]
+++

## Overview

Shodan is the world's first search engine for Internet-connected devices. It continuously scans the entire Internet and indexes the services running on devices, from web servers to IoT devices, industrial control systems, and everything in between.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Open Ports** | All detected open ports and services |
| **Banners** | Service banners and version information |
| **SSL/[TLS](@/glossary/tls.md)** | Certificate details and security analysis |
| **Vulnerabilities** | Known CVEs affecting the host |
| **Geolocation** | IP location with ASN information |
| **Historical** | Changes over time (paid feature) |

## Use Cases

### Attack Surface Discovery
- Identify all Internet-exposed assets for a domain
- Find forgotten or shadow IT systems
- Discover misconfigured services

### Vulnerability Assessment
- Check if systems are running vulnerable software
- Identify exposed databases (MongoDB, Elasticsearch)
- Find open admin panels and dashboards

### Competitive Intelligence
- Analyze competitor infrastructure
- Identify technology stack
- Monitor industry trends

## Query Examples

```bash
# Find all hosts for an organization
org:"Target Company"

# Find exposed MongoDB databases
product:mongodb port:27017

# Find Elasticsearch clusters
port:9200 "elastic"

# Industrial control systems
port:502 "schneider"

# Webcams
webcam has_screenshot:true
```

## Integration

The Prismatic adapter provides:

```elixir
# Search for hosts
{:ok, results} = Shodan.search("org:\"Example Corp\"")

# Get host details
{:ok, host} = Shodan.host("1.2.3.4")

# Check DNS
{:ok, dns} = Shodan.dns_resolve("example.com")

# Get honeypot score
{:ok, score} = Shodan.honeyscore("1.2.3.4")
```

## API Tiers

| Tier | Queries/Month | Features |
|------|---------------|----------|
| Free | 100 | Basic search, single IP lookup |
| Membership | 10,000 | Filters, exports, vulnerability info |
| Small Business | 100,000 | Everything + API access |
| Enterprise | Unlimited | Dedicated support, custom integrations |

## Related Sources

- [Censys](/osint/censys/) - Internet-wide scanning with certificate intelligence
- [GreyNoise](/osint/greynoise/) - Distinguish scanners from targeted attacks
- [AbuseIPDB](/osint/abuseipdb/) - IP reputation and abuse reporting
- [Spyse](/osint/spyse/) - Internet assets search engine
- [VirusTotal](/osint/virustotal/) - Multi-engine threat analysis
