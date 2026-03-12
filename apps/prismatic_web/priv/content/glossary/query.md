+++
title = "Query"
weight = 50

[extra]
description = "A structured request for data retrieval or manipulation against a data store, search engine, or API endpoint, forming the fundamental unit of data interaction in any platform."
category = "data"
related_terms = ["query-plan", "sequential-scan", "schema", "resolver", "ecto", "sql", "meilisearch", "storage-adapter"]
tags = ["query", "data", "sql", "ecto", "search", "database", "retrieval", "filtering", "elixir"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "intermediate"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Queries are the universal interface between application logic and data stores, and Prismatic Platform abstracts them through Ecto, Meilisearch, and custom storage adapters."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Query", "SQL", "Ecto", "search", "glossary", "Prismatic Platform", "BEAM"]
image = "/images/sections/glossary.png"
image_alt = "Query - Prismatic Platform"
word_count = 950
see_also = ["capabilities", "architecture", "apps"]
+++

## Definition

A **query** is a formal expression that specifies what data to retrieve, insert, update, or delete from a data store. Queries range from simple key-value lookups to complex multi-table joins, full-text searches with faceted filtering, and graph traversals. In the context of the Prismatic Platform, queries operate across multiple storage backends -- PostgreSQL via Ecto, Meilisearch for full-text search, ETS for in-memory lookups, and KuzuDB for graph traversals -- each with its own query language and optimization characteristics.

The concept of a query extends beyond traditional SQL. In modern platforms, a query can be an HTTP request against a REST API, a GraphQL operation, a search request against a full-text engine, or a pattern match against an ETS table. What unifies these is the intent: expressing a declarative specification of desired data that the underlying engine translates into an execution plan.

## Technical Deep Dive

At the database level, a query goes through several phases: parsing (syntax validation), planning (generating execution strategies), optimization (selecting the cheapest plan), and execution (fetching results). PostgreSQL's query planner considers table statistics, available indexes, join strategies, and cost estimates to produce an optimal execution plan.

Ecto, Elixir's database wrapper, provides a composable query DSL that compiles to SQL at runtime. Ecto queries are data structures (not strings), which means they can be composed, extended, and inspected programmatically. This composability is central to how Prismatic Platform builds dynamic queries for OSINT tool execution, DD pipeline fetching, and Academy topic filtering.

For full-text search, Meilisearch queries support typo tolerance, faceted filtering, and relevance ranking out of the box. The query model differs fundamentally from SQL -- instead of exact matching, Meilisearch uses inverted indexes and proximity-based ranking to return results ordered by relevance.

ETS queries use match specifications -- Erlang term patterns compiled to a small virtual machine that runs inside the ETS table's memory space. This provides sub-microsecond lookups for the platform's registries (ToolRegistry, TopicRegistry, SourceRegistry).

## Usage in Prismatic Platform

Prismatic Platform uses queries extensively across all subsystems. The OSINT toolbox queries the ToolRegistry ETS table for tool metadata. The DD pipeline queries PostgreSQL for entity records, relationships, and fetch history. The Academy system queries the TopicRegistry for topic metadata and the InterconnectionEngine for semantic links. The API gateway uses introspection queries to discover available endpoints at boot time.

The storage adapter pattern abstracts query differences behind a common interface, allowing application code to express intent without coupling to a specific backend. Each adapter translates the common query format into backend-specific operations.

## Code Examples

```elixir
defmodule PrismaticStorage.Query do
  @moduledoc """
  Composable query building for Prismatic storage adapters.
  Demonstrates Ecto query composition and ETS match specs.
  """

  import Ecto.Query, warn: false

  alias PrismaticDd.Schemas.EntityRecord

  @spec entities_by_source(String.t()) :: Ecto.Query.t()
  def entities_by_source(source_slug) do
    from(e in EntityRecord,
      where: e.source_slug == ^source_slug,
      where: not is_nil(e.loaded_at),
      order_by: [desc: e.updated_at],
      select: %{
        id: e.id,
        name: e.name,
        entity_type: e.entity_type,
        attributes: e.attributes
      }
    )
  end

  @spec search_tools(atom(), String.t()) :: list(map())
  def search_tools(category, term) do
    match_spec = [
      {{:"$1", :"$2"},
       [{:andalso,
         {:==, {:map_get, :category, :"$2"}, category},
         {:orelse,
           {:==, {:map_get, :slug, :"$2"}, term},
           {:==, {:map_get, :name, :"$2"}, term}}}],
       [:"$2"]}
    ]

    :ets.select(:osint_tool_registry, match_spec)
  end

  @spec compose_filters(Ecto.Query.t(), map()) :: Ecto.Query.t()
  def compose_filters(query, %{} = filters) do
    Enum.reduce(filters, query, fn
      {:category, cat}, q -> where(q, [e], e.category == ^cat)
      {:since, date}, q -> where(q, [e], e.inserted_at >= ^date)
      {:limit, n}, q -> limit(q, ^n)
      _, q -> q
    end)
  end
end
```

## Best Practices

1. **Compose queries incrementally** -- build base queries and layer filters, avoiding monolithic query strings that cannot be reused or tested independently.
2. **Use parameterized queries exclusively** -- never interpolate user input into query strings; Ecto's `^` pin operator and prepared statements prevent SQL injection by design.
3. **Profile before optimizing** -- use `EXPLAIN ANALYZE` for PostgreSQL and `:ets.info/2` for ETS to understand actual query performance before adding indexes or restructuring.
4. **Limit result sets** -- always apply reasonable limits and pagination to prevent unbounded memory consumption on large tables.
5. **Separate read and write paths** -- queries that read data should be clearly separated from commands that modify state, following CQRS principles where appropriate.

## Related Terms

- [Query Plan](@/glossary/query-plan.md) -- the execution strategy a database generates for a query
- **Sequential Scan** -- a full-table scan when no index is available
- [Schema](@/glossary/schema.md) -- the structural definition that queries operate against
- [Resolver](@/glossary/resolver.md) -- the function that executes a query in GraphQL contexts
- **Storage Adapter** -- the abstraction layer that translates queries to backend-specific operations
- [Meilisearch](@/glossary/meilisearch.md) -- full-text search engine used by Prismatic Platform

## See Also

- [Storage Architecture](/architecture/) -- how Prismatic Platform organizes its multi-backend storage
- [OSINT Toolbox](/osint/) -- querying intelligence tools through the self-registering system
- [DD Pipeline](/dd/) -- entity queries in the due diligence pipeline

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
