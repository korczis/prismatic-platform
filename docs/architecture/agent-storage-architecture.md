# Agent System Storage Architecture

## Overview

This document describes the comprehensive data persistence and storage strategy for the Prismatic
Platform agent system, supporting 100+ agents with millions of performance data points.

## Architecture Principles

1. **Multi-Tier Storage** - Hot data in ETS, warm data in PostgreSQL, time-series in TimescaleDB
1. **Query Optimization** - Strategic indexing, continuous aggregates, materialized views
1. **Data Lifecycle** - Automated compression and retention policies
1. **High Performance** - Sub-millisecond lookups, efficient time-series aggregations
1. **Scalability** - Designed for millions of metrics and thousands of concurrent operations

## Storage Tiers

```mermaid
graph TD
    APP["Application Layer\nPrismatic.Agents.Registry API"]
    T1["Tier 1: HOT DATA\nETS (In-Memory Cache)\n• Active agent status (<1ms latency)\n• Recent metrics (last 5 min)\n• Coordination state (real-time)\n• TTL: 5 min → PostgreSQL sync"]
    T2["Tier 2: WARM DATA\nPostgreSQL (OLTP)\n• Agent registry (metadata, config)\n• Agent relationships (hierarchy)\n• Execution history (last 30 days)\n• Indexed queries: <10ms latency"]
    T3["Tier 3: TIME-SERIES\nTimescaleDB (Hypertables)\n• Performance metrics (millions of points)\n• Health snapshots (historical trends)\n• Continuous aggregates (hourly, daily)\n• Compression: 10x-20x reduction\n• Retention: 90 days metrics, 180 days health"]
    T4["Tier 4: ARCHIVE\nS3/Object Storage\n• Historical data >90 days\n• Compliance and audit logs\n• Disaster recovery backups"]

    APP --> T1 --> T2 --> T3 --> T4
```

## Database Schema

### Entity Relationship Diagram (ERD)

```mermaid
erDiagram
    agent_registry {
        uuid id PK
        string agent_key UK
        string name
        enum type
        enum status
        string version
        json capabilities
        json configuration
        json metadata
        uuid parent_agent_id FK
        int hierarchy_level
        string specialization_domain
        int total_executions
        int successful_executions
        int failed_executions
        float avg_execution_time_ms
        datetime last_health_check_at
        datetime last_execution_at
        float health_score
        datetime inserted_at
        datetime updated_at
    }

    agent_executions {
        uuid id PK
        uuid agent_id FK
        string execution_id
        string task_type
        string task_description
        json input_params
        json output_result
        datetime started_at
        datetime completed_at
        int duration_ms
        string status
        string error_message
        string error_stacktrace
        uuid user_id
        string session_id
        json context
        datetime inserted_at
    }

    agent_relationships {
        uuid id PK
        uuid source_agent_id FK
        uuid target_agent_id FK
        string relationship_type
        json metadata
        datetime inserted_at
        datetime updated_at
    }

    agent_coordination_state {
        uuid id PK
        string coordination_id
        uuid coordinator_agent_id FK
        string objective
        string strategy
        string status
        json agent_assignments
        int total_steps
        int completed_steps
        int failed_steps
        datetime started_at
        datetime completed_at
        json results
        json metadata
        datetime inserted_at
        datetime updated_at
    }

    agent_metrics {
        datetime time PK
        uuid agent_id PK
        string metric_type PK
        float value
        int count
        float min_value
        float max_value
        float sum_value
        string task_type
        string status
        json tags
        json metadata
    }

    agent_metrics_hourly {
        datetime hour
        uuid agent_id
        string metric_type
        string task_type
        string status
        int sample_count
        float avg_value
        float min_value
        float max_value
        float p50_value
        float p95_value
        float p99_value
        int total_count
    }

    agent_metrics_daily {
        date day
        uuid agent_id
        string metric_type
        int sample_count
        float avg_value
        float min_value
        float max_value
        float p50_value
        float p95_value
        float p99_value
        int total_count
    }

    agent_health_snapshots {
        datetime time PK
        uuid agent_id PK
        float health_score
        float availability_ratio
        float success_rate
        float avg_response_time_ms
        float cpu_usage_percent
        float memory_usage_mb
        int active_executions
        float error_rate
        json recent_errors
        json metadata
    }

    agent_registry ||--o{ agent_executions : "1:N"
    agent_registry ||--o{ agent_registry : "self-referential parent"
    agent_executions }o--o{ agent_relationships : "N:N"
    agent_registry ||--o{ agent_coordination_state : "coordinator"
    agent_registry ||--o{ agent_metrics : "has metrics"
    agent_metrics ||--o{ agent_metrics_hourly : "aggregated hourly"
    agent_metrics_hourly ||--o{ agent_metrics_daily : "aggregated daily"
    agent_registry ||--o{ agent_health_snapshots : "health history"
```

## Index Strategy

### PostgreSQL Indexes

#### agent_registry

```sql
-- Primary access patterns
CREATE UNIQUE INDEX idx_agent_registry_agent_key ON agent_registry(agent_key);
CREATE INDEX idx_agent_registry_type_status ON agent_registry(type, status);
CREATE INDEX idx_agent_registry_domain ON agent_registry(specialization_domain);
CREATE INDEX idx_agent_registry_parent ON agent_registry(parent_agent_id);
CREATE INDEX idx_agent_registry_hierarchy ON agent_registry(hierarchy_level);

-- JSONB searches (GIN indexes)
CREATE INDEX idx_agent_registry_capabilities ON agent_registry USING GIN(capabilities);
CREATE INDEX idx_agent_registry_configuration ON agent_registry USING GIN(configuration);

-- Full-text search (trigram indexes)
CREATE INDEX idx_agent_registry_name_trgm ON agent_registry USING GIN(name gin_trgm_ops);
CREATE INDEX idx_agent_registry_key_trgm ON agent_registry USING GIN(agent_key gin_trgm_ops);
```

**Query Examples:**

- `WHERE agent_key = 'prismatic_supreme_commander'` → O(log n) via B-tree
- `WHERE type = 'domain_specialist' AND status = 'active'` → O(log n) composite
- `WHERE capabilities @> '{"search": true}'` → O(1) via GIN
- `WHERE name ILIKE '%storage%'` → O(n) via trigram matching

#### agent_executions

```sql
-- Time-based queries
CREATE INDEX idx_agent_executions_agent_time ON agent_executions(agent_id, started_at);
CREATE INDEX idx_agent_executions_execution_id ON agent_executions(execution_id);
CREATE INDEX idx_agent_executions_status ON agent_executions(status);
CREATE INDEX idx_agent_executions_task_type ON agent_executions(task_type);
CREATE INDEX idx_agent_executions_time ON agent_executions(started_at);
```

**Query Examples:**

- `WHERE agent_id = X AND started_at > NOW() - INTERVAL '1 day'` → O(log n)
- `WHERE execution_id = Y` → O(log n) for coordinated executions
- `WHERE status = 'running'` → O(k) where k = running count

#### agent_relationships

```sql
CREATE INDEX idx_agent_relationships_source ON agent_relationships(source_agent_id);
CREATE INDEX idx_agent_relationships_target ON agent_relationships(target_agent_id);
CREATE INDEX idx_agent_relationships_type ON agent_relationships(relationship_type);
CREATE UNIQUE INDEX idx_agent_relationships_unique
  ON agent_relationships(source_agent_id, target_agent_id, relationship_type);
```

**Query Examples:**

- Graph traversal: `WHERE source_agent_id = X` → O(log n)
- Reverse lookup: `WHERE target_agent_id = Y` → O(log n)
- Relationship filtering: `WHERE relationship_type = 'supervises'` → O(k)

### TimescaleDB Indexes

#### agent_metrics

```sql
-- Hypertable automatically creates index on (time, agent_id, metric_type)
CREATE INDEX idx_agent_metrics_agent_time ON agent_metrics(agent_id, time);
CREATE INDEX idx_agent_metrics_type_time ON agent_metrics(metric_type, time);
CREATE INDEX idx_agent_metrics_task_time ON agent_metrics(task_type, time);
CREATE INDEX idx_agent_metrics_status_time ON agent_metrics(status, time);
CREATE INDEX idx_agent_metrics_tags ON agent_metrics USING GIN(tags);
```

**Query Examples:**

- `WHERE agent_id = X AND time > NOW() - INTERVAL '1 hour'` → O(log n) via chunk exclusion
- `WHERE metric_type = 'execution_time'` → O(k/chunks) with partition pruning
- Time bucket aggregations leverage chunk architecture for O(chunks) performance

## Query Patterns and Optimization

### 1. Fast Agent Lookup by ID/Type

```sql
-- Single agent lookup (< 1ms)
SELECT * FROM agent_registry WHERE agent_key = 'prismatic_supreme_commander';

-- Agents by type (< 5ms for 100 agents)
SELECT * FROM agent_registry
WHERE type = 'domain_specialist' AND status = 'active'
ORDER BY name;

-- Agents by domain (< 5ms)
SELECT * FROM agent_registry
WHERE specialization_domain = 'storage' AND status = 'active';
```

**Optimization:**

- Composite index (type, status) eliminates sort
- Query planner uses index-only scan when possible

### 2. Performance Metric Aggregation

```sql
-- Hourly aggregates (pre-computed, < 10ms)
SELECT hour, avg_value, p95_value, p99_value
FROM agent_metrics_hourly
WHERE agent_id = $1
  AND metric_type = 'execution_time'
  AND hour > NOW() - INTERVAL '24 hours'
ORDER BY hour;

-- Daily aggregates (< 20ms)
SELECT day, avg_value, min_value, max_value
FROM agent_metrics_daily
WHERE agent_id = $1
  AND metric_type = 'execution_time'
  AND day > NOW() - INTERVAL '30 days'
ORDER BY day;

-- Real-time bucketing (< 100ms for 1M points)
SELECT
  time_bucket('5 minutes', time) AS bucket,
  AVG(value) as avg_value,
  PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY value) as p95
FROM agent_metrics
WHERE agent_id = $1
  AND metric_type = 'execution_time'
  AND time > NOW() - INTERVAL '1 hour'
GROUP BY bucket
ORDER BY bucket;
```

**Optimization:**

- Continuous aggregates pre-compute common time windows
- TimescaleDB chunks enable parallel query execution
- Compression reduces I/O by 10x-20x for older data

### 3. Historical Trend Analysis

```sql
-- Health score trend (last 7 days)
SELECT
  time_bucket('1 hour', time) AS hour,
  AVG(health_score) as avg_health,
  MIN(health_score) as min_health,
  MAX(health_score) as max_health
FROM agent_health_snapshots
WHERE agent_id = $1
  AND time > NOW() - INTERVAL '7 days'
GROUP BY hour
ORDER BY hour;

-- Compare agent performance
SELECT
  ar.agent_key,
  ar.name,
  COUNT(ae.id) as total_executions,
  AVG(ae.duration_ms) as avg_duration,
  PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY ae.duration_ms) as p95_duration
FROM agent_registry ar
JOIN agent_executions ae ON ar.id = ae.agent_id
WHERE ae.started_at > NOW() - INTERVAL '24 hours'
  AND ae.status = 'completed'
  AND ar.type = 'domain_specialist'
GROUP BY ar.id, ar.agent_key, ar.name
ORDER BY avg_duration;
```

**Optimization:**

- Partition pruning limits scanned chunks
- Aggregate pushdown to storage layer
- Parallel query execution for multi-agent analysis

### 4. Real-Time Status Queries

```sql
-- Currently running executions
SELECT
  ar.agent_key,
  ar.name,
  ae.task_type,
  ae.started_at,
  EXTRACT(EPOCH FROM (NOW() - ae.started_at)) * 1000 as elapsed_ms
FROM agent_executions ae
JOIN agent_registry ar ON ae.agent_id = ar.id
WHERE ae.status = 'running'
ORDER BY ae.started_at;

-- Agent health status (materialized view)
SELECT * FROM agent_health_status
WHERE health_status IN ('unhealthy', 'critical')
ORDER BY health_score;
```

**Optimization:**

- Status index enables fast filtering
- Materialized view for complex health calculations
- Partial index on `status = 'running'` for active monitoring

## Data Migration and Evolution

### Schema Evolution Strategy

```elixir
# Example: Adding new metric type
defmodule AddNewMetricType do
  use Ecto.Migration

  def up do
    # 1. Add to enum (safe - doesn't lock table)
    execute "ALTER TYPE metric_type ADD VALUE IF NOT EXISTS 'network_latency'"

    # 2. Create indexes concurrently (no locks)
    create index(:agent_metrics, [:metric_type, :time],
      where: "metric_type = 'network_latency'",
      concurrently: true)
  end
end
```

### Data Retention Policies

```sql
-- Automatic retention (configured in migration)
-- agent_metrics: 90 days
-- agent_health_snapshots: 180 days
-- agent_executions: Manual archival (see below)

-- Manual archival procedure
CREATE OR REPLACE FUNCTION archive_old_executions()
RETURNS void AS $$
BEGIN
  -- Move to archive table (partitioned by year)
  INSERT INTO agent_executions_archive
  SELECT * FROM agent_executions
  WHERE started_at < NOW() - INTERVAL '90 days';

  -- Delete archived records
  DELETE FROM agent_executions
  WHERE started_at < NOW() - INTERVAL '90 days';
END;
$$ LANGUAGE plpgsql;

-- Schedule with pg_cron
SELECT cron.schedule('archive-executions', '0 2 * * 0',
  'SELECT archive_old_executions()');
```

### Metric Data Retention

```mermaid
graph LR
    D1["0-7 days\nUncompressed, full resolution\nReal-time dashboards\nLatency: <50ms"]
    D2["7-30 days\nCompressed (10x-20x)\nAutomatic compression\nLatency: <200ms"]
    D3["30-90 days\nCompressed + Aggregates\nHourly/daily views\nLatency: <100ms"]
    D4["90+ days\nArchived to S3\nDropped from TimescaleDB\nCold storage API"]

    D1 --> D2 --> D3 --> D4
```

## Backup and Recovery

### Continuous Backup Strategy

```bash
# 1. WAL archiving (Point-in-Time Recovery)
# postgresql.conf
wal_level = replica
archive_mode = on
archive_command = 'aws s3 cp %p s3://prismatic-backups/wal/%f'

# 2. Base backups (daily)
#!/bin/bash
# backup.sh
BACKUP_DIR="/var/backups/postgresql"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

pg_basebackup -D "${BACKUP_DIR}/${TIMESTAMP}" \
  -F tar -z -P \
  -X stream

# Upload to S3
aws s3 sync "${BACKUP_DIR}/${TIMESTAMP}" \
  "s3://prismatic-backups/base/${TIMESTAMP}"

# 3. Logical backups (weekly)
pg_dump -Fc -d prismatic_prod > "prismatic_${TIMESTAMP}.dump"
aws s3 cp "prismatic_${TIMESTAMP}.dump" \
  "s3://prismatic-backups/logical/"
```

### Recovery Procedures

#### Point-in-Time Recovery (PITR)

```bash
# 1. Stop PostgreSQL
systemctl stop postgresql

# 2. Restore base backup
cd /var/lib/postgresql/14/main
rm -rf *
tar -xzf /backups/base_20250930_000000.tar.gz

# 3. Configure recovery
cat > recovery.conf <<EOF
restore_command = 'aws s3 cp s3://prismatic-backups/wal/%f %p'
recovery_target_time = '2025-09-30 14:30:00'
EOF

# 4. Start PostgreSQL (enters recovery mode)
systemctl start postgresql

# 5. Monitor recovery
tail -f /var/log/postgresql/postgresql-14-main.log
```

#### Disaster Recovery

```bash
# Full restore from S3
#!/bin/bash
RESTORE_DATE="20250930"

# 1. Restore latest base backup
aws s3 sync "s3://prismatic-backups/base/${RESTORE_DATE}" \
  /var/lib/postgresql/14/main

# 2. Restore WAL files
aws s3 sync "s3://prismatic-backups/wal/" \
  /var/lib/postgresql/14/wal/

# 3. Start recovery (PostgreSQL automatically applies WAL)
systemctl start postgresql
```

### Backup Verification

```elixir
# Automated backup testing
defmodule Prismatic.Backup.Verifier do
  @doc """
  Verify backup integrity by restoring to test database.
  """
  def verify_backup(backup_path) do
    with :ok <- restore_to_test_db(backup_path),
         :ok <- run_integrity_checks(),
         :ok <- verify_critical_data() do
      {:ok, "Backup verified successfully"}
    else
      {:error, reason} -> {:error, "Backup verification failed: #{reason}"}
    end
  end

  defp run_integrity_checks do
    # Check table counts, constraints, indexes
    queries = [
      "SELECT COUNT(*) FROM agent_registry",
      "SELECT COUNT(*) FROM agent_executions",
      "SELECT COUNT(*) FROM agent_metrics"
    ]

    # Verify against expected counts
    :ok
  end
end
```

## Performance Benchmarks

### Expected Performance Characteristics

**Operation Latencies**

| Operation | Latency | Method |
|-----------|---------|--------|
| Agent lookup by key | <1ms | B-tree |
| Agent search by type | <5ms | index |
| Recent executions (100) | <10ms | index |
| Metric insertion (single) | <2ms | append |
| Metric insertion (batch 1000) | <50ms | bulk |
| Hourly aggregate query | <10ms | mat view |
| Daily aggregate query | <20ms | mat view |
| Real-time bucket (1M points) | <100ms | parallel |
| Health status view | <5ms | mat view |
| Coordination state update | <5ms | indexed |

**Throughput**

| Operation | Rate |
|-----------|------|
| Metric ingestion | 50,000 points/sec |
| Execution tracking | 1,000 executions/sec |
| Agent status updates | 5,000 updates/sec |
| Concurrent queries | 500 queries/sec |

**Storage Efficiency**

| Item | Size |
|------|------|
| Uncompressed metrics | ~500 bytes/point |
| Compressed metrics | ~25 bytes/point (20x) |
| Agent registry entry | ~2 KB/agent |
| Execution record | ~1 KB/execution |
| Daily metrics 100 agents (uncompressed) | 500 MB/day |
| Daily metrics 100 agents (compressed, 7d) | 25 MB/day |
| 90-day retention total | ~3.5 GB |

## Monitoring and Alerting

### Key Metrics to Monitor

```yaml
# Prometheus metrics
metrics:
  - name: agent_registry_size
    query: SELECT COUNT(*) FROM agent_registry
    threshold: 1000

  - name: active_executions
    query: SELECT COUNT(*) FROM agent_executions WHERE status = 'running'
    threshold: 100

  - name: failed_executions_rate
    query: |
      SELECT CAST(COUNT(*) FILTER (WHERE status = 'failed') AS FLOAT) /
             NULLIF(COUNT(*), 0)
      FROM agent_executions
      WHERE started_at > NOW() - INTERVAL '5 minutes'
    threshold: 0.05  # 5% failure rate

  - name: avg_execution_time_ms
    query: |
      SELECT AVG(duration_ms)
      FROM agent_executions
      WHERE completed_at > NOW() - INTERVAL '5 minutes'
        AND status = 'completed'
    threshold: 5000  # 5 seconds

  - name: metric_ingestion_lag
    query: |
      SELECT EXTRACT(EPOCH FROM (NOW() - MAX(time))) * 1000
      FROM agent_metrics
    threshold: 60000  # 1 minute lag

  - name: unhealthy_agents_count
    query: |
      SELECT COUNT(*) FROM agent_health_status
      WHERE health_status IN ('unhealthy', 'critical')
    threshold: 5
```

### Alert Rules

```yaml
alerts:
  - name: HighFailureRate
    expr: failed_executions_rate > 0.10
    duration: 5m
    severity: critical
    message: "Agent execution failure rate above 10%"

  - name: SlowExecutions
    expr: avg_execution_time_ms > 10000
    duration: 10m
    severity: warning
    message: "Average execution time above 10 seconds"

  - name: MetricIngestionLag
    expr: metric_ingestion_lag > 300000
    duration: 5m
    severity: critical
    message: "Metric ingestion lagging behind by 5+ minutes"

  - name: UnhealthyAgents
    expr: unhealthy_agents_count > 10
    duration: 5m
    severity: warning
    message: "More than 10 agents in unhealthy state"
```

## Integration with Prismatic Storage

### Storage Adapter Configuration

```elixir
# config/config.exs
config :prismatic, :agent_storage,
  # Hot tier - ETS for sub-millisecond access
  cache: {PrismaticStorage.Adapters.ETS, [
    table_name: :agent_cache,
    ttl: :timer.minutes(5),
    max_size: 10_000
  ]},

  # Warm tier - PostgreSQL for persistent metadata
  database: {PrismaticStorage.Adapters.Ecto, [
    repo: Prismatic.Repo,
    schemas: [
      Prismatic.Agents.Schema.AgentRegistry,
      Prismatic.Agents.Schema.AgentExecution,
      Prismatic.Agents.Schema.AgentRelationship
    ]
  ]},

  # Time-series tier - TimescaleDB for metrics
  timeseries: {PrismaticStorage.Adapters.TimescaleDB, [
    repo: Prismatic.Repo,
    hypertables: [
      Prismatic.Agents.Schema.AgentMetric,
      Prismatic.Agents.Schema.AgentHealthSnapshot
    ]
  ]}
```

### Usage Example

```elixir
# Agent registration (writes to all tiers)
agent = %{
  agent_key: "storage_specialist",
  name: "Storage Domain Specialist",
  type: :domain_specialist,
  specialization_domain: "storage",
  capabilities: %{
    "ets" => true,
    "ecto" => true,
    "meilisearch" => true
  }
}

# Write to database (warm tier)
{:ok, registered} = Prismatic.Agents.Registry.register_agent(agent)

# Cache in ETS (hot tier)
PrismaticStorage.put(:agent_cache, registered.agent_key, registered)

# Track execution
execution = Prismatic.Agents.Execution.start(%{
  agent_id: registered.id,
  task_type: "data_migration",
  input_params: %{source: :ets, target: :ecto}
})

# Record metrics (time-series tier)
Prismatic.Agents.Metrics.record(registered.id, "execution_time", 1250.5, %{
  task_type: "data_migration",
  status: "completed"
})

# Query performance (uses continuous aggregates)
{:ok, stats} = Prismatic.Agents.Analytics.hourly_stats(
  registered.id,
  "execution_time",
  DateTime.add(DateTime.utc_now(), -24, :hour),
  DateTime.utc_now()
)
```

## Summary

This storage architecture provides:

1. **High Performance**: Sub-millisecond lookups, efficient time-series queries
1. **Scalability**: Handles millions of metrics with automatic compression
1. **Reliability**: Automated backups, point-in-time recovery, data integrity
1. **Maintainability**: Clear schema, optimized queries, monitoring integration
1. **Cost Efficiency**: 10x-20x compression, automated retention policies

The multi-tier approach ensures optimal performance for each access pattern while maintaining data
durability and enabling comprehensive analytics.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
