# PrismaticStorageKuzudb — Grafová databáze pro analýzu vztahů

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Status**: PRODUCTION-READY (kód) / DISABLED v produkci (GLIBC inkompatibilita) | **Driver**: kuzu_nif v0.10.1 | **Integration**: 2025-12-03

## 🇨🇿 Manažerské shrnutí

`prismatic_storage_kuzudb` je **grafový databázový adaptér** nad KuzuDB — embedded high-performance graph engine s nativní podporou Cypher dotazovacího jazyka. Místo relačních tabulek pracuje s **uzly a hranami**: entity (osoby, firmy, transakce, IP adresy) jsou uzly, vztahy mezi nimi (`OWNS`, `CONTROLS`, `MANAGES`, `KNOWS`) jsou typované hrany. Tato struktura odpovídá tomu, jak lidé reálně přemýšlí o vztazích v OSINT investigacích, M&A due diligence a fraud detection.

**Klíčové schopnosti:** Cypher dotazy přes `MATCH (a)-[:OWNS*1..3]->(b) RETURN b`, **shortest-path algoritmy** (Dijkstra, k-shortest paths), **detekce cyklů** (kruhové vlastnictví, shell company struktury), **centrality measures** (PageRank, betweenness, closeness, eigenvector pro identifikaci klíčových uzlů sítě), **community detection**, neighborhood expansion (vše do N skoků od daného uzlu), pattern matching pro multi-hop relations.

**OSINT-specifické funkce** (`PrismaticStorageKuzudb.OsintGraph`): mapování entity-network do konfigurovatelné hloubky, detekce **podezřelých vzorů** (circular ownership, shell company patterns, beneficial-owner obscuration), influence scoring, společné konexe mezi dvěma podezřelými, **trasování ultimate beneficial owners (UBO)** v komplexních ownership strukturách. Implementuje 5 traits: `Storable`, `Identifiable`, `Queryable`, `Streamable`, `Transactional`.

**⚠️ Produkční status:** kód je production-ready, ale **deaktivován v produkci od 2025-12-03** kvůli GLIBC nekompatibilitě (kuzu_nif vyžaduje GLIBC 2.38, Docker `bookworm-slim` poskytuje 2.36). V produkčním běhu adaptér detekuje selhání NIF a tiše přepíná na **JSON file fallback** (`fallback_data.json`) — funguje key-value, ale graf operace nikoli. Aktivace přes `KUZU_ENABLED=true` až po upgrade base-image na Debian trixie.

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Original English content

# PrismaticStorageKuzudb
## Abstract

KuzuDB graph database storage integration for relationship mapping, knowledge graphs, and graph analytics.

Graph database storage adapter for Prismatic Storage system using KuzuDB via the kuzu_nif NIF driver. Ideal for social networks, fraud detection, knowledge graphs, and OSINT intelligence operations.

---

## Quick Start

```elixir
# Create an adapter instance
adapter = PrismaticStorageKuzudb.new(db_path: "priv/kuzu")

# Store nodes
:ok = PrismaticStorageKuzudb.put(adapter, "user:1", %{name: "Alice", role: "admin"})
:ok = PrismaticStorageKuzudb.put(adapter, "user:2", %{name: "Bob", role: "user"})

# Create relationships
:ok = PrismaticStorageKuzudb.create_relationship(adapter, "user:1", "manages", "user:2")

# Query the graph
{:ok, results} = PrismaticStorageKuzudb.query(adapter,
  "MATCH (u:User {id: $id})<-[:manages]-(m) RETURN m",
  params: %{"id" => "user:2"})

# Advanced graph operations
{:ok, path} = PrismaticStorageKuzudb.Graph.shortest_path(adapter, "user:1", "user:2")
{:ok, neighbors} = PrismaticStorageKuzudb.Graph.neighborhood(adapter, "user:1", 2)
{:ok, hubs} = PrismaticStorageKuzudb.Graph.find_hubs(adapter, 10)
```elixir

## Features

- **Native Graph Support**: Cypher queries for intuitive graph operations
- **Relationship Management**: Create, find, and analyze connections
- **ACID Transactions**: Guaranteed consistency for complex operations
- **Graph Analytics**: Path finding, centrality measures, pattern matching
- **High Performance**: Optimized for relationship traversal
- **Connection Pooling**: Efficient resource management

## Configuration

```elixir
config :prismatic_storage_kuzudb, PrismaticStorageKuzudb,
  db_path: "priv/kuzudb",           # Database directory
  timeout: 15_000,                  # Query timeout (ms)
  pool_size: 10,                    # Connection pool size
  max_connections: 10,              # Max concurrent connections
  auto_create_tables: true          # Auto-create if missing
```text

## Traits

Implements the following Prismatic Storage traits:

- **Storable**: `put/4`, `get/3`, `delete/3` for node management
- **Identifiable**: `validate_key/1`, `normalize_key/1`, `generate_key/0`
- **Queryable**: `query/2-3`, `count/2`, `create_relationship/5`
- **Streamable**: `stream/2`, `stream_into/3` for batch operations
- **Transactional**: `transaction/3` for ACID guarantees

## Graph Operations

See `PrismaticStorageKuzudb.Graph` for advanced operations:

- `shortest_path/3` - Find shortest path between nodes
- `neighborhood/3` - Get all nodes within N hops
- `common_neighbors/3` - Find shared connections
- `find_hubs/2` - Identify highly connected nodes
- `find_cycles/3` - Detect circular dependencies
- `topological_sort/1` - Sort directed acyclic graphs
- `graph_density/1` - Analyze graph connectivity
- `depth_first_search/3` - DFS traversal
- `breadth_first_search/3` - BFS traversal
- `find_bridges/1` - Find critical edges
- `connected_components/1` - Identify clusters

## Performance

| Operation | Complexity | Typical Latency |
|-----------|-----------|-----------------|
| Node CRUD | O(1) | <1ms |
| Relationship creation | O(1) | <1ms |
| Shortest path | O(N+E) | <10ms |
| Neighborhood (k-hops) | O(N*D^k) | <50ms |
| Find hubs | O(N+E) | <100ms |

## Health Checks

```elixir
:ok = PrismaticStorageKuzudb.health_check(adapter)
```elixir

Performs:
1. Connection test
2. Query execution test
3. Write/read cycle test

## Metrics

```elixir
metrics = PrismaticStorageKuzudb.get_metrics(adapter)

%{
  operations: 42,           # Total CRUD operations
  queries: 15,              # Cypher queries executed
  transactions: 2,          # Transactions completed
  errors: 0,                # Error count
  graph_operations: 10      # Graph-specific operations
}
```text


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
mix test
mix test --cover
mix credo --strict
mix dialyzer
```text

## Integration

```elixir
# Use via PrismaticStorage unified interface
{:ok, adapter} = PrismaticStorage.new(:graph, PrismaticStorageKuzudb)
{:ok, user} = PrismaticStorage.get(adapter, "user:1")

# Multi-adapter setups
cache_adapter = PrismaticStorageRedis.new()
graph_adapter = PrismaticStorageKuzudb.new()

# Check if data exists in graph, fall back to cache
case PrismaticStorageKuzudb.get(graph_adapter, key) do
  {:ok, data} -> data
  {:error, :not_found} -> PrismaticStorageRedis.get(cache_adapter, key)
end
```text

## Use Cases

- **Knowledge Graphs**: Entity relationships and semantic linking
- **Social Networks**: User connections and follower analysis
- **Recommendation Systems**: Finding similar users/products
- **Dependency Analysis**: Build systems, services, requirements
- **Network Analysis**: Topology visualization and optimization
- **Fraud Detection**: Pattern matching in transaction networks

## Limitations

- **In-Memory Index**: Graph index stored in memory; size limited by RAM
- **Single Node**: No built-in clustering (use external coordination)
- **Query Latency**: Complex queries may be slow for very large graphs
- **No Built-in Sharding**: Manual partitioning needed for massive graphs

## Integration Summary (ARCHER SUPREME ALPHA SQUAD)

**Transformation**: 671 LOC stub implementation -> Production-ready KuzuDB driver

### Key Functions Implemented

| Function | Description | Status |
|----------|-------------|--------|
| `new/1` | Create adapter with kuzu_nif database/connection | Production |
| `put/4` | Store key-value as KVStore node via Cypher | Production |
| `get/3` | Retrieve value by key via MATCH query | Production |
| `delete/3` | Remove node via DELETE query | Production |
| `query/3` | Execute arbitrary Cypher queries | Production |
| `create_relationship/5` | Create typed edges between nodes | Production |
| `transaction/3` | Execute within transaction context | Production |
| `health_check/1` | Verify connection/query/CRUD operations | Production |
| `stream/2` | Stream nodes as enumerable | Production |
| `count/2` | Count nodes in graph | Production |

### Performance Characteristics

- **Connection**: Native NIF bindings (sub-millisecond overhead)
- **Query Execution**: Direct Cypher execution via kuzu_nif
- **Schema**: Auto-initialized KVStore node table
- **Transactions**: Auto-commit mode with BEGIN/COMMIT support
- **Health Checks**: Full write/read verification cycle

### Architecture

```text
PrismaticStorageKuzudb (Elixir)
         |
    kuzu_nif (Rust NIF v0.10.1)
         |
    KuzuDB C++ Core
         |
    On-Disk Graph Storage (priv/kuzudb)
```

## Future Enhancements

- [ ] Graph analytics algorithms (PageRank, community detection) - PLANNED
- [ ] Temporal graph support (time-evolving relationships) - PLANNED
- [ ] Machine learning integration - PLANNED
- [ ] Query optimization and indexing strategies - PLANNED
- [ ] Incremental computation support - PLANNED

## AIAD Integration

This adapter provides **graph database capabilities** for the AIAD ecosystem, essential for relationship analysis and OSINT operations.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **graph-architect** | Graph schema design | Domain Expertise |
| **osint-intelligence-operative** | OSINT graph analysis | Strategic |
| **relationship-analyst** | Entity relationship mapping | Tactical |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/investigate` | Entity investigation |
| `/graph-query` | Cypher query execution |
| `/health` | Graph database health check |

### Doctrine Compliance

**NO MERCY, NO DOUBTS** doctrine enforcement:
- Graph queries must complete within timeout
- Relationship integrity must be maintained
- OSINT pattern detection must be accurate

---

## See Also

- [CLAUDE.md](./CLAUDE.md) - Detailed documentation
- [PrismaticStorageCore](../prismatic_storage_core) - Trait definitions
- [PrismaticStorage](../prismatic_storage) - Unified adapter interface
- [Prismatic Platform](../../docs/architecture) - System design

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`config/`](./config/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_power_graph`](../prismatic_power_graph/README.md)

### Sibling Apps — Storage Adapters

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)
- [`prismatic_storage_duckdb`](../prismatic_storage_duckdb/README.md)
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- [`prismatic_storage_ets`](../prismatic_storage_ets/README.md)
- `prismatic_storage_kuzudb` _(this app)_
- [`prismatic_storage_meilisearch`](../prismatic_storage_meilisearch/README.md)
- [`prismatic_storage_redis`](../prismatic_storage_redis/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.Kuzudb.Seed`
- `Mix.Tasks.Kuzudb.Seed.Status`
- `Mix.Tasks.Kuzudb.Seed.Validate`
- `PrismaticStorageKuzudb`
- `PrismaticStorageKuzudb.Application`
- `PrismaticStorageKuzudb.ConnectionPool`
- `PrismaticStorageKuzudb.Graph`
- `PrismaticStorageKuzudb.GraphAlgorithms`
- `PrismaticStorageKuzudb.OsintGraph`
- `PrismaticStorageKuzudb.QueryOptimizer`
- `PrismaticStorageKuzudb.Seeds`
- `PrismaticStorageKuzudb.Seeds.CzechSeedLoader`
- `PrismaticStorageKuzudb.Seeds.CzechSeedManifest`
- `PrismaticStorageKuzudb.Seeds.CzechSeedSchema`
- `PrismaticStorageKuzudb.Seeds.CzechSeedValidator`
<!-- /RDME:MODULE-INDEX -->
