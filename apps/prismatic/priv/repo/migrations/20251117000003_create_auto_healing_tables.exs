defmodule Prismatic.Repo.Migrations.CreateAutoHealingTables do
  @moduledoc """
  Create tables for STEROID 6: Auto-Healing & Self-Optimization.

  Tables:
  - healing_attempts - Track healing execution attempts
  - failure_events - Store detected failures
  - optimization_results - Track optimization executions
  - maintenance_tasks - Store maintenance task executions
  - resource_scaling_events - Track auto-healing resource scaling events
  - health_check_results - Store health check results
  """

  use Ecto.Migration

  def up do
    # 1. Healing Attempts Table
    create table(:healing_attempts, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:component, :string, null: false)
      add(:issue, :text)
      add(:protocol, :string, null: false)
      add(:status, :string, null: false)
      add(:started_at, :utc_datetime_usec, null: false)
      add(:completed_at, :utc_datetime_usec)
      add(:duration_ms, :integer)
      add(:attempts, :integer, default: 1)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:healing_attempts, [:component]))
    create(index(:healing_attempts, [:status]))
    create(index(:healing_attempts, [:started_at]))
    create(index(:healing_attempts, [:component, :started_at]))

    # 2. Failure Events Table
    create table(:failure_events, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:component, :string, null: false)
      add(:type, :string, null: false)
      add(:severity, :string, null: false)
      add(:message, :text, null: false)
      add(:detected_at, :utc_datetime_usec, null: false)
      add(:resolved_at, :utc_datetime_usec)
      add(:resolution_method, :string)
      add(:metadata, :map, default: %{})
      add(:is_cascading, :boolean, default: false)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:failure_events, [:component]))
    create(index(:failure_events, [:type]))
    create(index(:failure_events, [:severity]))
    create(index(:failure_events, [:detected_at]))
    create(index(:failure_events, [:component, :detected_at]))
    create(index(:failure_events, [:is_cascading]))

    # 3. Anomaly Detections Table
    create table(:anomaly_detections, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:anomaly_type, :string, null: false)
      add(:component, :string, null: false)
      add(:metric, :string, null: false)
      add(:value, :float, null: false)
      add(:expected_value, :float)
      add(:deviation, :float)
      add(:confidence, :float)
      add(:detected_at, :utc_datetime_usec, null: false)
      add(:acknowledged_at, :utc_datetime_usec)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:anomaly_detections, [:component]))
    create(index(:anomaly_detections, [:anomaly_type]))
    create(index(:anomaly_detections, [:detected_at]))
    create(index(:anomaly_detections, [:component, :detected_at]))

    # 4. Optimization Results Table
    create table(:optimization_results, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:optimization_type, :string, null: false)
      add(:status, :string, null: false)
      add(:improvements, :jsonb, default: "[]")
      add(:metrics_before, :map, default: %{})
      add(:metrics_after, :map, default: %{})
      add(:duration_ms, :integer)
      add(:recommendations, :jsonb, default: "[]")
      add(:executed_at, :utc_datetime_usec, null: false)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:optimization_results, [:optimization_type]))
    create(index(:optimization_results, [:status]))
    create(index(:optimization_results, [:executed_at]))
    create(index(:optimization_results, [:optimization_type, :executed_at]))

    # 5. Maintenance Tasks Table
    create table(:maintenance_tasks, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:task_type, :string, null: false)
      add(:status, :string, null: false)
      add(:scheduled_at, :utc_datetime_usec, null: false)
      add(:started_at, :utc_datetime_usec)
      add(:completed_at, :utc_datetime_usec)
      add(:duration_ms, :integer)
      add(:result, :map, default: %{})
      add(:error, :text)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:maintenance_tasks, [:task_type]))
    create(index(:maintenance_tasks, [:status]))
    create(index(:maintenance_tasks, [:scheduled_at]))
    create(index(:maintenance_tasks, [:task_type, :scheduled_at]))

    # 6. Resource Scaling Events Table (Auto-Healing)
    create table(:resource_scaling_events, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:resource, :string, null: false)
      add(:direction, :string, null: false)
      add(:from_value, :integer, null: false)
      add(:to_value, :integer, null: false)
      add(:reason, :text)
      add(:triggered_by, :string, null: false)
      add(:executed_at, :utc_datetime_usec, null: false)
      add(:status, :string, null: false)
      add(:error, :text)
      add(:cost_impact, :float)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:resource_scaling_events, [:resource]))
    create(index(:resource_scaling_events, [:direction]))
    create(index(:resource_scaling_events, [:triggered_by]))
    create(index(:resource_scaling_events, [:executed_at]))
    create(index(:resource_scaling_events, [:resource, :executed_at]))

    # 7. Health Check Results Table
    create table(:health_check_results, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:check_name, :string, null: false)
      add(:category, :string, null: false)
      add(:status, :string, null: false)
      add(:score, :integer, null: false)
      add(:message, :text)
      add(:details, :map, default: %{})
      add(:duration_ms, :integer)
      add(:checked_at, :utc_datetime_usec, null: false)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:health_check_results, [:check_name]))
    create(index(:health_check_results, [:category]))
    create(index(:health_check_results, [:status]))
    create(index(:health_check_results, [:checked_at]))
    create(index(:health_check_results, [:check_name, :checked_at]))
    create(index(:health_check_results, [:category, :checked_at]))

    # 8. Circuit Breaker States Table
    create table(:circuit_breaker_states, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:service, :string, null: false)
      add(:state, :string, null: false)
      add(:failure_count, :integer, default: 0)
      add(:last_failure_at, :utc_datetime_usec)
      add(:opened_at, :utc_datetime_usec)
      add(:will_retry_at, :utc_datetime_usec)
      add(:threshold, :integer)
      add(:timeout_ms, :integer)

      timestamps(type: :utc_datetime_usec)
    end

    create(unique_index(:circuit_breaker_states, [:service]))
    create(index(:circuit_breaker_states, [:state]))
    create(index(:circuit_breaker_states, [:last_failure_at]))

    # 9. Performance Baselines Table
    create table(:performance_baselines, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:component, :string, null: false)
      add(:metric_name, :string, null: false)
      add(:baseline_value, :float, null: false)
      add(:std_deviation, :float)
      add(:sample_count, :integer)
      add(:computed_at, :utc_datetime_usec, null: false)
      add(:valid_until, :utc_datetime_usec)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:performance_baselines, [:component]))
    create(index(:performance_baselines, [:metric_name]))
    create(index(:performance_baselines, [:computed_at]))
    create(unique_index(:performance_baselines, [:component, :metric_name, :computed_at]))

    # 10. Incident Patterns Table
    create table(:incident_patterns, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:pattern_id, :string, null: false)
      add(:components, {:array, :string}, default: [])
      add(:frequency, :integer, default: 0)
      add(:avg_interval_seconds, :float)
      add(:last_occurrence, :utc_datetime_usec)
      add(:predicted_next, :utc_datetime_usec)
      add(:confidence, :float)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(unique_index(:incident_patterns, [:pattern_id]))
    create(index(:incident_patterns, [:last_occurrence]))
    create(index(:incident_patterns, [:predicted_next]))

    # 11. System Health Snapshots Table
    create table(:system_health_snapshots, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:overall_score, :integer, null: false)
      add(:overall_status, :string, null: false)
      add(:checks_passed, :integer)
      add(:checks_failed, :integer)
      add(:checks_warning, :integer)
      add(:critical_issues, :jsonb, default: "[]")
      add(:warnings, :jsonb, default: "[]")
      add(:recommendations, :jsonb, default: "[]")
      add(:snapshot_at, :utc_datetime_usec, null: false)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:system_health_snapshots, [:snapshot_at]))
    create(index(:system_health_snapshots, [:overall_status]))
    create(index(:system_health_snapshots, [:overall_score]))

    # 12. Recovery Protocols Table (for custom protocols)
    create table(:recovery_protocols, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:component, :string, null: false)
      add(:protocol_name, :string, null: false)
      add(:success_count, :integer, default: 0)
      add(:failure_count, :integer, default: 0)
      add(:avg_duration_ms, :float)
      add(:last_executed_at, :utc_datetime_usec)
      add(:enabled, :boolean, default: true)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(unique_index(:recovery_protocols, [:component, :protocol_name]))
    create(index(:recovery_protocols, [:component]))
    create(index(:recovery_protocols, [:enabled]))
    create(index(:recovery_protocols, [:last_executed_at]))

    # Materialized View for Real-time Health Dashboard
    execute("""
    CREATE MATERIALIZED VIEW auto_healing_dashboard AS
    SELECT
      (SELECT COUNT(*) FROM healing_attempts WHERE started_at > NOW() - INTERVAL '24 hours') as healings_last_24h,
      (SELECT COUNT(*) FROM healing_attempts WHERE status = 'success' AND started_at > NOW() - INTERVAL '24 hours') as successful_healings_24h,
      (SELECT COUNT(*) FROM failure_events WHERE detected_at > NOW() - INTERVAL '24 hours') as failures_last_24h,
      (SELECT COUNT(*) FROM failure_events WHERE resolved_at IS NOT NULL AND detected_at > NOW() - INTERVAL '24 hours') as resolved_failures_24h,
      (SELECT COUNT(*) FROM anomaly_detections WHERE detected_at > NOW() - INTERVAL '24 hours') as anomalies_last_24h,
      (SELECT AVG(overall_score) FROM system_health_snapshots WHERE snapshot_at > NOW() - INTERVAL '24 hours') as avg_health_score_24h,
      (SELECT COUNT(*) FROM resource_scaling_events WHERE executed_at > NOW() - INTERVAL '24 hours') as scaling_events_24h,
      (SELECT COUNT(*) FROM maintenance_tasks WHERE status = 'completed' AND completed_at > NOW() - INTERVAL '24 hours') as maintenance_tasks_24h,
      NOW() as computed_at
    """)

    create(unique_index(:auto_healing_dashboard, [:computed_at]))
  end

  def down do
    # Drop materialized view
    execute("DROP MATERIALIZED VIEW IF EXISTS auto_healing_dashboard")

    # Drop tables in reverse order
    drop(table(:recovery_protocols))
    drop(table(:system_health_snapshots))
    drop(table(:incident_patterns))
    drop(table(:performance_baselines))
    drop(table(:circuit_breaker_states))
    drop(table(:health_check_results))
    drop(table(:resource_scaling_events))
    drop(table(:maintenance_tasks))
    drop(table(:optimization_results))
    drop(table(:anomaly_detections))
    drop(table(:failure_events))
    drop(table(:healing_attempts))
  end
end
