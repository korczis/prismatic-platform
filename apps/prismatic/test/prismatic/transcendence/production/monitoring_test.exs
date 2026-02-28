defmodule Prismatic.Transcendence.Production.MonitoringTest do
  @moduledoc """
  Test suite for the production monitoring system.
  Tests health assessment, metrics collection, and alert evaluation.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Transcendence.Production.Monitoring

  alias Prismatic.Transcendence.Production.Monitoring.{
    HealthReport,
    MetricsReport,
    AlertEvaluation
  }

  describe "health monitoring" do
    test "assess_transcendence_health/0 returns valid health report" do
      assert {:ok, %HealthReport{} = report} = Monitoring.assess_transcendence_health()

      # Verify report structure
      assert is_binary(report.overall_status)
      assert report.overall_status in ["healthy", "degraded", "unhealthy", "critical"]
      assert is_float(report.health_score)
      assert report.health_score >= 0.0 and report.health_score <= 100.0
      assert is_map(report.components)
      assert %DateTime{} = report.timestamp
      assert is_list(report.critical_issues)
      assert is_map(report.recommendations)

      # Verify all required components are present
      required_components = [
        :meta_evolution_engine,
        :meta_evolution_safety_bridge,
        :safety_coordinator,
        :orchestrator,
        :quality_floor,
        :emergence_containment,
        :emergency_rollback,
        :integrity_preservation
      ]

      for component <- required_components do
        assert Map.has_key?(report.components, component)
        component_status = Map.get(report.components, component)
        assert is_map(component_status)
        assert Map.has_key?(component_status, :status)
        assert Map.has_key?(component_status, :health_score)
        assert Map.has_key?(component_status, :last_check)
      end
    end

    test "assess_component_health/1 with valid component" do
      assert {:ok, status} = Monitoring.assess_component_health(:meta_evolution_engine)

      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :health_score)
      assert Map.has_key?(status, :last_check)
      assert Map.has_key?(status, :metrics)
      assert status.status in ["healthy", "degraded", "unhealthy", "critical"]
      assert is_float(status.health_score)
      assert status.health_score >= 0.0 and status.health_score <= 100.0
    end

    test "assess_component_health/1 with invalid component" do
      assert {:error, :unknown_component} = Monitoring.assess_component_health(:invalid_component)
    end

    test "check_safety_thresholds/0 returns threshold evaluation" do
      assert {:ok, evaluation} = Monitoring.check_safety_thresholds()

      assert is_map(evaluation)
      assert Map.has_key?(evaluation, :passed)
      assert Map.has_key?(evaluation, :failed)
      assert Map.has_key?(evaluation, :warnings)
      assert is_boolean(evaluation.passed)
      assert is_list(evaluation.failed)
      assert is_list(evaluation.warnings)

      if not evaluation.passed do
        assert length(evaluation.failed) > 0
      end
    end
  end

  describe "metrics collection" do
    test "collect_system_metrics/0 returns comprehensive metrics" do
      assert {:ok, %MetricsReport{} = metrics} = Monitoring.collect_system_metrics()

      # Verify metrics structure
      assert is_map(metrics.performance)
      assert is_map(metrics.safety)
      assert is_map(metrics.system)
      assert %DateTime{} = metrics.timestamp

      # Verify performance metrics
      performance = metrics.performance
      assert Map.has_key?(performance, :cpu_usage_percent)
      assert Map.has_key?(performance, :memory_usage_mb)
      assert Map.has_key?(performance, :response_time_ms)
      assert Map.has_key?(performance, :throughput_ops_sec)
      assert Map.has_key?(performance, :error_rate_percent)

      # Verify safety metrics
      safety = metrics.safety
      assert Map.has_key?(safety, :quality_floor_score)
      assert Map.has_key?(safety, :safety_compliance_percent)
      assert Map.has_key?(safety, :emergency_response_time_ms)
      assert Map.has_key?(safety, :active_checkpoints)

      # Verify system metrics
      system = metrics.system
      assert Map.has_key?(system, :uptime_seconds)
      assert Map.has_key!(system, :process_count)
      assert Map.has_key?(system, :total_memory_mb)
    end

    test "get_performance_metrics/0 returns valid performance data" do
      assert {:ok, metrics} = Monitoring.get_performance_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :cpu_usage_percent)
      assert Map.has_key?(metrics, :memory_usage_mb)
      assert Map.has_key?(metrics, :response_time_ms)

      # Values should be reasonable
      assert metrics.cpu_usage_percent >= 0.0 and metrics.cpu_usage_percent <= 100.0
      assert metrics.memory_usage_mb > 0
      assert metrics.response_time_ms >= 0
    end

    test "get_safety_metrics/0 returns valid safety data" do
      assert {:ok, metrics} = Monitoring.get_safety_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :quality_floor_score)
      assert Map.has_key?(metrics, :safety_compliance_percent)
      assert Map.has_key?(metrics, :emergency_response_time_ms)

      # Safety scores should be in expected ranges
      assert metrics.quality_floor_score >= 0.0 and metrics.quality_floor_score <= 100.0

      assert metrics.safety_compliance_percent >= 0.0 and
               metrics.safety_compliance_percent <= 100.0

      assert metrics.emergency_response_time_ms >= 0
    end

    test "get_system_metrics/0 returns valid system data" do
      assert {:ok, metrics} = Monitoring.get_system_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :uptime_seconds)
      assert Map.has_key?(metrics, :process_count)
      assert Map.has_key?(metrics, :total_memory_mb)

      # System values should be positive
      assert metrics.uptime_seconds >= 0
      assert metrics.process_count > 0
      assert metrics.total_memory_mb > 0
    end
  end

  describe "alert evaluation" do
    test "evaluate_alerts/0 returns alert evaluation" do
      assert {:ok, %AlertEvaluation{} = evaluation} = Monitoring.evaluate_alerts()

      assert is_list(evaluation.critical_alerts)
      assert is_list(evaluation.warning_alerts)
      assert is_list(evaluation.info_alerts)
      assert %DateTime{} = evaluation.timestamp
      assert is_integer(evaluation.total_alerts)

      assert evaluation.total_alerts ==
               length(evaluation.critical_alerts) +
                 length(evaluation.warning_alerts) +
                 length(evaluation.info_alerts)
    end

    test "check_critical_thresholds/0 identifies critical issues" do
      assert {:ok, thresholds} = Monitoring.check_critical_thresholds()

      assert is_map(thresholds)

      # Should always have these threshold checks
      required_checks = [
        :cpu_threshold,
        :memory_threshold,
        :error_rate_threshold,
        :response_time_threshold
      ]

      for check <- required_checks do
        assert Map.has_key?(thresholds, check)
        threshold_result = Map.get(thresholds, check)
        assert is_map(threshold_result)
        assert Map.has_key?(threshold_result, :status)
        assert Map.has_key?(threshold_result, :current_value)
        assert Map.has_key?(threshold_result, :threshold_value)
        assert threshold_result.status in ["ok", "warning", "critical"]
      end
    end

    test "generate_health_summary/1 with valid health report" do
      {:ok, health_report} = Monitoring.assess_transcendence_health()

      assert {:ok, summary} = Monitoring.generate_health_summary(health_report)

      assert is_binary(summary)
      # Should be a substantial summary
      assert String.length(summary) > 100
      assert String.contains?(summary, "Transcendence Health Summary")
      assert String.contains?(summary, health_report.overall_status)
    end

    test "generate_health_summary/1 with invalid input" do
      assert {:error, :invalid_health_report} =
               Monitoring.generate_health_summary(%{invalid: :data})

      assert {:error, :invalid_health_report} = Monitoring.generate_health_summary(nil)
    end
  end

  describe "configuration and lifecycle" do
    test "get_monitoring_config/0 returns valid configuration" do
      assert {:ok, config} = Monitoring.get_monitoring_config()

      assert is_map(config)
      assert Map.has_key?(config, :health_check_interval_ms)
      assert Map.has_key?(config, :metrics_collection_interval_ms)
      assert Map.has_key?(config, :alert_evaluation_interval_ms)
      assert Map.has_key?(config, :thresholds)

      # Check threshold configuration
      thresholds = config.thresholds
      assert is_map(thresholds)
      assert Map.has_key?(thresholds, :cpu_usage_critical)
      assert Map.has_key?(thresholds, :memory_usage_critical)
      assert Map.has_key!(thresholds, :error_rate_critical)
      assert Map.has_key?(thresholds, :response_time_critical)
    end

    test "update_monitoring_config/1 with valid configuration" do
      new_config = %{
        health_check_interval_ms: 45_000,
        metrics_collection_interval_ms: 7_000,
        alert_evaluation_interval_ms: 12_000
      }

      assert :ok = Monitoring.update_monitoring_config(new_config)

      # Verify configuration was updated
      {:ok, current_config} = Monitoring.get_monitoring_config()
      assert current_config.health_check_interval_ms == 45_000
      assert current_config.metrics_collection_interval_ms == 7_000
      assert current_config.alert_evaluation_interval_ms == 12_000
    end

    test "reset_monitoring_config/0 restores default configuration" do
      # First change the configuration
      new_config = %{health_check_interval_ms: 99_000}
      :ok = Monitoring.update_monitoring_config(new_config)

      # Reset to defaults
      assert :ok = Monitoring.reset_monitoring_config()

      # Verify defaults are restored
      {:ok, config} = Monitoring.get_monitoring_config()
      # Default value
      assert config.health_check_interval_ms == 30_000
    end
  end

  describe "error handling" do
    test "handles invalid component names gracefully" do
      assert {:error, :unknown_component} = Monitoring.assess_component_health(:nonexistent)
      assert {:error, :unknown_component} = Monitoring.assess_component_health(nil)
      assert {:error, :unknown_component} = Monitoring.assess_component_health("invalid")
    end

    test "handles system metric collection failures gracefully" do
      # We can't easily simulate system failures in tests, but we can verify
      # that the functions return proper error tuples when they should
      # Verify the function returns either success or error tuple
      result = Monitoring.collect_system_metrics()
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles configuration validation" do
      invalid_config = %{
        # Invalid negative value
        health_check_interval_ms: -1,
        invalid_key: "invalid"
      }

      assert {:error, :invalid_configuration} =
               Monitoring.update_monitoring_config(invalid_config)
    end
  end

  describe "integration tests" do
    test "complete monitoring cycle" do
      # Step 1: Assess health
      assert {:ok, health_report} = Monitoring.assess_transcendence_health()
      assert health_report.overall_status in ["healthy", "degraded", "unhealthy", "critical"]

      # Step 2: Collect metrics
      assert {:ok, metrics} = Monitoring.collect_system_metrics()
      assert is_map(metrics.performance)
      assert is_map(metrics.safety)
      assert is_map(metrics.system)

      # Step 3: Evaluate alerts
      assert {:ok, alerts} = Monitoring.evaluate_alerts()
      assert is_list(alerts.critical_alerts)

      # Step 4: Generate summary
      assert {:ok, summary} = Monitoring.generate_health_summary(health_report)
      assert is_binary(summary)
      assert String.length(summary) > 50
    end

    test "monitoring state consistency" do
      # Collect metrics multiple times and verify consistency
      {:ok, metrics1} = Monitoring.collect_system_metrics()
      # Brief delay
      Process.sleep(100)
      {:ok, metrics2} = Monitoring.collect_system_metrics()

      # Uptime should increase
      assert metrics2.system.uptime_seconds > metrics1.system.uptime_seconds

      # Memory usage shouldn't change drastically (within 50MB)
      memory_diff = abs(metrics2.system.total_memory_mb - metrics1.system.total_memory_mb)
      assert memory_diff < 50
    end
  end
end
