---
title: "Prismatic Storage KuzuDB - Agent Specifications"
application: "prismatic_storage_kuzudb"
category: "agents"
version: "1.0.0"
status: "active"
tags: [agents, storage, kuzudb, graph-database, cypher, relationships, network-analysis, traversal]
created: "2025-10-01"
updated: "2025-10-01"
author: "Claude AI"
maintainer: "korczis"
---

# Prismatic Storage KuzuDB - Agent Deployment Guide

## Overview

**Prismatic Storage KuzuDB** is a graph database adapter providing relationship-centric data modeling with efficient graph traversal and network analysis capabilities. It implements the storage trait system with KuzuDB-specific optimizations for graph queries and relationship-heavy data. This document specifies agent deployment patterns for KuzuDB adapter development and graph database optimization.

## Agent Ecosystem

### Supreme Command (Strategic Authority)

- **`/storage_core_architect`** - Ultimate authority for graph adapter architecture
- **`/px_architecture_coordinator`** - Platform integration and consistency
- **`/database_core_specialist`** - Primary authority for graph database design

### Primary Agents (Tier 1 - Essential)

#### Graph Database Expertise
- **`/database_core_specialist`** - Lead agent for KuzuDB and graph database architecture
  - **Focus**: Graph modeling, Cypher queries, relationship design, traversal algorithms
  - **Authority**: Full authority over graph database architecture
  - **Primary Responsibility**: KuzuDB adapter graph design

- **`/elixir_core_specialist`** - KuzuDB client integration and OTP patterns
  - **Focus**: Native library integration, port communication, GenServer patterns
  - **Authority**: Full authority over Elixir/KuzuDB integration

#### Storage Implementation
- **`/storage_architecture_expert`** - Trait implementation and adapter patterns
  - **Focus**: Trait compliance, graph query interface, relationship mapping
  - **Authority**: High authority over trait implementation

#### Quality Assurance
- **`/qa_testing_specialist`** - Comprehensive testing strategy
  - **Focus**: Graph query testing, traversal correctness, performance benchmarks
  - **Authority**: Full authority over test requirements

- **`/qa_review_specialist`** - Code review and quality gates
  - **Focus**: Query safety, graph integrity, relationship consistency
  - **Authority**: High authority over quality standards

### Supporting Agents (Tier 2 - Specialized)

#### Graph Modeling
- **`/graph_modeling_specialist`** - Graph schema and relationship design
  - **Focus**: Node types, relationship patterns, property modeling
  - **Collaboration**: Works with database_core_specialist

- **`/network_analysis_specialist`** - Graph algorithms and network analysis
  - **Focus**: Pathfinding, centrality, community detection, graph algorithms
  - **Collaboration**: Works with database_core_specialist

#### Performance
- **`/backend_performance_engineer`** - Query performance and optimization
  - **Focus**: Query optimization, index strategy, traversal performance
  - **Collaboration**: Works with database_core_specialist

#### Documentation
- **`/technical_documentation_specialist`** - Graph adapter documentation
  - **Focus**: Graph patterns, Cypher examples, relationship modeling

### Tactical Agents (Tier 3 - Rapid Response)

- **`/storage_commando`** - Fast tactical operations for critical graph issues
- **`/hit_and_run_specialist`** - Quick query optimization and fixes
- **`/search_and_destroy_commando`** - Complex query and performance issue hunting

## Deployment Patterns

### Pattern 1: Graph Schema Design

**Objective**: Design graph schema with nodes and relationships

**Agent Coordination Workflow**:

1. **Requirements Analysis** (Supreme Command)
   ```
   /storage_core_architect → Define graph data model within trait system
   /database_core_specialist → Analyze relationship patterns
   ```

2. **Schema Design** (Primary Agents)
   ```
   /database_core_specialist → Design node types and relationships
   /graph_modeling_specialist → Define relationship patterns
   /elixir_core_specialist → Design Elixir integration
   ```

3. **Implementation** (Primary + Supporting)
   ```
   /elixir_core_specialist → Implement KuzuDB client wrapper
   /database_core_specialist → Implement graph schema
   /backend_performance_engineer → Add indexes and optimize
   ```

4. **Verification** (Quality Assurance)
   ```
   /qa_testing_specialist → Test graph integrity and queries
   /qa_review_specialist → Review schema design
   ```

**Example Scenario**: Social network graph schema

```elixir
# Led by /database_core_specialist and /graph_modeling_specialist
defmodule PrismaticStorageKuzuDB.SocialGraph do
  @moduledoc """
  Social network graph schema with users and relationships.
  Designed by /database_core_specialist
  """

  def create_schema(conn) do
    # Define node types
    node_schemas = [
      # User node
      """
      CREATE NODE TABLE User(
        id STRING,
        username STRING,
        email STRING,
        joined_at TIMESTAMP,
        bio STRING,
        PRIMARY KEY (id)
      )
      """,

      # Post node
      """
      CREATE NODE TABLE Post(
        id STRING,
        content STRING,
        created_at TIMESTAMP,
        likes_count INT64,
        PRIMARY KEY (id)
      )
      """,

      # Comment node
      """
      CREATE NODE TABLE Comment(
        id STRING,
        content STRING,
        created_at TIMESTAMP,
        PRIMARY KEY (id)
      )
      """
    ]

    # Define relationship types
    relationship_schemas = [
      # User follows User
      """
      CREATE REL TABLE FOLLOWS(
        FROM User TO User,
        followed_at TIMESTAMP
      )
      """,

      # User authored Post
      """
      CREATE REL TABLE AUTHORED(
        FROM User TO Post,
        created_at TIMESTAMP
      )
      """,

      # User liked Post
      """
      CREATE REL TABLE LIKED(
        FROM User TO Post,
        liked_at TIMESTAMP
      )
      """,

      # User commented on Post
      """
      CREATE REL TABLE COMMENTED_ON(
        FROM User TO Comment,
        created_at TIMESTAMP
      )
      """,

      # Comment belongs to Post
      """
      CREATE REL TABLE BELONGS_TO(
        FROM Comment TO Post
      )
      """
    ]

    # Execute schema creation
    Enum.each(node_schemas ++ relationship_schemas, fn schema ->
      case KuzuDB.query(conn, schema) do
        {:ok, _} -> :ok
        {:error, reason} ->
          Logger.error("Failed to create schema: #{inspect(reason)}")
      end
    end)

    :ok
  end

  def create_indexes(conn) do
    indexes = [
      "CREATE INDEX ON User(username)",
      "CREATE INDEX ON User(email)",
      "CREATE INDEX ON Post(created_at)",
      "CREATE INDEX ON Comment(created_at)"
    ]

    Enum.each(indexes, fn index ->
      KuzuDB.query(conn, index)
    end)
  end
end
```

### Pattern 2: Complex Graph Queries and Traversals

**Objective**: Implement efficient graph traversal and pathfinding queries

**Agent Coordination Workflow**:

1. **Query Design** (Graph Experts)
   ```
   /database_core_specialist → Design Cypher queries
   /network_analysis_specialist → Design traversal algorithms
   ```

2. **Optimization** (Performance)
   ```
   /backend_performance_engineer → Optimize query performance
   /database_core_specialist → Optimize graph structure
   ```

3. **Implementation** (Core Development)
   ```
   /elixir_core_specialist → Implement query interface
   /database_core_specialist → Implement graph operations
   ```

4. **Testing** (Quality Assurance)
   ```
   /qa_testing_specialist → Test query correctness
   /backend_performance_engineer → Benchmark performance
   ```

**Example: Social Network Queries**

```elixir
# Optimized by /database_core_specialist and /network_analysis_specialist
defmodule PrismaticStorageKuzuDB.SocialQueries do
  @moduledoc """
  Complex graph queries for social network analysis.
  """

  # Find friends of friends (2-hop connections)
  def friends_of_friends(user_id) do
    query = """
    MATCH (user:User {id: $user_id})-[:FOLLOWS]->(friend:User)-[:FOLLOWS]->(fof:User)
    WHERE fof.id <> $user_id
    AND NOT (user)-[:FOLLOWS]->(fof)
    RETURN DISTINCT fof.id, fof.username, fof.bio, COUNT(*) as mutual_friends
    ORDER BY mutual_friends DESC
    LIMIT 20
    """

    case KuzuDB.query(:kuzudb_conn, query, %{user_id: user_id}) do
      {:ok, results} -> {:ok, parse_friends(results)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Find shortest path between two users
  def shortest_path(from_user_id, to_user_id) do
    query = """
    MATCH path = shortestPath((from:User {id: $from_id})-[:FOLLOWS*]->(to:User {id: $to_id}))
    RETURN path, length(path) as path_length
    """

    case KuzuDB.query(:kuzudb_conn, query, %{
      from_id: from_user_id,
      to_id: to_user_id
    }) do
      {:ok, results} -> {:ok, parse_path(results)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Find influential users (by follower count and engagement)
  def influential_users(limit \\ 10) do
    query = """
    MATCH (user:User)<-[:FOLLOWS]-(follower:User)
    OPTIONAL MATCH (user)-[:AUTHORED]->(post:Post)<-[:LIKED]-(liker:User)
    RETURN
      user.id,
      user.username,
      COUNT(DISTINCT follower) as follower_count,
      COUNT(DISTINCT liker) as total_likes,
      COUNT(DISTINCT post) as post_count
    ORDER BY follower_count DESC, total_likes DESC
    LIMIT $limit
    """

    case KuzuDB.query(:kuzudb_conn, query, %{limit: limit}) do
      {:ok, results} -> {:ok, parse_influencers(results)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Find users with similar interests (based on liked posts)
  def similar_users(user_id, limit \\ 10) do
    query = """
    MATCH (user:User {id: $user_id})-[:LIKED]->(post:Post)<-[:LIKED]-(similar:User)
    WHERE similar.id <> $user_id
    WITH similar, COUNT(post) as shared_likes
    MATCH (similar)-[:LIKED]->(all_posts:Post)
    RETURN
      similar.id,
      similar.username,
      shared_likes,
      COUNT(all_posts) as total_likes,
      toFloat(shared_likes) / COUNT(all_posts) as similarity_score
    ORDER BY similarity_score DESC, shared_likes DESC
    LIMIT $limit
    """

    case KuzuDB.query(:kuzudb_conn, query, %{user_id: user_id, limit: limit}) do
      {:ok, results} -> {:ok, parse_similar_users(results)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Detect communities using label propagation
  def detect_communities do
    query = """
    CALL community_detection.label_propagation('User', 'FOLLOWS')
    YIELD node, community
    RETURN community, COUNT(node) as size
    ORDER BY size DESC
    """

    case KuzuDB.query(:kuzudb_conn, query) do
      {:ok, results} -> {:ok, parse_communities(results)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Find trending posts (high engagement in recent time window)
  def trending_posts(hours_ago \\ 24, limit \\ 20) do
    cutoff = DateTime.add(DateTime.utc_now(), -hours_ago, :hour)

    query = """
    MATCH (post:Post)<-[:LIKED]-(user:User)
    WHERE post.created_at > $cutoff
    WITH post, COUNT(user) as like_count
    MATCH (post)<-[:COMMENTED_ON]-(comment:Comment)
    RETURN
      post.id,
      post.content,
      like_count,
      COUNT(comment) as comment_count,
      like_count * 2 + COUNT(comment) as engagement_score
    ORDER BY engagement_score DESC
    LIMIT $limit
    """

    case KuzuDB.query(:kuzudb_conn, query, %{
      cutoff: DateTime.to_unix(cutoff),
      limit: limit
    }) do
      {:ok, results} -> {:ok, parse_posts(results)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Recommend posts based on follower activity
  def recommend_posts(user_id, limit \\ 20) do
    query = """
    MATCH (user:User {id: $user_id})-[:FOLLOWS]->(followed:User)-[:AUTHORED]->(post:Post)
    WHERE NOT (user)-[:LIKED]->(post)
    WITH post, COUNT(followed) as authored_by_followed
    MATCH (post)<-[:LIKED]-(liker:User)
    RETURN
      post.id,
      post.content,
      authored_by_followed,
      COUNT(liker) as total_likes,
      authored_by_followed * 3 + COUNT(liker) as recommendation_score
    ORDER BY recommendation_score DESC
    LIMIT $limit
    """

    case KuzuDB.query(:kuzudb_conn, query, %{user_id: user_id, limit: limit}) do
      {:ok, results} -> {:ok, parse_recommendations(results)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Helper functions for parsing results
  defp parse_friends(results), do: Enum.map(results, &parse_friend_row/1)
  defp parse_path(results), do: List.first(results)
  defp parse_influencers(results), do: Enum.map(results, &parse_influencer_row/1)
  defp parse_similar_users(results), do: Enum.map(results, &parse_similar_user_row/1)
  defp parse_communities(results), do: Enum.map(results, &parse_community_row/1)
  defp parse_posts(results), do: Enum.map(results, &parse_post_row/1)
  defp parse_recommendations(results), do: Enum.map(results, &parse_recommendation_row/1)

  defp parse_friend_row(row) do
    %{
      id: row["fof.id"],
      username: row["fof.username"],
      bio: row["fof.bio"],
      mutual_friends: row["mutual_friends"]
    }
  end

  defp parse_influencer_row(row) do
    %{
      id: row["user.id"],
      username: row["user.username"],
      follower_count: row["follower_count"],
      total_likes: row["total_likes"],
      post_count: row["post_count"]
    }
  end

  defp parse_similar_user_row(row) do
    %{
      id: row["similar.id"],
      username: row["similar.username"],
      shared_likes: row["shared_likes"],
      total_likes: row["total_likes"],
      similarity_score: row["similarity_score"]
    }
  end

  defp parse_community_row(row) do
    %{
      community_id: row["community"],
      size: row["size"]
    }
  end

  defp parse_post_row(row) do
    %{
      id: row["post.id"],
      content: row["post.content"],
      like_count: row["like_count"],
      comment_count: row["comment_count"],
      engagement_score: row["engagement_score"]
    }
  end

  defp parse_recommendation_row(row) do
    %{
      id: row["post.id"],
      content: row["post.content"],
      authored_by_followed: row["authored_by_followed"],
      total_likes: row["total_likes"],
      recommendation_score: row["recommendation_score"]
    }
  end
end
```

### Pattern 3: Graph Analytics and Network Metrics

**Objective**: Implement network analysis algorithms for graph insights

**Agent Coordination Workflow**:

1. **Algorithm Design** (Network Analysis)
   ```
   /network_analysis_specialist → Design graph algorithms
   /database_core_specialist → Design efficient implementation
   ```

2. **Implementation** (Core Development)
   ```
   /elixir_core_specialist → Implement algorithm wrappers
   /database_core_specialist → Implement Cypher queries
   ```

3. **Optimization** (Performance)
   ```
   /backend_performance_engineer → Optimize algorithm performance
   /database_core_specialist → Optimize graph structure
   ```

4. **Testing** (Quality Assurance)
   ```
   /qa_testing_specialist → Test algorithm correctness
   /network_analysis_specialist → Validate results
   ```

**Example: Network Analysis**

```elixir
# Led by /network_analysis_specialist and /database_core_specialist
defmodule PrismaticStorageKuzuDB.NetworkAnalysis do
  @moduledoc """
  Graph analytics and network metrics.
  """

  # Calculate PageRank centrality
  def pagerank(damping_factor \\ 0.85, max_iterations \\ 100) do
    query = """
    CALL pagerank('User', 'FOLLOWS', {
      dampingFactor: $damping_factor,
      maxIterations: $max_iterations
    })
    YIELD node, score
    RETURN node.id as user_id, node.username, score
    ORDER BY score DESC
    LIMIT 100
    """

    case KuzuDB.query(:kuzudb_conn, query, %{
      damping_factor: damping_factor,
      max_iterations: max_iterations
    }) do
      {:ok, results} -> {:ok, parse_centrality_results(results)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Calculate betweenness centrality (users bridging communities)
  def betweenness_centrality do
    query = """
    CALL betweenness_centrality('User', 'FOLLOWS')
    YIELD node, score
    RETURN node.id as user_id, node.username, score
    ORDER BY score DESC
    LIMIT 50
    """

    case KuzuDB.query(:kuzudb_conn, query) do
      {:ok, results} -> {:ok, parse_centrality_results(results)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Detect strongly connected components
  def strongly_connected_components do
    query = """
    CALL strongly_connected_components('User', 'FOLLOWS')
    YIELD node, component
    WITH component, COLLECT(node) as members
    RETURN component, SIZE(members) as size, members
    ORDER BY size DESC
    """

    case KuzuDB.query(:kuzudb_conn, query) do
      {:ok, results} -> {:ok, parse_component_results(results)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Calculate clustering coefficient (measure of "cliquishness")
  def clustering_coefficient(user_id) do
    query = """
    MATCH (user:User {id: $user_id})-[:FOLLOWS]->(friend:User)
    WITH user, COLLECT(friend) as friends
    UNWIND friends as f1
    UNWIND friends as f2
    WHERE f1 <> f2
    MATCH (f1)-[:FOLLOWS]->(f2)
    WITH user, COUNT(*) as existing_connections, SIZE(friends) as friend_count
    RETURN
      user.id,
      friend_count,
      existing_connections,
      toFloat(existing_connections) / (friend_count * (friend_count - 1)) as clustering_coefficient
    """

    case KuzuDB.query(:kuzudb_conn, query, %{user_id: user_id}) do
      {:ok, [result]} -> {:ok, parse_clustering_result(result)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Find graph diameter (longest shortest path)
  def graph_diameter do
    query = """
    MATCH (u1:User), (u2:User)
    WHERE u1 <> u2
    MATCH path = shortestPath((u1)-[:FOLLOWS*]->(u2))
    RETURN MAX(length(path)) as diameter
    """

    case KuzuDB.query(:kuzudb_conn, query) do
      {:ok, [result]} -> {:ok, result["diameter"]}
      {:error, reason} -> {:error, reason}
    end
  end

  # Graph statistics
  def graph_statistics do
    queries = %{
      node_count: "MATCH (u:User) RETURN COUNT(u) as count",
      edge_count: "MATCH ()-[r:FOLLOWS]->() RETURN COUNT(r) as count",
      avg_degree: """
        MATCH (u:User)-[:FOLLOWS]->()
        WITH u, COUNT(*) as degree
        RETURN AVG(degree) as avg_degree
      """,
      density: """
        MATCH (u:User)
        WITH COUNT(u) as n
        MATCH ()-[r:FOLLOWS]->()
        WITH n, COUNT(r) as m
        RETURN toFloat(m) / (n * (n - 1)) as density
      """
    }

    stats = Enum.reduce(queries, %{}, fn {key, query}, acc ->
      case KuzuDB.query(:kuzudb_conn, query) do
        {:ok, [result]} ->
          value = result[Atom.to_string(key)] || Map.values(result) |> List.first()
          Map.put(acc, key, value)

        {:error, _} ->
          Map.put(acc, key, nil)
      end
    end)

    {:ok, stats}
  end

  defp parse_centrality_results(results) do
    Enum.map(results, fn row ->
      %{
        user_id: row["user_id"],
        username: row["username"],
        score: row["score"]
      }
    end)
  end

  defp parse_component_results(results) do
    Enum.map(results, fn row ->
      %{
        component_id: row["component"],
        size: row["size"],
        members: row["members"]
      }
    end)
  end

  defp parse_clustering_result(row) do
    %{
      user_id: row["user.id"],
      friend_count: row["friend_count"],
      existing_connections: row["existing_connections"],
      clustering_coefficient: row["clustering_coefficient"]
    }
  end
end
```

### Pattern 4: Production Troubleshooting

**Objective**: Diagnose and fix graph query performance issues

**Agent Coordination Workflow**:

1. **Rapid Assessment** (Tactical)
   ```
   /storage_commando → Initial triage
   /database_core_specialist → Strategic guidance
   ```

2. **Query Analysis** (Specialists)
   ```
   /database_core_specialist → Analyze query plans
   /backend_performance_engineer → Profile query execution
   /network_analysis_specialist → Analyze graph structure
   ```

3. **Optimization** (Core Development)
   ```
   /database_core_specialist → Optimize queries
   /backend_performance_engineer → Add indexes
   ```

4. **Verification** (Quality + Performance)
   ```
   /qa_testing_specialist → Regression testing
   /backend_performance_engineer → Performance verification
   ```

## Usage Examples

### Example 1: Real-Time Relationship Updates

**Scenario**: Implement real-time updates to graph relationships

**Agent Deployment**:

```mermaid
graph TD
    A[/database_core_specialist] -->|Lead| B[Update Design]
    C[/elixir_core_specialist] -->|Implement| B
    D[/backend_performance_engineer] -->|Optimize| B
    B -->|Test| E[/qa_testing_specialist]
```

**Implementation** (led by `/database_core_specialist`):

```elixir
defmodule PrismaticStorageKuzuDB.RealTimeUpdates do
  use GenStage

  @moduledoc """
  Real-time graph updates with batching.
  """

  def create_relationship(from_id, to_id, rel_type, properties \\ %{}) do
    GenStage.cast(__MODULE__, {:create_rel, from_id, to_id, rel_type, properties})
  end

  def handle_cast({:create_rel, from_id, to_id, rel_type, properties}, state) do
    query = """
    MATCH (from:User {id: $from_id}), (to:User {id: $to_id})
    CREATE (from)-[r:#{rel_type}]->(to)
    SET r = $properties
    RETURN r
    """

    case KuzuDB.query(:kuzudb_conn, query, %{
      from_id: from_id,
      to_id: to_id,
      properties: properties
    }) do
      {:ok, _} ->
        :telemetry.execute(
          [:prismatic_storage_kuzudb, :relationship, :created],
          %{},
          %{type: rel_type}
        )

      {:error, reason} ->
        Logger.error("Failed to create relationship: #{inspect(reason)}")
    end

    {:noreply, [], state}
  end
end
```

## Coordination Workflows

```mermaid
graph TB
    subgraph Supreme Command
        SC[/storage_core_architect]
        DB[/database_core_specialist]
    end

    subgraph Primary Agents
        EC[/elixir_core_specialist]
        SA[/storage_architecture_expert]
        QT[/qa_testing_specialist]
    end

    subgraph Supporting Agents
        GM[/graph_modeling_specialist]
        NA[/network_analysis_specialist]
        BP[/backend_performance_engineer]
    end

    SC -->|Strategic Direction| DB
    DB -->|Graph Design| EC
    SA -->|Trait Requirements| EC

    EC -->|Implementation| QT
    GM -.->|Schema Design| DB
    NA -.->|Algorithms| DB
    BP -.->|Performance| DB
```

## Agent Registry References

- **Platform Registry**: [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md)
- **Database Core Specialist**: [../../.claude/agents/database-core-specialist.md](../../.claude/agents/database-core-specialist.md)
- **Elixir Core Specialist**: [../../.claude/agents/domain/elixir-core-specialist.md](../../.claude/agents/domain/elixir-core-specialist.md)

## Related Documentation

- **Core Documentation**: [README.md](./README.md)
- **Technical Guide**: [CLAUDE.md](./CLAUDE.md) *(to be created)*
- **Storage Core**: [../prismatic_storage_core/CLAUDE.md](../prismatic_storage_core/CLAUDE.md)
- **Root Storage Docs**: [../../CLAUDE.md#storage-layer](../../CLAUDE.md)

## Best Practices

### When to Deploy Which Agents

#### Graph Schema Design
- **Always**: `/database_core_specialist`, `/graph_modeling_specialist`
- **Often**: `/elixir_core_specialist`, `/storage_architecture_expert`

#### Complex Queries
- **Always**: `/database_core_specialist`, `/network_analysis_specialist`
- **Often**: `/backend_performance_engineer`, `/qa_testing_specialist`

#### Performance Optimization
- **Always**: `/backend_performance_engineer`, `/database_core_specialist`
- **Often**: `/elixir_core_specialist`

#### Production Issues
- **Immediate**: `/storage_commando`, `/database_core_specialist`
- **Follow-up**: `/network_analysis_specialist`, `/backend_performance_engineer`

---

**Last Updated**: 2025-10-01
**Maintained By**: korczis
**Agent Authority**: `/database_core_specialist` (Lead) → `/elixir_core_specialist` (Implementation)
