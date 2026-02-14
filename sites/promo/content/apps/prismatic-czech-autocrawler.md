+++
title = "Prismatic Czech Autocrawler"
weight = 42
[extra]
icon = "flag"
color = "blue"
description = "Automated crawler for Czech government registries and public data sources"
category = "Collection"
files = "185"
status = "Development"
+++

## Overview

Prismatic Czech Autocrawler automates data collection from Czech government registries and public data sources, handling the specific authentication patterns, anti-bot protections, and data formats used by Czech public administration portals. Built on [Elixir](@/glossary/elixir.md)'s concurrency model and [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md)s, the autocrawler maintains fresh copies of registry data for offline analysis, cross-referencing, and integration with the platform's [OSINT](@/glossary/osint.md) intelligence pipeline.

The autocrawler implements intelligent incremental update detection, minimizing network traffic and registry load by tracking document hashes, modification timestamps, and registry-specific change indicators. When a Czech business registry entity changes its registered address, files new annual accounts, or undergoes ownership transfer, the autocrawler detects and captures the change within the configured polling interval. Historical version preservation ensures that all prior states of an entity's registry profile remain accessible for temporal analysis and [audit trail](@/glossary/audit-trail.md) compliance.

Data quality validation runs on every imported record, checking ICO/DIC format correctness, cross-referencing entity identifiers across multiple registries, and flagging inconsistencies for human review. The autocrawler integrates with the [Prismatic OSINT Business](@/apps/prismatic-osint-business-financial.md) adapter layer for normalized entity profile construction and with the [knowledge graph](@/glossary/knowledge-graph.md) for [entity resolution](@/glossary/entity-resolution.md) across Czech and international sources.

## Architecture

```
Scheduler ──> Registry Adapter ──> Response Parser ──> Data Validator ──> Storage
     │              │                     │                  │              │
  Cron Config   ARES/Justice/        HTML/XML/JSON       ICO/DIC        PostgreSQL
  Priorities    Insolvency/CEDR      Normalization       Cross-Check    Meilisearch
     │              │                     │                  │              │
     └──────────────┴─────────────────────┴──────────────────┴──────────────┘
                                    │
                             Change Detector ──> Notification Pipeline
                                    │
                             History Store ──> Version Archive
```

All parsing and validation logic follows [pure function](@/glossary/pure-function.md) principles. Network requests and storage writes occur only at supervision boundaries, with [rate limiting](@/glossary/rate-limiting.md) and [backpressure](@/glossary/backpressure.md) mechanisms preventing registry overload.

## Key Features

### Registry Integration
- ARES (business registry) bulk data collection with incremental and full sync modes
- Justice.cz company filing extraction including annual accounts, ownership changes, and board appointments
- Insolvency registry monitoring with real-time proceeding status tracking
- Public procurement tender tracking from Verejne zakazky and Registr smluv portals

### Czech-Specific Data Handling
- ICO/DIC validation and formatting with checksum verification against official algorithms
- Czech date, currency, and address parsing with locale-aware normalization
- Diacritics-aware text processing for entity name matching and deduplication
- Czech legal entity type recognition (s.r.o., a.s., v.o.s., k.s., OSVIC, etc.)

### Data Freshness Management
- Incremental update detection using document hashes and registry-specific change indicators
- Configurable polling intervals per registry with [circuit breaker](@/glossary/circuit-breaker.md) patterns for unavailable sources
- Historical version preservation enabling point-in-time entity profile reconstruction
- Data quality validation on every import with automated anomaly flagging

## Supported Registries

| Registry | Frequency | Data Volume |
|----------|-----------|-------------|
| ARES | Daily | ~3M entities |
| Justice.cz | Daily | ~800K filings |
| Insolvencni rejstrik | Hourly | ~200K proceedings |
| Verejne zakazky | Hourly | ~500K tenders |
| Registr smluv | Hourly | ~3M contracts |
| CEDR | Daily | ~2M subsidies |

## Usage

```elixir
# Run incremental update for ARES
{:ok, stats} = PrismaticCzechAutocrawler.update(:ares, mode: :incremental)
# => %{new: 142, updated: 89, unchanged: 2_999_769, errors: 0}

# Full sync for Justice.cz
{:ok, stats} = PrismaticCzechAutocrawler.sync(:justice, mode: :full)

# Check data freshness across all registries
{:ok, freshness} = PrismaticCzechAutocrawler.freshness()
# => %{ares: ~U[2026-02-14 03:00:00Z], justice: ~U[2026-02-14 02:45:00Z], ...}

# Lookup entity history
{:ok, versions} = PrismaticCzechAutocrawler.entity_history(ico: "12345678")
```

## Integration Points

- **[Prismatic OSINT Business](@/apps/prismatic-osint-business-financial.md)** -- Normalized entity profiles from crawled Czech registry data
- **[Prismatic OSINT Sources](@/apps/prismatic-osint-sources.md)** -- Registry adapters registered in the unified [OSINT](@/glossary/osint.md) source catalog
- **[Prismatic Storage Ecto](@/apps/prismatic-storage-ecto.md)** -- [PostgreSQL](@/glossary/postgresql.md) persistence for crawled entity data
- **[Prismatic Graph](@/apps/prismatic-graph.md)** -- Entity relationship mapping in the [knowledge graph](@/glossary/knowledge-graph.md)

## Related Components

- [Prismatic Crawler Core](@/apps/prismatic-crawler-core.md) -- Shared crawler infrastructure and [adapter pattern](@/glossary/adapter-pattern.md) definitions
- [Prismatic OSINT Czech Legal](@/apps/prismatic-osint-czech-legal.md) -- Czech court and legal intelligence complementing registry data
- [Prismatic DD](@/apps/prismatic-dd.md) -- Due diligence workflows consuming autocrawler entity profiles

## Related Agents

- [Czech Autocrawler Supreme](@/agents/czech-autocrawler-supreme.md) -- Orchestrates crawling campaigns and monitors data freshness
- [Czech Business Intelligence Specialist](@/agents/czech-business-intelligence-specialist.md) -- Analyzes crawled data for business intelligence insights
- [Crawler Development Specialist](@/agents/crawler-development-specialist.md) -- Develops and maintains registry adapter implementations

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-registry evidence fusion for entity profile construction
- [Quality Gates](@/capabilities/quality-gates.md) -- Data quality validation enforcement on imported records
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Crawler health and data freshness monitoring
