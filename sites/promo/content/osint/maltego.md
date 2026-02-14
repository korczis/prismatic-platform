+++
title = "Maltego"
weight = 42
[extra]
category = "global"
type = "osint"
module = "Maltego"
description = "Visual link analysis tool for OSINT investigations and graph-based intelligence"
has_api = true
url = "https://maltego.com"
rate_limit = "Transform-dependent, varies by data provider"
capabilities = ["Entity Resolution", "Link Analysis", "Graph Visualization", "Transform Hub", "Social Network Mapping", "Infrastructure Mapping"]
+++

## Overview

Maltego is the premier visual link analysis tool used by law enforcement, intelligence agencies, and corporate investigators worldwide. It provides an interactive graph environment where entities (people, companies, domains, IPs, etc.) are connected through automated transforms that query hundreds of data sources. Maltego turns raw [OSINT](@/glossary/osint.md) data into actionable visual intelligence by revealing hidden relationships.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Person Entities** | Names, emails, phone numbers, social profiles |
| **Infrastructure** | Domains, DNS records, IP addresses, AS numbers |
| **Company Data** | Registration details, officers, subsidiaries |
| **Social Networks** | Profile connections, group memberships, activity |
| **Documents** | Metadata extraction, authorship attribution |
| **Dark Web** | .onion site mapping, leaked credentials |

## Use Cases

### Corporate Investigation
- Map organizational structures and beneficial ownership
- Identify undisclosed relationships between entities
- Track digital footprints across platforms
- Visualize financial flows and corporate connections

### Threat Intelligence
- Map adversary infrastructure (C2 servers, malware domains)
- Correlate indicators of compromise across campaigns
- Track threat actor personas and TTPs
- Identify infrastructure overlaps between groups

### Due Diligence
- Verify entity claims and disclosures
- Identify red flags and adverse media
- Map complex corporate structures
- Cross-reference with sanctions and watchlists

## Transform Categories

```
Person → Email → Domain → IP → ASN → Geolocation
   ↓        ↓        ↓       ↓       ↓
Social   WHOIS   DNS     Ports   Network
Profile  Owner   Records Scan    Topology
```

## Integration

Prismatic Platform integrates with Maltego through the Transform Hub API, enabling automated graph construction and enrichment as part of OSINT workflows. [Entity resolution](@/glossary/entity-resolution.md) results feed into the platform's [knowledge graph](@/glossary/knowledge-graph.md) for cross-source correlation and temporal analysis.

```elixir
# Execute a transform on an entity
{:ok, results} = Maltego.transform("domain", "example.com", :dns_to_ip)

# Build investigation graph
{:ok, graph} = Maltego.investigate("person", "John Doe", depth: 3)

# Export graph for analysis
{:ok, graphml} = Maltego.export(graph, format: :graphml)
```

## Editions

| Edition | Entities | Transforms | Use Case |
|---------|----------|------------|----------|
| Community | 10,000 | Limited | Personal research |
| Classic | Unlimited | Standard | Professional OSINT |
| XL | Unlimited | All + Hub | Enterprise investigations |
| Server | Unlimited | All + Custom | Team collaboration |

## Related Sources

- [Shodan](/osint/shodan/) - Internet device scanning for infrastructure context
- [Censys](/osint/censys/) - Certificate and host intelligence
- [Open Corporates](/osint/open-corporates/) - Global corporate [registry](@/glossary/registry-otp.md) data
- [Hunter.io](/osint/hunter-io/) - Email discovery and verification
- [SecurityTrails](/osint/securitytrails/) - DNS and domain history
