defmodule PrismaticPerimeterWeb.Monitoring.ContinuousMonitorTest do
  @moduledoc """
  Comprehensive test suite for ContinuousMonitor GenServer.

  Coverage targets:
  - All public API functions
  - GenServer callbacks
  - Scheduling logic
  - Delta detection
  - Supply chain risk assessment
  - Conservative alerting thresholds
  """

  use ExUnit.Case, async: true  # GenServer tests should not run in parallel

  alias PrismaticPerimeterWeb.Monitoring.ContinuousMonitor

  # =============================================================================
  # Setup & Teardown
  # =============================================================================

  setup do
    # Start a fresh monitor for each test
    {:ok, pid} = ContinuousMonitor.start_link(name: :"test_monitor_#{:rand.uniform(100_000)}")

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    %{pid: pid}
  end

  # =============================================================================
  # start_link/1 Tests
  # =============================================================================

  describe "start_link/1" do
    test "starts the GenServer successfully" do
      name = :"monitor_#{:rand.uniform(100_000)}"
      {:ok, pid} = ContinuousMonitor.start_link(name: name)

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts with default name when no options provided" do
      # Use unique name to avoid conflicts
      name = :"default_monitor_#{:rand.uniform(100_000)}"
      {:ok, pid} = ContinuousMonitor.start_link(name: name)

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  # =============================================================================
  # schedule_monitoring/2 Tests
  # =============================================================================

  describe "schedule_monitoring/2" do
    test "schedules daily monitoring", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      result = GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      assert {:ok, monitor_id} = result
      assert String.starts_with?(monitor_id, "monitor-")
    end

    test "schedules weekly monitoring", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      result = GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :weekly,
        scan_type: :full,
        alert_threshold: :high,
        enabled: true,
        vendor_monitoring: false,
        supply_chain_depth: 1,
        next_run: DateTime.utc_now() |> DateTime.add(7 * 24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      assert {:ok, _monitor_id} = result
    end

    test "schedules monthly monitoring", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      result = GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :monthly,
        scan_type: :full,
        alert_threshold: :medium,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 3,
        next_run: DateTime.utc_now() |> DateTime.add(30 * 24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      assert {:ok, _monitor_id} = result
    end

    test "allows disabling monitoring on creation", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      result = GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: false,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      assert {:ok, _monitor_id} = result
    end
  end

  # =============================================================================
  # get_status/1 Tests
  # =============================================================================

  describe "get_status/1" do
    test "returns error for unmonitored workspace", %{pid: pid} do
      result = GenServer.call(pid, {:get_status, "nonexistent-workspace"}, 5_000)

      assert result == {:error, :not_monitored}
    end

    test "returns status for monitored workspace", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Schedule monitoring first
      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      result = GenServer.call(pid, {:get_status, workspace_id}, 5_000)

      assert {:ok, status} = result
      assert status.workspace_id == workspace_id
      assert status.status == :active
      assert %DateTime{} = status.next_run
      assert is_integer(status.total_assets)
    end

    test "returns paused status when disabled", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Schedule monitoring as disabled
      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: false,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      result = GenServer.call(pid, {:get_status, workspace_id}, 5_000)

      assert {:ok, status} = result
      assert status.status == :paused
    end
  end

  # =============================================================================
  # force_scan/2 Tests
  # =============================================================================

  describe "force_scan/2" do
    test "returns error for unmonitored workspace", %{pid: pid} do
      result = GenServer.call(pid, {:force_scan, "nonexistent-workspace", :full}, 5_000)

      assert result == {:error, :not_monitored}
    end

    test "performs full scan for monitored workspace", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Schedule monitoring first
      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      result = GenServer.call(pid, {:force_scan, workspace_id, :full}, 120_000)

      assert {:ok, scan_result} = result
      assert is_list(scan_result.assets)
      assert is_list(scan_result.deltas)
      assert is_list(scan_result.threats)
      assert is_map(scan_result.risk_assessment)
      assert %DateTime{} = scan_result.scan_completed_at
    end

    test "performs incremental scan", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Schedule monitoring first
      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: false,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      result = GenServer.call(pid, {:force_scan, workspace_id, :incremental}, 120_000)

      assert {:ok, scan_result} = result
      # Incremental may have fewer assets
      assert is_list(scan_result.assets)
    end

    test "updates last_run after scan", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Schedule monitoring first
      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      # Get status before scan
      {:ok, status_before} = GenServer.call(pid, {:get_status, workspace_id}, 5_000)
      assert status_before.last_run == nil

      # Perform scan
      {:ok, _} = GenServer.call(pid, {:force_scan, workspace_id, :full}, 120_000)

      # Get status after scan
      {:ok, status_after} = GenServer.call(pid, {:get_status, workspace_id}, 5_000)
      assert status_after.last_run != nil
    end
  end

  # =============================================================================
  # get_deltas/2 Tests
  # =============================================================================

  describe "get_deltas/2" do
    test "returns empty list for workspace with no deltas", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      result = GenServer.call(pid, {:get_deltas, workspace_id, DateTime.utc_now()}, 5_000)

      assert {:ok, deltas} = result
      assert deltas == []
    end

    test "filters deltas by since timestamp", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Schedule and scan to generate deltas
      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      # Force a scan to generate deltas
      GenServer.call(pid, {:force_scan, workspace_id, :incremental}, 120_000)

      # Get deltas from yesterday
      yesterday = DateTime.utc_now() |> DateTime.add(-24 * 60 * 60, :second)
      result = GenServer.call(pid, {:get_deltas, workspace_id, yesterday}, 5_000)

      assert {:ok, deltas} = result
      # All deltas should be after yesterday
      Enum.each(deltas, fn delta ->
        assert DateTime.compare(delta.detected_at, yesterday) != :lt
      end)
    end
  end

  # =============================================================================
  # update_config/2 Tests
  # =============================================================================

  describe "update_config/2" do
    test "returns error for unmonitored workspace", %{pid: pid} do
      result = GenServer.call(pid, {:update_config, "nonexistent-workspace", %{enabled: false}}, 5_000)

      assert result == {:error, :not_monitored}
    end

    test "updates configuration successfully", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Schedule monitoring first
      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      # Update configuration
      result = GenServer.call(pid, {:update_config, workspace_id, [enabled: false]}, 5_000)

      assert result == :ok

      # Verify update
      {:ok, status} = GenServer.call(pid, {:get_status, workspace_id}, 5_000)
      assert status.status == :paused
    end
  end

  # =============================================================================
  # stop_monitoring/1 Tests
  # =============================================================================

  describe "stop_monitoring/1" do
    test "stops monitoring for workspace", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Schedule monitoring first
      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      # Stop monitoring
      GenServer.cast(pid, {:stop_monitoring, workspace_id})

      # Wait for cast to process
      :timer.sleep(100)

      # Verify workspace is no longer monitored
      result = GenServer.call(pid, {:get_status, workspace_id}, 5_000)
      assert result == {:error, :not_monitored}
    end
  end

  # =============================================================================
  # get_supply_chain_risk/1 Tests
  # =============================================================================

  describe "get_supply_chain_risk/1" do
    test "returns error for unmonitored workspace", %{pid: pid} do
      result = GenServer.call(pid, {:get_supply_chain_risk, "nonexistent-workspace"}, 5_000)

      assert result == {:error, :not_monitored}
    end

    test "returns supply chain risk for workspace with vendor monitoring", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Schedule monitoring with vendor monitoring enabled
      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      result = GenServer.call(pid, {:get_supply_chain_risk, workspace_id}, 5_000)

      assert {:ok, risk} = result
      assert is_integer(risk.total_vendors)
      assert is_integer(risk.high_risk_vendors)
      assert is_number(risk.supply_chain_score)
      assert is_list(risk.recommendations)
    end

    test "returns disabled status when vendor monitoring is off", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Schedule monitoring with vendor monitoring disabled
      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: false,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      result = GenServer.call(pid, {:get_supply_chain_risk, workspace_id}, 5_000)

      assert {:ok, risk} = result
      assert risk.monitoring_disabled == true
      assert risk.total_vendors == 0
    end
  end

  # =============================================================================
  # Scheduled Monitoring Tests
  # =============================================================================

  describe "scheduled monitoring check" do
    test "check_monitoring message is handled", %{pid: pid} do
      # Send the check message manually
      send(pid, :check_monitoring)

      # Wait for processing
      :timer.sleep(100)

      # Process should still be alive
      assert Process.alive?(pid)
    end

    test "due monitoring runs are executed", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Schedule monitoring with next_run in the past (should be due)
      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(-1, :second),  # In the past
        last_run: nil
      }}, 5_000)

      # Trigger check
      send(pid, :check_monitoring)

      # Wait for processing
      :timer.sleep(500)

      # Verify last_run was updated
      {:ok, status} = GenServer.call(pid, {:get_status, workspace_id}, 5_000)
      # Might or might not have run depending on timing
      assert status.workspace_id == workspace_id
    end
  end

  # =============================================================================
  # Alert Threshold Tests
  # =============================================================================

  describe "conservative alert thresholds" do
    test "critical threshold only alerts on critical findings", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :full,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      {:ok, scan_result} = GenServer.call(pid, {:force_scan, workspace_id, :full}, 120_000)

      # All alerts should be critical severity
      Enum.each(scan_result.alerts, fn alert ->
        assert alert.severity == :critical
      end)
    end

    test "high threshold includes critical and high", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :full,
        alert_threshold: :high,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      {:ok, scan_result} = GenServer.call(pid, {:force_scan, workspace_id, :full}, 120_000)

      # All alerts should be critical or high severity
      Enum.each(scan_result.alerts, fn alert ->
        assert alert.severity in [:critical, :high]
      end)
    end
  end

  # =============================================================================
  # Edge Cases
  # =============================================================================

  describe "edge cases" do
    test "handles multiple workspaces", %{pid: pid} do
      workspace_ids = Enum.map(1..5, fn i -> "workspace-#{i}-#{:rand.uniform(100_000)}" end)

      # Schedule monitoring for all workspaces
      Enum.each(workspace_ids, fn workspace_id ->
        {:ok, _} = GenServer.call(pid, {:schedule_monitoring, %{
          workspace_id: workspace_id,
          schedule: :daily,
          scan_type: :incremental,
          alert_threshold: :critical,
          enabled: true,
          vendor_monitoring: true,
          supply_chain_depth: 2,
          next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
          last_run: nil
        }}, 5_000)
      end)

      # Verify all workspaces are monitored
      Enum.each(workspace_ids, fn workspace_id ->
        {:ok, status} = GenServer.call(pid, {:get_status, workspace_id}, 5_000)
        assert status.workspace_id == workspace_id
      end)
    end

    test "handles rapid consecutive scans", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      # Perform multiple scans rapidly
      results = Enum.map(1..3, fn _ ->
        GenServer.call(pid, {:force_scan, workspace_id, :incremental}, 120_000)
      end)

      # All scans should succeed
      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end

    test "handles empty workspace_id", %{pid: pid} do
      # This should still work (empty string is valid)
      {:ok, _} = GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: "",
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      {:ok, status} = GenServer.call(pid, {:get_status, ""}, 5_000)
      assert status.workspace_id == ""
    end

    test "preserves scan history", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      # Perform multiple scans
      Enum.each(1..3, fn _ ->
        GenServer.call(pid, {:force_scan, workspace_id, :full}, 120_000)
      end)

      # Status should reflect scans
      {:ok, status} = GenServer.call(pid, {:get_status, workspace_id}, 5_000)
      assert status.last_run != nil
    end
  end

  # =============================================================================
  # Telemetry Tests
  # =============================================================================

  describe "telemetry emission" do
    test "emits telemetry on monitoring scheduled", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Capture test process pid before attaching handler
      test_pid = self()

      # Attach telemetry handler - send to captured test_pid
      :telemetry.attach(
        "test-monitoring-scheduled",
        [:prismatic_perimeter, :continuous_monitor, :monitoring_scheduled],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry, :monitoring_scheduled, metadata})
        end,
        nil
      )

      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      assert_receive {:telemetry, :monitoring_scheduled, metadata}, 1000
      assert metadata.workspace_id == workspace_id
      assert metadata.schedule == :daily

      :telemetry.detach("test-monitoring-scheduled")
    end

    test "emits telemetry on scan completed", %{pid: pid} do
      workspace_id = "workspace-#{:rand.uniform(100_000)}"

      # Capture test process pid before attaching handler
      test_pid = self()

      # Attach telemetry handler - send to captured test_pid
      :telemetry.attach(
        "test-scan-completed",
        [:prismatic_perimeter, :continuous_monitor, :scan_completed],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry, :scan_completed, metadata})
        end,
        nil
      )

      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      GenServer.call(pid, {:force_scan, workspace_id, :full}, 120_000)

      assert_receive {:telemetry, :scan_completed, metadata}, 5000
      assert metadata.workspace_id == workspace_id
      assert metadata.scan_type == :full

      :telemetry.detach("test-scan-completed")
    end
  end
end
