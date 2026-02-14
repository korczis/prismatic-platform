+++
title = "Prismatic Storage KuzuDB"
weight = 39
[extra]
icon = "share"
color = "purple"
description = "KuzuDB graph database adapter for relationship-centric intelligence analysis"
category = "Storage"
files = "110"
status = "Production"
+++

## Overview

[Prismatic Storage](@/glossary/prismatic-storage.md) [KuzuDB](@/glossary/kuzudb.md) implements the storage adapter [protocol](@/glossary/protocol.md) using KuzuDB, an embedded graph database optimized for analytical graph queries. It stores entity relationships, ownership chains, communication networks, and infrastructure topology as native graph structures, enabling efficient traversal, [pattern matching](@/glossary/pattern-matching.md), and community detection queries that are impractical in relational databases.

As an embedded database, KuzuDB runs within the [BEAM](@/glossary/beam.md) process without requiring an external server. This eliminates network latency for graph queries and simplifies deployment. The adapter manages the database lifecycle through [OTP](@/glossary/otp.md) supervision, handles schema evolution for node and edge types, and provides a Cypher query interface that intelligence analysts can use to express complex relationship traversals.

Graph storage is the natural complement to the platform's relational ([PostgreSQL](@/apps/prismatic-storage-ecto.md)) and search ([Meilisearch](@/apps/prismatic-storage-meilisearch.md)) layers. While PostgreSQL stores entity attributes and Meilisearch indexes text, KuzuDB captures the relationships between entities -- corporate ownership hierarchies, network infrastructure dependencies, communication patterns, and social connections.

## Architecture

```
Application Code
       |
  PrismaticStorageCore Behaviour (Protocol)
       |
  KuzuDB Adapter
       |
  +----+----+----+
  |         |         |
Graph     Query     Schema
Manager   Engine    Manager
  |         |         |
  +----+----+----+
       |
  KuzuDB Embedded Engine
       |
  +----+----+
  |         |
Node      Edge
Tables    Tables
```

The Graph Manager [GenServer](@/glossary/genserver.md) owns the KuzuDB database connection and coordinates write operations. The Query Engine translates both structured API calls and raw Cypher queries into KuzuDB operations. The Schema Manager handles node and edge type definitions, property schemas, and index creation for frequently queried attributes.

## Key Features

### Graph Storage
- Native node and edge storage with typed properties
- Cypher query language support for expressive graph traversals
- Schema-flexible property graphs with runtime type evolution
- Embedded deployment -- no external server, no network overhead
- Automatic indexing on frequently queried node properties

### Graph Queries
- Multi-hop relationship traversal with variable-length path patterns
- Shortest path computation between any two entities
- Pattern matching with complex structural constraints
- Graph projection for analytical subgraph extraction
- Community detection for identifying entity clusters

### Integration
- Automatic graph population from [OSINT data](@/apps/prismatic-osint-core.md) through adapter hooks
- [Entity resolution](@/glossary/entity-resolution.md) with graph merge for deduplicating nodes from multiple sources
- Temporal graph versioning for tracking relationship changes over time
- Export to visualization tools (GraphML, DOT, JSON) for analyst consumption

## Usage

```elixir
# Store an entity relationship as a graph edge
PrismaticStorageKuzudb.create_edge(:owns, company_node, subsidiary_node, %{
  share: 0.75,
  since: ~D[2020-01-15],
  source: :business_registry
})

# Traverse an ownership chain up to 5 hops deep
{:ok, chain} = PrismaticStorageKuzudb.query("""
  MATCH (root:Company {ico: '12345678'})-[:OWNS*1..5]->(subsidiary:Company)
  RETURN subsidiary.name, subsidiary.ico, length(path) AS depth
  ORDER BY depth
""")
# => {:ok, [%{name: "Sub Corp A", ico: "87654321", depth: 1}, ...]}

# Find shortest path between two entities
{:ok, path} = PrismaticStorageKuzudb.shortest_path(entity_a, entity_b)
# => {:ok, %Path{nodes: [...], edges: [...], length: 3}}

# Community detection for network analysis
{:ok, communities} = PrismaticStorageKuzudb.detect_communities(:Company,
  algorithm: :label_propagation,
  min_size: 3
)
# => {:ok, [%Community{id: 1, members: ["e-1", "e-2", "e-3"], density: 0.85}]}

# Export subgraph for visualization
{:ok, graphml} = PrismaticStorageKuzudb.export(
  "MATCH (n:Company)-[r:OWNS]->(m:Company) RETURN n, r, m",
  format: :graphml
)
```

## Integration Points

The graph store receives entity relationships from multiple platform sources. [Prismatic Tracking](@/apps/prismatic-tracking.md) feeds infrastructure topology changes as graph mutations. [Social media intelligence](@/apps/prismatic-osint-social-media.md) contributes social connection edges between person entities. [Prismatic Modalities](@/apps/prismatic-modalities.md) cross-modal entity resolution creates edges linking entities discovered across different intelligence modalities. The [Prismatic HAWKEYE](@/apps/prismatic-hawkeye.md) visitor intelligence system queries graph paths to assess whether visitor IP addresses are associated with known threat infrastructure.

## Related Components

- [Prismatic Storage Core](@/apps/prismatic-storage-core.md) -- Adapter protocol definition
- [Prismatic Storage Ecto](@/apps/prismatic-storage-ecto.md) -- Relational entity attribute storage
- [Prismatic OSINT Core](@/apps/prismatic-osint-core.md) -- Intelligence source feeding graph population
- [Prismatic Telemetry](@/apps/prismatic-telemetry.md) -- Graph query performance [metrics](@/glossary/metrics.md)

## Related Agents

- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures KuzuDB adapter conforms to the PrismaticStorageCore protocol contract
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews graph schema design and query optimization strategies
- [Consolidation Architect](@/agents/consolidation-architect.md) -- Entity deduplication and graph merge operations for data consistency

## Related Capabilities

- [Cross-Domain Flexibility](@/capabilities/cross-domain-flexibility.md) -- Graph storage spans corporate, network, and social relationship domains
- [Quality Gates](@/capabilities/quality-gates.md) -- Contract tests verify graph adapter protocol compliance and query correctness
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Graph traversal enables cross-domain entity relationship discovery
