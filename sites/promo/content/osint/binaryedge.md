+++
title = "BinaryEdge"
weight = 33
[extra]
icon = "server"
color = "cyan"
category = "global"
type = "ip"
module = "BinaryEdge"
source_type = "IP"
description = "Internet scanning and threat intelligence - real-time view of exposed services, vulnerabilities, and data leaks"
has_api = true
url = "https://www.binaryedge.io"
rate_limit = "Free: 250 req/mo, Starter: $10/mo, Business: custom"
capabilities = ["Host Discovery", "Vulnerability Scanning", "Data Leak Detection", "Subdomain Enumeration", "Torrent Monitoring", "Image Search"]
+++

## Overview

BinaryEdge is an internet-wide scanning platform that continuously maps the [attack surface](@/glossary/attack-surface.md) of the entire IPv4 space. Unlike traditional scanners that focus primarily on ports and banners, BinaryEdge also monitors data leaks, torrent activity, remote desktop exposure, and other non-traditional indicators. Acquired by Coalfire in 2021, BinaryEdge provides a comprehensive real-time view of internet-connected assets and their security posture.

For [OSINT](@/glossary/osint.md) investigators, BinaryEdge offers a broader view of internet exposure than port-scanning alone, revealing data leaks from misconfigured databases, exposed remote desktop services, and even torrent download activity associated with IP addresses.

## Key Features

- Comprehensive port scanning with service identification across IPv4
- Data leak detection from exposed databases (Elasticsearch, MongoDB, [Redis](@/glossary/redis.md))
- Remote desktop (RDP, VNC) exposure monitoring
- Torrent activity monitoring by IP address

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Open Ports** | All detected services with banners and versions |
| **Vulnerabilities** | CVEs detected through service fingerprinting |
| **Data Leaks** | Exposed databases, directory listings, cloud storage |
| **Remote Desktops** | Exposed RDP, VNC, and similar services with screenshots |
| **Subdomains** | Discovered subdomains for target domains |
| **Torrents** | Torrent download activity associated with IP ranges |

## API Access

BinaryEdge provides a [REST API](@/glossary/rest-api.md) at `https://api.binaryedge.io/v2/` with JSON responses. Authentication uses API key in headers. The free tier includes 250 queries per month. Paid plans start at $10/month (Starter) with increased quotas. The API supports host queries, domain searches, image search, torrent lookups, and data leak searches. Real-time streaming is available on enterprise plans.

## Use Cases

- Comprehensive attack surface assessment beyond traditional port scanning
- Detecting data leaks from misconfigured databases and storage services
- Identifying exposed remote access services in organizational IP ranges
- Monitoring for unauthorized torrent activity on corporate networks
- Supplementing [Shodan](@/glossary/shodan.md) and [Censys](@/glossary/censys.md) with additional scanning perspectives

## Integration

Prismatic Platform integrates BinaryEdge as a supplementary internet scanning source alongside Shodan and Censys. The three-scanner approach provides cross-validation of exposed services and broader coverage. BinaryEdge's data leak detection feeds directly into the [Prismatic Perimeter](@/glossary/prismatic-perimeter.md) [security rating](@/glossary/security-rating.md) calculation, and its torrent monitoring provides unique behavioral intelligence not available from other sources.

## Related Sources

- [Shodan](/osint/shodan/) - Internet-connected device search engine
- [Censys](/osint/censys/) - Internet-wide scanning with certificate focus
- [GreyNoise](/osint/greynoise/) - Internet scanner and noise identification
- [ZoomEye](/osint/zoomeye/) - Chinese cyberspace search engine
- [SecurityTrails](/osint/securitytrails/) - DNS and domain intelligence
