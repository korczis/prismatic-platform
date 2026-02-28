+++
title = "Edge"
weight = 50

[extra]
description = "Connection between two nodes in a graph data structure, or computing infrastructure positioned at network boundaries to minimize latency and improve data locality."
category = "data"
related_terms = ["digraph", "graph-database", "kuzudb", "graph-theory", "fly-io", "distributed-erlang"]
tags = ["glossary", "edge", "graph", "network", "infrastructure", "latency"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 82
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Edges in the Prismatic Platform serve dual roles: as relationship connections in KuzuDB graph queries and DD entity graphs, and as Fly.io edge deployment locations minimizing client latency."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Edge", "graph", "network", "computing", "glossary", "Prismatic Platform", "infrastructure"]
image = "/images/sections/glossary.png"
image_alt = "Edge - Prismatic Platform"
word_count = 830
see_also = ["technologies", "architecture", "capabilities"]
+++

## Definition

The term "edge" carries two distinct but related meanings in the Prismatic Platform context. In graph theory and graph databases, an edge is a connection between two vertices (nodes) representing a relationship, dependency, or association. Edges can be directed (having a source and target) or undirected, and may carry labels and properties describing the relationship type and attributes. In infrastructure and networking, edge computing refers to processing and serving data at network boundary locations physically close to end users, reducing latency and improving data locality.

Both meanings share a common theme: edges define boundaries and connections within larger systems.

## Technical Deep Dive

### Graph Edges

| Edge Type | Direction | Example | Database |
|-----------|-----------|---------|----------|
| **Directed** | Source -> Target | "company employs person" | KuzuDB, :digraph |
| **Undirected** | Bidirectional | "person knows person" | KuzuDB |
| **Labeled** | Named relationship | `:owns`, `:manages`, `:related_to` | KuzuDB |
| **Weighted** | Numeric property | Confidence score on relationship | KuzuDB, :digraph |
| **Temporal** | Time-bounded | "CEO from 2020 to 2024" | KuzuDB |

### Infrastructure Edges

| Edge Location | Provider | Latency Benefit | Prismatic Usage |
|--------------|----------|-----------------|-----------------|
| **Frankfurt** | Fly.io | EU Central < 20ms | Primary production |
| **Amsterdam** | Fly.io | EU West < 25ms | Secondary |
| **US East** | Fly.io | Americas < 30ms | Monitoring |

## Usage in Prismatic Platform

```elixir
defmodule PrismaticDd.Graph.Edge do
  @moduledoc """
  Represents relationships between DD entities in the
  knowledge graph. Edges connect entities with typed,
  weighted, and temporal relationships.
  """

  @type t :: %__MODULE__{
    id: String.t(),
    source_id: String.t(),
    target_id: String.t(),
    relationship_type: atom(),
    weight: float(),
    properties: map(),
    valid_from: DateTime.t() | nil,
    valid_to: DateTime.t() | nil
  }

  defstruct [:id, :source_id, :target_id, :relationship_type,
             weight: 1.0, properties: %{}, valid_from: nil, valid_to: nil]

  @spec create(String.t(), String.t(), atom(), keyword()) :: t()
  def create(source_id, target_id, rel_type, opts \\ []) do
    %__MODULE__{
      id: Ecto.UUID.generate(),
      source_id: source_id,
      target_id: target_id,
      relationship_type: rel_type,
      weight: Keyword.get(opts, :weight, 1.0),
      properties: Keyword.get(opts, :properties, %{}),
      valid_from: Keyword.get(opts, :valid_from),
      valid_to: Keyword.get(opts, :valid_to)
    }
  end

  @spec active?(t()) :: boolean()
  def active?(%__MODULE__{valid_to: nil}), do: true
  def active?(%__MODULE__{valid_to: valid_to}) do
    DateTime.compare(DateTime.utc_now(), valid_to) == :lt
  end

  @spec matches_type?(t(), atom() | list(atom())) :: boolean()
  def matches_type?(%__MODULE__{relationship_type: type}, types) when is_list(types) do
    type in types
  end
  def matches_type?(%__MODULE__{relationship_type: type}, type), do: true
  def matches_type?(_, _), do: false
end
```

## Best Practices

1. **Type all edges with meaningful relationship names** -- generic edges like "related_to" carry less analytical value than specific types like "employs" or "owns".
2. **Include temporal validity on edges** -- relationships change over time; temporal edges enable historical analysis and current-state queries.
3. **Weight edges by confidence** -- in OSINT contexts, relationship confidence varies by source; edge weights capture this uncertainty.
4. **Index frequently traversed edge types** -- graph query performance depends on efficient edge traversal for common relationship patterns.
5. **Deploy at edges closest to users** -- Fly.io edge regions reduce p95 latency for LiveView WebSocket connections.

## Related Terms

- [Digraph](@/glossary/digraph.md) -- Erlang's directed graph implementation with edges
- [Graph Database](@/glossary/graph-database.md) -- Persistent storage for edges and vertices
- [KuzuDB](@/glossary/kuzudb.md) -- Graph database storing DD entity relationships
- [Graph Theory](@/glossary/graph-theory.md) -- Mathematical foundations of edge properties
- [Fly.io](@/glossary/fly-io.md) -- Edge deployment platform

## See Also

- [Technologies](@/technologies/_index.md) -- Graph and edge computing technologies
- [Architecture](@/architecture/_index.md) -- Platform graph and deployment architecture

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
