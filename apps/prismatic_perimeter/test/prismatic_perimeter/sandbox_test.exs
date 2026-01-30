defmodule PrismaticPerimeter.SandboxTest do
  use ExUnit.Case, async: false

  alias PrismaticPerimeter.Sandbox
  alias PrismaticPerimeter.Sandbox.{NetworkIsolation, ResourceMonitor}

  describe "Sandbox" do
    setup do
      if Process.whereis(NetworkIsolation) do
        GenServer.stop(NetworkIsolation, :normal)
      end

      if Process.whereis(ResourceMonitor) do
        GenServer.stop(ResourceMonitor, :normal)
      end

      :timer.sleep(50)
      :ok
    end

    test "initialize/1 starts sandbox with default settings" do
      assert :ok = Sandbox.initialize()
      status = Sandbox.report_isolation_status()
      assert status.active
    end

    test "initialize/1 accepts isolation level option" do
      assert :ok = Sandbox.initialize(isolation_level: :strict)
      status = Sandbox.report_isolation_status()
      assert status.active
    end

    test "verify_discovery_allowed/2 blocks internal networks" do
      Sandbox.initialize()

      assert {:error, :internal_network_blocked} = Sandbox.verify_discovery_allowed("192.168.1.1")
      assert {:error, :internal_network_blocked} = Sandbox.verify_discovery_allowed("10.0.0.1")
      assert {:error, :internal_network_blocked} = Sandbox.verify_discovery_allowed("localhost")

      assert :ok = Sandbox.verify_discovery_allowed("example.com")
    end

    test "with_isolated_discovery/2 executes function and tracks operation" do
      Sandbox.initialize()

      result = Sandbox.with_isolated_discovery(fn -> {:success, 42} end)
      assert {:ok, {:success, 42}} = result
    end

    test "with_isolated_discovery/2 handles timeout" do
      Sandbox.initialize()

      result = Sandbox.with_isolated_discovery(fn ->
        :timer.sleep(200)
        :should_not_reach
      end, timeout: 50)

      assert {:error, :timeout} = result
    end
  end

  describe "NetworkIsolation" do
    setup do
      if Process.whereis(NetworkIsolation) do
        GenServer.stop(NetworkIsolation, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = NetworkIsolation.start_link()
      :ok
    end

    test "is_host_allowed?/1 allows CT log hosts" do
      assert NetworkIsolation.is_host_allowed?("crt.sh")
      assert NetworkIsolation.is_host_allowed?("ct.googleapis.com")
    end

    test "is_host_allowed?/1 allows OSINT API hosts" do
      assert NetworkIsolation.is_host_allowed?("api.shodan.io")
      assert NetworkIsolation.is_host_allowed?("api.virustotal.com")
    end

    test "is_host_allowed?/1 blocks unknown hosts" do
      refute NetworkIsolation.is_host_allowed?("malicious-site.com")
    end

    test "lockdown/0 blocks all hosts" do
      assert NetworkIsolation.is_host_allowed?("crt.sh")
      NetworkIsolation.lockdown()
      refute NetworkIsolation.is_host_allowed?("crt.sh")
    end
  end

  describe "ResourceMonitor" do
    setup do
      if Process.whereis(ResourceMonitor) do
        GenServer.stop(ResourceMonitor, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = ResourceMonitor.start_link()
      :ok
    end

    test "check_limits/0 returns ok when within limits" do
      assert :ok = ResourceMonitor.check_limits()
    end

    test "track_operation/2 tracks operation lifecycle" do
      assert :ok = ResourceMonitor.track_operation("op-1", :started)
      assert :ok = ResourceMonitor.track_operation("op-1", :completed)

      metrics = ResourceMonitor.get_metrics()
      assert metrics.completed_operations == 1
    end

    test "get_metrics/0 returns current metrics" do
      metrics = ResourceMonitor.get_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :memory_used_mb)
      assert Map.has_key?(metrics, :active_operations)
    end

    test "lockdown/0 blocks new operations" do
      ResourceMonitor.lockdown()
      assert {:error, :lockdown} = ResourceMonitor.check_limits()
    end
  end
end
