+++
title = "Meilisearch"
weight = 33
[extra]
category = "database"
description = "Lightning-fast, typo-tolerant full-text search engine designed for instant search experiences"
url = "https://www.meilisearch.com"
version = "1.6+"
icon = "meilisearch"
color = "purple"
+++

## Overview

Meilisearch is the full-text search engine that powers the Prismatic Platform's search functionality across agents, commands, OSINT sources, security findings, and documentation. It delivers sub-50ms search responses with typo tolerance, faceted filtering, and ranking customization -- enabling users to find any platform resource instantly.

The Prismatic Platform indexes its 404 agents, 211 commands, 121+ OSINT sources, and thousands of intelligence records into Meilisearch for instant search and discovery. Meilisearch's typo tolerance means users find what they need even with imprecise queries, while its faceted search enables filtering by category, status, domain, and other attributes.

Meilisearch's simple HTTP API and Elixir client library make integration straightforward, with the platform maintaining real-time index synchronization through PubSub-triggered updates whenever data changes.

## Key Features

- **Sub-50ms Search**: Instant results even across millions of documents
- **Typo Tolerance**: Fuzzy matching for imprecise queries
- **Faceted Search**: Multi-criteria filtering with count aggregation
- **Ranking Rules**: Customizable result ordering by relevance and attributes
- **Synonyms**: Custom synonym dictionaries for domain-specific language
- **Multi-Index**: Separate searchable indexes per data type

## Platform Integration

Meilisearch provides instant search across all platform resources.

```elixir
defmodule PrismaticStorage.Search.Client do
  @base_url "http://localhost:7700"

  def search(index, query, opts \\ []) do
    body = %{
      q: query,
      limit: Keyword.get(opts, :limit, 20),
      filter: Keyword.get(opts, :filter),
      facets: Keyword.get(opts, :facets, [])
    }

    case HTTPoison.post("#{@base_url}/indexes/#{index}/search", Jason.encode!(body)) do
      {:ok, %{body: body}} -> {:ok, Jason.decode!(body)}
      {:error, reason} -> {:error, reason}
    end
  end
end
```

## Configuration

```elixir
config :prismatic, :meilisearch,
  url: System.get_env("MEILI_URL", "http://localhost:7700"),
  api_key: System.get_env("MEILI_MASTER_KEY"),
  indexes: ["agents", "commands", "osint_sources", "findings"]
```

## Related Technologies

- [PostgreSQL](@/technologies/postgresql.md) - Primary persistent storage
- [ETS](@/technologies/ets.md) - In-memory caching complement
- [Redis](@/technologies/redis.md) - Distributed caching

## Related Apps

- [prismatic_storage_meilisearch](@/apps/prismatic-storage-meilisearch.md) - Meilisearch adapter
- [prismatic_web](@/apps/prismatic-web.md) - Search UI
