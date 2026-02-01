+++
title = "Prismatic OSINT Sources"
weight = 67
[extra]
icon = "squares-2x2"
color = "teal"
description = "OSINT source registry and adapter management for 121+ intelligence sources"
category = "OSINT"
files = "260"
status = "Production"
+++

## Overview

Prismatic OSINT Sources manages the registry and lifecycle of all 121+ OSINT source adapters. It provides source discovery, health monitoring, capability querying, and unified access to all intelligence sources through a consistent adapter protocol.

## Key Features

### Source Registry
- Centralized catalog of all OSINT sources
- Capability-based source discovery
- Health monitoring and availability tracking
- Rate limit management per source

### Adapter Protocol
- Unified interface for all OSINT queries
- Structured result normalization
- Error handling with source-specific context
- Credential and authentication management

### Source Orchestration
- Multi-source parallel querying
- Result deduplication across sources
- Source priority and fallback ordering
- Cost-aware source selection

## Source Categories

| Category | Sources | Examples |
|----------|---------|---------|
| Network Intelligence | 15+ | Shodan, Censys, BinaryEdge |
| Domain/DNS | 10+ | SecurityTrails, WHOIS, crt.sh |
| Threat Intelligence | 12+ | VirusTotal, OTX, ThreatFox |
| Business/Financial | 8+ | ARES, Open Corporates, OFAC |
| Czech Registries | 15+ | Justice.cz, CEDR, RZP |
| Breach/Leak | 5+ | HIBP, DeHashed, IntelX |
| Vulnerability | 6+ | NVD, Exploit-DB, OSV |

## Usage

```elixir
# List all available sources
{:ok, sources} = PrismaticOsintSources.list()

# Query by capability
{:ok, sources} = PrismaticOsintSources.with_capability(:ip_lookup)

# Unified multi-source query
{:ok, results} = PrismaticOsintSources.query("example.com",
  sources: [:shodan, :censys, :crtsh],
  parallel: true)
```
