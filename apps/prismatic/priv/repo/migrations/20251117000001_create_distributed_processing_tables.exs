defmodule Prismatic.Repo.Migrations.CreateDistributedProcessingTables do
  @moduledoc """
  STEROID 4: Distributed Processing Engine - Database Foundation

  Creates tables for distributed session processing, edge computing, performance
  optimization, and cluster coordination.

  Tables:
  - cluster_nodes: Node registry with health monitoring
  - distributed_sessions: Session processing state across cluster
  - performance_metrics: Real-time performance monitoring data
  - scaling_events: Auto-scaling event log
  - data_partitions: Data partitioning and replication tracking
  """
  use Ecto.Migration

  def up do
    # Enable required extensions
    execute("CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\"")
    execute("CREATE EXTENSION IF NOT EXISTS pg_stat_statements")

    # Cluster Nodes - Node registry with health monitoring
    create table(:cluster_nodes, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()"))
      add(:node_name, :string, null: false)
      add(:node_type, :string, null: false, comment: "primary, worker, edge")
      add(:region, :string, null: false)
      add(:zone, :string)

      add(:status, :string,
        null: false,
        default: "initializing",
        comment: "initializing, healthy, degraded, unhealthy, offline"
      )

      add(:capacity, :jsonb,
        null: false,
        default: "{}",
        comment: "{cpu_cores, memory_mb, storage_gb, max_sessions}"
      )

      add(:current_load, :jsonb,
        null: false,
        default: "{}",
        comment: "{cpu_usage, memory_usage, active_sessions, queue_depth}"
      )

      add(:capabilities, {:array, :string}, default: [], comment: "Supported features")
      add(:metadata, :jsonb, default: "{}")
      add(:last_heartbeat_at, :utc_datetime)
      add(:joined_at, :utc_datetime)
      add(:left_at, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:cluster_nodes, [:node_name]))
    create(index(:cluster_nodes, [:status]))
    create(index(:cluster_nodes, [:region]))
    create(index(:cluster_nodes, [:node_type]))
    create(index(:cluster_nodes, [:last_heartbeat_at]))
    create(index(:cluster_nodes, :metadata, using: :gin))
    create(index(:cluster_nodes, :current_load, using: :gin))

    # Distributed Sessions - Session processing state across cluster
    create table(:distributed_sessions, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()"))
      add(:session_id, :string, null: false, comment: "Original session identifier")
      add(:node_id, references(:cluster_nodes, type: :uuid, on_delete: :nilify_all))
      add(:primary_node, :string, null: false)
      add(:replica_nodes, {:array, :string}, default: [])

      add(:status, :string,
        null: false,
        default: "pending",
        comment: "pending, processing, completed, failed, migrating"
      )

      add(:priority, :integer, null: false, default: 5, comment: "1-10 scale")
      add(:partition_key, :string, null: false, comment: "For data locality")
      add(:session_data, :jsonb, default: "{}")

      add(:processing_metadata, :jsonb,
        default: "{}",
        comment: "{started_at, checkpoints, progress_pct}"
      )

      add(:consistency_version, :integer, null: false, default: 1)
      add(:conflict_resolution, :string, default: "last_write_wins")
      add(:ttl_seconds, :integer)
      add(:expires_at, :utc_datetime)
      add(:completed_at, :utc_datetime)
      add(:failed_at, :utc_datetime)
      add(:error_message, :text)

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:distributed_sessions, [:session_id]))
    create(index(:distributed_sessions, [:node_id]))
    create(index(:distributed_sessions, [:status]))
    create(index(:distributed_sessions, [:priority, :inserted_at]))
    create(index(:distributed_sessions, [:partition_key]))
    create(index(:distributed_sessions, [:primary_node]))
    create(index(:distributed_sessions, [:expires_at]))
    create(index(:distributed_sessions, :session_data, using: :gin))
    create(index(:distributed_sessions, :processing_metadata, using: :gin))

    # Performance Metrics - Real-time performance monitoring
    create table(:performance_metrics, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()"))
      add(:node_id, references(:cluster_nodes, type: :uuid, on_delete: :delete_all))

      add(:metric_type, :string,
        null: false,
        comment: "cpu, memory, latency, throughput, error_rate"
      )

      add(:metric_name, :string, null: false)
      add(:value, :float, null: false)
      add(:unit, :string, null: false, comment: "percent, bytes, ms, ops/sec, errors/min")

      add(:aggregation, :string,
        null: false,
        default: "gauge",
        comment: "gauge, counter, histogram"
      )

      add(:tags, :jsonb, default: "{}")
      add(:timestamp, :utc_datetime, null: false)

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create(index(:performance_metrics, [:node_id, :timestamp]))
    create(index(:performance_metrics, [:metric_type, :metric_name]))
    create(index(:performance_metrics, [:timestamp]))
    create(index(:performance_metrics, :tags, using: :gin))

    # Composite index for time-series queries
    create(index(:performance_metrics, [:metric_type, :metric_name, :timestamp]))

    # Scaling Events - Auto-scaling event log
    create table(:scaling_events, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()"))

      add(:event_type, :string,
        null: false,
        comment: "scale_up, scale_down, node_add, node_remove, migrate_session"
      )

      add(:trigger, :string, null: false, comment: "manual, threshold, predictive, scheduled")
      add(:source_node_id, references(:cluster_nodes, type: :uuid, on_delete: :nilify_all))
      add(:target_node_id, references(:cluster_nodes, type: :uuid, on_delete: :nilify_all))
      add(:session_id, references(:distributed_sessions, type: :uuid, on_delete: :nilify_all))
      add(:reason, :text, null: false)
      add(:metrics_snapshot, :jsonb, default: "{}", comment: "Metrics at time of event")
      add(:action_taken, :jsonb, default: "{}", comment: "Specific actions performed")

      add(:result, :string,
        null: false,
        default: "pending",
        comment: "pending, success, failed, partial"
      )

      add(:duration_ms, :integer)
      add(:error_message, :text)
      add(:triggered_at, :utc_datetime, null: false)
      add(:completed_at, :utc_datetime)

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create(index(:scaling_events, [:event_type]))
    create(index(:scaling_events, [:trigger]))
    create(index(:scaling_events, [:source_node_id]))
    create(index(:scaling_events, [:target_node_id]))
    create(index(:scaling_events, [:session_id]))
    create(index(:scaling_events, [:triggered_at]))
    create(index(:scaling_events, [:result]))
    create(index(:scaling_events, :metrics_snapshot, using: :gin))

    # Data Partitions - Data partitioning and replication tracking
    create table(:data_partitions, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()"))
      add(:partition_key, :string, null: false)
      add(:partition_type, :string, null: false, comment: "hash, range, geographic")
      add(:primary_node_id, references(:cluster_nodes, type: :uuid, on_delete: :restrict))
      add(:replica_node_ids, {:array, :uuid}, default: [])
      add(:replication_factor, :integer, null: false, default: 3)

      add(:consistency_level, :string,
        null: false,
        default: "eventual",
        comment: "strong, eventual, causal"
      )

      add(:data_size_bytes, :bigint, default: 0)
      add(:record_count, :bigint, default: 0)
      add(:last_sync_at, :utc_datetime)

      add(:sync_status, :string,
        null: false,
        default: "synced",
        comment: "synced, syncing, conflict, error"
      )

      add(:conflict_count, :integer, default: 0)
      add(:metadata, :jsonb, default: "{}")

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:data_partitions, [:partition_key]))
    create(index(:data_partitions, [:primary_node_id]))
    create(index(:data_partitions, [:partition_type]))
    create(index(:data_partitions, [:sync_status]))
    create(index(:data_partitions, [:last_sync_at]))
    create(index(:data_partitions, :metadata, using: :gin))

    # Add constraint for replication factor
    execute("""
    ALTER TABLE data_partitions
    ADD CONSTRAINT replication_factor_range
    CHECK (replication_factor >= 1 AND replication_factor <= 10)
    """)

    # Create materialized view for cluster health dashboard
    execute("""
    CREATE MATERIALIZED VIEW cluster_health_summary AS
    SELECT
      COUNT(DISTINCT cn.id) as total_nodes,
      COUNT(DISTINCT cn.id) FILTER (WHERE cn.status = 'healthy') as healthy_nodes,
      COUNT(DISTINCT cn.id) FILTER (WHERE cn.status = 'degraded') as degraded_nodes,
      COUNT(DISTINCT cn.id) FILTER (WHERE cn.status = 'unhealthy') as unhealthy_nodes,
      COUNT(DISTINCT cn.id) FILTER (WHERE cn.status = 'offline') as offline_nodes,
      COUNT(DISTINCT ds.id) as total_sessions,
      COUNT(DISTINCT ds.id) FILTER (WHERE ds.status = 'processing') as active_sessions,
      AVG(CAST(cn.current_load->>'cpu_usage' AS FLOAT)) as avg_cpu_usage,
      AVG(CAST(cn.current_load->>'memory_usage' AS FLOAT)) as avg_memory_usage,
      MAX(cn.last_heartbeat_at) as latest_heartbeat,
      NOW() as computed_at
    FROM cluster_nodes cn
    LEFT JOIN distributed_sessions ds ON cn.id = ds.node_id
    WHERE cn.left_at IS NULL
    """)

    # Create index on materialized view
    create(unique_index(:cluster_health_summary, [:computed_at]))

    # Add comment explaining refresh strategy
    execute("""
    COMMENT ON MATERIALIZED VIEW cluster_health_summary IS
    'Real-time cluster health summary. Refresh every 30 seconds via scheduled job.'
    """)
  end

  def down do
    execute("DROP MATERIALIZED VIEW IF EXISTS cluster_health_summary")
    drop(table(:data_partitions))
    drop(table(:scaling_events))
    drop(table(:performance_metrics))
    drop(table(:distributed_sessions))
    drop(table(:cluster_nodes))
  end
end
