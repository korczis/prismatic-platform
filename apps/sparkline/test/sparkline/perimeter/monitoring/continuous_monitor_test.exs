defmodule Sparkline.Perimeter.Monitoring.ContinuousMonitorTest do
  use ExUnit.Case, async: true

  alias Sparkline.Perimeter.Monitoring.ContinuousMonitor

  setup do
    # Start a test instance of the monitor
    {:ok, pid} =
      ContinuousMonitor.start_link(
        name: :test_monitor,
        check_interval: 60_000
      )

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    {:ok, monitor: pid}
  end

  describe "start_monitoring/2" do
    test "starts monitoring for a new perimeter", %{monitor: _monitor} do
      perimeter_id = "test-perimeter-#{:rand.uniform(1000)}"

      config = %{
        scan_interval: 300,
        alert_thresholds: %{
          critical: %{new_vulnerabilities: 1}
        }
      }

      assert {:ok, ^perimeter_id} =
               GenServer.call(:test_monitor, {:start_monitoring, perimeter_id, config}, 5_000)
    end

    test "can start multiple perimeters", %{monitor: _monitor} do
      perimeter1 = "test-perimeter-1"
      perimeter2 = "test-perimeter-2"

      assert {:ok, ^perimeter1} =
               GenServer.call(:test_monitor, {:start_monitoring, perimeter1, %{}}, 5_000)

      assert {:ok, ^perimeter2} =
               GenServer.call(:test_monitor, {:start_monitoring, perimeter2, %{}}, 5_000)
    end
  end

  describe "stop_monitoring/1" do
    test "stops monitoring for a perimeter", %{monitor: _monitor} do
      perimeter_id = "test-perimeter-stop"

      # Start monitoring first
      {:ok, ^perimeter_id} =
        GenServer.call(:test_monitor, {:start_monitoring, perimeter_id, %{}}, 5_000)

      # Then stop it
      assert :ok = GenServer.call(:test_monitor, {:stop_monitoring, perimeter_id}, 5_000)

      # Verify it's stopped
      assert {:error, :not_found} =
               GenServer.call(:test_monitor, {:get_status, perimeter_id}, 5_000)
    end
  end

  describe "update_config/2" do
    test "updates configuration for monitored perimeter", %{monitor: _monitor} do
      perimeter_id = "test-perimeter-update"

      # Start with initial config
      initial_config = %{scan_interval: 300}

      {:ok, ^perimeter_id} =
        GenServer.call(:test_monitor, {:start_monitoring, perimeter_id, initial_config}, 5_000)

      # Update config
      new_config = %{scan_interval: 600, new_field: "test"}

      assert {:ok, updated} =
               GenServer.call(:test_monitor, {:update_config, perimeter_id, new_config}, 5_000)

      assert updated[:scan_interval] == 600
      assert updated[:new_field] == "test"
    end

    test "returns error for non-existent perimeter", %{monitor: _monitor} do
      assert {:error, :not_found} =
               GenServer.call(:test_monitor, {:update_config, "non-existent", %{}}, 5_000)
    end
  end

  describe "get_status/1" do
    test "returns status for monitored perimeter", %{monitor: _monitor} do
      perimeter_id = "test-perimeter-status"

      {:ok, ^perimeter_id} =
        GenServer.call(:test_monitor, {:start_monitoring, perimeter_id, %{}}, 5_000)

      assert {:ok, status} =
               GenServer.call(:test_monitor, {:get_status, perimeter_id}, 5_000)

      assert status[:status] == :active
      assert is_map(status[:config])
    end

    test "returns error for non-existent perimeter", %{monitor: _monitor} do
      assert {:error, :not_found} =
               GenServer.call(:test_monitor, {:get_status, "non-existent"}, 5_000)
    end
  end

  describe "force_check/1" do
    test "triggers immediate check for monitored perimeter", %{monitor: _monitor} do
      perimeter_id = "test-perimeter-force"

      {:ok, ^perimeter_id} =
        GenServer.call(:test_monitor, {:start_monitoring, perimeter_id, %{}}, 5_000)

      assert {:ok, %{status: :checking}} =
               GenServer.call(:test_monitor, {:force_check, perimeter_id}, 5_000)
    end

    test "returns error for non-existent perimeter", %{monitor: _monitor} do
      assert {:error, :not_found} =
               GenServer.call(:test_monitor, {:force_check, "non-existent"}, 5_000)
    end
  end

  describe "get_stats/0" do
    test "returns monitoring statistics", %{monitor: _monitor} do
      # Start a few monitors
      GenServer.call(:test_monitor, {:start_monitoring, "perimeter-1", %{}}, 5_000)
      GenServer.call(:test_monitor, {:start_monitoring, "perimeter-2", %{}}, 5_000)

      stats = GenServer.call(:test_monitor, :get_stats, 5_000)

      assert stats[:active_monitors] == 2
      assert stats[:total_checks] >= 0
      assert stats[:changes_detected] >= 0
      assert stats[:alerts_generated] >= 0
      assert stats[:errors] >= 0
      assert %DateTime{} = stats[:started_at]
    end
  end

  describe "scheduled checks" do
    @tag :slow
    test "performs scheduled checks", %{monitor: _monitor} do
      perimeter_id = "test-perimeter-scheduled"

      # Start with very short interval for testing
      {:ok, _pid} =
        ContinuousMonitor.start_link(
          name: :test_scheduled_monitor,
          # 100ms for testing
          check_interval: 100
        )

      {:ok, ^perimeter_id} =
        GenServer.call(:test_scheduled_monitor, {:start_monitoring, perimeter_id, %{}}, 5_000)

      # Wait for at least one scheduled check
      Process.sleep(150)

      stats = GenServer.call(:test_scheduled_monitor, :get_stats, 5_000)
      assert stats[:total_checks] > 0

      GenServer.stop(:test_scheduled_monitor)
    end
  end

  describe "monitoring state persistence" do
    test "preserves monitoring state across checks", %{monitor: _monitor} do
      perimeter_id = "test-perimeter-state"

      {:ok, ^perimeter_id} =
        GenServer.call(:test_monitor, {:start_monitoring, perimeter_id, %{}}, 5_000)

      # Force first check
      {:ok, _} = GenServer.call(:test_monitor, {:force_check, perimeter_id}, 5_000)
      Process.sleep(50)

      # Get status after first check
      {:ok, status1} = GenServer.call(:test_monitor, {:get_status, perimeter_id}, 5_000)
      assert status1[:last_scan] != nil

      # Force second check
      {:ok, _} = GenServer.call(:test_monitor, {:force_check, perimeter_id}, 5_000)
      Process.sleep(50)

      # Status should be updated
      {:ok, status2} = GenServer.call(:test_monitor, {:get_status, perimeter_id}, 5_000)
      assert status2[:last_scan] != status1[:last_scan]
    end
  end
end
