+++
title = "Prismatic Meilisearch"
weight = 13
[extra]
icon = "search"
color = "pink"
description = "Full-text search engine integration with typo-tolerant instant search"
category = "Storage"
files = "210"
status = "Production"
port = "7700"
+++

## Overview

Prismatic [Meilisearch](@/glossary/meilisearch.md) integrates the Meilisearch full-text search engine into the Prismatic Platform, providing lightning-fast, typo-tolerant search across all indexed data. Meilisearch delivers sub-50ms search responses with built-in relevancy ranking, faceted search, and filtering -- essential for searching across the platform's vast [OSINT](@/glossary/osint.md) intelligence data, entity records, and agent outputs.

As part of the [Prismatic Storage](@/apps/prismatic-storage.md) adapter ecosystem, Meilisearch is accessed through the `Indexable` and `Queryable` traits, allowing transparent search operations across the platform. The actual application is `prismatic_storage_meilisearch`, implementing the storage adapter [protocol](@/glossary/protocol.md) for consistent access patterns alongside [ETS](@/glossary/ets.md), [Ecto](@/glossary/ecto.md), [KuzuDB](@/glossary/kuzudb.md), and [DuckDB](@/glossary/duckdb.md) adapters.

## Architecture

```
PrismaticStorageMeilisearch.Application
└── PrismaticStorageMeilisearch.Supervisor (:one_for_one)
    ├── PrismaticStorageMeilisearch.Client (GenServer)
    │   └── HTTP client for Meilisearch API (port 7700)
    ├── PrismaticStorageMeilisearch.IndexManager (GenServer)
    │   └── Index lifecycle: create, configure, delete
    ├── PrismaticStorageMeilisearch.SearchEngine (GenServer)
    │   └── Query builder with facets, filters, sorting
    ├── PrismaticStorageMeilisearch.Sync (GenServer)
    │   └── Data synchronization from other storage adapters
    └── PrismaticStorageMeilisearch.Adapter
        └── Indexable + Queryable trait implementation
```

```
Application Code → PrismaticStorage.search(:meilisearch_adapter, query)
                        ↓
                   PrismaticStorageMeilisearch.Adapter (Indexable trait)
                        ↓
                   Meilisearch Engine (port 7700)
                        ↓
                   Search Results → Application Code
```

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticStorageMeilisearch` | Main API facade for search operations |
| `PrismaticStorageMeilisearch.Client` | HTTP client managing Meilisearch API communication |
| `PrismaticStorageMeilisearch.IndexManager` | Index creation, configuration, and lifecycle management |
| `PrismaticStorageMeilisearch.SearchEngine` | Query building with facets, filters, and sorting |
| `PrismaticStorageMeilisearch.Sync` | Cross-adapter data synchronization pipeline |
| `PrismaticStorageMeilisearch.Adapter` | Prismatic Storage trait implementation (Indexable, Queryable) |
| `PrismaticStorageMeilisearch.Config` | Index configuration and schema management |

## Configuration

```elixir
config :prismatic_storage_meilisearch,
  # Meilisearch connection
  url: System.get_env("MEILISEARCH_URL", "http://localhost:7700"),
  api_key: System.get_env("MEILISEARCH_API_KEY"),

  # Index defaults
  default_ranking_rules: ["words", "typo", "proximity", "attribute", "sort", "exactness"],
  typo_tolerance: %{enabled: true, min_word_size_for_typos: %{one_typo: 4, two_typos: 8}},

  # Sync settings
  sync_batch_size: 1000,
  sync_interval_ms: 60_000,

  # HTTP client
  http_timeout_ms: 5_000,
  http_pool_size: 10
```

## API Reference

```elixir
# Search across all indexed documents
{:ok, results} = PrismaticMeilisearch.search("companies", "Prismatic s.r.o.",
  limit: 20,
  offset: 0,
  filter: "country = 'CZ' AND status = 'active'",
  sort: ["relevancy:desc", "created_at:desc"]
)
# => %{hits: [...], estimated_total_hits: 3, processing_time_ms: 12}

# Typo-tolerant search (finds "Prismtic" -> "Prismatic")
{:ok, results} = PrismaticMeilisearch.search("companies", "Prismtic")

# Faceted search with filters
{:ok, results} = PrismaticMeilisearch.search("osint_reports",
  "vulnerability assessment",
  facets: ["source", "severity", "category"],
  filter: "severity IN ['critical', 'high']"
)

# Multi-index search
{:ok, results} = PrismaticMeilisearch.multi_search([
  %{index: "companies", query: "Novak"},
  %{index: "persons", query: "Novak"},
  %{index: "domains", query: "novak"}
])

# Create an index with configuration
{:ok, index} = PrismaticMeilisearch.create_index("companies",
  primary_key: "ico",
  searchable_attributes: ["name", "address", "business_activities"],
  filterable_attributes: ["country", "legal_form", "status"],
  sortable_attributes: ["name", "created_at"]
)

# Add documents in bulk
{:ok, task} = PrismaticMeilisearch.add_documents("companies", company_list)

# Get index statistics
{:ok, stats} = PrismaticMeilisearch.stats("companies")
# => %{number_of_documents: 45_230, is_indexing: false, field_distribution: %{...}}
```

## Testing

```bash
# Run all Meilisearch adapter tests
cd apps/prismatic_storage_meilisearch && mix test

# Run with coverage
mix test --cover

# Run search engine tests (requires running Meilisearch instance)
mix test test/prismatic_storage_meilisearch/search_engine_test.exs

# Run adapter contract tests
mix test test/prismatic_storage_meilisearch/adapter_test.exs
```

Testing validates search accuracy with typo tolerance, faceted filtering, multi-index queries, and index lifecycle management. Adapter contract tests verify trait compliance against the `PrismaticStorage.AdapterContractTest` suite. Integration tests require a running Meilisearch instance on port 7700.

## Indexed Data

| Index | Documents | Description |
|-------|-----------|-------------|
| **companies** | 45K+ | Czech and international company records |
| **persons** | 120K+ | Statutory bodies, directors, UBOs |
| **domains** | 80K+ | Discovered domains and subdomains |
| **osint_reports** | 200K+ | Intelligence reports and findings |
| **agents** | 400+ | Agent definitions and capabilities |
| **vulnerabilities** | 50K+ | CVE and vulnerability records |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| [Prismatic Storage Core](@/apps/prismatic-storage-core.md) | Indexable and Queryable trait implementation |
| [Prismatic OSINT Core](@/apps/prismatic-osint-core.md) | OSINT data indexing for full-text search |
| [Prismatic Web](@/apps/prismatic-web.md) | Search UI components in LiveView dashboards |
| [Prismatic Perimeter](@/apps/prismatic-perimeter.md) | Asset search and filtering |
| [Prismatic Modalities](@/apps/prismatic-modalities.md) | OCR and transcription text indexing |

## NABLA Compliance

| NABLA Axiom | Enforcement | Implementation |
|-------------|------------|----------------|
| Provenance Mandatory | HARD -- search results include source index and document ID | Every hit includes provenance metadata |
| Time Decay | HARD -- indexed documents carry timestamps | created_at and updated_at as sortable attributes |
| Signal Plurality | N/A -- Meilisearch is a storage layer, not a signal source | Search aggregates signals stored by other components |

Meilisearch serves as a retrieval layer rather than a signal source. NABLA compliance is enforced at the indexing stage by upstream components that populate search indices with provenance-tagged documents.

## Performance

| Metric | Value | Notes |
|--------|-------|-------|
| Search latency | < 50ms | Average across all indexes |
| Typo-tolerant search | < 50ms | 2-character threshold |
| Multi-index search | < 100ms | 3 indexes in parallel |
| Bulk indexing | 10K+ docs/s | Batch mode |
| Total documents | 500K+ | Across 6 indexes |
| Index size | ~2GB | All indexes combined |

## Related Resources

- [Prismatic Storage Core](@/apps/prismatic-storage-core.md) -- Storage adapter trait system
- [Prismatic Storage ETS](@/apps/prismatic-storage-ets.md) -- In-memory storage complement
- [Prismatic Storage KuzuDB](@/apps/prismatic-storage-kuzudb.md) -- Graph storage for relationships
- [Consolidation Architect](@/agents/consolidation-architect.md) -- Data deduplication across indexes
- [Cross-Domain Flexibility](@/capabilities/cross-domain-flexibility.md) -- Search spanning all data domains
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Search latency and index health monitoring
