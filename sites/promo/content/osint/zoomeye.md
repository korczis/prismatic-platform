+++
title = "ZoomEye"
weight = 39
[extra]
icon = "server"
color = "cyan"
category = "global"
type = "ip"
module = "ZoomEye"
source_type = "IP"
description = "Cyberspace search engine - Chinese internet scanning platform for hosts, services, and web applications"
has_api = true
url = "https://www.zoomeye.org"
rate_limit = "Free: 10,000 results/mo, VIP plans available"
capabilities = ["Host Search", "Web App Search", "Banner Analysis", "Component Detection", "Vulnerability Matching", "Historical Data"]
+++

## Overview

ZoomEye is a cyberspace search engine developed by Knownsec, a major Chinese cybersecurity firm. Often described as the "Chinese [Shodan](@/glossary/shodan.md)," ZoomEye scans the entire IPv4 address space and indexes exposed services, web applications, and network devices. It uses two scanning engines: Xmap for host-level port and service detection, and Wmap for web application fingerprinting. ZoomEye provides particularly strong coverage of Chinese and Asia-Pacific internet infrastructure.

For [OSINT](@/glossary/osint.md) investigators, ZoomEye provides an additional scanning perspective that complements Shodan and [Censys](@/glossary/censys.md). Its Asia-Pacific coverage, web application fingerprinting, and component-level detection make it valuable for investigations targeting organizations with infrastructure in that region.

## Key Features

- Dual-engine scanning (Xmap for hosts, Wmap for web applications)
- Strong coverage of Chinese and Asia-Pacific internet infrastructure
- Web application component detection (CMS, frameworks, server software)
- Historical data showing infrastructure changes over time

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Open Ports** | Detected services with [protocol](@/glossary/protocol.md) identification |
| **Service Banners** | Detailed banner information including versions |
| **Web Components** | CMS, framework, server, and language detection |
| **SSL Certificates** | Certificate details including issuer and validity |
| **Geolocation** | Country, city, ISP, and ASN information |
| **Device Type** | Routers, cameras, SCADA, NAS, and other device classification |

## API Access

ZoomEye provides a [REST API](@/glossary/rest-api.md) at `https://api.zoomeye.org/` with JSON responses. Free accounts receive 10,000 results per month after registration. VIP plans offer increased quotas and access to advanced features. Authentication uses API token obtained after login. The API supports host search, web search, and individual resource queries. The search syntax supports filters for port, service, country, city, OS, and application.

## Use Cases

- Scanning for exposed services in Asia-Pacific infrastructure
- Web application fingerprinting and component identification
- Cross-validating Shodan and Censys findings with a third scanning source
- Identifying specific device types (IoT, SCADA, networking equipment)
- Monitoring changes in organizational internet exposure over time

## Integration

Prismatic Platform integrates ZoomEye as a supplementary internet scanning source providing geographic and web application intelligence. ZoomEye results are merged with Shodan, Censys, and BinaryEdge data for comprehensive cross-scanner validation. Its web application fingerprinting feeds into BuiltWith technology profiles, and its Asia-Pacific coverage fills gaps in Western-focused scanning platforms.

## Related Sources

- [Shodan](/osint/shodan/) - Primary internet-connected device search engine
- [Censys](/osint/censys/) - Internet-wide scanning with certificate focus
- [BinaryEdge](/osint/binaryedge/) - Internet scanning with data leak detection
- [BuiltWith](/osint/builtwith/) - Technology profiling for websites
- [SecurityTrails](/osint/securitytrails/) - DNS and domain intelligence
