# Agent System Query Cookbook

## Overview

This cookbook provides optimized SQL queries and Ecto query examples for common agent system
operations.

## Table of Contents

1. [Agent Registry Queries](#agent-registry-queries)
1. [Performance Metrics Queries](#performance-metrics-queries)
1. [Health Monitoring Queries](#health-monitoring-queries)
1. [Execution Tracking Queries](#execution-tracking-queries)
1. [Coordination Queries](#coordination-queries)
1. [Analytics and Reporting](#analytics-and-reporting)

## Agent Registry Queries

### Find Agent by Key

```elixir
# Ecto
alias Prismatic.Agents.Schema.AgentRegistry
alias Prismatic.Repo

Repo.get_by(AgentRegistry, agent_key: "prismatic_supreme_commander")
```

```sql
-- Raw SQL
SELECT * FROM agent_registry
WHERE agent_key = 'prismatic_supreme_commander';
```

### List All Active Agents by Type

```elixir
# Ecto
from(a in AgentRegistry,
  where: a.type == :domain_specialist,
  where: a.status == :active,
  order_by: [asc: a.name]
)
|> Repo.all()
```

```sql
-- Raw SQL
SELECT * FROM agent_registry
WHERE type = 'domain_specialist'
  AND status = 'active'
ORDER BY name;
```

### Search Agents by Name (Fuzzy)

```elixir
# Ecto
search_term = "%storage%"

from(a in AgentRegistry,
  where: ilike(a.name, ^search_term) or ilike(a.agent_key, ^search_term)
)
|> Repo.all()
```

```sql
-- Raw SQL (uses trigram index)
SELECT * FROM agent_registry
WHERE name ILIKE '%storage%'
   OR agent_key ILIKE '%storage%';

-- With similarity ranking
SELECT *,
  similarity(name, 'storage') AS name_sim,
  similarity(agent_key, 'storage') AS key_sim
FROM agent_registry
WHERE name % 'storage' OR agent_key % 'storage'
ORDER BY GREATEST(name_sim, key_sim) DESC;
```

### Get Agent Hierarchy

```elixir
# Ecto - Get all children of an agent
defmodule Prismatic.Agents.Queries do
  import Ecto.Query

  def get_agent_hierarchy(agent_id) do
    # Recursive CTE for full hierarchy
    initial_query =
      from a in AgentRegistry,
        where: a.id == ^agent_id,
        select: %{
          id: a.id,
          agent_key: a.agent_key,
          name: a.name,
          parent_agent_id: a.parent_agent_id,
          hierarchy_level: a.hierarchy_level,
          path: fragment("ARRAY[?]", a.id)
        }

    recursive_query =
      from a in AgentRegistry,
        join: h in "agent_hierarchy",
        on: a.parent_agent_id == h.id,
        select: %{
          id: a.id,
          agent_key: a.agent_key,
          name: a.name,
          parent_agent_id: a.parent_agent_id,
          hierarchy_level: a.hierarchy_level,
          path: fragment("? || ?", h.path, a.id)
        }

    Repo.all(
      initial_query
      |> union_all(^recursive_query)
      |> recursive_ctes(true)
      |> with_cte("agent_hierarchy", as: ^initial_query)
    )
  end
end
```

```sql
-- Raw SQL - Recursive CTE
WITH RECURSIVE agent_hierarchy AS (
  -- Base case: start with specific agent
  SELECT
    id,
    agent_key,
    name,
    parent_agent_id,
    hierarchy_level,
    ARRAY[id] AS path,
    0 AS depth
  FROM agent_registry
  WHERE agent_key = 'prismatic_supreme_commander'

  UNION ALL

  -- Recursive case: get children
  SELECT
    ar.id,
    ar.agent_key,
    ar.name,
    ar.parent_agent_id,
    ar.hierarchy_level,
    ah.path || ar.id,
    ah.depth + 1
  FROM agent_registry ar
  JOIN agent_hierarchy ah ON ar.parent_agent_id = ah.id
  WHERE ah.depth < 10  -- Prevent infinite loops
)
SELECT * FROM agent_hierarchy
ORDER BY path;
```

### Find Agents with Specific Capabilities

```elixir
# Ecto
from(a in AgentRegistry,
  where: fragment("? @> ?::jsonb", a.capabilities, ~s({"search": true})),
  where: a.status == :active
)
|> Repo.all()
```

```sql
-- Raw SQL (uses GIN index)
SELECT * FROM agent_registry
WHERE capabilities @> '{"search": true}'::jsonb
  AND status = 'active';

-- Multiple capability check
SELECT * FROM agent_registry
WHERE capabilities ?& ARRAY['search', 'analytics']
  AND status = 'active';
```

### Top Performing Agents by Success Rate

```elixir
# Ecto
from(a in AgentRegistry,
  where: a.total_executions > 10,
  select: %{
    agent_key: a.agent_key,
    name: a.name,
    total_executions: a.total_executions,
    success_rate: fragment(
      "CAST(? AS FLOAT) / NULLIF(?, 0)",
      a.successful_executions,
      a.total_executions
    )
  },
  order_by: [desc: fragment("CAST(? AS FLOAT) / NULLIF(?, 0)",
                            a.successful_executions, a.total_executions)],
  limit: 10
)
|> Repo.all()
```

```sql
-- Raw SQL
SELECT
  agent_key,
  name,
  total_executions,
  CAST(successful_executions AS FLOAT) / NULLIF(total_executions, 0) AS success_rate
FROM agent_registry
WHERE total_executions > 10
ORDER BY success_rate DESC
LIMIT 10;
```

## Performance Metrics Queries

### Latest Metrics for Agent

```elixir
# Ecto
alias Prismatic.Agents.Schema.AgentMetric

from(m in AgentMetric,
  where: m.agent_id == ^agent_id,
  where: m.metric_type == "execution_time",
  order_by: [desc: m.time],
  limit: 100
)
|> Repo.all()
```

```sql
-- Raw SQL
SELECT * FROM agent_metrics
WHERE agent_id = 'uuid-here'
  AND metric_type = 'execution_time'
ORDER BY time DESC
LIMIT 100;
```

### Hourly Averages (Last 24 Hours)

```elixir
# Ecto - Uses continuous aggregate
from(m in "agent_metrics_hourly",
  where: m.agent_id == ^agent_id,
  where: m.metric_type == "execution_time",
  where: m.hour > ago(24, "hour"),
  select: %{
    hour: m.hour,
    avg_value: m.avg_value,
    p50_value: m.p50_value,
    p95_value: m.p95_value,
    p99_value: m.p99_value,
    sample_count: m.sample_count
  },
  order_by: [asc: m.hour]
)
|> Repo.all()
```

```sql
-- Raw SQL (uses continuous aggregate)
SELECT
  hour,
  avg_value,
  p50_value,
  p95_value,
  p99_value,
  sample_count
FROM agent_metrics_hourly
WHERE agent_id = 'uuid-here'
  AND metric_type = 'execution_time'
  AND hour > NOW() - INTERVAL '24 hours'
ORDER BY hour;
```

### Real-Time Bucketing (5-Minute Intervals)

```elixir
# Ecto
from(m in AgentMetric,
  where: m.agent_id == ^agent_id,
  where: m.metric_type == "execution_time",
  where: m.time > ago(1, "hour"),
  group_by: fragment("time_bucket('5 minutes', ?)", m.time),
  select: %{
    bucket: fragment("time_bucket('5 minutes', ?)", m.time),
    avg_value: avg(m.value),
    min_value: min(m.value),
    max_value: max(m.value),
    p95: fragment("PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY ?)", m.value),
    count: sum(m.count)
  },
  order_by: [asc: fragment("time_bucket('5 minutes', ?)", m.time)]
)
|> Repo.all()
```

```sql
-- Raw SQL (TimescaleDB time_bucket)
SELECT
  time_bucket('5 minutes', time) AS bucket,
  AVG(value) AS avg_value,
  MIN(value) AS min_value,
  MAX(value) AS max_value,
  PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY value) AS p95,
  SUM(count) AS total_count
FROM agent_metrics
WHERE agent_id = 'uuid-here'
  AND metric_type = 'execution_time'
  AND time > NOW() - INTERVAL '1 hour'
GROUP BY bucket
ORDER BY bucket;
```

### Compare Agents Performance

```elixir
# Ecto
agent_ids = ["uuid-1", "uuid-2", "uuid-3"]
metric_type = "execution_time"
start_time = DateTime.add(DateTime.utc_now(), -24, :hour)
end_time = DateTime.utc_now()

from(m in AgentMetric,
  join: a in AgentRegistry, on: m.agent_id == a.id,
  where: m.agent_id in ^agent_ids,
  where: m.metric_type == ^metric_type,
  where: m.time >= ^start_time and m.time <= ^end_time,
  group_by: [m.agent_id, a.agent_key, a.name],
  select: %{
    agent_id: m.agent_id,
    agent_key: a.agent_key,
    name: a.name,
    avg_value: avg(m.value),
    min_value: min(m.value),
    max_value: max(m.value),
    p50: fragment("PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY ?)", m.value),
    p95: fragment("PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY ?)", m.value),
    count: sum(m.count)
  },
  order_by: [asc: avg(m.value)]
)
|> Repo.all()
```

```sql
-- Raw SQL
SELECT
  m.agent_id,
  ar.agent_key,
  ar.name,
  AVG(m.value) AS avg_value,
  MIN(m.value) AS min_value,
  MAX(m.value) AS max_value,
  PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY m.value) AS p50,
  PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY m.value) AS p95,
  SUM(m.count) AS total_count
FROM agent_metrics m
JOIN agent_registry ar ON m.agent_id = ar.id
WHERE m.agent_id IN ('uuid-1', 'uuid-2', 'uuid-3')
  AND m.metric_type = 'execution_time'
  AND m.time BETWEEN '2025-09-30 00:00:00' AND '2025-10-01 00:00:00'
GROUP BY m.agent_id, ar.agent_key, ar.name
ORDER BY avg_value;
```

## Health Monitoring Queries

### Current Health Status (All Agents)

```sql
-- Uses materialized view
SELECT * FROM agent_health_status
ORDER BY
  CASE health_status
    WHEN 'critical' THEN 1
    WHEN 'unhealthy' THEN 2
    WHEN 'degraded' THEN 3
    WHEN 'healthy' THEN 4
  END,
  health_score;
```

### Health Trend Over Time

```sql
-- Last 7 days, hourly buckets
SELECT
  time_bucket('1 hour', time) AS hour,
  AVG(health_score) AS avg_health,
  MIN(health_score) AS min_health,
  MAX(health_score) AS max_health,
  AVG(success_rate) AS avg_success_rate,
  AVG(error_rate) AS avg_error_rate
FROM agent_health_snapshots
WHERE agent_id = 'uuid-here'
  AND time > NOW() - INTERVAL '7 days'
GROUP BY hour
ORDER BY hour;
```

### Agents with Declining Health

```sql
-- Compare current vs. 24h ago
WITH current_health AS (
  SELECT DISTINCT ON (agent_id)
    agent_id,
    health_score AS current_score,
    time
  FROM agent_health_snapshots
  WHERE time > NOW() - INTERVAL '1 hour'
  ORDER BY agent_id, time DESC
),
previous_health AS (
  SELECT DISTINCT ON (agent_id)
    agent_id,
    health_score AS previous_score,
    time
  FROM agent_health_snapshots
  WHERE time BETWEEN NOW() - INTERVAL '25 hours' AND NOW() - INTERVAL '23 hours'
  ORDER BY agent_id, time DESC
)
SELECT
  ar.agent_key,
  ar.name,
  ch.current_score,
  ph.previous_score,
  ch.current_score - ph.previous_score AS score_change
FROM current_health ch
JOIN previous_health ph ON ch.agent_id = ph.agent_id
JOIN agent_registry ar ON ch.agent_id = ar.id
WHERE ch.current_score < ph.previous_score
ORDER BY score_change;
```

### Identify Unhealthy Agents with Context

```sql
SELECT
  ar.agent_key,
  ar.name,
  ar.type,
  ar.status,
  ahs.health_score,
  ahs.success_rate,
  ahs.error_rate,
  ahs.avg_response_time_ms,
  ae.recent_errors
FROM agent_registry ar
JOIN LATERAL (
  SELECT DISTINCT ON (agent_id)
    agent_id,
    health_score,
    success_rate,
    error_rate,
    avg_response_time_ms
  FROM agent_health_snapshots
  WHERE agent_id = ar.id
  ORDER BY agent_id, time DESC
) ahs ON true
LEFT JOIN LATERAL (
  SELECT jsonb_agg(
    jsonb_build_object(
      'error', error_message,
      'time', started_at
    )
  ) AS recent_errors
  FROM (
    SELECT error_message, started_at
    FROM agent_executions
    WHERE agent_id = ar.id
      AND status = 'failed'
      AND started_at > NOW() - INTERVAL '1 hour'
    ORDER BY started_at DESC
    LIMIT 5
  ) recent
) ae ON true
WHERE ahs.health_score < 0.7
ORDER BY ahs.health_score;
```

## Execution Tracking Queries

### Currently Running Executions

```elixir
# Ecto
alias Prismatic.Agents.Schema.AgentExecution

from(e in AgentExecution,
  join: a in AgentRegistry, on: e.agent_id == a.id,
  where: e.status == "running",
  select: %{
    agent_key: a.agent_key,
    agent_name: a.name,
    task_type: e.task_type,
    started_at: e.started_at,
    elapsed_ms: fragment("EXTRACT(EPOCH FROM (NOW() - ?)) * 1000", e.started_at)
  },
  order_by: [asc: e.started_at]
)
|> Repo.all()
```

```sql
-- Raw SQL
SELECT
  ar.agent_key,
  ar.name AS agent_name,
  ae.task_type,
  ae.started_at,
  EXTRACT(EPOCH FROM (NOW() - ae.started_at)) * 1000 AS elapsed_ms
FROM agent_executions ae
JOIN agent_registry ar ON ae.agent_id = ar.id
WHERE ae.status = 'running'
ORDER BY ae.started_at;
```

### Failed Executions with Error Analysis

```sql
-- Last 24 hours
SELECT
  ar.agent_key,
  ar.name,
  ae.task_type,
  COUNT(*) AS failure_count,
  jsonb_agg(
    jsonb_build_object(
      'error', ae.error_message,
      'time', ae.started_at,
      'duration_ms', ae.duration_ms
    ) ORDER BY ae.started_at DESC
  ) FILTER (WHERE ae.error_message IS NOT NULL) AS errors
FROM agent_executions ae
JOIN agent_registry ar ON ae.agent_id = ar.id
WHERE ae.status = 'failed'
  AND ae.started_at > NOW() - INTERVAL '24 hours'
GROUP BY ar.id, ar.agent_key, ar.name, ae.task_type
ORDER BY failure_count DESC;
```

### Execution Performance by Task Type

```sql
SELECT
  task_type,
  COUNT(*) AS total_executions,
  COUNT(*) FILTER (WHERE status = 'completed') AS successful,
  COUNT(*) FILTER (WHERE status = 'failed') AS failed,
  AVG(duration_ms) AS avg_duration_ms,
  PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY duration_ms) AS p50_duration_ms,
  PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY duration_ms) AS p95_duration_ms,
  PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY duration_ms) AS p99_duration_ms,
  MAX(duration_ms) AS max_duration_ms
FROM agent_executions
WHERE started_at > NOW() - INTERVAL '24 hours'
  AND status IN ('completed', 'failed')
GROUP BY task_type
ORDER BY total_executions DESC;
```

### Slowest Executions

```sql
-- Top 20 slowest executions in last 24 hours
SELECT
  ar.agent_key,
  ar.name,
  ae.task_type,
  ae.duration_ms,
  ae.started_at,
  ae.completed_at,
  ae.status
FROM agent_executions ae
JOIN agent_registry ar ON ae.agent_id = ar.id
WHERE ae.started_at > NOW() - INTERVAL '24 hours'
  AND ae.duration_ms IS NOT NULL
ORDER BY ae.duration_ms DESC
LIMIT 20;
```

### Coordinated Execution Tracking

```sql
-- All executions part of a coordinated operation
SELECT
  ae.execution_id,
  ar.agent_key,
  ae.task_type,
  ae.status,
  ae.started_at,
  ae.completed_at,
  ae.duration_ms,
  ae.error_message
FROM agent_executions ae
JOIN agent_registry ar ON ae.agent_id = ar.id
WHERE ae.execution_id = 'coordination-uuid-here'
ORDER BY ae.started_at;

-- Summary of coordinated execution
SELECT
  execution_id,
  COUNT(*) AS total_agents,
  COUNT(*) FILTER (WHERE status = 'completed') AS completed,
  COUNT(*) FILTER (WHERE status = 'failed') AS failed,
  COUNT(*) FILTER (WHERE status = 'running') AS running,
  MIN(started_at) AS coordination_started,
  MAX(completed_at) AS coordination_completed,
  EXTRACT(EPOCH FROM (MAX(completed_at) - MIN(started_at))) * 1000 AS total_duration_ms
FROM agent_executions
WHERE execution_id = 'coordination-uuid-here'
GROUP BY execution_id;
```

## Coordination Queries

### Active Coordinations

```sql
SELECT
  acs.coordination_id,
  ar.agent_key AS coordinator,
  acs.objective,
  acs.strategy,
  acs.status,
  acs.total_steps,
  acs.completed_steps,
  acs.failed_steps,
  CAST(acs.completed_steps AS FLOAT) / NULLIF(acs.total_steps, 0) AS progress_ratio,
  acs.started_at,
  EXTRACT(EPOCH FROM (NOW() - acs.started_at)) * 1000 AS elapsed_ms
FROM agent_coordination_state acs
JOIN agent_registry ar ON acs.coordinator_agent_id = ar.id
WHERE acs.status IN ('planning', 'executing')
ORDER BY acs.started_at;
```

### Coordination Success Rates by Strategy

```sql
SELECT
  strategy,
  COUNT(*) AS total_coordinations,
  COUNT(*) FILTER (WHERE status = 'completed') AS successful,
  COUNT(*) FILTER (WHERE status = 'failed') AS failed,
  CAST(COUNT(*) FILTER (WHERE status = 'completed') AS FLOAT) /
    NULLIF(COUNT(*), 0) AS success_rate,
  AVG(EXTRACT(EPOCH FROM (completed_at - started_at)) * 1000) AS avg_duration_ms
FROM agent_coordination_state
WHERE started_at > NOW() - INTERVAL '7 days'
  AND status IN ('completed', 'failed')
GROUP BY strategy
ORDER BY total_coordinations DESC;
```

## Analytics and Reporting

### Daily Agent Activity Report

```sql
SELECT
  DATE(ae.started_at) AS activity_date,
  ar.agent_key,
  ar.name,
  ar.type,
  COUNT(*) AS total_executions,
  COUNT(*) FILTER (WHERE ae.status = 'completed') AS successful,
  COUNT(*) FILTER (WHERE ae.status = 'failed') AS failed,
  AVG(ae.duration_ms) AS avg_duration_ms,
  SUM(ae.duration_ms) AS total_duration_ms
FROM agent_executions ae
JOIN agent_registry ar ON ae.agent_id = ar.id
WHERE ae.started_at > NOW() - INTERVAL '7 days'
GROUP BY activity_date, ar.id, ar.agent_key, ar.name, ar.type
ORDER BY activity_date DESC, total_executions DESC;
```

### Agent Utilization Matrix

```sql
-- Show which agents are busiest by hour of day
SELECT
  ar.agent_key,
  EXTRACT(HOUR FROM ae.started_at) AS hour_of_day,
  COUNT(*) AS execution_count,
  AVG(ae.duration_ms) AS avg_duration_ms
FROM agent_executions ae
JOIN agent_registry ar ON ae.agent_id = ar.id
WHERE ae.started_at > NOW() - INTERVAL '7 days'
GROUP BY ar.agent_key, hour_of_day
ORDER BY ar.agent_key, hour_of_day;
```

### System-Wide Performance Dashboard

```sql
-- Combined view for dashboard
WITH agent_stats AS (
  SELECT
    COUNT(*) AS total_agents,
    COUNT(*) FILTER (WHERE status = 'active') AS active_agents,
    COUNT(*) FILTER (WHERE status = 'busy') AS busy_agents,
    COUNT(*) FILTER (WHERE status = 'failed') AS failed_agents
  FROM agent_registry
),
execution_stats AS (
  SELECT
    COUNT(*) AS total_executions_24h,
    COUNT(*) FILTER (WHERE status = 'running') AS running_executions,
    COUNT(*) FILTER (WHERE status = 'completed') AS completed_24h,
    COUNT(*) FILTER (WHERE status = 'failed') AS failed_24h,
    AVG(duration_ms) AS avg_duration_ms,
    PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY duration_ms) AS p95_duration_ms
  FROM agent_executions
  WHERE started_at > NOW() - INTERVAL '24 hours'
),
health_stats AS (
  SELECT
    COUNT(*) AS total_monitored,
    COUNT(*) FILTER (WHERE health_score >= 0.9) AS healthy,
    COUNT(*) FILTER (WHERE health_score BETWEEN 0.7 AND 0.9) AS degraded,
    COUNT(*) FILTER (WHERE health_score < 0.7) AS unhealthy,
    AVG(health_score) AS avg_health_score
  FROM agent_health_status
)
SELECT
  jsonb_build_object(
    'agents', to_jsonb(agent_stats.*),
    'executions', to_jsonb(execution_stats.*),
    'health', to_jsonb(health_stats.*)
  ) AS dashboard_data
FROM agent_stats, execution_stats, health_stats;
```

## Performance Tips

### Use Prepared Statements

```elixir
# Ecto automatically uses prepared statements
defmodule Prismatic.Agents.Queries do
  def get_agent_metrics(agent_id, metric_type, hours_back) do
    from(m in AgentMetric,
      where: m.agent_id == ^agent_id,
      where: m.metric_type == ^metric_type,
      where: m.time > ago(^hours_back, "hour")
    )
    |> Repo.all()
  end
end
```

### Leverage Indexes

```sql
-- Good: Uses index
SELECT * FROM agent_registry WHERE agent_key = 'key123';

-- Good: Uses composite index
SELECT * FROM agent_registry
WHERE type = 'domain_specialist' AND status = 'active';

-- Bad: Full table scan
SELECT * FROM agent_registry
WHERE UPPER(name) = 'STORAGE SPECIALIST';

-- Good: Uses trigram index
SELECT * FROM agent_registry
WHERE name ILIKE '%storage%';
```

### Use EXPLAIN ANALYZE

```sql
EXPLAIN ANALYZE
SELECT * FROM agent_metrics
WHERE agent_id = 'uuid-here'
  AND time > NOW() - INTERVAL '1 hour';

-- Look for:
-- - Seq Scan (bad) vs Index Scan (good)
-- - Bitmap Heap Scan (okay for moderate selectivity)
-- - Actual time vs Estimated time
```

### Batch Operations

```elixir
# Bad: N+1 queries
Enum.each(agent_ids, fn id ->
  Repo.get(AgentRegistry, id)
end)

# Good: Single query
Repo.all(from a in AgentRegistry, where: a.id in ^agent_ids)

# Good: Batch insert
Repo.insert_all(AgentMetric, metrics_batch)
```

## Summary

This cookbook provides production-ready queries optimized for:

- Fast lookups using appropriate indexes
- Efficient aggregations using TimescaleDB features
- Complex analytics with CTEs and window functions
- Real-time monitoring with materialized views

Always use `EXPLAIN ANALYZE` to verify query performance and monitor with application metrics.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
