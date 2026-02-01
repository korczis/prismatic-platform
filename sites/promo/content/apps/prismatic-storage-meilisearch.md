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

Prismatic Storage Meilisearch provides a full-text search adapter for the Prismatic Platform, enabling fast, typo-tolerant querying across all indexed platform data. Built on the PrismaticStorageCore behavior system, it integrates seamlessly with the unified storage layer.

## Key Features

### Search Capabilities

| Feature | Description |
|---------|-------------|
| **Full-Text Search** | Sub-50ms search across all indexed documents |
| **Typo Tolerance** | Automatic handling of misspellings and near-matches |
| **Faceted Search** | Filter and aggregate results by attributes |
| **Ranking Rules** | Configurable relevance scoring |

### Architecture

```
Query --> Meilisearch Adapter --> Meilisearch Server --> Results
  |            |                       |                   |
Input     PrismaticStorageCore    Index Lookup        Ranked Docs
          Behaviour Impl         + Ranking
```

### Integration Points

- Implements `PrismaticStorageCore` adapter behaviour
- Indexes agent definitions, OSINT sources, and platform documentation
- Powers search in [Prismatic Web](@/apps/prismatic-web.md) dashboards
- Used by [Prismatic API](@/apps/prismatic-api.md) for endpoint discovery

## Configuration

```elixir
config :prismatic_storage_meilisearch,
  url: "http://localhost:7700",
  api_key: System.get_env("MEILI_MASTER_KEY"),
  index_prefix: "prismatic_"
```

## Doctrine Compliance

All storage operations follow [NO MERCY](@/capabilities/no-mercy.md) quality standards with full test coverage and zero-tolerance for data inconsistency.
