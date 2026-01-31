+++
title = "Meilisearch"
weight = 8
[extra]
icon = "lightning"
color = "orange"
description = "Blazing-fast full-text search with typo tolerance and faceting"
+++

## Overview

Meilisearch powers Prismatic Platform's search functionality. With sub-50ms response times, typo tolerance, and instant indexing, it enables real-time search across agents, assets, documents, and intelligence data.

## Architecture

```
Application ──→ PrismaticSearch.Client ──→ Meilisearch
     ↓                   ↓                      ↓
  Query             Serialize              Index/Search
     ↓                   ↓                      ↓
  Results ←──────── Deserialize ←────────── Response
```

## Index Configuration

### Agent Index

```elixir
defmodule PrismaticSearch.Indexes.Agents do
  @settings %{
    searchableAttributes: [
      "name",
      "description",
      "commands",
      "capabilities"
    ],
    filterableAttributes: [
      "type",
      "tier",
      "status",
      "color_team"
    ],
    sortableAttributes: [
      "name",
      "created_at",
      "usage_count"
    ],
    rankingRules: [
      "words",
      "typo",
      "proximity",
      "attribute",
      "sort",
      "exactness"
    ]
  }
end
```

### Asset Index

```elixir
defmodule PrismaticSearch.Indexes.Assets do
  @settings %{
    searchableAttributes: [
      "domain",
      "ip_addresses",
      "technologies",
      "services"
    ],
    filterableAttributes: [
      "security_rating",
      "compliance_status",
      "asset_type",
      "discovered_at"
    ],
    sortableAttributes: [
      "domain",
      "security_score",
      "last_scanned"
    ]
  }
end
```

## Client Implementation

### Search Operations

```elixir
defmodule PrismaticSearch.Client do
  @base_url "http://localhost:7700"

  def search(index, query, opts \\ []) do
    body = %{
      q: query,
      limit: Keyword.get(opts, :limit, 20),
      offset: Keyword.get(opts, :offset, 0),
      filter: Keyword.get(opts, :filter),
      facets: Keyword.get(opts, :facets),
      attributesToHighlight: ["*"]
    }

    post("/indexes/#{index}/search", body)
  end

  def add_documents(index, documents) do
    post("/indexes/#{index}/documents", documents)
  end

  def delete_document(index, id) do
    delete("/indexes/#{index}/documents/#{id}")
  end
end
```

### Batch Indexing

```elixir
defmodule PrismaticSearch.Indexer do
  use GenServer

  @batch_size 1000
  @flush_interval 5_000

  def handle_info(:flush, state) do
    if length(state.buffer) > 0 do
      PrismaticSearch.Client.add_documents(
        state.index,
        state.buffer
      )
    end

    schedule_flush()
    {:noreply, %{state | buffer: []}}
  end
end
```

## Search Features

### Typo Tolerance

```elixir
# All return same results
PrismaticSearch.search("agents", "archar")    # typo
PrismaticSearch.search("agents", "archer")    # correct
PrismaticSearch.search("agents", "archre")    # typo
```

### Faceted Search

```elixir
{:ok, results} = PrismaticSearch.search("assets", "example.com",
  facets: ["security_rating", "asset_type"],
  filter: "security_rating = A OR security_rating = B"
)

# Results include facet distribution
%{
  hits: [...],
  facetDistribution: %{
    "security_rating" => %{"A" => 45, "B" => 32},
    "asset_type" => %{"domain" => 50, "ip" => 27}
  }
}
```

### Highlighting

```elixir
# Search results include highlighted matches
%{
  "domain" => "example.com",
  "_formatted" => %{
    "domain" => "<em>example</em>.com"
  }
}
```

## Synchronization

### Real-Time Sync

```elixir
defmodule PrismaticSearch.Sync do
  use GenServer

  def handle_info({:asset_created, asset}, state) do
    PrismaticSearch.Client.add_documents("assets", [asset])
    {:noreply, state}
  end

  def handle_info({:asset_updated, asset}, state) do
    PrismaticSearch.Client.add_documents("assets", [asset])
    {:noreply, state}
  end

  def handle_info({:asset_deleted, id}, state) do
    PrismaticSearch.Client.delete_document("assets", id)
    {:noreply, state}
  end
end
```

### Full Reindex

```elixir
def reindex_all do
  Stream.resource(
    fn -> 0 end,
    fn offset ->
      case Repo.all(from a in Asset, limit: 1000, offset: ^offset) do
        [] -> {:halt, offset}
        assets -> {[assets], offset + 1000}
      end
    end,
    fn _ -> :ok end
  )
  |> Stream.each(&PrismaticSearch.Client.add_documents("assets", &1))
  |> Stream.run()
end
```

## Performance

| Metric | Value |
|--------|-------|
| Search latency | < 50ms |
| Indexing speed | 10K docs/sec |
| Typo tolerance | Up to 2 chars |
| Index size | ~500MB for 1M docs |

## Integration

### LiveView Search

```elixir
def handle_event("search", %{"query" => query}, socket) do
  {:ok, results} = PrismaticSearch.search("assets", query,
    limit: 20,
    filter: build_filter(socket.assigns.filters)
  )

  {:noreply, assign(socket, :results, results.hits)}
end
```
