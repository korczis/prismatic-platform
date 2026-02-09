+++
title = "Shodan"
weight = 9
[extra]
category = "security"
description = "Internet-wide search engine for discovering connected devices, open ports, services, and vulnerabilities across the global attack surface."
related_terms = ["easm", "censys", "greynoise", "security-rating"]
+++

## Definition

Shodan is a search engine that continuously scans the entire IPv4 address space, cataloging open ports, running services, banners, SSL certificates, and device metadata. Unlike traditional search engines that index web content, Shodan indexes the internet's infrastructure: servers, IoT devices, industrial control systems, databases, and network equipment. It provides API access for programmatic queries and is a primary data source for external attack surface management.

Security professionals use Shodan for asset discovery, vulnerability assessment, and exposure monitoring.

## Context in Prismatic

The Prismatic Platform integrates Shodan as a primary data source in the Perimeter module's asset discovery pipeline. When performing external attack surface management (EASM), the platform queries Shodan's API for exposed services, open ports, and banner data associated with target domains and IP ranges. Shodan findings feed into the epistemic pipeline, where Signal Plurality requires corroboration from at least one additional source (Censys, GreyNoise) before affecting security ratings.

## Key Characteristics

- **Internet-Wide Scanning**: Continuous scanning of the entire IPv4 address space
- **Service Detection**: Identifies running services, versions, and configurations
- **API Access**: Programmatic queries for integration into security tooling
- **Historical Data**: Tracks changes in exposure over time

## Related Terms

- [EASM](@/glossary/easm.md) - Attack surface management consuming Shodan data
- [Censys](@/glossary/censys.md) - Complementary internet scan data source
- [GreyNoise](@/glossary/greynoise.md) - Internet noise analysis complementing Shodan
- [Security Rating](@/glossary/security-rating.md) - A-F grades informed by Shodan findings

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
