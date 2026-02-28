# CLAUDE.md - Prismatic Nexus

## Overview

`prismatic_nexus` is the Unified Entity Resolution engine for the Prismatic Platform.
It provides a canonical entity model with full provenance tracking, deterministic
identity generation, and evidence chain management.

**Status**: Phase 1 Complete - Foundation Ready
**Version**: 0.1.0
**Tests**: 113 tests, 0 failures, 0 warnings

## Purpose

PrismaticNexus serves as the single source of truth for all entities discovered
across 127+ OSINT adapters. It provides:

- **Canonical Entity Model** - Unified representation merging data from multiple sources
- **Evidence Chain** - Complete provenance trail for every piece of entity data
- **Deterministic Identity** - Reproducible entity IDs based on type + key identifiers
- **ETS-backed Store** - High-performance concurrent entity storage

## Architecture

### Entity Model (3 pillars)

| Module | Purpose | Lines |
|--------|---------|-------|
| `PrismaticNexus.Entity.Canonical` | Unified entity struct with 10 entity types | ~340 |
| `PrismaticNexus.Entity.Evidence` | Provenance chain with confidence tiers | ~230 |
| `PrismaticNexus.Entity.Identity` | Deterministic SHA-256 ID generation | ~130 |
| `PrismaticNexus.Entity.Store` | ETS-backed entity storage with stats | ~150 |

### Entity Types

| Type | Description | Example |
|------|-------------|---------|
| `:person` | Natural person | Jan Novak |
| `:company` | Business entity | Navigara AI s.r.o. |
| `:organization` | NGO, government body | Czech Statistical Office |
| `:domain` | Internet domain | example.com |
| `:ip_address` | IP address | 203.0.113.1 |
| `:email` | Email address | info@example.com |
| `:phone` | Phone number | +420123456789 |
| `:document` | Legal document | Court filing #12345 |
| `:asset` | Financial asset | Property registration |
| `:event` | Proceeding/transaction | Court case 2025/001 |

### Evidence Confidence Tiers

| Tier | Range | Description |
|------|-------|-------------|
| official_registry | 0.95-1.0 | Government registries (ARES, Justice) |
| commercial_database | 0.80-0.94 | Shodan, VirusTotal, etc. |
| web_scraping | 0.60-0.79 | Social media, web sources |
| derived | 0.40-0.59 | Inferred or computed data |
| unverified | 0.00-0.39 | Unverified sources |

### Identity Generation

```
ID format: nexus:{type}:sha256:{hex_digest_first_16}
Algorithm: SHA-256(type + sorted_key_pairs)
```

Same inputs always produce same ID regardless of key ordering.

## Supervision Tree

```
PrismaticNexus.Supervisor
  PrismaticNexus.Supervision.EntitySupervisor
    PrismaticNexus.Entity.Store (GenServer + ETS)
```

## Usage

```elixir
# Create entity
{:ok, entity} = PrismaticNexus.Entity.Canonical.new(:company, "Navigara AI", %{ico: "21893641"})

# Add evidence
evidence = PrismaticNexus.Entity.Evidence.new(
  source_adapter: "czech_ares",
  source_category: :czech,
  confidence: 0.98,
  raw_data: %{nazev: "Navigara AI s.r.o."}
)
{:ok, entity} = PrismaticNexus.Entity.Canonical.add_evidence(entity, evidence)

# Store and retrieve
PrismaticNexus.Entity.Store.put(entity)
{:ok, retrieved} = PrismaticNexus.Entity.Store.get(entity.id)
```

## Dependencies

- `jason` - JSON encoding
- `telemetry` - Metrics emission
- `:crypto` - SHA-256 hashing (Erlang stdlib)

## Testing

```bash
cd apps/prismatic_nexus && mix test
# 113 tests, 0 failures
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
