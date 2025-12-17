# CLAUDE.md - Prismatic OSINT Network

## Overview

`prismatic_osint_network` provides network analysis capabilities for OSINT investigations, including infrastructure mapping, domain analysis, and network topology discovery.

## Purpose

- **DNS Analysis** - Domain records, history, and relationships
- **IP Intelligence** - Geolocation, ASN, reputation
- **Infrastructure Mapping** - Server fingerprinting, technology stack
- **Network Topology** - Connection graphs and relationships
- **Certificate Analysis** - SSL/TLS certificate intelligence

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticOsintNetwork` | Main API |
| `PrismaticOsintNetwork.DNS` | DNS analysis |
| `PrismaticOsintNetwork.IP` | IP intelligence |
| `PrismaticOsintNetwork.Cert` | Certificate analysis |
| `PrismaticOsintNetwork.Graph` | Network graphing |

## Usage

```elixir
# DNS analysis
{:ok, records} = PrismaticOsintNetwork.dns_lookup("example.com")

# IP intelligence
{:ok, info} = PrismaticOsintNetwork.ip_info("8.8.8.8")
# => %{asn: "AS15169", org: "Google LLC", country: "US"}

# Certificate analysis
{:ok, cert} = PrismaticOsintNetwork.cert_info("example.com")

# Build network graph
{:ok, graph} = PrismaticOsintNetwork.build_graph("example.com",
  depth: 2,
  include: [:dns, :certs, :whois]
)
```

## Data Sources

- DNS resolvers (multiple)
- IP geolocation databases
- Certificate transparency logs
- WHOIS databases
- Passive DNS

## Dependencies

- `prismatic_core` - Core utilities
- `dns` - DNS client
- `x509` - Certificate parsing

## Configuration

```elixir
config :prismatic_osint_network,
  dns_servers: ["8.8.8.8", "1.1.1.1"],
  timeout: 10_000,
  cache_ttl: 3600
```

## Testing

```bash
cd apps/prismatic_osint_network
mix test
```
