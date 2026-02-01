+++
title = "KuzuDB"
weight = 34
[extra]
category = "database"
description = "Embedded graph database optimized for relationship-heavy data models and complex traversal queries"
url = "https://kuzudb.com"
version = "0.3+"
icon = "kuzu"
color = "green"
+++

## Overview

KuzuDB is the embedded graph database used in the Prismatic Platform for modeling and querying complex relationships between entities -- companies, people, IP addresses, domains, security findings, and agent interactions. Unlike relational databases that require expensive JOIN operations for relationship traversal, KuzuDB stores relationships as first-class citizens and traverses them in constant time per hop.

The Prismatic Platform leverages KuzuDB for its OSINT intelligence graph, where entity relationships (person-owns-company, company-uses-domain, domain-resolves-to-ip) form a knowledge graph that enables deep investigative queries. KuzuDB's Cypher query language allows analysts to express complex graph patterns naturally.

KuzuDB's embedded architecture means it runs in-process with the Elixir application, eliminating network overhead and simplifying deployment. The platform's custom `kuzu-ex` library provides an Elixir-native interface to KuzuDB.

## Key Features

- **Embedded Architecture**: In-process execution with no network overhead
- **Cypher Query Language**: Expressive graph pattern matching queries
- **Property Graphs**: Nodes and relationships with typed properties
- **Index Support**: Hash and B-tree indexes for fast lookups
- **Vectorized Execution**: Columnar storage with SIMD-optimized queries
- **ACID Transactions**: Full transactional guarantees for graph mutations

## Platform Integration

KuzuDB models the platform's intelligence relationship graph.

```elixir
defmodule PrismaticStorage.Graph.IntelligenceGraph do
  alias KuzuEx.Connection

  def find_connections(entity_id, depth \\ 3) do
    query = """
    MATCH path = (start:Entity {id: $id})-[*1..#{depth}]-(connected:Entity)
    RETURN connected.name, connected.type,
           length(path) as distance,
           relationships(path) as rels
    ORDER BY distance
    LIMIT 100
    """

    Connection.execute(query, %{id: entity_id})
  end
end
```

## Configuration

```elixir
config :prismatic, :kuzudb,
  database_path: Path.join(["priv", "kuzudb", "intelligence_graph"]),
  buffer_pool_size: 256 * 1024 * 1024  # 256MB
```

## Related Technologies

- [PostgreSQL](@/technologies/postgresql.md) - Relational data complement
- [Meilisearch](@/technologies/meilisearch.md) - Full-text search
- [Ecto](@/technologies/ecto.md) - Relational query interface

## Related Apps

- [prismatic_storage_kuzudb](@/apps/prismatic-storage-kuzudb.md) - KuzuDB adapter
- [prismatic_osint_sources](@/apps/prismatic-osint-sources.md) - Intelligence graph
