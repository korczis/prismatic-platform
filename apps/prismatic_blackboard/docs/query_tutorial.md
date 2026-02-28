# Prismatic Blackboard Query DSL Tutorial

A comprehensive guide to the Blackboard Query Builder DSL, covering everything
from basic lookups to complex aggregations and cross-app integration.

## Table of Contents

1. [Getting Started](#getting-started)
2. [Basic Queries](#basic-queries)
3. [Pattern Matching](#pattern-matching)
4. [Compound Queries](#compound-queries)
5. [Filtering and Sorting](#filtering-and-sorting)
6. [Aggregation Patterns](#aggregation-patterns)
7. [Memory Tier Targeting](#memory-tier-targeting)
8. [Temporal Queries](#temporal-queries)
9. [Full-Text Search](#full-text-search)
10. [Cross-App Integration](#cross-app-integration)
11. [Performance Tips](#performance-tips)
12. [Advanced Patterns](#advanced-patterns)

---

## Getting Started

The Blackboard Query DSL uses a fluent builder pattern. Import the builder module
and chain operations to construct queries:

```elixir
alias PrismaticBlackboard.Query.Builder

# Create a new query
query = Builder.new()
|> Builder.where(:type, "investigation")
|> Builder.limit(50)

# Execute against a blackboard instance
{:ok, results} = PrismaticBlackboard.query(:my_blackboard, query)

# Results contain:
# %{
#   frames: [...],           # Matching frames
#   total_count: 42,         # Total matches (before limit)
#   execution_time_ms: 3,    # Query duration
#   memory_tiers_queried: [:hot, :warm, :cold],
#   query_stats: %{},
#   aggregations: %{}
# }
```

### Storing Data

Before querying, store frames in the blackboard:

```elixir
# Start or reference a blackboard
{:ok, _pid} = PrismaticBlackboard.start_link(name: :my_blackboard)

# Store a frame
frame = %{
  id: "frame-001",
  type: "investigation",
  data: %{
    entity: "example.com",
    findings: ["active domain", "web server running"],
    threat_level: "medium"
  },
  created_at: DateTime.utc_now() |> DateTime.truncate(:second),
  metadata: %{
    source: "osint-agent",
    priority: "high",
    tags: ["domain", "web"]
  }
}

:ok = PrismaticBlackboard.put(:my_blackboard, frame)
```

---

## Basic Queries

### Simple Get by ID

```elixir
# Direct get (no query builder needed)
{:ok, frame} = PrismaticBlackboard.get(:my_blackboard, "frame-001")
```

### Equality Conditions

```elixir
# Single condition
query = Builder.new()
|> Builder.where(:type, "investigation")

# Multiple conditions (AND)
query = Builder.new()
|> Builder.where(:type, "investigation")
|> Builder.where(:status, "active")

# Using eq/3 shorthand
query = Builder.new()
|> Builder.eq(:type, "task")
|> Builder.eq(:priority, "high")
```

### Delete

```elixir
# Delete is done directly, not through queries
:ok = PrismaticBlackboard.Memory.delete(:my_blackboard, "frame-001")
```

---

## Pattern Matching

### Comparison Operators

```elixir
# Greater than
query = Builder.new()
|> Builder.where(:score, :gt, 80)

# Greater than or equal
query = Builder.new()
|> Builder.where(:score, :gte, 90)

# Less than
query = Builder.new()
|> Builder.where(:age, :lt, 30)

# Less than or equal
query = Builder.new()
|> Builder.where(:price, :lte, 100.0)

# Not equal
query = Builder.new()
|> Builder.ne(:status, "deleted")

# Shorthand methods
query = Builder.new()
|> Builder.gt(:score, 80)
|> Builder.lte(:price, 50)
|> Builder.ne(:status, "archived")
```

### List Membership

```elixir
# In list
query = Builder.new()
|> Builder.in(:category, ["tech", "science", "engineering"])

# Not in list
query = Builder.new()
|> Builder.nin(:status, ["deleted", "archived", "spam"])
```

### Regex Matching

```elixir
# Match email pattern
query = Builder.new()
|> Builder.regex(:email, "@example\\.com$")

# Match domain pattern
query = Builder.new()
|> Builder.regex(:domain, "^.*\\.gov$")
```

### Field Existence

```elixir
# Check if field exists
query = Builder.new()
|> Builder.exists(:metadata)

# Combined with other conditions
query = Builder.new()
|> Builder.where(:type, "finding")
|> Builder.exists(:threat_indicators)
```

### Collection Conditions

```elixir
# Check collection size
query = Builder.new()
|> Builder.size(:tags, 3)

# Check if collection contains value
query = Builder.new()
|> Builder.contains(:tags, "critical")
```

---

## Compound Queries

### AND Conditions

All `where` conditions are implicitly AND-ed:

```elixir
# Implicit AND
query = Builder.new()
|> Builder.where(:type, "task")
|> Builder.where(:status, "active")
|> Builder.where(:priority, :gte, "high")
```

For explicit AND with grouped conditions:

```elixir
query = Builder.new()
|> Builder.and_where([
  Builder.condition(:type, :eq, "task"),
  Builder.condition(:status, :eq, "active")
])
```

### OR Conditions

```elixir
# Match high priority OR urgent
query = Builder.new()
|> Builder.or_where([
  Builder.condition(:priority, :eq, "high"),
  Builder.condition(:urgent, :eq, true)
])
```

### NOT Conditions

```elixir
# Exclude deleted items
query = Builder.new()
|> Builder.where(:type, "finding")
|> Builder.not_where([
  Builder.condition(:status, :eq, "deleted")
])
```

### Nested Logical Operators

```elixir
# Complex: type = "task" AND (priority >= "high" OR urgent = true) AND NOT status = "deleted"
query = Builder.new()
|> Builder.where(:type, "task")
|> Builder.and_where([
  Builder.or_([
    Builder.condition(:priority, :gte, "high"),
    Builder.condition(:urgent, :eq, true)
  ])
])
|> Builder.not_where([
  Builder.condition(:status, :eq, "deleted")
])
```

### Standalone Logical Helpers

For deeply nested logic, use standalone helpers:

```elixir
# (A AND B) OR (C AND D)
query = Builder.new()
|> Builder.or_where([
  Builder.and_([
    Builder.condition(:type, :eq, "investigation"),
    Builder.condition(:source, :eq, "osint")
  ]),
  Builder.and_([
    Builder.condition(:type, :eq, "alert"),
    Builder.condition(:severity, :eq, "critical")
  ])
])
```

---

## Filtering and Sorting

### Ordering Results

```elixir
# Single field sort
query = Builder.new()
|> Builder.where(:type, "finding")
|> Builder.order_by(:created_at, :desc)

# Multi-field sort
query = Builder.new()
|> Builder.where(:type, "task")
|> Builder.order_by(:priority, :desc)
|> Builder.order_by(:created_at, :asc)
```

### Pagination

```elixir
# First page (50 results)
page_1 = Builder.new()
|> Builder.where(:type, "finding")
|> Builder.order_by(:created_at, :desc)
|> Builder.limit(50)

# Second page
page_2 = Builder.new()
|> Builder.where(:type, "finding")
|> Builder.order_by(:created_at, :desc)
|> Builder.limit(50)
|> Builder.skip(50)

# Third page
page_3 = Builder.new()
|> Builder.where(:type, "finding")
|> Builder.order_by(:created_at, :desc)
|> Builder.limit(50)
|> Builder.skip(100)
```

---

## Aggregation Patterns

### Count

```elixir
# Total count grouped by type
query = Builder.new()
|> Builder.where(:status, "active")
|> Builder.count()
|> Builder.group_by(:type)
```

### Statistical Aggregations

```elixir
# Average response time by agent
query = Builder.new()
|> Builder.where(:type, "metric")
|> Builder.avg(:response_time_ms)
|> Builder.group_by(:agent_id)

# Sum of scores
query = Builder.new()
|> Builder.where(:type, "score")
|> Builder.sum(:value)
|> Builder.group_by(:category)

# Min and max
query = Builder.new()
|> Builder.where(:type, "measurement")
|> Builder.min(:temperature)
|> Builder.max(:temperature)
|> Builder.group_by(:sensor_id)
```

### Multiple Aggregations

```elixir
# Full statistics per agent
query = Builder.new()
|> Builder.where(:type, "performance_metric")
|> Builder.count(:total_ops)
|> Builder.avg(:duration_ms)
|> Builder.min(:duration_ms)
|> Builder.max(:duration_ms)
|> Builder.sum(:bytes_processed)
|> Builder.group_by([:agent_id, :operation_type])
```

### Custom Aggregation Aliases

```elixir
query = Builder.new()
|> Builder.where(:type, "request")
|> Builder.aggregate(:avg, :latency_ms, :avg_latency)
|> Builder.aggregate(:max, :latency_ms, :peak_latency)
|> Builder.aggregate(:count, nil, :request_count)
|> Builder.group_by(:endpoint)
```

---

## Memory Tier Targeting

The blackboard uses a biological memory architecture with five tiers.
Target specific tiers for optimal query performance:

```elixir
# Query only hot (fastest, most recent) memory
query = Builder.new()
|> Builder.memory_tier(:hot)
|> Builder.where(:type, "active_task")

# Query hot and warm tiers
query = Builder.new()
|> Builder.memory_tier([:hot, :warm])
|> Builder.where(:type, "recent_finding")

# Query pattern memory (extracted patterns)
query = Builder.new()
|> Builder.memory_tier(:pattern)

# Query all data tiers
query = Builder.new()
|> Builder.memory_tiers([:hot, :warm, :cold])
|> Builder.where(:type, "historical_record")
```

### Tier Selection Guidelines

| Tier | Access Time | Data Age | Best For |
|------|-------------|----------|----------|
| `:hot` | <1ms | Last hour | Real-time queries, active operations |
| `:warm` | <5ms | Last 24h | Recent history, trend analysis |
| `:cold` | <50ms | Last 30d | Historical analysis, compliance |
| `:pattern` | <10ms | N/A | Pattern matching, learned behaviors |
| `:stats` | <5ms | N/A | Aggregated metrics, summaries |

---

## Temporal Queries

### Relative Time Windows

```elixir
# Last 24 hours
query = Builder.new()
|> Builder.within_hours(24)
|> Builder.where(:type, "alert")

# Last 7 days
query = Builder.new()
|> Builder.within_days(7)
|> Builder.where(:type, "finding")
```

### Absolute Time Ranges

```elixir
# Since a specific date
query = Builder.new()
|> Builder.since(~U[2025-01-01 00:00:00Z])
|> Builder.where(:type, "investigation")

# Until a specific date
query = Builder.new()
|> Builder.until(~U[2025-12-31 23:59:59Z])
|> Builder.where(:type, "report")

# Between two dates
query = Builder.new()
|> Builder.since(~U[2025-01-01 00:00:00Z])
|> Builder.until(~U[2025-06-30 23:59:59Z])
|> Builder.where(:type, "audit_log")
```

---

## Full-Text Search

```elixir
# Basic search
query = Builder.new()
|> Builder.search("entity analysis")

# Search with boost
query = Builder.new()
|> Builder.search("critical vulnerability", boost: 2.0)

# Search with minimum score
query = Builder.new()
|> Builder.search("suspicious activity")
|> Builder.min_score(0.7)

# Combined with filters
query = Builder.new()
|> Builder.search("network anomaly")
|> Builder.where(:type, "alert")
|> Builder.memory_tier(:hot)
|> Builder.within_hours(4)
|> Builder.min_score(0.5)
```

---

## Cross-App Integration

### With prismatic_agents

```elixir
# Store agent findings on the blackboard
defmodule MyAgent do
  def store_finding(blackboard, finding) do
    frame = %{
      id: "finding-#{System.unique_integer([:positive])}",
      type: "agent_finding",
      data: finding,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        agent_id: __MODULE__,
        source: "investigation"
      }
    }

    PrismaticBlackboard.put(blackboard, frame)
  end

  def query_findings(blackboard, agent_id) do
    alias PrismaticBlackboard.Query.Builder

    query = Builder.new()
    |> Builder.where(:type, "agent_finding")
    |> Builder.where(:agent_id, agent_id)
    |> Builder.memory_tier(:hot)
    |> Builder.within_hours(24)
    |> Builder.order_by(:created_at, :desc)
    |> Builder.limit(100)

    PrismaticBlackboard.query(blackboard, query)
  end
end
```

### With prismatic_osint_core

```elixir
# OSINT investigation results
defmodule OsintIntegration do
  alias PrismaticBlackboard.Query.Builder

  def store_osint_result(blackboard, entity, results) do
    frame = %{
      id: "osint-#{entity}-#{System.unique_integer([:positive])}",
      type: "osint_result",
      data: %{
        entity: entity,
        results: results,
        confidence: calculate_confidence(results)
      },
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        source: "osint_pipeline",
        entity_type: classify_entity(entity)
      }
    }

    PrismaticBlackboard.put(blackboard, frame)
  end

  def find_related_entities(blackboard, entity) do
    query = Builder.new()
    |> Builder.where(:type, "osint_result")
    |> Builder.contains(:related_entities, entity)
    |> Builder.order_by(:created_at, :desc)
    |> Builder.limit(50)

    PrismaticBlackboard.query(blackboard, query)
  end

  defp calculate_confidence(_results), do: 0.85
  defp classify_entity(_entity), do: "domain"
end
```

### With prismatic_bifurcation

```elixir
# Store bifurcation detection results
defmodule BifurcationIntegration do
  alias PrismaticBlackboard.Query.Builder

  def store_detection(blackboard, detection) do
    frame = %{
      id: "bifurcation-#{System.unique_integer([:positive])}",
      type: "bifurcation_detection",
      data: detection,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        detector: detection.detector_type,
        confidence: detection.confidence
      }
    }

    PrismaticBlackboard.put(blackboard, frame)
  end

  def query_recent_detections(blackboard, detector_type) do
    query = Builder.new()
    |> Builder.where(:type, "bifurcation_detection")
    |> Builder.where(:detector, detector_type)
    |> Builder.memory_tier([:hot, :warm])
    |> Builder.within_hours(6)
    |> Builder.order_by(:created_at, :desc)

    PrismaticBlackboard.query(blackboard, query)
  end
end
```

### With Coordination Module

```elixir
# Multi-agent investigation using coordination
defmodule CoordinatedInvestigation do
  alias PrismaticBlackboard.{Query.Builder, Coordination}

  def start_investigation(coord, blackboard, target) do
    # Share context
    :ok = Coordination.shared_context(coord, "investigation:#{target}", %{
      target: target,
      started_at: DateTime.utc_now(),
      status: "active"
    })

    # Coordinate tasks
    {:ok, task_id} = Coordination.coordinate_task(coord, :investigate, %{
      payload: %{target: target},
      agents: ["crawler", "dns-resolver", "whois-agent"]
    })

    # Query existing knowledge
    query = Builder.new()
    |> Builder.where(:type, "osint_result")
    |> Builder.contains(:entities, target)
    |> Builder.within_days(30)
    |> Builder.order_by(:created_at, :desc)

    {:ok, existing} = PrismaticBlackboard.query(blackboard, query)

    {:ok, %{task_id: task_id, existing_results: existing}}
  end
end
```

---

## Performance Tips

### 1. Target Specific Memory Tiers

The single most impactful optimization. Avoid scanning all tiers when you
know where your data is:

```elixir
# SLOW: Scans all tiers
query = Builder.new()
|> Builder.where(:type, "active_session")

# FAST: Only scans hot memory
query = Builder.new()
|> Builder.memory_tier(:hot)
|> Builder.where(:type, "active_session")
```

### 2. Use Limit for Large Result Sets

Always set a limit to avoid loading enormous result sets into memory:

```elixir
# Bad: Could return millions of frames
query = Builder.new()
|> Builder.where(:type, "log_entry")

# Good: Bounded result set
query = Builder.new()
|> Builder.where(:type, "log_entry")
|> Builder.order_by(:created_at, :desc)
|> Builder.limit(100)
```

### 3. Add Temporal Filters

Temporal filters dramatically reduce the scan space:

```elixir
# Good: Narrow time window
query = Builder.new()
|> Builder.where(:type, "metric")
|> Builder.within_hours(1)
|> Builder.memory_tier(:hot)
```

### 4. Prefer Exact Matches Over Regex

Regex is powerful but expensive. Use exact matches when possible:

```elixir
# SLOW: Regex scan
query = Builder.new()
|> Builder.regex(:domain, "^example\\.com$")

# FAST: Exact match
query = Builder.new()
|> Builder.where(:domain, "example.com")
```

### 5. Use Small IN Lists

Large IN conditions degrade performance. Break them up if needed:

```elixir
# Okay: Small list
query = Builder.new()
|> Builder.in(:status, ["active", "pending"])

# Consider splitting: Very large list
# Instead of Builder.in(:id, huge_list_of_1000_ids)
# Query in batches of 50
```

### 6. Validate Queries Before Execution

Catch errors early by validating:

```elixir
query = Builder.new()
|> Builder.where(:type, "task")

case Builder.validate(query) do
  {:ok, validated} ->
    PrismaticBlackboard.query(blackboard, validated)
  {:error, reasons} ->
    Logger.error("Invalid query: #{inspect(reasons)}")
end
```

### 7. Use Query Explain for Optimization

```elixir
alias PrismaticBlackboard.Query.Language

query = Builder.new()
|> Builder.where(:type, "investigation")
|> Builder.where(:status, "active")

{:ok, explanation} = Language.explain(query)
IO.inspect(explanation.estimated_cost)
IO.inspect(explanation.performance_hints)
```

---

## Advanced Patterns

### Query Compilation and Reuse

Compile frequently-used queries once and reuse:

```elixir
# Compile once
{:ok, compiled_query} = Builder.new()
|> Builder.where(:type, "metric")
|> Builder.memory_tier(:hot)
|> Builder.within_hours(1)
|> Builder.compile()

# Reuse many times
{:ok, results_1} = PrismaticBlackboard.query(blackboard, compiled_query)
{:ok, results_2} = PrismaticBlackboard.query(blackboard, compiled_query)
```

### Bang Compilation

For scripts and IEx sessions where you want to fail fast:

```elixir
query = Builder.new()
|> Builder.where(:type, "task")
|> Builder.compile!()
```

### Query String Representation

Get a human-readable representation of a query for logging:

```elixir
query = Builder.new()
|> Builder.where(:type, "task")
|> Builder.where(:status, "active")
|> Builder.order_by(:created_at, :desc)
|> Builder.limit(50)

IO.puts(Builder.to_string(query))
# Output: WHERE type = "task" AND status = "active" ORDER BY created_at DESC LIMIT 50
```

### JSON/MongoDB-Style Queries

Parse MongoDB-style JSON queries:

```elixir
alias PrismaticBlackboard.Query.Language

json_query = ~s({"type": "investigation", "priority": {"$gte": "high"}})
{:ok, parsed} = Language.parse(json_query)
{:ok, results} = Language.execute(blackboard, parsed)
```

### Conditional Query Building

Build queries dynamically based on input:

```elixir
def build_search_query(params) do
  query = Builder.new()

  query = if params[:type], do: Builder.where(query, :type, params[:type]), else: query
  query = if params[:status], do: Builder.where(query, :status, params[:status]), else: query
  query = if params[:since], do: Builder.since(query, params[:since]), else: query
  query = if params[:search], do: Builder.search(query, params[:search]), else: query

  query
  |> Builder.order_by(:created_at, :desc)
  |> Builder.limit(params[:limit] || 50)
end
```

---

## Quick Reference

| Operation | Method | Example |
|-----------|--------|---------|
| Equals | `where/3` | `Builder.where(q, :type, "task")` |
| Not equals | `ne/3` | `Builder.ne(q, :status, "deleted")` |
| Greater than | `gt/3` | `Builder.gt(q, :score, 80)` |
| Greater or equal | `gte/3` | `Builder.gte(q, :score, 90)` |
| Less than | `lt/3` | `Builder.lt(q, :price, 100)` |
| Less or equal | `lte/3` | `Builder.lte(q, :price, 50)` |
| In list | `in/3` | `Builder.in(q, :tag, ["a", "b"])` |
| Not in list | `nin/3` | `Builder.nin(q, :status, ["x"])` |
| Regex | `regex/3` | `Builder.regex(q, :name, "^A")` |
| Exists | `exists/2` | `Builder.exists(q, :field)` |
| Size | `size/3` | `Builder.size(q, :tags, 3)` |
| Contains | `contains/3` | `Builder.contains(q, :tags, "x")` |
| AND | `and_where/2` | `Builder.and_where(q, [...])` |
| OR | `or_where/2` | `Builder.or_where(q, [...])` |
| NOT | `not_where/2` | `Builder.not_where(q, [...])` |
| Memory tier | `memory_tier/2` | `Builder.memory_tier(q, :hot)` |
| Within hours | `within_hours/2` | `Builder.within_hours(q, 24)` |
| Within days | `within_days/2` | `Builder.within_days(q, 7)` |
| Since | `since/2` | `Builder.since(q, datetime)` |
| Until | `until/2` | `Builder.until(q, datetime)` |
| Order by | `order_by/3` | `Builder.order_by(q, :f, :desc)` |
| Limit | `limit/2` | `Builder.limit(q, 100)` |
| Skip | `skip/2` | `Builder.skip(q, 50)` |
| Search | `search/3` | `Builder.search(q, "text")` |
| Count | `count/1` | `Builder.count(q)` |
| Average | `avg/2` | `Builder.avg(q, :field)` |
| Sum | `sum/2` | `Builder.sum(q, :field)` |
| Min | `min/2` | `Builder.min(q, :field)` |
| Max | `max/2` | `Builder.max(q, :field)` |
| Group by | `group_by/2` | `Builder.group_by(q, :field)` |
| Validate | `validate/1` | `Builder.validate(q)` |
| Compile | `compile/1` | `Builder.compile(q)` |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
