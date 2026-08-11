defmodule Prismatic.Repo.Migrations.CreateAnalyticsTables do
  @moduledoc """
  Migration for STEROID 5: Advanced Analytics Dashboard tables.

  Creates comprehensive analytics infrastructure for:
  - Session analytics tracking
  - Agent performance metrics
  - Quality debt monitoring
  - Platform health snapshots
  - Analytics insights storage
  """

  use Ecto.Migration

  def up do
    # ============================================================================
    # Table 1: session_analytics
    # Purpose: Track session completion patterns and metrics
    # ============================================================================
    create table(:session_analytics, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:session_id, :string, null: false)
      add(:agent_id, :string, null: false)
      # completed, failed, processing, timeout
      add(:status, :string, null: false)
      add(:started_at, :utc_datetime, null: false)
      add(:completed_at, :utc_datetime)
      # Milliseconds
      add(:duration_ms, :bigint)
      add(:success, :boolean, default: false, null: false)

      # Session metadata
      add(:user_id, :string)
      # web, cli, api
      add(:platform, :string)
      add(:version, :string)
      # steroid, regular, emergency
      add(:context_type, :string)

      # Performance metrics
      add(:cpu_time_ms, :bigint)
      add(:memory_peak_mb, :integer)
      add(:io_operations, :integer)

      # Quality metrics
      add(:code_lines_changed, :integer)
      add(:files_modified, :integer)
      add(:tests_added, :integer)
      # 0-100
      add(:quality_score, :integer)

      # Error tracking
      add(:error_type, :string)
      add(:error_message, :text)
      add(:error_stacktrace, :text)

      # Additional data
      add(:metadata, :jsonb, default: "{}")

      timestamps(type: :utc_datetime)
    end

    # Indexes for session_analytics
    create(unique_index(:session_analytics, [:session_id]))
    create(index(:session_analytics, [:agent_id]))
    create(index(:session_analytics, [:status]))
    create(index(:session_analytics, [:started_at]))
    create(index(:session_analytics, [:completed_at]))
    create(index(:session_analytics, [:success]))
    create(index(:session_analytics, [:agent_id, :started_at]))
    create(index(:session_analytics, [:status, :started_at]))

    # GIN index for metadata JSONB queries
    execute(
      "CREATE INDEX session_analytics_metadata_gin_idx ON session_analytics USING gin (metadata)"
    )

    # ============================================================================
    # Table 2: agent_analytics
    # Purpose: Track agent performance and utilization metrics
    # ============================================================================
    create table(:agent_analytics, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:agent_id, :string, null: false)
      add(:period_start, :utc_datetime, null: false)
      add(:period_end, :utc_datetime, null: false)

      # Invocation metrics
      add(:total_invocations, :integer, default: 0, null: false)
      add(:success_count, :integer, default: 0, null: false)
      add(:failure_count, :integer, default: 0, null: false)
      add(:timeout_count, :integer, default: 0, null: false)

      # Duration metrics
      add(:total_duration_ms, :bigint, default: 0, null: false)
      add(:avg_duration_ms, :bigint)
      add(:median_duration_ms, :bigint)
      add(:p95_duration_ms, :bigint)
      add(:p99_duration_ms, :bigint)

      # Performance metrics
      # 0.0 - 1.0
      add(:success_rate, :float)
      add(:avg_cpu_time_ms, :bigint)
      add(:avg_memory_mb, :integer)
      # 0-100
      add(:performance_score, :integer)

      # Utilization metrics
      # 0.0 - 1.0
      add(:utilization_rate, :float)
      add(:concurrent_peak, :integer)
      add(:queue_time_avg_ms, :bigint)

      # Quality metrics
      # 0-100
      add(:avg_quality_score, :integer)
      # percentage change
      add(:quality_improvement, :float)

      # Cost metrics
      add(:estimated_cost, :decimal, precision: 10, scale: 2)

      # Additional data
      add(:metadata, :jsonb, default: "{}")

      timestamps(type: :utc_datetime)
    end

    # Indexes for agent_analytics
    create(index(:agent_analytics, [:agent_id]))
    create(index(:agent_analytics, [:period_start]))
    create(index(:agent_analytics, [:period_end]))
    create(index(:agent_analytics, [:agent_id, :period_start]))
    create(index(:agent_analytics, [:performance_score]))

    # Composite index for time-range queries
    create(index(:agent_analytics, [:agent_id, :period_start, :period_end]))

    # GIN index for metadata
    execute(
      "CREATE INDEX agent_analytics_metadata_gin_idx ON agent_analytics USING gin (metadata)"
    )

    # ============================================================================
    # Table 3: quality_debt_metrics
    # Purpose: Track quality debt evolution over time
    # ============================================================================
    create table(:quality_debt_metrics, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:measured_at, :utc_datetime, null: false)

      # Total debt points
      add(:total_points, :integer, null: false, default: 0)
      add(:todo_points, :integer, null: false, default: 0)
      add(:credo_points, :integer, null: false, default: 0)

      # Category breakdown (JSONB for flexibility)
      add(:category_breakdown, :jsonb, default: "{}", null: false)

      # Trend metrics
      # Points change per day
      add(:velocity_1d, :float)
      add(:velocity_7d, :float)
      add(:velocity_30d, :float)

      # Projections
      add(:projected_zero_date, :date)
      # If increasing
      add(:projected_100_date, :date)

      # Code metrics
      add(:total_files_scanned, :integer)
      add(:total_lines_of_code, :bigint)
      # Debt points per 1000 LOC
      add(:debt_density, :float)

      # Violations by severity
      add(:critical_violations, :integer, default: 0)
      add(:high_violations, :integer, default: 0)
      add(:medium_violations, :integer, default: 0)
      add(:low_violations, :integer, default: 0)

      # Additional data
      add(:metadata, :jsonb, default: "{}")

      timestamps(type: :utc_datetime)
    end

    # Indexes for quality_debt_metrics
    create(index(:quality_debt_metrics, [:measured_at]))
    create(index(:quality_debt_metrics, [:total_points]))
    create(index(:quality_debt_metrics, [:projected_zero_date]))

    # GIN indexes
    execute(
      "CREATE INDEX quality_debt_category_breakdown_gin_idx ON quality_debt_metrics USING gin (category_breakdown)"
    )

    execute(
      "CREATE INDEX quality_debt_metadata_gin_idx ON quality_debt_metrics USING gin (metadata)"
    )

    # ============================================================================
    # Table 4: platform_health_snapshots
    # Purpose: Periodic platform health snapshots for trend analysis
    # ============================================================================
    create table(:platform_health_snapshots, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:snapshot_at, :utc_datetime, null: false)

      # Health score (0-100)
      add(:health_score, :integer, null: false)
      # healthy, degraded, critical
      add(:health_status, :string, null: false)

      # Active resources
      add(:active_sessions, :integer, default: 0, null: false)
      add(:active_agents, :integer, default: 0, null: false)
      add(:active_users, :integer, default: 0, null: false)

      # Resource utilization (0.0 - 1.0)
      add(:cpu_utilization, :float)
      add(:memory_utilization, :float)
      add(:disk_utilization, :float)
      add(:network_utilization, :float)

      # Agent metrics
      # 0.0 - 1.0
      add(:agent_utilization, :float)
      # 0-100
      add(:avg_agent_performance, :integer)

      # Session metrics
      add(:session_success_rate_1h, :float)
      add(:session_success_rate_24h, :float)
      add(:avg_session_duration_ms, :bigint)

      # Quality metrics
      add(:quality_debt_points, :integer)
      add(:quality_debt_velocity, :float)

      # Anomaly metrics
      add(:anomaly_count, :integer, default: 0)
      add(:critical_anomalies, :integer, default: 0)

      # Trend indicators
      # improving, stable, declining
      add(:trend_health, :string)
      add(:trend_performance, :string)
      add(:trend_quality, :string)

      # Additional data
      add(:metadata, :jsonb, default: "{}")

      timestamps(type: :utc_datetime)
    end

    # Indexes for platform_health_snapshots
    create(index(:platform_health_snapshots, [:snapshot_at]))
    create(index(:platform_health_snapshots, [:health_score]))
    create(index(:platform_health_snapshots, [:health_status]))

    # Composite indexes for time-series queries
    create(index(:platform_health_snapshots, [:snapshot_at, :health_score]))

    # GIN index for metadata
    execute(
      "CREATE INDEX platform_health_metadata_gin_idx ON platform_health_snapshots USING gin (metadata)"
    )

    # ============================================================================
    # Table 5: analytics_insights
    # Purpose: Store AI-generated insights and recommendations
    # ============================================================================
    create table(:analytics_insights, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:generated_at, :utc_datetime, null: false)

      # Insight metadata
      # trend, anomaly, recommendation, prediction
      add(:insight_type, :string, null: false)
      # low, medium, high, critical
      add(:severity, :string, null: false)
      # platform, sessions, agents, quality, performance
      add(:category, :string, null: false)

      # Insight content
      add(:title, :string, null: false)
      add(:description, :text, null: false)
      add(:recommendation, :text)

      # Supporting data
      # 0.0 - 1.0 (AI confidence)
      add(:confidence_score, :float)
      # 0-100 (estimated business impact)
      add(:impact_score, :integer)
      # low, medium, high, immediate
      add(:urgency, :string)

      # Context
      # session, agent, cluster, etc.
      add(:related_entity_type, :string)
      add(:related_entity_id, :string)
      # last_1h, last_24h, last_7d, etc.
      add(:time_period, :string)

      # Action tracking
      add(:actionable, :boolean, default: true, null: false)
      add(:action_taken, :boolean, default: false, null: false)
      add(:action_taken_at, :utc_datetime)
      add(:action_result, :text)

      # Dismissal tracking
      add(:dismissed, :boolean, default: false, null: false)
      add(:dismissed_at, :utc_datetime)
      add(:dismissed_by, :string)
      add(:dismissal_reason, :text)

      # Additional data
      add(:data, :jsonb, default: "{}")
      add(:metadata, :jsonb, default: "{}")

      timestamps(type: :utc_datetime)
    end

    # Indexes for analytics_insights
    create(index(:analytics_insights, [:generated_at]))
    create(index(:analytics_insights, [:insight_type]))
    create(index(:analytics_insights, [:severity]))
    create(index(:analytics_insights, [:category]))
    create(index(:analytics_insights, [:actionable]))
    create(index(:analytics_insights, [:action_taken]))
    create(index(:analytics_insights, [:dismissed]))

    # Composite indexes
    create(index(:analytics_insights, [:category, :severity, :generated_at]))
    create(index(:analytics_insights, [:related_entity_type, :related_entity_id]))

    # GIN indexes
    execute("CREATE INDEX analytics_insights_data_gin_idx ON analytics_insights USING gin (data)")

    execute(
      "CREATE INDEX analytics_insights_metadata_gin_idx ON analytics_insights USING gin (metadata)"
    )

    # ============================================================================
    # Materialized View: analytics_summary
    # Purpose: Fast access to recent analytics summary
    # ============================================================================
    execute("""
    CREATE MATERIALIZED VIEW analytics_summary AS
    SELECT
      NOW() as computed_at,

      -- Session metrics (last 24h)
      (SELECT COUNT(*) FROM session_analytics WHERE started_at > NOW() - INTERVAL '24 hours') as sessions_24h,
      (SELECT COUNT(*) FROM session_analytics WHERE started_at > NOW() - INTERVAL '24 hours' AND success = true) as sessions_success_24h,
      (SELECT AVG(duration_ms) FROM session_analytics WHERE started_at > NOW() - INTERVAL '24 hours' AND success = true) as avg_session_duration_ms,

      -- Agent metrics
      (SELECT COUNT(DISTINCT agent_id) FROM agent_analytics WHERE period_start > NOW() - INTERVAL '24 hours') as active_agents_24h,
      (SELECT AVG(performance_score) FROM agent_analytics WHERE period_start > NOW() - INTERVAL '24 hours') as avg_agent_performance,

      -- Quality metrics (latest)
      (SELECT total_points FROM quality_debt_metrics ORDER BY measured_at DESC LIMIT 1) as current_quality_debt,
      (SELECT velocity_1d FROM quality_debt_metrics ORDER BY measured_at DESC LIMIT 1) as quality_debt_velocity,

      -- Platform health (latest)
      (SELECT health_score FROM platform_health_snapshots ORDER BY snapshot_at DESC LIMIT 1) as current_health_score,
      (SELECT health_status FROM platform_health_snapshots ORDER BY snapshot_at DESC LIMIT 1) as current_health_status,

      -- Active insights
      (SELECT COUNT(*) FROM analytics_insights WHERE actionable = true AND action_taken = false AND dismissed = false) as active_insights,
      (SELECT COUNT(*) FROM analytics_insights WHERE severity = 'critical' AND actionable = true AND action_taken = false AND dismissed = false) as critical_insights
    """)

    # Create unique index on computed_at for refresh
    execute(
      "CREATE UNIQUE INDEX analytics_summary_computed_at_idx ON analytics_summary (computed_at)"
    )
  end

  def down do
    # Drop materialized view
    execute("DROP MATERIALIZED VIEW IF EXISTS analytics_summary")

    # Drop tables in reverse order
    drop(table(:analytics_insights))
    drop(table(:platform_health_snapshots))
    drop(table(:quality_debt_metrics))
    drop(table(:agent_analytics))
    drop(table(:session_analytics))
  end
end
