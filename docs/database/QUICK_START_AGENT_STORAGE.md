# Quick Start: Agent Storage System

## 5-Minute Setup Guide

### Prerequisites

```bash
# Ensure database is running
psql -d prismatic_dev -c "SELECT version();"

# Verify TimescaleDB extension
psql -d prismatic_dev -c "SELECT * FROM pg_extension WHERE extname = 'timescaledb';"
```

### Run Migrations

```bash
cd apps/prismatic
mix ecto.migrate
```

### Verify Installation

```bash
# Check tables
psql -d prismatic_dev -c "\dt agent*"

# Check hypertables
psql -d prismatic_dev -c "SELECT hypertable_name FROM timescaledb_information.hypertables WHERE hypertable_name LIKE 'agent%';"

# Check views
psql -d prismatic_dev -c "\dv agent*"
```

## Common Operations

### 1. Register an Agent

```elixir
alias Prismatic.Agents.Schema.AgentRegistry
alias Prismatic.Repo

agent = %AgentRegistry{
  agent_key: "storage_specialist",
  name: "Storage Domain Specialist",
  type: :domain_specialist,
  specialization_domain: "storage",
  capabilities: %{
    "ets" => true,
    "ecto" => true,
    "meilisearch" => true
  },
  configuration: %{
    "max_concurrent_tasks" => 10,
    "timeout_ms" => 30000
  }
}

{:ok, registered_agent} = Repo.insert(agent)
```

### 2. Track Agent Execution

```elixir
alias Prismatic.Agents.Schema.AgentExecution

# Start execution
execution_changeset = AgentExecution.start_changeset(%{
  agent_id: registered_agent.id,
  task_type: "data_migration",
  input_params: %{
    source: "ets",
    target: "ecto",
    batch_size: 1000
  }
})

{:ok, execution} = Repo.insert(execution_changeset)

# Complete execution
completed = AgentExecution.complete_changeset(execution, %{
  output_result: %{
    records_migrated: 5000,
    duration_ms: 1250
  }
})

{:ok, _} = Repo.update(completed)
```

### 3. Record Performance Metrics

```elixir
alias Prismatic.Agents.Schema.AgentMetric

# Single metric
metric = %AgentMetric{
  time: DateTime.utc_now(),
  agent_id: registered_agent.id,
  metric_type: "execution_time",
  value: 1250.5,
  task_type: "data_migration",
  status: "completed",
  tags: %{"priority" => "high"}
}

Repo.insert(metric)

# Batch metrics
metrics = [
  %{time: DateTime.utc_now(), agent_id: agent_id, metric_type: "cpu_usage", value: 45.2},
  %{time: DateTime.utc_now(), agent_id: agent_id, metric_type: "memory_usage", value: 128.5},
  %{time: DateTime.utc_now(), agent_id: agent_id, metric_type: "error_count", value: 0.0}
]

Repo.insert_all(AgentMetric, metrics)
```

### 4. Query Agent Performance

```elixir
import Ecto.Query

# Get recent executions
recent_executions =
  from(e in AgentExecution,
    where: e.agent_id == ^agent_id,
    where: e.started_at > ago(24, "hour"),
    order_by: [desc: e.started_at],
    limit: 100
  )
  |> Repo.all()

# Get hourly performance (uses continuous aggregate)
hourly_stats =
  from(m in "agent_metrics_hourly",
    where: m.agent_id == ^agent_id,
    where: m.metric_type == "execution_time",
    where: m.hour > ago(24, "hour"),
    select: %{
      hour: m.hour,
      avg: m.avg_value,
      p95: m.p95_value
    },
    order_by: [asc: m.hour]
  )
  |> Repo.all()
```

### 5. Monitor Agent Health

```elixir
# Get current health status (uses view)
health_status =
  from(h in "agent_health_status",
    where: h.agent_id == ^agent_id,
    select: %{
      health_score: h.health_score,
      health_status: h.health_status,
      success_rate: h.success_rate,
      avg_response_time_ms: h.avg_response_time_ms
    }
  )
  |> Repo.one()

# Get all unhealthy agents
unhealthy_agents =
  from(h in "agent_health_status",
    where: h.health_status in ["unhealthy", "critical"],
    order_by: [asc: h.health_score]
  )
  |> Repo.all()
```

## Quick Queries

### SQL One-Liners

```bash
# Count total agents
psql -d prismatic_dev -c "SELECT COUNT(*) FROM agent_registry;"

# Active agents
psql -d prismatic_dev -c "SELECT agent_key, name FROM agent_registry WHERE status = 'active';"

# Running executions
psql -d prismatic_dev -c "SELECT COUNT(*) FROM agent_executions WHERE status = 'running';"

# Latest health scores
psql -d prismatic_dev -c "SELECT * FROM agent_health_status ORDER BY health_score LIMIT 10;"

# Failed executions (last hour)
psql -d prismatic_dev -c "SELECT COUNT(*) FROM agent_executions WHERE status = 'failed' AND started_at > NOW() - INTERVAL '1 hour';"
```

## Common Patterns

### Pattern: Agent with Relationships

```elixir
# Create parent agent
{:ok, supreme} = Repo.insert(%AgentRegistry{
  agent_key: "prismatic_supreme_commander",
  name: "Prismatic Supreme Commander",
  type: :supreme_coordinator,
  hierarchy_level: 0
})

# Create child agent
{:ok, specialist} = Repo.insert(%AgentRegistry{
  agent_key: "storage_specialist",
  name: "Storage Specialist",
  type: :domain_specialist,
  parent_agent_id: supreme.id,
  hierarchy_level: 1,
  specialization_domain: "storage"
})

# Create relationship
alias Prismatic.Agents.Schema.AgentRelationship

{:ok, _relationship} = Repo.insert(%AgentRelationship{
  source_agent_id: supreme.id,
  target_agent_id: specialist.id,
  relationship_type: "supervises",
  metadata: %{"established_at" => DateTime.utc_now()}
})
```

### Pattern: Coordinated Multi-Agent Operation

```elixir
alias Prismatic.Agents.Schema.AgentCoordinationState

# Start coordination
{:ok, coordination} = Repo.insert(%AgentCoordinationState{
  coordinator_agent_id: supreme.id,
  objective: "Migrate 1M records from ETS to Ecto",
  strategy: "parallel",
  status: "planning",
  agent_assignments: [
    %{
      "agent_id" => agent1_id,
      "role" => "extractor",
      "status" => "assigned"
    },
    %{
      "agent_id" => agent2_id,
      "role" => "transformer",
      "status" => "assigned"
    },
    %{
      "agent_id" => agent3_id,
      "role" => "loader",
      "status" => "assigned"
    }
  ],
  total_steps: 100
})

# Start execution
updated = AgentCoordinationState.start_execution_changeset(coordination)
{:ok, executing} = Repo.update(updated)

# Update progress
progress = AgentCoordinationState.progress_changeset(executing, 50, 2)
{:ok, _} = Repo.update(progress)

# Complete
completed = AgentCoordinationState.complete_changeset(executing, %{
  total_records: 1_000_000,
  success_count: 998_000,
  error_count: 2_000
})
{:ok, _} = Repo.update(completed)
```

### Pattern: Time-Series Analysis

```elixir
# Compare agent performance over time
defmodule AgentAnalytics do
  import Ecto.Query
  alias Prismatic.Repo

  def performance_trend(agent_id, hours_back \\ 24) do
    from(m in "agent_metrics_hourly",
      where: m.agent_id == ^agent_id,
      where: m.metric_type == "execution_time",
      where: m.hour > ago(^hours_back, "hour"),
      select: %{
        hour: m.hour,
        avg_ms: m.avg_value,
        p50_ms: m.p50_value,
        p95_ms: m.p95_value,
        p99_ms: m.p99_value,
        sample_count: m.sample_count
      },
      order_by: [asc: m.hour]
    )
    |> Repo.all()
  end

  def compare_agents(agent_ids, metric_type, hours_back \\ 24) do
    from(m in AgentMetric,
      join: a in AgentRegistry, on: m.agent_id == a.id,
      where: m.agent_id in ^agent_ids,
      where: m.metric_type == ^metric_type,
      where: m.time > ago(^hours_back, "hour"),
      group_by: [m.agent_id, a.agent_key, a.name],
      select: %{
        agent_id: m.agent_id,
        agent_key: a.agent_key,
        name: a.name,
        avg_value: avg(m.value),
        p95_value: fragment("PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY ?)", m.value),
        count: sum(m.count)
      },
      order_by: [asc: avg(m.value)]
    )
    |> Repo.all()
  end
end
```

## Troubleshooting

### Issue: Slow Queries

```sql
-- Check query plan
EXPLAIN ANALYZE
SELECT * FROM agent_metrics
WHERE agent_id = 'uuid-here'
  AND time > NOW() - INTERVAL '1 hour';

-- Verify indexes are being used
SELECT schemaname, tablename, indexname, idx_scan
FROM pg_stat_user_indexes
WHERE tablename LIKE 'agent%'
ORDER BY idx_scan DESC;
```

### Issue: Missing Metrics

```sql
-- Check continuous aggregate refresh
SELECT view_name, last_run_success_time
FROM timescaledb_information.continuous_aggregate_stats;

-- Manually refresh if needed
CALL refresh_continuous_aggregate('agent_metrics_hourly', NULL, NULL);
```

### Issue: Storage Growing Too Fast

```sql
-- Check compression status
SELECT hypertable_name, chunk_name, compression_status
FROM timescaledb_information.chunks
WHERE hypertable_name = 'agent_metrics';

-- Check retention policy
SELECT hypertable, drop_after
FROM timescaledb_information.policy;

-- Manually compress old chunks
SELECT compress_chunk(i)
FROM show_chunks('agent_metrics', older_than => INTERVAL '7 days') i;
```

## Performance Tips

1. **Use Continuous Aggregates** for dashboard queries
2. **Batch metric inserts** instead of individual inserts
3. **Query recent data** from uncompressed chunks
4. **Use prepared statements** for repeated queries
5. **Leverage indexes** - check with EXPLAIN ANALYZE

## Next Steps

1. **Read full documentation**:
   - `/Users/korczis/dev/prismatic-platform/docs/architecture/agent-storage-architecture.md`
   - `/Users/korczis/dev/prismatic-platform/docs/database/agent-queries-cookbook.md`

2. **Explore schemas**:
   - `/Users/korczis/dev/prismatic-platform/apps/prismatic/lib/prismatic/agents/schema/`

3. **Check migrations**:
   - `/Users/korczis/dev/prismatic-platform/apps/prismatic/priv/repo/migrations/`

## Support

For issues or questions:
1. Check EXPLAIN ANALYZE output
2. Review schema definitions
3. Consult query cookbook
4. Check TimescaleDB documentation

---

**Quick Reference Complete** - You're ready to use the agent storage system!

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
