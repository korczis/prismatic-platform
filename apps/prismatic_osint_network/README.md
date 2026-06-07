# Prismatic OSINT Network — Síťové zpravodajství a mapování infrastruktury

## Manažerské shrnutí

`prismatic_osint_network` poskytuje komplexní síťové zpravodajské schopnosti pro OSINT vyšetřování — analýzu domén, IP adres, certifikátů, mapování infrastruktury a topologie sítí. Sjednocuje globální adaptéry (**Shodan**, **Censys**, **SecurityTrails**, **VirusTotal**, **AbuseIPDB**, **IPInfo**, **Team Cymru**, **ViewDNS**, **Certificate Transparency** přes crt.sh) s lokálními průzkumnými nástroji (**Nmap**, **Masscan**, **Subfinder**, **Amass**, **TheHarvester**, **HTTPx**) do jednotného API.

**Pro koho je to určeno:** Red/Blue/Purple security týmy, EASM (External Attack Surface Management) operátoři, threat intelligence analytici, SOC týmy mapující protivníka, penetrační testeři, auditoři kybernetické bezpečnosti dle NIS2/CER, threat hunting a forenzní vyšetřování síťových incidentů.

**Klíčové funkce:** komplexní DNS analýza (A/AAAA/MX/NS/TXT/CNAME/SOA záznamy, subdoménový discovery brute force + CT logy + API zdroje, DNSSEC validace, kontrola zranitelnosti zónového transferu, DNS historie), IP intelligence (geolokace, ASN lookup, reputace přes blacklisty, WHOIS, detekce proxy/VPN/TOR, hosting fingerprinting), TLS/SSL analýza (řetězec certifikátů, SAN extrakce pro subdomain discovery, CT log historie, monitoring expirace, SHA-256 fingerprinting), grafový builder vztahů (uzly: domain/IP/cert/ASN/org; hrany: resolves_to/subdomain_of/shares_certificate/belongs_to_asn; cluster detekce, centrality analýza), risk skóring 0.0–1.0 s actionable doporučeními a cross-source entity korelací s confidence skóringem.

**Provozní model:** ETS cache (DNS 300s, IP geo 3600s, certifikáty 1800s), circuit breakery na adaptéry (3–5 selhání → 60–300s timeout), graceful degradation. Doby odezvy: DNS lookup 50–200ms, IP geolokace 100–500ms, cert analýza 200–1000ms, network graph hloubky 2 v 3–10s, komplexní assessment 5–15s. **Production-Ready** (verze leden 2026, ~2500 LOC, 7 core modulů).

**Bezpečnost a etika:** výhradně autorizované cíle pro port scanning, etické DNS enumerace, právní compliance, žádné perzistentní ukládání citlivých dat, automatická expirace cache.

---

## Abstract

Provides network intelligence for OSINT investigations, including infrastructure mapping, domain analysis, and topology discovery.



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

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticOsintNetwork`
- `PrismaticOsintNetwork.Application`
- `PrismaticOsintNetwork.Assessment`
- `PrismaticOsintNetwork.Certificate`
- `PrismaticOsintNetwork.Correlation`
- `PrismaticOsintNetwork.DNS`
- `PrismaticOsintNetwork.Discovery.ActiveScanner`
- `PrismaticOsintNetwork.Discovery.CloudDetector`
- `PrismaticOsintNetwork.Discovery.HardcoreScanner`
- `PrismaticOsintNetwork.Discovery.Masscan`
- `PrismaticOsintNetwork.Discovery.Methodology`
- `PrismaticOsintNetwork.Discovery.Nmap`
- `PrismaticOsintNetwork.Discovery.PassiveDNS`
- `PrismaticOsintNetwork.Discovery.PerimeterMapper`
- `PrismaticOsintNetwork.Discovery.ServiceFingerprint`
- `PrismaticOsintNetwork.IP`
- `PrismaticOsintNetwork.InfrastructureMapper`
- `PrismaticOsintNetwork.Mycelial.NetworkCoordinator`
- `PrismaticOsintNetwork.NetworkGraph`
- `PrismaticOsintNetwork.Tools.Amass`
- `PrismaticOsintNetwork.Tools.Behaviour`
- `PrismaticOsintNetwork.Tools.Dig`
- `PrismaticOsintNetwork.Tools.Ffuf`
- `PrismaticOsintNetwork.Tools.Gobuster`
- `PrismaticOsintNetwork.Tools.HttpProbe`
- `PrismaticOsintNetwork.Tools.Httpx`
- `PrismaticOsintNetwork.Tools.Installer`
- `PrismaticOsintNetwork.Tools.Nuclei`
- `PrismaticOsintNetwork.Tools.Scanner`
- `PrismaticOsintNetwork.Tools.Subfinder`
- `PrismaticOsintNetwork.Tools.TheHarvester`
- `PrismaticOsintNetwork.Tools.Traceroute`
- `PrismaticOsintNetwork.Tools.Whatweb`
- `PrismaticOsintNetwork.Tools.Whois`
<!-- /RDME:MODULE-INDEX -->
