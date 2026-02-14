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

The Prismatic Platform leverages KuzuDB for its [OSINT](@/glossary/osint.md) intelligence graph, where entity relationships (person-owns-company, company-uses-domain, domain-resolves-to-ip) form a [knowledge graph](@/glossary/knowledge-graph.md) that enables deep investigative queries. KuzuDB's Cypher query language allows analysts to express complex graph patterns naturally, such as finding all entities within three hops of a suspicious domain or identifying shared infrastructure between seemingly unrelated organizations.

KuzuDB's embedded architecture means it runs in-process with the [Elixir](@/glossary/elixir.md) application via the custom `kuzu-ex` NIF library, eliminating network overhead and simplifying deployment. This is a key differentiator from external graph databases like Neo4j -- there is no separate service to manage, no network latency for queries, and the graph data lives alongside the application on the same host.

## Key Features

- **Embedded Architecture**: In-process execution with zero network overhead, accessed through Elixir NIFs
- **Cypher Query Language**: Expressive graph [pattern matching](@/glossary/pattern-matching.md) with `MATCH`, `WHERE`, `RETURN` syntax
- **Property Graphs**: Nodes and relationships carry typed properties for rich entity metadata
- **Index Support**: Hash and B-tree indexes for fast lookups on node and relationship properties
- **Vectorized Execution**: Columnar storage with SIMD-optimized query processing for analytical workloads
- **ACID Transactions**: Full transactional guarantees for concurrent graph mutations
- **Schema Enforcement**: Typed node and relationship tables with enforced property constraints

## Platform Integration

KuzuDB models the platform's intelligence relationship graph. The `kuzu-ex` library provides an idiomatic Elixir interface to the underlying C++ engine.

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

  def find_shared_infrastructure(domain_a, domain_b) do
    query = """
    MATCH (a:Domain {name: $domain_a})-[:RESOLVES_TO]->(ip:IPAddress)
          <-[:RESOLVES_TO]-(b:Domain {name: $domain_b})
    RETURN ip.address, a.name, b.name
    """

    Connection.execute(query, %{domain_a: domain_a, domain_b: domain_b})
  end

  def build_entity_subgraph(entity_id, max_depth \\ 2) do
    query = """
    MATCH path = (start:Entity {id: $id})-[r*1..#{max_depth}]-(neighbor)
    RETURN nodes(path) as nodes, relationships(path) as edges
    """

    case Connection.execute(query, %{id: entity_id}) do
      {:ok, results} -> {:ok, to_graph_structure(results)}
      error -> error
    end
  end
end
```

The graph data feeds into the platform's [Three.js](@/technologies/threejs.md) 3D visualizations, where entity nodes and relationships are rendered as an interactive 3D graph that analysts can explore spatially.

## Configuration

```elixir
# KuzuDB configuration in config/config.exs
config :prismatic, :kuzudb,
  database_path: Path.join(["priv", "kuzudb", "intelligence_graph"]),
  buffer_pool_size: 256 * 1024 * 1024,  # 256MB buffer pool
  max_threads: System.schedulers_online(),
  read_only: false
```

The graph schema is defined at database creation time with typed node and relationship tables:

```elixir
defmodule PrismaticStorage.Graph.Schema do
  def create_schema(conn) do
    KuzuEx.Connection.execute(conn, "CREATE NODE TABLE Entity(id STRING, name STRING, type STRING, PRIMARY KEY(id))")
    KuzuEx.Connection.execute(conn, "CREATE NODE TABLE Domain(name STRING, registrar STRING, PRIMARY KEY(name))")
    KuzuEx.Connection.execute(conn, "CREATE NODE TABLE IPAddress(address STRING, asn INT64, PRIMARY KEY(address))")
    KuzuEx.Connection.execute(conn, "CREATE REL TABLE RESOLVES_TO(FROM Domain TO IPAddress)")
    KuzuEx.Connection.execute(conn, "CREATE REL TABLE OWNS(FROM Entity TO Domain, since DATE)")
  end
end
```

## Best Practices

- **Use Cypher for relationship-heavy queries** -- if a query involves more than two JOINs in SQL, it likely belongs in the graph
- **Index lookup properties** -- always create indexes on properties used in `MATCH` node patterns
- **Limit traversal depth** -- unbounded variable-length paths can be expensive; always specify a maximum depth
- **Keep [PostgreSQL](@/technologies/postgresql.md) as source of truth** -- use KuzuDB as a materialized graph view of relational data, not as the primary store
- **Batch graph updates** -- accumulate changes and apply them in transactions rather than issuing individual writes

## Related Technologies

- [PostgreSQL](@/technologies/postgresql.md) - Primary relational data store, source of truth for graph entities
- [Meilisearch](@/technologies/meilisearch.md) - Full-text search complementing graph traversal
- [Ecto](@/technologies/ecto.md) - Relational query interface for non-graph data
- [Three.js](@/technologies/threejs.md) - 3D visualization of graph data

## Related Apps

- [prismatic_storage_kuzudb](@/apps/prismatic-storage-kuzudb.md) - KuzuDB storage adapter with Elixir NIF bindings
- [prismatic_osint_sources](@/apps/prismatic-osint-sources.md) - Intelligence graph population and querying
