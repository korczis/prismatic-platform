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

As part of the [Prismatic Storage](/apps/prismatic-storage/) adapter ecosystem, Meilisearch is accessed through the `Indexable` and `Queryable` traits, allowing transparent search operations across the platform.

## Key Features

### Full-Text Search

```elixir
# Search across all indexed documents
{:ok, results} = PrismaticMeilisearch.search("companies", "Prismatic s.r.o.",
  limit: 20,
  offset: 0,
  filter: "country = 'CZ' AND status = 'active'",
  sort: ["relevancy:desc", "created_at:desc"]
)
# => %{
#   hits: [%{id: "12345678", name: "Prismatic s.r.o.", ...}],
#   estimated_total_hits: 3,
#   processing_time_ms: 12,
#   query: "Prismatic s.r.o."
# }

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
```

### Index Management

```elixir
# Create an index with configuration
{:ok, index} = PrismaticMeilisearch.create_index("companies",
  primary_key: "ico",
  searchable_attributes: ["name", "address", "business_activities"],
  filterable_attributes: ["country", "legal_form", "status"],
  sortable_attributes: ["name", "created_at"],
  ranking_rules: ["words", "typo", "proximity", "attribute", "sort", "exactness"]
)

# Add documents in bulk
{:ok, task} = PrismaticMeilisearch.add_documents("companies", company_list)

# Update index settings
{:ok, _} = PrismaticMeilisearch.update_settings("companies", %{
  synonyms: %{
    "sro" => ["s.r.o.", "spolecnost s rucenim omezenym"],
    "as" => ["a.s.", "akciova spolecnost"]
  },
  stop_words: ["the", "a", "an", "and", "or"]
})

# Get index statistics
{:ok, stats} = PrismaticMeilisearch.stats("companies")
# => %{number_of_documents: 45_230, is_indexing: false, field_distribution: %{...}}
```

### Autocomplete and Suggestions

```elixir
# Instant search for autocomplete (sub-50ms)
{:ok, suggestions} = PrismaticMeilisearch.search("companies", "Pris",
  limit: 5,
  attributes_to_retrieve: ["name", "ico"]
)
```

## Architecture

```
PrismaticMeilisearch
├── Client          # HTTP client for Meilisearch API
├── Index           # Index lifecycle management
├── Search          # Search query builder
├── Sync            # Data synchronization from other adapters
├── Adapter         # Prismatic Storage Indexable/Queryable adapter
└── Config          # Index configuration and schema management
```

### Integration with Storage Layer

```
Application Code → PrismaticStorage.search(:meilisearch_adapter, query)
                        ↓
                   PrismaticMeilisearch.Adapter (Indexable trait)
                        ↓
                   Meilisearch Engine (port 7700)
                        ↓
                   Search Results → Application Code
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| [Prismatic Storage](/apps/prismatic-storage/) | Indexable and Queryable trait implementation |
| [Prismatic OSINT Core](/apps/prismatic-osint-core/) | OSINT data indexing |
| [Prismatic Web](/apps/prismatic-web/) | Search UI components |
| [Prismatic Perimeter](/apps/prismatic-perimeter/) | Asset search and filtering |

## Indexed Data

| Index | Documents | Description |
|-------|-----------|-------------|
| **companies** | 45K+ | Czech and international company records |
| **persons** | 120K+ | Statutory bodies, directors, UBOs |
| **domains** | 80K+ | Discovered domains and subdomains |
| **osint_reports** | 200K+ | Intelligence reports and findings |
| **agents** | 400+ | Agent definitions and capabilities |
| **vulnerabilities** | 50K+ | [CVE](@/glossary/cve.md) and vulnerability records |

## Related Agents

- [Consolidation Architect](@/agents/consolidation-architect.md) -- Data deduplication and merging across search indexes
- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures Meilisearch integration follows consistent adapter patterns
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews index configuration and ranking rule strategies

## Related Capabilities

- [Cross-Domain Flexibility](@/capabilities/cross-domain-flexibility.md) -- Full-text search spanning company, OSINT, agent, and vulnerability indexes
- [Quality Gates](@/capabilities/quality-gates.md) -- Search accuracy and index synchronization verified through quality checks
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Search latency and index health continuously monitored

## Production Status

**Status**: Production Core
**Engine**: Meilisearch v1.x (port 7700)
**Total Documents**: 500K+ across 6 indexes
**Search Latency**: Sub-50ms average
**Typo Tolerance**: Enabled with 2-character threshold
