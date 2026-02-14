+++
title = "Prismatic Storage Meilisearch"
weight = 30
[extra]
icon = "search"
color = "blue"
description = "Full-text search adapter using Meilisearch for fast, typo-tolerant querying across platform data"
category = "Storage"
files = "85"
status = "Production"
port = "7700"
+++

## Overview

[Prismatic Storage](@/glossary/prismatic-storage.md) [Meilisearch](@/glossary/meilisearch.md) provides a full-text search adapter for the Prismatic Platform, enabling fast, typo-tolerant querying across all indexed platform data. Built on the PrismaticStorageCore behavior system, it integrates seamlessly with the unified storage layer while exposing Meilisearch-specific capabilities such as faceted search, custom ranking rules, and filterable attributes.

Meilisearch excels at search scenarios where user-facing typo tolerance and sub-50ms response times are critical. Within the platform, it powers the search functionality across [web dashboards](@/apps/prismatic-web.md), the agent and command registries, [OSINT](@/glossary/osint.md) source documentation, and [glossary](@/glossary/_index.md) term discovery. Unlike the relational queries handled by [PostgreSQL](@/apps/prismatic-storage-ecto.md), Meilisearch focuses on relevance-ranked, human-friendly search over document collections.

The adapter handles index management, document synchronization, and query translation, ensuring that indexed data stays consistent with the platform's authoritative storage layers.

## Architecture

```
Search Query
       |
  Meilisearch Adapter
       |
  +----+----+
  |         |
Query     Index
Builder   Manager
  |         |
  +----+----+
       |
  Meilisearch Server (port 7700)
       |
  +----+----+----+
  |         |         |
Agent    OSINT    Platform
Index    Source   Docs
         Index    Index
```

The Index Manager is a [GenServer](@/glossary/genserver.md) that owns the lifecycle of all Meilisearch indexes -- creating them on boot, configuring ranking rules and filterable attributes, and dispatching document synchronization tasks when source data changes. The Query Builder translates platform query structures into Meilisearch API calls with proper filter syntax and pagination.

## Key Features

### Search Capabilities

| Feature | Description |
|---------|-------------|
| **Full-Text Search** | Sub-50ms search across all indexed documents with relevance ranking |
| **Typo Tolerance** | Automatic handling of misspellings and near-matches up to 2 edit distances |
| **Faceted Search** | Filter and aggregate results by attributes (category, status, source) |
| **Ranking Rules** | Configurable relevance scoring with custom attribute boosting |
| **Highlighting** | Search term highlighting in result snippets for UI display |
| **Synonyms** | Configurable synonym sets for domain-specific term equivalence |

### Index Management
- Automatic index creation and schema configuration on application boot
- Incremental document synchronization from source storage adapters
- Filterable and sortable attribute configuration per index
- Index health monitoring with document count and update status tracking

### Integration Points

- Implements `PrismaticStorageCore` adapter [behaviour](@/glossary/behaviour.md) for [protocol](@/glossary/protocol.md) compliance
- Indexes agent definitions, OSINT sources, and platform documentation
- Powers search in [Prismatic Web](@/apps/prismatic-web.md) dashboards
- Used by [Prismatic API](@/apps/prismatic-api.md) for endpoint discovery
- Indexes extracted text from [Prismatic Modalities](@/apps/prismatic-modalities.md) OCR and transcription

## Configuration

```elixir
config :prismatic_storage_meilisearch,
  url: "http://localhost:7700",
  api_key: System.get_env("MEILI_MASTER_KEY"),
  index_prefix: "prismatic_",
  indexes: [
    %{name: "agents", primary_key: "id", filterable: [:category, :status, :domain]},
    %{name: "osint_sources", primary_key: "id", filterable: [:type, :provider]},
    %{name: "documents", primary_key: "id", filterable: [:section, :format]}
  ],
  sync_interval: :timer.minutes(15)
```

## Usage

```elixir
# Full-text search with typo tolerance
{:ok, results} = PrismaticStorageMeilisearch.search("agents", "anomly detecton",
  limit: 20,
  filter: "category = 'intelligence'"
)
# => {:ok, %{hits: [%{title: "Anomaly Detector", ...}], total: 3, processing_time_ms: 12}}

# Faceted search for dashboard filtering
{:ok, results} = PrismaticStorageMeilisearch.search("osint_sources", "social media",
  facets: [:type, :provider],
  limit: 50
)

# Index a new document
PrismaticStorageMeilisearch.index("documents", %{
  id: "doc-42",
  title: "OSINT Collection Guide",
  content: full_text_content,
  section: "guides"
})
```

## Related Components

- [Prismatic Storage Core](@/apps/prismatic-storage-core.md) -- Adapter protocol definition
- [Prismatic Storage Ecto](@/apps/prismatic-storage-ecto.md) -- Source of truth for indexed data
- [Prismatic Web](@/apps/prismatic-web.md) -- Dashboard search UI consumer
- [Prismatic API](@/apps/prismatic-api.md) -- Endpoint discovery search

## Doctrine Compliance

All storage operations follow [NO MERCY](@/capabilities/no-mercy.md) quality standards with full test coverage and zero-tolerance for data inconsistency.

## Related Agents

- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures Meilisearch adapter conforms to the PrismaticStorageCore protocol contract
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews index configuration, ranking rules, and synchronization strategies
- [Consolidation Architect](@/agents/consolidation-architect.md) -- Data deduplication across search indexes for consistent search results

## Related Capabilities

- [Cross-Domain Flexibility](@/capabilities/cross-domain-flexibility.md) -- Meilisearch powers search across agents, OSINT sources, and platform documentation
- [Quality Gates](@/capabilities/quality-gates.md) -- Contract tests verify adapter protocol compliance and search result accuracy
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Search latency and index health metrics emitted for performance monitoring
