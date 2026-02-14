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

Meilisearch is the full-text search engine that powers the Prismatic Platform's search functionality across agents, commands, [OSINT](@/glossary/osint.md) sources, security findings, and documentation. It delivers sub-50ms search responses with typo tolerance, faceted filtering, and ranking customization -- enabling users to find any platform resource instantly.

The Prismatic Platform indexes its 404 agents, 211 commands, 121+ OSINT sources, and thousands of intelligence records into Meilisearch for instant search and discovery. Meilisearch's typo tolerance means users find what they need even with imprecise queries (searching "perimitr" still returns Perimeter-related results), while its faceted search enables filtering by category, status, domain, and other attributes simultaneously.

Meilisearch's simple HTTP API and the platform's [Elixir](@/glossary/elixir.md) client wrapper make integration straightforward, with real-time index synchronization through [PubSub](@/technologies/pubsub.md)-triggered updates whenever data changes. When a new agent is registered or a security finding is created, a PubSub event triggers an immediate index update so the resource becomes searchable within seconds.

## Key Features

- **Sub-50ms Search**: Instant results even across millions of documents, with prefix matching for search-as-you-type
- **Typo Tolerance**: Fuzzy matching with configurable edit distance for imprecise queries
- **Faceted Search**: Multi-criteria filtering with count aggregation for building filter UIs
- **Ranking Rules**: Customizable result ordering by relevance, recency, and domain-specific attributes
- **Synonyms**: Custom synonym dictionaries for domain-specific language (e.g., "vuln" matches "vulnerability")
- **Multi-Index**: Separate searchable indexes per data type with independent configurations
- **Filterable Attributes**: Pre-defined attributes for fast filtered queries without full-text overhead

## Platform Integration

Meilisearch provides instant search across all platform resources through a unified search client.

```elixir
defmodule PrismaticStorage.Search.MeilisearchAdapter do
  @behaviour PrismaticStorage.Search.Behaviour

  @impl true
  def search(index, query, opts \\ []) do
    body = %{
      q: query,
      limit: Keyword.get(opts, :limit, 20),
      offset: Keyword.get(opts, :offset, 0),
      filter: Keyword.get(opts, :filter),
      facets: Keyword.get(opts, :facets, []),
      attributesToHighlight: ["name", "description"]
    }

    case post("/indexes/#{index}/search", body) do
      {:ok, %{"hits" => hits, "estimatedTotalHits" => total}} ->
        {:ok, %{hits: hits, total: total}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  def index_document(index, document) do
    post("/indexes/#{index}/documents", [document])
  end

  @impl true
  def delete_document(index, document_id) do
    delete("/indexes/#{index}/documents/#{document_id}")
  end

  defp post(path, body) do
    url = "#{base_url()}#{path}"
    headers = [{"Authorization", "Bearer #{api_key()}"}, {"Content-Type", "application/json"}]

    case HTTPoison.post(url, Jason.encode!(body), headers) do
      {:ok, %{status_code: status, body: body}} when status in 200..299 ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status_code: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

Index synchronization is triggered by PubSub events, keeping search results current with the latest platform state:

```elixir
defmodule PrismaticStorage.Search.IndexSync do
  use GenServer

  def handle_info({:agent_registered, agent}, state) do
    PrismaticStorage.Search.MeilisearchAdapter.index_document("agents", %{
      id: agent.id,
      name: agent.name,
      domain: agent.domain,
      description: agent.description,
      status: to_string(agent.status)
    })
    {:noreply, state}
  end
end
```

## Configuration

```elixir
# Meilisearch connection and index configuration
config :prismatic, :meilisearch,
  url: System.get_env("MEILI_URL", "http://localhost:7700"),
  api_key: System.get_env("MEILI_MASTER_KEY"),
  indexes: ["agents", "commands", "osint_sources", "findings", "glossary"],
  timeout: 5_000
```

## Best Practices

- **Define filterable attributes upfront** -- Meilisearch requires attributes to be declared filterable before they can be used in filter expressions
- **Use facets for filter UIs** -- faceted search returns counts per filter value, enabling dynamic filter interfaces
- **Keep documents denormalized** -- Meilisearch performs best with flat, denormalized documents rather than nested structures
- **Sync incrementally** -- update individual documents rather than re-indexing entire collections on each change
- **Handle service unavailability gracefully** -- the adapter includes [circuit breaker](@/glossary/circuit-breaker.md) logic to prevent cascading failures when Meilisearch is down

## Related Technologies

- [PostgreSQL](@/technologies/postgresql.md) - Primary persistent storage, source of truth for indexed data
- [ETS](@/technologies/ets.md) - In-memory caching complement for frequently accessed search results
- [Redis](@/technologies/redis.md) - Distributed caching for search result pages
- [KuzuDB](@/technologies/kuzudb.md) - Graph database complementing text search with relationship traversal

## Related Apps

- [prismatic_storage_meilisearch](@/apps/prismatic-storage-meilisearch.md) - Meilisearch storage adapter
- [prismatic_web](@/apps/prismatic-web.md) - Search UI components and [LiveView](@/glossary/liveview.md) search integration
