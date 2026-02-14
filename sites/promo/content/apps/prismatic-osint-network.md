+++
title = "Prismatic OSINT Network"
weight = 31
[extra]
icon = "globe-americas"
color = "cyan"
description = "Network intelligence OSINT adapters - IP, DNS, port scanning, and infrastructure analysis"
category = "OSINT"
files = "280"
status = "Production"
+++

## Overview

Prismatic [OSINT](@/glossary/osint.md) Network provides adapters for network-focused intelligence sources, integrating with platforms such as [Shodan](@/glossary/shodan.md), [Censys](@/glossary/censys.md), BinaryEdge, SecurityTrails, and [GreyNoise](@/glossary/greynoise.md) to collect data about IP addresses, domains, DNS records, open ports, and network infrastructure. Each external source is accessed through a standardized adapter that normalizes data into a common schema, enabling uniform querying regardless of the originating platform.

Network intelligence forms the backbone of [attack surface](@/glossary/attack-surface.md) discovery. When [Prismatic Perimeter](@/apps/prismatic-perimeter.md) evaluates an organization's external exposure, it relies on OSINT Network adapters to enumerate subdomains, identify exposed services, correlate IP addresses with autonomous systems, and track [certificate transparency](@/glossary/certificate-transparency.md) logs. The resulting data feeds directly into [security rating](@/glossary/security-rating.md) algorithms in [Prismatic Perimeter Core](@/apps/prismatic-perimeter-core.md).

The module implements intelligent source orchestration. Rather than querying all sources for every request, it selects the optimal combination of sources based on the query type, data freshness requirements, and API quota availability. Source responses are cached with configurable TTLs and cross-validated for consistency, adhering to the platform's [signal plurality](@/glossary/signal-plurality.md) requirements under the [NABLA framework](@/glossary/nabla-infinity.md).

## Architecture

```
Query Interface → Source Selector → Adapter Pool → Response Normalizer → Cache
       ↓                ↓                ↓                 ↓               ↓
  IP/Domain Query   Quota Aware     Per-Source       Common Schema    TTL-Based
  Infrastructure    Freshness       Rate Limiting    Confidence       ETS Store
  DNS/WHOIS         Type Matching   Error Handling   Scoring          Invalidation
```

Each adapter runs as a supervised process with its own [rate limiting](@/glossary/rate-limiting.md) state, ensuring that API quotas are never exceeded even under concurrent query load. The [adapter pattern](@/glossary/adapter-pattern.md) follows the platform's storage adapter design from [Prismatic Storage Core](@/apps/prismatic-storage-core.md).

## Key Features

### IP Intelligence
- Geolocation, ASN, and organization mapping from multiple sources
- Reverse DNS and PTR record resolution with history tracking
- Port and service enumeration with banner analysis
- Reputation scoring aggregated from [threat intelligence](@/glossary/threat-intelligence.md) feeds

### DNS Intelligence
- Forward and reverse DNS resolution with DNSSEC validation
- Historical DNS record tracking through passive DNS databases
- Passive DNS database queries across SecurityTrails, VirusTotal, and others
- Zone transfer detection and DNS configuration analysis

### Infrastructure Mapping
- Subdomain enumeration across certificate transparency, DNS, and web sources
- Certificate transparency log monitoring for new certificate issuances
- [WHOIS](@/glossary/whois.md) and registration data aggregation with change tracking
- Technology stack fingerprinting from HTTP headers and response analysis

## Integrated Sources

| Source | Data Type | Key Capability |
|--------|-----------|----------------|
| Shodan | IP/Port | Service banner collection and vulnerability tagging |
| Censys | Cert/Host | Certificate intelligence and host profiling |
| BinaryEdge | Scan | Internet-wide scanning with [protocol](@/glossary/protocol.md) analysis |
| SecurityTrails | DNS | Historical DNS data and domain intelligence |
| GreyNoise | IP | Scanner identification and benign traffic classification |
| IPInfo | IP | Geolocation, ASN mapping, and company attribution |

## Usage

```elixir
# Multi-source IP intelligence with automatic source selection
{:ok, intel} = PrismaticOsintNetwork.ip_intelligence("1.2.3.4")
# => %{geo: %{country: "US", city: "San Francisco"}, asn: 13335,
#       org: "Cloudflare", ports: [80, 443], reputation: 0.92}

# Comprehensive domain reconnaissance
{:ok, recon} = PrismaticOsintNetwork.domain_recon("example.com")
# => %{subdomains: 47, dns_records: [...], certificates: [...], technologies: [...]}

# Full infrastructure mapping with relationship graph
{:ok, infra} = PrismaticOsintNetwork.map_infrastructure("example.com")
# => %{hosts: 23, services: 89, certificates: 12, relationships: [...]}

# Check source API quota status
{:ok, quotas} = PrismaticOsintNetwork.quota_status()
```

## Integration Points

- **[Prismatic Perimeter](@/apps/prismatic-perimeter.md)** -- Primary consumer for attack surface discovery
- **[Prismatic OSINT Core](@/apps/prismatic-osint-core.md)** -- Implements core OSINT adapter protocol
- **[Prismatic OSINT Monitoring](@/apps/prismatic-osint-monitoring.md)** -- Network source checks for continuous monitoring
- **[Prismatic Detection Engine](@/apps/prismatic-detection-engine.md)** -- Network intelligence feeds threat detection rules

## Related Components

- [Prismatic OSINT Sources](@/apps/prismatic-osint-sources.md) -- Source [registry](@/glossary/registry-otp.md) and API key management
- [Prismatic Crawler Core](@/apps/prismatic-crawler-core.md) -- HTTP-based collection infrastructure
- [Prismatic Traits](@/apps/prismatic-traits.md) -- Network intelligence contributes to entity trait computation

## Related Agents

- [Competitor Researcher](@/agents/competitor-researcher.md) -- Leverages network intelligence for competitive infrastructure analysis
- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Manages alerts from network intelligence change detection
- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures OSINT source adapters follow consistent interface patterns

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-source network intelligence fusion across Shodan, Censys, and others
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Continuous monitoring of network infrastructure changes
- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Signal plurality enforced across independent network intelligence sources
