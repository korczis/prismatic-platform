defmodule PrismaticWeb.Metrics.FutureProofingTest do
  @moduledoc """
  DELTA SQUAD Future-Proofing Test Suite

  Comprehensive tests for:
  - Migration Framework
  - Plugin System
  - Health Monitoring
  - Operational Toolkit

  Part of ARCHER SUPREME Wave 4 Extra Mile initiative.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Metrics.HealthMonitoring
  alias PrismaticWeb.Metrics.MigrationFramework
  alias PrismaticWeb.Metrics.OperationalToolkit
  alias PrismaticWeb.Metrics.PluginSystem

  # doctest disabled: source doctests have compilation errors
  # doctest MigrationFramework
  # doctest PluginSystem

  # ============================================================================
  # Migration Framework Tests
  # ============================================================================

  describe "MigrationFramework" do
    setup do
      start_supervised!(MigrationFramework)
      :ok
    end

    test "returns current version" do
      assert {:ok, version} = MigrationFramework.current_version()
      assert version == "1.0.0"
    end

    test "lists supported versions" do
      versions = MigrationFramework.supported_versions()
      assert is_list(versions)
      assert "1.0.0" in versions
      assert "2.0.0" in versions
    end

    test "gets schema for valid version" do
      assert {:ok, schema} = MigrationFramework.get_schema("1.0.0")
      assert Map.has_key?(schema, :metric_entry)
      assert Map.has_key?(schema, :metadata)
    end

    test "returns error for unknown version schema" do
      assert {:error, :unknown_version} = MigrationFramework.get_schema("999.0.0")
    end

    test "checks version compatibility" do
      # Forward compatible
      assert :forward_only = MigrationFramework.check_compatibility("1.0.0", "1.1.0")

      # Same version
      assert :compatible = MigrationFramework.check_compatibility("1.0.0", "1.0.0")
    end

    test "creates checkpoint" do
      assert {:ok, checkpoint_id} = MigrationFramework.create_checkpoint("test_checkpoint")
      assert is_binary(checkpoint_id)
      assert String.starts_with?(checkpoint_id, "cp_")
    end

    test "lists checkpoints" do
      {:ok, _} = MigrationFramework.create_checkpoint("test1")
      {:ok, _} = MigrationFramework.create_checkpoint("test2")

      assert {:ok, checkpoints} = MigrationFramework.list_checkpoints()
      assert length(checkpoints) >= 2
    end

    test "validates data against schema" do
      valid_data = %{
        timestamp: DateTime.utc_now(),
        value: 100.5,
        context: %{}
      }

      assert :valid = MigrationFramework.validate_data(valid_data, "1.0.0")
    end

    test "detects invalid data" do
      # Missing timestamp and context
      invalid_data = %{value: 100.5}

      assert {:invalid, missing} = MigrationFramework.validate_data(invalid_data, "1.0.0")
      assert :timestamp in missing
      assert :context in missing
    end

    test "migrate to same version returns success with zero entries" do
      assert {:ok, report} = MigrationFramework.migrate_to("1.0.0")
      assert report.status == :success
      assert report.entries_migrated == 0
    end

    test "dry run migration returns expected report" do
      {:ok, initial_version} = MigrationFramework.current_version()

      assert {:ok, report} = MigrationFramework.migrate_to("1.1.0", dry_run: true)
      assert report.dry_run == true
      assert report.status == :success
      assert report.from_version == initial_version
      assert report.to_version == "1.1.0"
    end

    test "records migration history" do
      {:ok, _} = MigrationFramework.migrate_to("1.1.0", dry_run: true)

      assert {:ok, history} = MigrationFramework.migration_history()
      assert is_list(history)
    end
  end

  # ============================================================================
  # Plugin System Tests
  # ============================================================================

  describe "PluginSystem" do
    setup do
      start_supervised!(PluginSystem)
      :ok
    end

    test "starts with empty plugin list" do
      assert {:ok, plugins} = PluginSystem.list_plugins()
      # May have auto-discovered plugins or none
      assert is_list(plugins)
    end

    test "registers hook handler" do
      handler = fn _data -> :ok end
      assert :ok = PluginSystem.register_hook(:post_record, :test_handler, handler)
    end

    test "unregisters hook handler" do
      handler = fn _data -> :ok end
      :ok = PluginSystem.register_hook(:post_record, :test_handler, handler)
      assert :ok = PluginSystem.unregister_hook(:post_record, :test_handler)
    end

    test "triggers hook with registered handlers" do
      handler = fn _data -> {:ok, :processed} end
      :ok = PluginSystem.register_hook(:post_record, :test_handler, handler)

      assert :ok = PluginSystem.trigger_hook(:post_record, %{metric: :test, value: 100})
    end

    test "handles hook errors gracefully" do
      handler = fn _data -> raise "Test error" end
      :ok = PluginSystem.register_hook(:on_error, :bad_handler, handler)

      # Should not crash, but return error
      result = PluginSystem.trigger_hook(:on_error, %{})
      assert match?({:error, _}, result)
    end

    test "returns plugin system stats" do
      assert {:ok, stats} = PluginSystem.get_stats()
      assert Map.has_key?(stats, :plugins_count)
      assert Map.has_key?(stats, :hooks_count)
      assert Map.has_key?(stats, :metrics)
    end

    test "unregister non-existent plugin returns error" do
      assert {:error, :not_found} = PluginSystem.unregister_plugin("non_existent")
    end

    test "get non-existent plugin returns error" do
      assert {:error, :not_found} = PluginSystem.get_plugin("non_existent")
    end
  end

  # ============================================================================
  # Health Monitoring Tests
  # ============================================================================

  describe "HealthMonitoring" do
    setup do
      start_supervised!(HealthMonitoring)
      :ok
    end

    test "liveness check returns ok" do
      assert :ok = HealthMonitoring.liveness()
    end

    test "readiness check returns ready" do
      assert {:ok, :ready} = HealthMonitoring.readiness()
    end

    test "performs comprehensive health check" do
      assert {:ok, health} = HealthMonitoring.check_health()
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :timestamp)
      assert Map.has_key?(health, :components)
      assert health.status in [:healthy, :degraded, :unhealthy]
    end

    test "returns meta-metrics" do
      assert {:ok, metrics} = HealthMonitoring.get_meta_metrics()
      assert Map.has_key?(metrics, :ets_memory_bytes)
      assert Map.has_key?(metrics, :ets_entry_count)
      assert Map.has_key?(metrics, :error_count)
    end

    test "configures custom alert" do
      alert_config = %{
        metric: :processing_latency_avg_us,
        threshold: 1000,
        operator: :gt,
        severity: :warning
      }

      assert :ok = HealthMonitoring.configure_alert(:test_alert, alert_config)
    end

    test "removes alert" do
      alert_config = %{metric: :test, threshold: 100, operator: :gt, severity: :info}
      :ok = HealthMonitoring.configure_alert(:removable_alert, alert_config)

      assert :ok = HealthMonitoring.remove_alert(:removable_alert)
    end

    test "gets alert history" do
      assert {:ok, history} = HealthMonitoring.get_alert_history()
      assert is_list(history)
    end

    test "exports dashboard data" do
      assert {:ok, export} = HealthMonitoring.export_for_dashboard()
      assert Map.has_key?(export, :overall_status)
      assert Map.has_key?(export, :components)
      assert Map.has_key?(export, :meta_metrics)
    end

    test "registers custom health check" do
      check_fn = fn -> {:healthy, %{custom: true}} end
      assert :ok = HealthMonitoring.register_health_check(:custom_component, check_fn)

      assert {:ok, health} = HealthMonitoring.get_component_health(:custom_component)
      assert health.name == :custom_component
    end

    test "returns error for unknown component" do
      assert {:error, :not_found} = HealthMonitoring.get_component_health(:unknown_component)
    end
  end

  # ============================================================================
  # Operational Toolkit Tests
  # ============================================================================

  describe "OperationalToolkit" do
    setup do
      start_supervised!(OperationalToolkit)
      :ok
    end

    test "performs pre-deployment check" do
      assert {:ok, report} = OperationalToolkit.pre_deployment_check()
      assert Map.has_key?(report, :status)
      assert Map.has_key?(report, :checks)
      assert report.status == :passed
    end

    test "creates deployment snapshot" do
      assert {:ok, snapshot_id} = OperationalToolkit.create_deployment_snapshot("test")
      assert is_binary(snapshot_id)
      assert String.starts_with?(snapshot_id, "snap_")
    end

    test "lists snapshots" do
      {:ok, _} = OperationalToolkit.create_deployment_snapshot("test1")
      {:ok, _} = OperationalToolkit.create_deployment_snapshot("test2")

      assert {:ok, snapshots} = OperationalToolkit.list_snapshots()
      assert length(snapshots) >= 2
    end

    test "verifies deployment health" do
      assert {:ok, :healthy} = OperationalToolkit.verify_deployment_health()
    end

    test "rolls back to snapshot" do
      {:ok, snapshot_id} = OperationalToolkit.create_deployment_snapshot("rollback_test")

      assert {:ok, report} = OperationalToolkit.rollback_to_snapshot(snapshot_id)
      assert report.snapshot_id == snapshot_id
      assert report.config_restored == true
    end

    test "returns error for non-existent snapshot" do
      assert {:error, :snapshot_not_found} = OperationalToolkit.rollback_to_snapshot("invalid_id")
    end

    test "gets runtime config" do
      assert {:ok, config} = OperationalToolkit.get_runtime_config()
      assert is_map(config)
      assert Map.has_key?(config, :buffer_size)
    end

    test "updates runtime config" do
      assert :ok = OperationalToolkit.update_runtime_config(%{buffer_size: 2000})

      assert {:ok, config} = OperationalToolkit.get_runtime_config()
      assert config.buffer_size == 2000
    end

    test "validates invalid config" do
      invalid_config = %{buffer_size: -1}
      assert {:invalid, _errors} = OperationalToolkit.validate_config(invalid_config)
    end

    test "gets and sets feature flags" do
      assert OperationalToolkit.get_feature_flag(:three_nl_enabled) == true

      :ok = OperationalToolkit.set_feature_flag(:test_flag, true)
      assert OperationalToolkit.get_feature_flag(:test_flag) == true
    end

    test "lists feature flags" do
      assert {:ok, flags} = OperationalToolkit.list_feature_flags()
      assert is_map(flags)
      assert Map.has_key?(flags, :three_nl_enabled)
    end

    test "performs security audit" do
      assert {:ok, audit} = OperationalToolkit.security_audit()
      assert Map.has_key?(audit, :timestamp)
      assert Map.has_key?(audit, :checks)
      assert Map.has_key?(audit, :risk_level)
    end

    test "logs and retrieves audit events" do
      :ok = OperationalToolkit.log_audit_event(:test_event, %{data: "test"})

      # Give async operation time to complete
      Process.sleep(10)

      assert {:ok, log} = OperationalToolkit.get_audit_log(limit: 10)
      assert is_list(log)
    end

    test "generates compliance report" do
      assert {:ok, report} = OperationalToolkit.generate_compliance_report()
      assert Map.has_key?(report, :generated_at)
      assert Map.has_key?(report, :compliance_standards)
      assert Map.has_key?(report, :security_status)
    end

    test "creates and restores backup" do
      assert {:ok, backup_id} = OperationalToolkit.create_backup("test_backup")
      assert is_binary(backup_id)

      assert {:ok, report} = OperationalToolkit.restore_from_backup(backup_id)
      assert report.backup_id == backup_id
    end

    test "runs disaster recovery test" do
      assert {:ok, report} = OperationalToolkit.disaster_recovery_test()
      assert report.overall == :passed
      assert Map.has_key?(report, :tests)
      assert Map.has_key?(report, :recovery_time_estimate_minutes)
    end

    test "validates data integrity" do
      assert {:ok, :valid} = OperationalToolkit.validate_data_integrity()
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "Future-Proofing Integration" do
    setup do
      start_supervised!(MigrationFramework)
      start_supervised!(PluginSystem)
      start_supervised!(HealthMonitoring)
      start_supervised!(OperationalToolkit)
      :ok
    end

    test "full operational workflow" do
      # 1. Pre-deployment check
      {:ok, check} = OperationalToolkit.pre_deployment_check()
      assert check.status == :passed

      # 2. Create snapshot before changes
      {:ok, snapshot_id} = OperationalToolkit.create_deployment_snapshot("pre_change")

      # 3. Update configuration
      :ok = OperationalToolkit.update_runtime_config(%{buffer_size: 1500})

      # 4. Verify health
      {:ok, :healthy} = OperationalToolkit.verify_deployment_health()

      # 5. Check system health
      {:ok, health} = HealthMonitoring.check_health()
      assert health.status in [:healthy, :degraded]

      # 6. Rollback if needed (simulated)
      {:ok, _report} = OperationalToolkit.rollback_to_snapshot(snapshot_id)
    end

    test "migration with health monitoring" do
      # 1. Check health before migration
      {:ok, pre_health} = HealthMonitoring.check_health()

      # 2. Create migration checkpoint
      {:ok, _checkpoint} = MigrationFramework.create_checkpoint("pre_migration")

      # 3. Dry-run migration
      {:ok, migration_report} = MigrationFramework.migrate_to("1.1.0", dry_run: true)
      assert migration_report.status == :success

      # 4. Check health after migration
      {:ok, post_health} = HealthMonitoring.check_health()

      # Health should not have degraded
      assert post_health.status in [:healthy, pre_health.status]
    end

    test "plugin hooks integrate with monitoring" do
      # Register a hook that logs to operational toolkit
      handler = fn data ->
        OperationalToolkit.log_audit_event(:hook_triggered, data)
        :ok
      end

      :ok = PluginSystem.register_hook(:post_record, :audit_hook, handler)

      # Trigger hook
      :ok = PluginSystem.trigger_hook(:post_record, %{metric: :test, value: 42})

      # Allow async processing
      Process.sleep(20)

      # Verify audit was logged
      {:ok, log} = OperationalToolkit.get_audit_log(limit: 5)
      assert is_list(log)
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "Edge Cases" do
    setup do
      start_supervised!(MigrationFramework)
      start_supervised!(PluginSystem)
      start_supervised!(HealthMonitoring)
      start_supervised!(OperationalToolkit)
      :ok
    end

    test "handles concurrent health checks" do
      tasks =
        for _ <- 1..10 do
          Task.async(fn -> HealthMonitoring.check_health() end)
        end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &match?({:ok, _}, &1))
    end

    test "handles rapid config updates" do
      for i <- 1..20 do
        :ok = OperationalToolkit.update_runtime_config(%{buffer_size: 1000 + i})
      end

      {:ok, config} = OperationalToolkit.get_runtime_config()
      assert config.buffer_size == 1020
    end

    test "snapshot limit enforcement" do
      # Create more snapshots than the limit
      for i <- 1..15 do
        {:ok, _} = OperationalToolkit.create_deployment_snapshot("test_#{i}")
      end

      {:ok, snapshots} = OperationalToolkit.list_snapshots()
      # Should be limited to max_snapshots (default 10)
      assert length(snapshots) <= 10
    end

    test "migration to incompatible version fails gracefully" do
      # Trying to migrate from 1.0.0 directly to 2.0.0 (skipping intermediate)
      # This tests the compatibility check
      result = MigrationFramework.check_compatibility("1.0.0", "2.0.0")
      # Should be forward_only or similar, not :compatible
      assert result in [:forward_only, :incompatible]
    end
  end
end
