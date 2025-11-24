# PrismaticStorageKuzudb Documentation

**Status**: Production-Ready
**Version**: 0.1.0
**Traits**: Storable, Identifiable, Queryable, Streamable, Transactional

## Overview

PrismaticStorageKuzudb is a graph database storage adapter using KuzuDB (a DuckDB-based graph engine) for Prismatic Storage system. It provides efficient graph operations, relationship management, and pattern matching for complex network structures.

## Key Features

- **Native Graph Support**: Cypher query language for intuitive graph traversal
- **Efficient Relationships**: Optimized edge and node management
- **ACID Transactions**: Guaranteed consistency for complex operations
- **High Performance**: Graph optimizations for pattern matching
- **Full-Text Search**: Integration with DuckDB search capabilities
- **Schema Flexibility**: Dynamic node and relationship properties

## Traits Implementation

### Storable
- `put/4`: Store nodes with properties using MERGE
- `get/3`: Retrieve nodes by ID
- `delete/3`: Remove nodes with DETACH DELETE

### Identifiable
- `validate_key/1`: Ensure valid node IDs (1-255 bytes)
- `normalize_key/1`: Lowercase standardization
- `generate_key/0`: UUID v4 generation

### Queryable
- `query/2-3`: Execute Cypher queries
- `count/2`: Count nodes in graph
- `create_relationship/5`: Create typed edges

### Streamable
- `stream/2`: Read nodes as enumerable
- `stream_into/3`: Batch write operations

### Transactional
- `transaction/3`: ACID-compliant transactions
- Automatic rollback on errors

## Graph Operations

### Basic Operations

```elixir
adapter = PrismaticStorageKuzudb.new(db_path: "priv/kuzu")

# Create nodes
PrismaticStorageKuzudb.put(adapter, "user:1", %{name: "Alice", role: "admin"})
PrismaticStorageKuzudb.put(adapter, "user:2", %{name: "Bob", role: "user"})

# Create relationships
PrismaticStorageKuzudb.create_relationship(adapter, "user:1", "manages", "user:2")

# Query relationships
{:ok, managers} = PrismaticStorageKuzudb.query(adapter,
  "MATCH (u:User {id: $id})<-[:manages]-(m) RETURN m",
  params: %{"id" => "user:2"})
```

### Advanced Graph Queries

```elixir
# Shortest path between nodes
{:ok, path} = PrismaticStorageKuzudb.Graph.shortest_path(adapter, "user:1", "user:2")

# Find neighbors within N hops
{:ok, neighbors} = PrismaticStorageKuzudb.Graph.neighborhood(adapter, "user:1", 3)

# Detect common connections
{:ok, common} = PrismaticStorageKuzudb.Graph.common_neighbors(adapter, "user:1", "user:2")

# Find hubs (highly connected nodes)
{:ok, hubs} = PrismaticStorageKuzudb.Graph.find_hubs(adapter, 10)

# Graph density analysis
{:ok, density} = PrismaticStorageKuzudb.Graph.graph_density(adapter)

# Find cycles
{:ok, cycles} = PrismaticStorageKuzudb.Graph.find_cycles(adapter, "user:1")

# Topological sort
{:ok, sorted} = PrismaticStorageKuzudb.Graph.topological_sort(adapter)
```

## Configuration

```elixir
config :prismatic_storage_kuzudb, PrismaticStorageKuzudb,
  db_path: "priv/kuzudb",
  timeout: 15_000,
  pool_size: 10,
  max_connections: 10,
  auto_create_tables: true
```

## Performance Characteristics

| Operation | Complexity | Use Case |
|-----------|-----------|----------|
| `put` (MERGE) | O(1) | Node creation/updates |
| `get` | O(log N) | Node lookup by ID |
| `create_relationship` | O(1) | Edge creation |
| `shortest_path` | O(N + E) | Path finding |
| `neighborhood` | O(N * D) | N-hop traversal |
| `common_neighbors` | O(D²) | Mutual connection finding |
| `find_hubs` | O(N + E) | Degree centrality |

## Connection Pool

- **Default Size**: 10
- **Max Connections**: 10
- **Timeout**: 15 seconds
- **Health Check**: 30-second intervals

## Health Checks

The adapter performs comprehensive health checks:

1. **Connection Test**: Verify KuzuDB connectivity
2. **Query Execution**: Execute sample Cypher query
3. **Write/Read Operations**: Test full CRUD cycle

```elixir
:ok = PrismaticStorageKuzudb.health_check(adapter)
```

## Metrics

The adapter tracks:
- `operations`: Total CRUD operations
- `queries`: Cypher query count
- `transactions`: Transaction count
- `errors`: Error count
- `graph_operations`: Graph-specific operations

```elixir
metrics = PrismaticStorageKuzudb.get_metrics(adapter)
```

## Testing

```bash
cd apps/prismatic_storage_kuzudb
mix test
mix test --cover
mix credo --strict
```

## Integration with Prismatic Storage

```elixir
# Use as a storage adapter
{:ok, kuzu} = PrismaticStorage.new(:graph, PrismaticStorageKuzudb)

# Multi-adapter usage
{:ok, data} = PrismaticStorage.get(kuzu, "user:123")
```

## Limitations & Considerations

1. **KuzuDB Maturity**: Still in active development; check compatibility
2. **Schema Design**: Pre-define node/relationship types for optimal performance
3. **Memory Usage**: In-memory graph index; consider dataset size
4. **Query Timeout**: Default 15s; adjust for complex traversals

## Future Enhancements

- [ ] Graph analytics (PageRank, centrality measures)
- [ ] Incremental graph algorithms
- [ ] Machine learning integration
- [ ] Temporal graph support
- [ ] Graph visualization API
- [ ] Query planning/optimization hints

## Dependencies

- `kuzudb ~> 0.4` (DuckDB-based graph database)
- `jason ~> 1.2` (JSON serialization)
- `prismatic_storage_core` (trait definitions)

## License

Same as Prismatic Platform
