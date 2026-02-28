# Prismatic OSINT Network
## Abstract

[PROMPT: Describe this application.]



> Network analysis capabilities for OSINT investigations including infrastructure mapping, domain analysis, and network topology discovery.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-osint-blue.svg)]()

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Complete platform documentation |
| **Repository** | [README.md](../../README.md) | Development setup and quick start |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview (this file) |
| [CLAUDE.md](./CLAUDE.md) | Development and architecture guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

### Related Applications

| App | Relationship | Description |
|-----|--------------|-------------|
| [prismatic_osint_core](../prismatic_osint_core/) | Sibling | OSINT core behaviours |
| [prismatic_osint_sources](../prismatic_osint_sources/) | Sibling | OSINT data sources |
| [prismatic_perimeter](../prismatic_perimeter/) | Consumer | Attack surface management |

---

## Overview

`prismatic_osint_network` provides comprehensive network analysis capabilities for OSINT investigations.

### Key Features

- **DNS Analysis** - Domain records, history, and relationships
- **IP Intelligence** - Geolocation, ASN, reputation
- **Infrastructure Mapping** - Server fingerprinting, technology stack
- **Network Topology** - Connection graphs and relationships
- **Certificate Analysis** - SSL/TLS certificate intelligence

---

## Quick Start

### DNS Analysis

```elixir
{:ok, records} = PrismaticOsintNetwork.dns_lookup("example.com")
# => [%{type: :A, value: "93.184.216.34", ttl: 3600}, ...]
```elixir

### IP Intelligence

```elixir
{:ok, info} = PrismaticOsintNetwork.ip_info("8.8.8.8")
# => %{asn: "AS15169", org: "Google LLC", country: "US"}
```text

### Certificate Analysis

```elixir
{:ok, cert} = PrismaticOsintNetwork.cert_info("example.com")
# => %{issuer: "DigiCert", valid_until: ~U[2025-12-01], san: [...]}
```text

### Build Network Graph

```elixir
{:ok, graph} = PrismaticOsintNetwork.build_graph("example.com",
  depth: 2,
  include: [:dns, :certs, :whois]
)
# => %{nodes: [...], edges: [...]}
```text

---

## Data Sources

| Source | Purpose |
|--------|---------|
| DNS resolvers | Domain resolution |
| IP geolocation | Location mapping |
| Certificate logs | SSL/TLS intelligence |
| WHOIS databases | Registration data |
| Passive DNS | Historical records |

---


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/prismatic_osint_network
mix test
```text

---

## Configuration

```elixir
config :prismatic_osint_network,
  dns_servers: ["8.8.8.8", "1.1.1.1"],
  timeout: 10_000,
  cache_ttl: 3600
```

---

## Dependencies

- `prismatic` - Main application
- `jason` - JSON encoding
- `httpoison` - HTTP client
- `floki` - HTML parsing

---

## Links

- **[Development Guide](./CLAUDE.md)** - Architecture and development details
- **[Agent Deployment](./AGENTS.md)** - Agent coordination patterns
- **[Platform Documentation](../../CLAUDE.md)** - Main platform docs

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified intelligence operations platform.

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
