defmodule PrismaticCompetitiveIntelligence.MonitorTest do
  use ExUnit.Case

  alias PrismaticCompetitiveIntelligence.Monitor

  setup do
    {:ok, _pid} = Monitor.start_link()
    :ok
  end

  describe "start_monitoring/1" do
    test "successfully starts monitoring for valid vendors" do
      vendors = [:crowdstrike, :sentinelone]

      assert {:ok, result} = Monitor.start_monitoring(vendors)
      assert result.active_monitors == 2
      assert result.status == :monitoring
      assert result.valid_vendors == vendors
      assert result.invalid_vendors == []
    end

    test "filters out invalid vendors" do
      vendors = [:crowdstrike, :invalid_vendor, :sentinelone]

      assert {:ok, result} = Monitor.start_monitoring(vendors)
      assert result.active_monitors == 2
      assert result.valid_vendors == [:crowdstrike, :sentinelone]
      assert result.invalid_vendors == [:invalid_vendor]
    end

    test "handles empty vendor list" do
      assert {:ok, result} = Monitor.start_monitoring([])
      assert result.active_monitors == 0
      assert result.status == :stopped
    end
  end

  describe "stop_monitoring/1" do
    test "stops monitoring for specified vendors" do
      # Start monitoring first
      vendors = [:crowdstrike, :sentinelone, :palo_alto]
      {:ok, _result} = Monitor.start_monitoring(vendors)

      # Stop monitoring for some vendors
      assert {:ok, result} = Monitor.stop_monitoring([:crowdstrike, :sentinelone])
      assert result.active_monitors == 1
      assert result.status == :monitoring
      assert result.stopped_vendors == [:crowdstrike, :sentinelone]
    end

    test "stops all monitoring when all vendors removed" do
      vendors = [:crowdstrike]
      {:ok, _result} = Monitor.start_monitoring(vendors)

      assert {:ok, result} = Monitor.stop_monitoring([:crowdstrike])
      assert result.active_monitors == 0
      assert result.status == :stopped
    end
  end

  describe "get_status/0" do
    test "returns current monitoring status" do
      assert {:ok, status} = Monitor.get_status()

      assert Map.has_key?(status, :active_monitors)
      assert Map.has_key?(status, :monitoring_status)
      assert Map.has_key?(status, :metrics)
      assert is_list(status.active_monitors)
      assert status.monitoring_status in [:stopped, :monitoring]
    end

    test "includes metrics in status" do
      {:ok, status} = Monitor.get_status()

      assert Map.has_key?(status.metrics, :total_requests)
      assert Map.has_key?(status.metrics, :successful_requests)
      assert Map.has_key?(status.metrics, :failed_requests)
      assert is_integer(status.metrics.total_requests)
    end
  end

  describe "get_vendor_data/1" do
    test "returns data for monitored vendor" do
      vendors = [:crowdstrike]
      {:ok, _result} = Monitor.start_monitoring(vendors)

      assert {:ok, data} = Monitor.get_vendor_data(:crowdstrike)
      assert data.vendor == :crowdstrike
      assert Map.has_key?(data, :last_updated)
      assert Map.has_key?(data, :status)
    end

    test "returns error for unmonitored vendor" do
      assert {:error, :vendor_not_monitored} = Monitor.get_vendor_data(:unmonitored_vendor)
    end
  end

  describe "configure_vendor/2" do
    test "configures monitored vendor successfully" do
      vendors = [:crowdstrike]
      {:ok, _result} = Monitor.start_monitoring(vendors)

      config = %{monitoring_frequency: :daily}
      assert :ok = Monitor.configure_vendor(:crowdstrike, config)
    end

    test "returns error for unmonitored vendor" do
      config = %{monitoring_frequency: :daily}

      assert {:error, :vendor_not_monitored} =
               Monitor.configure_vendor(:unmonitored_vendor, config)
    end
  end

  describe "data collection integration" do
    test "handles data collection messages" do
      vendors = [:crowdstrike]
      {:ok, _result} = Monitor.start_monitoring(vendors)

      # Send a data collection message directly to the process
      monitor_pid = Process.whereis(Monitor)
      send(monitor_pid, {:collect_data, :crowdstrike})

      # Allow some time for message processing
      :timer.sleep(10)

      # Verify the process is still running and responsive
      assert {:ok, _status} = Monitor.get_status()
    end
  end

  describe "error handling" do
    test "handles invalid configuration gracefully" do
      vendors = [:crowdstrike]
      {:ok, _result} = Monitor.start_monitoring(vendors)

      # Try to configure with invalid data
      invalid_config = %{invalid_key: "invalid_value"}
      assert :ok = Monitor.configure_vendor(:crowdstrike, invalid_config)
    end

    test "recovers from data collection failures" do
      vendors = [:crowdstrike]
      {:ok, _result} = Monitor.start_monitoring(vendors)

      # Simulate failure scenario by checking status remains stable
      assert {:ok, status_before} = Monitor.get_status()

      # Wait a brief moment
      :timer.sleep(5)

      assert {:ok, status_after} = Monitor.get_status()
      assert status_before.monitoring_status == status_after.monitoring_status
    end
  end
end
