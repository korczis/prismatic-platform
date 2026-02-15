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

Data quality validation runs on every imported record, checking ICO/DIC format correctness, cross-referencing entity identifiers across multiple registries, and flagging inconsistencies for human review. The autocrawler integrates with the [Prismatic OSINT Business](/apps/prismatic-osint-business-financial/) adapter layer for normalized entity profile construction and with the [knowledge graph](@/glossary/knowledge-graph.md) for [entity resolution](@/glossary/entity-resolution.md) across Czech and international sources.

## Architecture

```
Scheduler --> Registry Adapter --> Response Parser --> Data Validator --> Storage
     |              |                     |                  |              |
  Cron Config   ARES/Justice/        HTML/XML/JSON       ICO/DIC        PostgreSQL
  Priorities    Insolvency/CEDR      Normalization       Cross-Check    Meilisearch
     |              |                     |                  |              |
     +-----Change Detector --> Notification Pipeline --> History Store
```

All parsing and validation logic follows [pure function](@/glossary/pure-function.md) principles. Network requests and storage writes occur only at supervision boundaries, with [rate limiting](@/glossary/rate-limiting.md) and [backpressure](@/glossary/backpressure.md) mechanisms preventing registry overload.

## Key Modules

| Module | Responsibility |
|--------|----------------|
| `PrismaticCzechAutocrawler` | Public facade: `update/2`, `sync/2`, `freshness/0`, `entity_history/1` |
| `PrismaticCzechAutocrawler.Application` | OTP application entry point |
| `PrismaticCzechAutocrawler.CommandInterface` | CLI command interface for manual crawl operations |
| `PrismaticCzechAutocrawler.Core` | Core crawling logic and registry adapter coordination |
| `PrismaticCzechAutocrawler.L1Pattern` | Level 1 pattern matching for registry data extraction |
| `PrismaticCzechAutocrawler.L2Synthesis` | Level 2 synthesis of multi-registry entity profiles |
| `PrismaticCzechAutocrawler.L3Meta` | Level 3 meta-analysis across crawled registry data |
| `PrismaticCzechAutocrawler.MeilisearchIndexer` | Search index population for crawled entity data |
| `PrismaticCzechAutocrawler.PipelineIntegration` | Integration with platform's data pipeline infrastructure |

## Configuration

```elixir
config :prismatic_czech_autocrawler,
  registries: [:ares, :justice, :insolvency, :verejne_zakazky, :registr_smluv, :cedr],
  polling_intervals: %{
    ares: :timer.hours(24),
    justice: :timer.hours(24),
    insolvency: :timer.hours(1),
    verejne_zakazky: :timer.hours(1),
    registr_smluv: :timer.hours(1),
    cedr: :timer.hours(24)
  },
  rate_limit_per_registry: {1, :second},
  incremental_detection: true,
  history_preservation: true,
  ico_validation: true
```

## API Reference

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

| Registry | Frequency | Data Volume |
|----------|-----------|-------------|
| ARES | Daily | ~3M entities |
| Justice.cz | Daily | ~800K filings |
| Insolvencni rejstrik | Hourly | ~200K proceedings |
| Verejne zakazky | Hourly | ~500K tenders |
| Registr smluv | Hourly | ~3M contracts |
| CEDR | Daily | ~2M subsidies |

## Testing

Registry adapter tests use HTML/XML fixtures captured from actual Czech government portals to verify extraction accuracy. ICO/DIC validation tests verify checksum algorithm correctness against known valid and invalid identifiers. Incremental detection tests verify correct change identification using document hash comparison.

Integration tests exercise the full pipeline from registry fetch through parsing, validation, and storage. Property-based tests generate random entity data to verify normalization consistency and cross-registry linking accuracy.

## Integration Points

| Application | Relationship |
|-------------|--------------|
| [Prismatic OSINT Business](/apps/prismatic-osint-business-financial/) | Normalized entity profiles from crawled registry data |
| [Prismatic OSINT Sources](/apps/prismatic-osint-sources/) | Registry adapters in unified OSINT source catalog |
| [Prismatic Storage Ecto](/apps/prismatic-storage-ecto/) | [PostgreSQL](@/glossary/postgresql.md) persistence for crawled entity data |
| [Prismatic Graph](/apps/prismatic-graph/) | Entity relationship mapping in the knowledge graph |
| [Prismatic Crawler Core](/apps/prismatic-crawler-core/) | Shared crawler infrastructure and adapter definitions |

## NABLA Compliance

| NABLA Axiom | Autocrawler Enforcement | Implementation |
|-------------|------------------------|----------------|
| Provenance Mandatory | Every crawled record carries registry source, timestamp, and hash | Full provenance chain from registry portal to storage |
| Signal Plurality | Cross-registry validation requires multiple source corroboration | Entity profiles assembled from multiple independent registries |
| Time Decay | Historical versions enable temporal analysis | Version timestamps on all entity state changes |
| Contradiction Preservation | Cross-registry inconsistencies flagged, not resolved silently | Discrepancies surface for human review |
| Source Independence | Each registry adapter operates independently | Adapters share no state, enabling independent evaluation |

## Performance

| Operation | Latency | Notes |
|-----------|---------|-------|
| Single entity lookup | 500ms-2s | Depends on registry response time |
| Incremental update (ARES) | 2-4 hours | ~3M entity comparison |
| ICO validation | < 1ms | Checksum algorithm |
| Entity history query | < 50ms | PostgreSQL indexed lookup |

[Telemetry](@/glossary/telemetry.md) events: `[:prismatic, :czech_autocrawler, :update]`, `[:prismatic, :czech_autocrawler, :entity_changed]`.

## Related Resources

- [Prismatic Crawler Core](/apps/prismatic-crawler-core/) -- Shared crawler infrastructure
- [Prismatic OSINT Czech Legal](/apps/prismatic-osint-czech-legal/) -- Czech legal intelligence
- [Prismatic DD](/apps/prismatic-dd/) -- Due diligence workflows consuming entity profiles
- [Czech Autocrawler Supreme](@/agents/czech-autocrawler-supreme.md) -- Orchestrates crawling campaigns
- [Czech Business Intelligence Specialist](@/agents/czech-business-intelligence-specialist.md) -- Analyzes crawled data
- [Crawler Development Specialist](@/agents/crawler-development-specialist.md) -- Maintains registry adapters
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-registry evidence fusion
- [Quality Gates](@/capabilities/quality-gates.md) -- Data quality validation on imported records
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Crawler health and data freshness monitoring
