# Prismatic Storage KuzuDB - Graph Database Adapter
## 📑 Navigation

- **[← Back to Apps](../README.md)** - All applications
- **[← Project Root](../../README.md)** - Project documentation
- **[Architecture Guide](../../CLAUDE.md)** - System architecture
- **[Knowledge Base](../../.claude/knowledge/README.md)** - Knowledge repository



A powerful graph database adapter for Prismatic Storage, built on KuzuDB. This adapter provides high-performance graph operations, Cypher query support, and efficient relationship modeling for complex data structures and network analysis.

[![Hex Version](https://img.shields.io/hexpm/v/prismatic_storage_kuzudb.svg)](https://hex.pm/packages/prismatic_storage_kuzudb)
[![Documentation](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/prismatic_storage_kuzudb/)

## Overview

Prismatic Storage KuzuDB leverages the power of KuzuDB's columnar graph database architecture to provide efficient storage and querying of graph data with full Cypher query language support.

## Key Features

- **🔗 Graph Data Model** - Native support for nodes, relationships, and properties
- **📋 Cypher Queries** - Full Cypher query language support
- **⚡ High Performance** - Columnar storage for efficient graph traversals
- **🔍 Pattern Matching** - Complex graph pattern matching and traversals
- **📊 Analytics** - Built-in graph algorithms and analytics
- **🔄 Transactions** - ACID transaction support for graph operations
- **🔗 Relationships** - Rich relationship modeling with properties

## Installation

Add `prismatic_storage_kuzudb` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_storage_kuzudb, "~> 0.1.0"},
    {:req, "~> 0.5"}
  ]
end
```

## Quick Start

### KuzuDB Setup

First, install and start KuzuDB:

```bash
# Download KuzuDB (example for Linux)
wget https://github.com/kuzudb/kuzu/releases/download/v0.4.0/kuzu-v0.4.0-linux-x86_64.tar.gz
tar -xzf kuzu-v0.4.0-linux-x86_64.tar.gz

# Start KuzuDB with a database
./kuzu_shell -d my_graph_db
```

### Basic Configuration

```elixir
# config/config.exs
config :prismatic_storage,
  adapters: [
    graph: {PrismaticStorageKuzudb, [
      database_path: "./graph_data",
      host: "localhost",
      port: 8000,
      timeout: 30_000
    ]}
  ]
```

### Basic Usage

```elixir
# Create adapter instance
adapter = PrismaticStorageKuzudb.new([
  database_path: "./my_graph",
  timeout: 30_000
])

# Create nodes
user_node = %{
  labels: ["User"],
  properties: %{
    name: "John Doe",
    email: "john@example.com",
    age: 30
  }
}

PrismaticStorageKuzudb.put(adapter, "user:123", user_node)

# Create relationships
friendship = %{
  type: "FRIENDS_WITH",
  from: "user:123",
  to: "user:456",
  properties: %{
    since: "2020-01-15",
    strength: 0.8
  }
}

PrismaticStorageKuzudb.put(adapter, "friendship:123-456", friendship)

# Query with Cypher
{:ok, results} = PrismaticStorageKuzudb.query(adapter, """
  MATCH (u:User)-[f:FRIENDS_WITH]->(friend:User)
  WHERE u.name = 'John Doe'
  RETURN friend.name, f.since
""")
```

## Configuration

### Adapter Configuration

```elixir
adapter = PrismaticStorageKuzudb.new([
  # Required: Database path or connection details
  database_path: "./graph_database",

  # Optional: Connection settings (if using remote KuzuDB)
  host: "localhost",
  port: 8000,
  username: nil,
  password: nil,

  # Optional: Performance settings
  timeout: 30_000,
  pool_size: 5,
  max_connections: 10,

  # Optional: Transaction settings
  auto_commit: true,
  transaction_timeout: 60_000,

  # Optional: Query optimization
  query_cache_size: 1000,
  enable_query_profiling: false,

  # Optional: Schema settings
  auto_create_schema: true,
  schema_validation: true
])
```

### Production Configuration

```elixir
config :prismatic_storage_kuzudb,
  # Database configuration
  database_path: System.get_env("KUZU_DATABASE_PATH") || "./prod_graph",

  # Connection pool
  pool_size: String.to_integer(System.get_env("KUZU_POOL_SIZE") || "10"),
  max_connections: String.to_integer(System.get_env("KUZU_MAX_CONNECTIONS") || "50"),

  # Performance tuning
  timeout: String.to_integer(System.get_env("KUZU_TIMEOUT") || "30000"),
  query_cache_size: String.to_integer(System.get_env("KUZU_CACHE_SIZE") || "5000"),

  # Monitoring
  enable_telemetry: true,
  query_logging: true,
  slow_query_threshold: 1000
```

## Core Operations

### Node Operations

```elixir
# Create a user node
user = %{
  labels: ["User", "Person"],
  properties: %{
    id: "u123",
    name: "Alice Johnson",
    email: "alice@example.com",
    age: 28,
    city: "San Francisco",
    joined_at: DateTime.utc_now()
  }
}

:ok = PrismaticStorageKuzudb.put(adapter, "user:123", user)

# Retrieve a node
{:ok, retrieved_user} = PrismaticStorageKuzudb.get(adapter, "user:123")

# Update node properties
updated_properties = %{age: 29, last_login: DateTime.utc_now()}
:ok = PrismaticStorageKuzudb.put(adapter, "user:123", %{
  labels: ["User", "Person"],
  properties: Map.merge(user.properties, updated_properties)
})

# Delete a node
:ok = PrismaticStorageKuzudb.delete(adapter, "user:123")
```

### Relationship Operations

```elixir
# Create relationships
relationships = [
  # Friendship relationship
  {"friendship:1", %{
    type: "FRIENDS_WITH",
    from: "user:123",
    to: "user:456",
    properties: %{
      since: "2019-05-15",
      strength: 0.9,
      mutual_friends: 12
    }
  }},

  # Work relationship
  {"works_at:1", %{
    type: "WORKS_AT",
    from: "user:123",
    to: "company:acme",
    properties: %{
      position: "Software Engineer",
      start_date: "2021-01-15",
      salary: 120000
    }
  }},

  # Skill relationship
  {"has_skill:1", %{
    type: "HAS_SKILL",
    from: "user:123",
    to: "skill:elixir",
    properties: %{
      level: "expert",
      years_experience: 5,
      certified: true
    }
  }}
]

:ok = PrismaticStorageKuzudb.put_batch(adapter, relationships)
```

### Cypher Queries

```elixir
# Find all friends of a user
{:ok, friends} = PrismaticStorageKuzudb.query(adapter, """
  MATCH (u:User {id: $user_id})-[:FRIENDS_WITH]->(friend:User)
  RETURN friend.name, friend.email
""", %{user_id: "u123"})

# Find mutual friends
{:ok, mutual_friends} = PrismaticStorageKuzudb.query(adapter, """
  MATCH (u1:User {id: $user1})-[:FRIENDS_WITH]->(mutual:User)<-[:FRIENDS_WITH]-(u2:User {id: $user2})
  RETURN mutual.name, mutual.id
""", %{user1: "u123", user2: "u456"})

# Find users with specific skills
{:ok, skilled_users} = PrismaticStorageKuzudb.query(adapter, """
  MATCH (u:User)-[hs:HAS_SKILL]->(s:Skill)
  WHERE s.name IN $skills AND hs.level = 'expert'
  RETURN u.name, u.email, s.name as skill
""", %{skills: ["elixir", "postgresql", "machine_learning"]})

# Complex traversal with aggregation
{:ok, company_stats} = PrismaticStorageKuzudb.query(adapter, """
  MATCH (c:Company)<-[:WORKS_AT]-(u:User)-[:HAS_SKILL]->(s:Skill)
  WHERE c.industry = 'technology'
  RETURN
    c.name as company,
    COUNT(DISTINCT u) as employee_count,
    COLLECT(DISTINCT s.name) as skills,
    AVG(u.age) as avg_age
  ORDER BY employee_count DESC
  LIMIT 10
""")
```

### Graph Analytics

```elixir
# Calculate centrality measures
{:ok, centrality} = PrismaticStorageKuzudb.query(adapter, """
  MATCH (u:User)
  OPTIONAL MATCH (u)-[:FRIENDS_WITH]->(friend)
  RETURN
    u.id,
    u.name,
    COUNT(friend) as degree_centrality
  ORDER BY degree_centrality DESC
  LIMIT 20
""")

# Find shortest path between users
{:ok, paths} = PrismaticStorageKuzudb.query(adapter, """
  MATCH path = shortestPath((u1:User {id: $start})-[:FRIENDS_WITH*]-(u2:User {id: $end}))
  RETURN
    [node in nodes(path) | node.name] as path_names,
    length(path) as path_length
""", %{start: "u123", end: "u789"})

# Community detection using connected components
{:ok, communities} = PrismaticStorageKuzudb.query(adapter, """
  MATCH (u:User)-[:FRIENDS_WITH]-(friend:User)
  WITH u, COLLECT(friend.id) as connections
  RETURN
    u.id,
    u.name,
    size(connections) as connection_count
  ORDER BY connection_count DESC
""")

# Recommendation engine - suggest friends
{:ok, recommendations} = PrismaticStorageKuzudb.query(adapter, """
  MATCH (u:User {id: $user_id})-[:FRIENDS_WITH]->(friend)-[:FRIENDS_WITH]->(recommendation:User)
  WHERE NOT (u)-[:FRIENDS_WITH]->(recommendation) AND u <> recommendation
  WITH recommendation, COUNT(*) as mutual_friends
  MATCH (recommendation)-[:HAS_SKILL]->(skill:Skill)<-[:HAS_SKILL]-(u)
  WITH recommendation, mutual_friends, COUNT(skill) as common_skills
  RETURN
    recommendation.id,
    recommendation.name,
    mutual_friends,
    common_skills,
    (mutual_friends * 2 + common_skills) as score
  ORDER BY score DESC
  LIMIT 10
""", %{user_id: "u123"})
```

## Advanced Features

### Schema Management

```elixir
# Define node schemas
schemas = %{
  node_schemas: [
    %{
      label: "User",
      properties: %{
        id: "STRING",
        name: "STRING",
        email: "STRING",
        age: "INTEGER",
        created_at: "TIMESTAMP"
      },
      constraints: [
        {:unique, [:id]},
        {:unique, [:email]}
      ]
    },
    %{
      label: "Company",
      properties: %{
        id: "STRING",
        name: "STRING",
        industry: "STRING",
        founded_year: "INTEGER"
      }
    }
  ],
  relationship_schemas: [
    %{
      type: "FRIENDS_WITH",
      properties: %{
        since: "DATE",
        strength: "DOUBLE"
      }
    },
    %{
      type: "WORKS_AT",
      properties: %{
        position: "STRING",
        start_date: "DATE",
        salary: "INTEGER"
      }
    }
  ]
}

:ok = PrismaticStorageKuzudb.create_schema(adapter, schemas)
```

### Transactions

```elixir
# Execute multiple operations in a transaction
{:ok, result} = PrismaticStorageKuzudb.transaction(adapter, fn ->
  # Create user
  user = %{
    labels: ["User"],
    properties: %{id: "u999", name: "New User", email: "new@example.com"}
  }
  PrismaticStorageKuzudb.put(adapter, "user:999", user)

  # Create relationships
  friendship = %{
    type: "FRIENDS_WITH",
    from: "user:999",
    to: "user:123",
    properties: %{since: "2024-01-15"}
  }
  PrismaticStorageKuzudb.put(adapter, "friendship:999-123", friendship)

  # Update user count in company
  PrismaticStorageKuzudb.query(adapter, """
    MATCH (c:Company {id: 'acme'})
    SET c.employee_count = c.employee_count + 1
  """)

  {:ok, "Transaction completed successfully"}
end)

case result do
  {:ok, message} -> IO.puts("Success: #{message}")
  {:error, reason} -> IO.puts("Transaction failed: #{reason}")
end
```

### Streaming Large Results

```elixir
# Stream large query results
query = """
  MATCH (u:User)-[:FRIENDS_WITH*2..4]->(distant:User)
  WHERE u.city = 'San Francisco'
  RETURN DISTINCT distant.id, distant.name, distant.city
"""

stream = PrismaticStorageKuzudb.stream_query(adapter, query, [], batch_size: 1000)

# Process results in batches
stream
|> Stream.chunk_every(100)
|> Enum.each(fn batch ->
  IO.puts("Processing batch of #{length(batch)} users")

  # Process each user in the batch
  Enum.each(batch, fn user ->
    # Perform some operation with the user
    process_user(user)
  end)
end)
```

## Use Cases

### Social Network Analysis

```elixir
defmodule MyApp.SocialNetwork do
  @adapter PrismaticStorageKuzudb.new([
    database_path: "./social_graph"
  ])

  def create_user(user_data) do
    user_node = %{
      labels: ["User", "Person"],
      properties: Map.merge(user_data, %{
        id: generate_user_id(),
        created_at: DateTime.utc_now(),
        follower_count: 0,
        following_count: 0
      })
    }

    PrismaticStorageKuzudb.put(@adapter, "user:#{user_node.properties.id}", user_node)
  end

  def create_friendship(user1_id, user2_id, metadata \\ %{}) do
    friendship = %{
      type: "FRIENDS_WITH",
      from: "user:#{user1_id}",
      to: "user:#{user2_id}",
      properties: Map.merge(metadata, %{
        created_at: DateTime.utc_now(),
        status: "active"
      })
    }

    relationship_id = "friendship:#{user1_id}-#{user2_id}"
    PrismaticStorageKuzudb.put(@adapter, relationship_id, friendship)

    # Update follower/following counts
    update_user_counts(user1_id, user2_id)
  end

  def get_friend_recommendations(user_id, limit \\ 10) do
    {:ok, results} = PrismaticStorageKuzudb.query(@adapter, """
      MATCH (u:User {id: $user_id})-[:FRIENDS_WITH]->(friend)-[:FRIENDS_WITH]->(rec:User)
      WHERE NOT (u)-[:FRIENDS_WITH]->(rec) AND u.id <> rec.id
      WITH rec, COUNT(*) as mutual_friends
      MATCH (u:User {id: $user_id}), (rec)
      OPTIONAL MATCH (u)-[:HAS_INTEREST]->(interest:Interest)<-[:HAS_INTEREST]-(rec)
      WITH rec, mutual_friends, COUNT(DISTINCT interest) as common_interests
      RETURN
        rec.id,
        rec.name,
        rec.profile_picture,
        mutual_friends,
        common_interests,
        (mutual_friends * 3 + common_interests * 2) as score
      ORDER BY score DESC
      LIMIT $limit
    """, %{user_id: user_id, limit: limit})

    parse_query_results(results)
  end

  def analyze_network_influence(user_id) do
    {:ok, results} = PrismaticStorageKuzudb.query(@adapter, """
      MATCH (u:User {id: $user_id})
      OPTIONAL MATCH (u)-[:FRIENDS_WITH]->(direct_friend)
      OPTIONAL MATCH (u)-[:FRIENDS_WITH*2]->(second_degree)
      OPTIONAL MATCH (u)-[:FRIENDS_WITH*3]->(third_degree)
      RETURN
        u.name,
        COUNT(DISTINCT direct_friend) as direct_connections,
        COUNT(DISTINCT second_degree) as second_degree_reach,
        COUNT(DISTINCT third_degree) as third_degree_reach
    """, %{user_id: user_id})

    calculate_influence_score(results)
  end

  def detect_communities(min_size \\ 5) do
    {:ok, results} = PrismaticStorageKuzudb.query(@adapter, """
      MATCH (u:User)-[:FRIENDS_WITH]-(friend:User)
      WITH u, COLLECT(friend.id) as friend_list
      WHERE size(friend_list) >= $min_size
      RETURN
        u.id,
        u.name,
        friend_list,
        size(friend_list) as community_size
      ORDER BY community_size DESC
    """, %{min_size: min_size})

    group_into_communities(results)
  end

  defp update_user_counts(user1_id, user2_id) do
    PrismaticStorageKuzudb.query(@adapter, """
      MATCH (u1:User {id: $user1_id}), (u2:User {id: $user2_id})
      SET u1.following_count = u1.following_count + 1,
          u2.follower_count = u2.follower_count + 1
    """, %{user1_id: user1_id, user2_id: user2_id})
  end

  defp parse_query_results(results), do: results
  defp calculate_influence_score(results), do: results
  defp group_into_communities(results), do: results
  defp generate_user_id, do: "user_#{System.unique_integer([:positive])}"
end
```

### Knowledge Graph

```elixir
defmodule MyApp.KnowledgeGraph do
  @adapter PrismaticStorageKuzudb.new([
    database_path: "./knowledge_graph"
  ])

  def create_entity(entity_type, properties) do
    entity = %{
      labels: [entity_type, "Entity"],
      properties: Map.merge(properties, %{
        id: generate_entity_id(),
        type: entity_type,
        created_at: DateTime.utc_now()
      })
    }

    PrismaticStorageKuzudb.put(@adapter, "entity:#{entity.properties.id}", entity)
  end

  def create_relationship(from_id, to_id, relationship_type, properties \\ %{}) do
    relationship = %{
      type: relationship_type,
      from: "entity:#{from_id}",
      to: "entity:#{to_id}",
      properties: Map.merge(properties, %{
        created_at: DateTime.utc_now(),
        confidence: 1.0
      })
    }

    rel_id = "rel:#{from_id}-#{relationship_type}-#{to_id}"
    PrismaticStorageKuzudb.put(@adapter, rel_id, relationship)
  end

  def query_related_entities(entity_id, relationship_types, max_depth \\ 2) do
    depth_clause = if max_depth > 1, do: "*1..#{max_depth}", else: ""
    type_clause = Enum.join(relationship_types, "|")

    {:ok, results} = PrismaticStorageKuzudb.query(@adapter, """
      MATCH (e:Entity {id: $entity_id})-[r:#{type_clause}#{depth_clause}]->(related:Entity)
      RETURN
        related.id,
        related.name,
        related.type,
        type(r) as relationship,
        length(r) as distance
      ORDER BY distance, related.name
    """, %{entity_id: entity_id})

    results
  end

  def find_paths_between_entities(from_id, to_id, max_hops \\ 4) do
    {:ok, results} = PrismaticStorageKuzudb.query(@adapter, """
      MATCH path = (from:Entity {id: $from_id})-[*1..#{max_hops}]->(to:Entity {id: $to_id})
      RETURN
        [node in nodes(path) | {id: node.id, name: node.name, type: node.type}] as path_nodes,
        [rel in relationships(path) | type(rel)] as path_relationships,
        length(path) as path_length
      ORDER BY path_length
      LIMIT 10
    """, %{from_id: from_id, to_id: to_id})

    results
  end

  def semantic_search(concept, similarity_threshold \\ 0.7) do
    {:ok, results} = PrismaticStorageKuzudb.query(@adapter, """
      MATCH (c:Concept)-[:RELATED_TO]->(related:Concept)
      WHERE c.name CONTAINS $concept OR related.name CONTAINS $concept
      WITH related, COUNT(*) as relevance_score
      WHERE relevance_score >= $threshold
      RETURN
        related.id,
        related.name,
        related.description,
        relevance_score
      ORDER BY relevance_score DESC
      LIMIT 20
    """, %{concept: concept, threshold: similarity_threshold})

    results
  end

  defp generate_entity_id, do: "ent_#{System.unique_integer([:positive])}"
end
```

## Testing

### Unit Tests

```elixir
defmodule PrismaticStorageKuzudbTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageKuzudb,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Transactional
    ]

  setup do
    # Use temporary database for tests
    db_path = "/tmp/test_graph_#{System.unique_integer()}"
    adapter = PrismaticStorageKuzudb.new(database_path: db_path)

    # Clean up after test
    on_exit(fn ->
      File.rm_rf!(db_path)
    end)

    {:ok, adapter: adapter}
  end

  test "creates and queries nodes", %{adapter: adapter} do
    # Create nodes
    user1 = %{
      labels: ["User"],
      properties: %{id: "u1", name: "Alice", age: 30}
    }

    user2 = %{
      labels: ["User"],
      properties: %{id: "u2", name: "Bob", age: 25}
    }

    assert :ok = PrismaticStorageKuzudb.put(adapter, "user:1", user1)
    assert :ok = PrismaticStorageKuzudb.put(adapter, "user:2", user2)

    # Create relationship
    friendship = %{
      type: "FRIENDS_WITH",
      from: "user:1",
      to: "user:2",
      properties: %{since: "2020-01-01"}
    }

    assert :ok = PrismaticStorageKuzudb.put(adapter, "friendship:1-2", friendship)

    # Query relationships
    {:ok, results} = PrismaticStorageKuzudb.query(adapter, """
      MATCH (u1:User)-[f:FRIENDS_WITH]->(u2:User)
      WHERE u1.name = 'Alice'
      RETURN u2.name, f.since
    """)

    assert length(results) == 1
    assert hd(results)["u2.name"] == "Bob"
  end

  test "supports transactions", %{adapter: adapter} do
    result = PrismaticStorageKuzudb.transaction(adapter, fn ->
      # Create multiple nodes in transaction
      nodes = [
        {"user:1", %{labels: ["User"], properties: %{name: "Alice"}}},
        {"user:2", %{labels: ["User"], properties: %{name: "Bob"}}}
      ]

      PrismaticStorageKuzudb.put_batch(adapter, nodes)
      {:ok, "success"}
    end)

    assert {:ok, "success"} = result

    # Verify nodes were created
    {:ok, alice} = PrismaticStorageKuzudb.get(adapter, "user:1")
    assert alice.properties.name == "Alice"
  end
end
```

### Integration Tests

```elixir
defmodule PrismaticStorageKuzudbIntegrationTest do
  use ExUnit.Case

  @moduletag :integration

  setup_all do
    # Ensure KuzuDB is available
    case System.find_executable("kuzu_shell") do
      nil -> raise "KuzuDB not available for integration tests"
      _ -> :ok
    end
  end

  test "complex graph operations" do
    adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/integration_test")

    # Create a small social network
    users = for i <- 1..100 do
      {"user:#{i}", %{
        labels: ["User"],
        properties: %{
          id: "u#{i}",
          name: "User #{i}",
          age: 20 + rem(i, 40),
          city: Enum.random(["SF", "NYC", "LA", "Chicago"])
        }
      }}
    end

    # Create friendships (random network)
    friendships = for i <- 1..200 do
      from = Enum.random(1..100)
      to = Enum.random(1..100)

      if from != to do
        {"friendship:#{from}-#{to}", %{
          type: "FRIENDS_WITH",
          from: "user:#{from}",
          to: "user:#{to}",
          properties: %{since: "2020-01-01"}
        }}
      else
        nil
      end
    end |> Enum.reject(&is_nil/1)

    # Batch insert
    {time, :ok} = :timer.tc(fn ->
      PrismaticStorageKuzudb.put_batch(adapter, users ++ friendships)
    end)

    IO.puts("Created #{length(users)} users and #{length(friendships)} relationships in #{time / 1_000} ms")

    # Test complex query performance
    {query_time, {:ok, results}} = :timer.tc(fn ->
      PrismaticStorageKuzudb.query(adapter, """
        MATCH (u:User)-[:FRIENDS_WITH*2..3]->(distant:User)
        WHERE u.city = 'SF' AND distant.city = 'NYC'
        RETURN DISTINCT u.name, distant.name
        LIMIT 50
      """)
    end)

    IO.puts("Complex traversal query completed in #{query_time / 1_000} ms")
    IO.puts("Found #{length(results)} connections between SF and NYC users")

    # Performance assertions
    assert time < 10_000_000    # Less than 10 seconds for setup
    assert query_time < 5_000_000  # Less than 5 seconds for query

    # Cleanup
    File.rm_rf!("/tmp/integration_test")
  end
end
```

## Performance

### Benchmarks

| Operation | Latency | Throughput |
|-----------|---------|------------|
| Node Creation | ~0.1-1ms | ~1000-10000 nodes/sec |
| Relationship Creation | ~0.2-2ms | ~500-5000 rels/sec |
| Simple Pattern Match | ~1-10ms | ~100-1000 queries/sec |
| Complex Traversal (3+ hops) | ~10-100ms | ~10-100 queries/sec |
| Batch Insert (1000 items) | ~10-100ms | ~10000-100000 items/sec |

### Performance Optimization

```elixir
# Optimize for read-heavy workloads
config = %{
  # Use more memory for caching
  buffer_pool_size: "2GB",

  # Optimize for analytical queries
  default_page_size: "256KB",

  # Enable query result caching
  enable_query_cache: true,
  query_cache_size: "500MB",

  # Optimize transaction handling
  checkpoint_frequency: 1000,
  wal_file_size: "1GB"
}

adapter = PrismaticStorageKuzudb.new([
  database_path: "./optimized_graph",
  config: config
])
```

## Production Considerations

### Deployment and Scaling

- **Hardware requirements**: 8-16 CPU cores, 16-64GB RAM for large graphs
- **Storage**: Fast SSD storage for optimal performance
- **Backup strategies**: Regular database snapshots and WAL archiving
- **Monitoring**: Query performance and resource utilization tracking

### Data Modeling Best Practices

- **Node design**: Keep node properties minimal, use relationships for complex data
- **Relationship modeling**: Design relationships to support your query patterns
- **Index strategy**: Create indexes on frequently queried properties
- **Schema evolution**: Plan for schema changes in production

### Security

- **Access control**: Implement application-level access controls
- **Data encryption**: Encrypt sensitive data at the application layer
- **Audit logging**: Log all graph modifications for compliance
- **Network security**: Secure database connections and access

## Dependencies

- `prismatic_storage_core` - Core trait system and protocols
- `req` - HTTP client for KuzuDB API
- `jason` - JSON encoding/decoding

## Links

- **[Main Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Storage API Documentation](../prismatic_storage/CLAUDE.md)** - Unified storage interface
- **[Core Foundation Documentation](../prismatic_storage_core/CLAUDE.md)** - Trait system
- **[KuzuDB Documentation](https://kuzudb.com/docs/)** - Official KuzuDB documentation

## License

This project is licensed under the MIT License - see the [LICENSE](../../LICENSE) file for details.

---

_Prismatic Storage KuzuDB provides powerful graph database capabilities for modeling and querying complex relationships in your data._

