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

Prismatic Storage KuzuDB implements the storage adapter protocol using KuzuDB, an embedded graph database optimized for analytical graph queries. It stores entity relationships, ownership chains, communication networks, and infrastructure topology as native graph structures, enabling efficient traversal, pattern matching, and community detection queries.

## Key Features

### Graph Storage
- Native node and edge storage with properties
- Cypher query language support
- Schema-flexible property graphs
- Embedded deployment (no external server)

### Graph Queries
- Multi-hop relationship traversal
- Shortest path computation
- Pattern matching with variable-length paths
- Graph projection for analytics

### Integration
- Automatic graph population from OSINT data
- Entity resolution with graph merge
- Temporal graph versioning
- Export to visualization tools (GraphML, DOT)

## Usage

```elixir
# Store entity relationship
PrismaticStorageKuzudb.create_edge(:owns, company_node, subsidiary_node, %{
  share: 0.75,
  since: ~D[2020-01-15]
})

# Traverse ownership chain
{:ok, chain} = PrismaticStorageKuzudb.query("""
  MATCH (root:Company {ico: '12345678'})-[:OWNS*1..5]->(subsidiary:Company)
  RETURN subsidiary.name, subsidiary.ico
""")

# Find shortest path
{:ok, path} = PrismaticStorageKuzudb.shortest_path(entity_a, entity_b)
```
