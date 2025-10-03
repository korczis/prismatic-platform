defmodule Prismatic.Repo.Migrations.CreateAgentMetricsTimeseries do
  use Ecto.Migration

  def up do
    # 1. Create agent_metrics hypertable for time-series performance data
    create table(:agent_metrics, primary_key: false) do
      add :time, :utc_datetime_usec, null: false
      add :agent_id, :uuid, null: false
      # "execution_time", "cpu_usage", "memory_usage", etc.
      add :metric_type, :string, null: false

      # Metric values
      add :value, :float, null: false
      add :count, :bigint, default: 1
      add :min_value, :float
      add :max_value, :float
      add :sum_value, :float

      # Dimensional data for grouping
      add :task_type, :string
      add :status, :string
      add :tags, :jsonb, default: "{}"

      # Additional context
      add :metadata, :jsonb, default: "{}"
    end

    # Create composite primary key (time, agent_id, metric_type)
    execute """
    ALTER TABLE agent_metrics
    ADD CONSTRAINT agent_metrics_pkey
    PRIMARY KEY (time, agent_id, metric_type)
    """

    # 2. Convert to TimescaleDB hypertable
    # Partition by time with 1-day chunks for optimal query performance
    execute """
    SELECT create_hypertable(
      'agent_metrics',
      'time',
      chunk_time_interval => INTERVAL '1 day',
      if_not_exists => TRUE
    )
    """

    # 3. Create indexes for common query patterns
    create index(:agent_metrics, [:agent_id, :time])
    create index(:agent_metrics, [:metric_type, :time])
    create index(:agent_metrics, [:task_type, :time])
    create index(:agent_metrics, [:status, :time])
    create index(:agent_metrics, [:tags], using: :gin)

    # 4. Configure compression
    # Compress data older than 7 days
    # Segment by agent_id and metric_type to keep related data together
    execute """
    ALTER TABLE agent_metrics SET (
      timescaledb.compress,
      timescaledb.compress_segmentby = 'agent_id, metric_type',
      timescaledb.compress_orderby = 'time DESC'
    )
    """

    # 5. Add compression policy
    # Automatically compress data older than 7 days
    execute """
    SELECT add_compression_policy(
      'agent_metrics',
      INTERVAL '7 days'
    )
    """

    # 6. Add retention policy
    # Keep detailed metrics for 90 days
    execute """
    SELECT add_retention_policy(
      'agent_metrics',
      INTERVAL '90 days'
    )
    """

    # 7. Create agent_metrics_hourly continuous aggregate
    # Pre-compute hourly aggregations for fast dashboard queries
    execute """
    CREATE MATERIALIZED VIEW agent_metrics_hourly
    WITH (timescaledb.continuous) AS
    SELECT
      time_bucket('1 hour', time) AS hour,
      agent_id,
      metric_type,
      task_type,
      status,
      COUNT(*) as sample_count,
      AVG(value) as avg_value,
      MIN(value) as min_value,
      MAX(value) as max_value,
      PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY value) as p50_value,
      PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY value) as p95_value,
      PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY value) as p99_value,
      SUM(count) as total_count
    FROM agent_metrics
    GROUP BY hour, agent_id, metric_type, task_type, status
    WITH NO DATA
    """

    # Add refresh policy for continuous aggregate
    execute """
    SELECT add_continuous_aggregate_policy(
      'agent_metrics_hourly',
      start_offset => INTERVAL '3 hours',
      end_offset => INTERVAL '1 hour',
      schedule_interval => INTERVAL '1 hour'
    )
    """

    # 8. Create agent_metrics_daily continuous aggregate
    execute """
    CREATE MATERIALIZED VIEW agent_metrics_daily
    WITH (timescaledb.continuous) AS
    SELECT
      time_bucket('1 day', time) AS day,
      agent_id,
      metric_type,
      COUNT(*) as sample_count,
      AVG(value) as avg_value,
      MIN(value) as min_value,
      MAX(value) as max_value,
      PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY value) as p50_value,
      PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY value) as p95_value,
      PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY value) as p99_value,
      SUM(count) as total_count
    FROM agent_metrics
    GROUP BY day, agent_id, metric_type
    WITH NO DATA
    """

    execute """
    SELECT add_continuous_aggregate_policy(
      'agent_metrics_daily',
      start_offset => INTERVAL '3 days',
      end_offset => INTERVAL '1 day',
      schedule_interval => INTERVAL '1 day'
    )
    """

    # 9. Create agent_health_snapshots table
    # Regular snapshots of agent health for trend analysis
    create table(:agent_health_snapshots, primary_key: false) do
      add :time, :utc_datetime_usec, null: false
      add :agent_id, :uuid, null: false

      # Health metrics
      # 0.0 to 1.0
      add :health_score, :float, null: false
      # Percentage uptime
      add :availability_ratio, :float
      # Successful executions / total executions
      add :success_rate, :float
      add :avg_response_time_ms, :float

      # Resource metrics
      add :cpu_usage_percent, :float
      add :memory_usage_mb, :float
      add :active_executions, :integer

      # Error tracking
      add :error_rate, :float
      add :recent_errors, :jsonb, default: "[]"

      add :metadata, :jsonb, default: "{}"
    end

    execute """
    ALTER TABLE agent_health_snapshots
    ADD CONSTRAINT agent_health_snapshots_pkey
    PRIMARY KEY (time, agent_id)
    """

    # Convert to hypertable
    execute """
    SELECT create_hypertable(
      'agent_health_snapshots',
      'time',
      chunk_time_interval => INTERVAL '1 day',
      if_not_exists => TRUE
    )
    """

    create index(:agent_health_snapshots, [:agent_id, :time])
    create index(:agent_health_snapshots, [:health_score, :time])

    # Configure compression for health snapshots
    execute """
    ALTER TABLE agent_health_snapshots SET (
      timescaledb.compress,
      timescaledb.compress_segmentby = 'agent_id',
      timescaledb.compress_orderby = 'time DESC'
    )
    """

    execute """
    SELECT add_compression_policy(
      'agent_health_snapshots',
      INTERVAL '30 days'
    )
    """

    # Keep health snapshots for 180 days (6 months)
    execute """
    SELECT add_retention_policy(
      'agent_health_snapshots',
      INTERVAL '180 days'
    )
    """

    # 10. Create useful views for common queries

    # View: Agent performance summary (last 24 hours)
    execute """
    CREATE VIEW agent_performance_24h AS
    SELECT
      ar.id,
      ar.agent_key,
      ar.name,
      ar.type,
      ar.status,
      COUNT(ae.id) as execution_count,
      COUNT(ae.id) FILTER (WHERE ae.status = 'completed') as successful_count,
      COUNT(ae.id) FILTER (WHERE ae.status = 'failed') as failed_count,
      AVG(ae.duration_ms) as avg_duration_ms,
      PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY ae.duration_ms) as p95_duration_ms,
      MAX(ae.started_at) as last_execution_at
    FROM agent_registry ar
    LEFT JOIN agent_executions ae ON ar.id = ae.agent_id
      AND ae.started_at > NOW() - INTERVAL '24 hours'
    GROUP BY ar.id, ar.agent_key, ar.name, ar.type, ar.status
    """

    # View: Agent health status
    execute """
    CREATE VIEW agent_health_status AS
    SELECT DISTINCT ON (agent_id)
      ahs.agent_id,
      ar.agent_key,
      ar.name,
      ahs.health_score,
      ahs.availability_ratio,
      ahs.success_rate,
      ahs.avg_response_time_ms,
      ahs.error_rate,
      ahs.time as snapshot_time,
      CASE
        WHEN ahs.health_score >= 0.9 THEN 'healthy'
        WHEN ahs.health_score >= 0.7 THEN 'degraded'
        WHEN ahs.health_score >= 0.5 THEN 'unhealthy'
        ELSE 'critical'
      END as health_status
    FROM agent_health_snapshots ahs
    JOIN agent_registry ar ON ahs.agent_id = ar.id
    ORDER BY agent_id, time DESC
    """
  end

  def down do
    # Drop views
    execute "DROP VIEW IF EXISTS agent_health_status"
    execute "DROP VIEW IF EXISTS agent_performance_24h"

    # Drop continuous aggregates
    execute "DROP MATERIALIZED VIEW IF EXISTS agent_metrics_daily CASCADE"
    execute "DROP MATERIALIZED VIEW IF EXISTS agent_metrics_hourly CASCADE"

    # Drop tables
    drop table(:agent_health_snapshots)
    drop table(:agent_metrics)
  end
end
