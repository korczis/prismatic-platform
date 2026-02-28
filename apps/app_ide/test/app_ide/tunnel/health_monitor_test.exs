defmodule AppIde.Tunnel.HealthMonitorTest do
  use ExUnit.Case, async: false

  alias AppIde.Tunnel.HealthMonitor

  describe "start_link/1" do
    test "starts the health monitor GenServer" do
      # Stop if already running from a previous test
      case GenServer.whereis(HealthMonitor) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 1000)
      end

      assert {:ok, pid} = HealthMonitor.start_link(check_interval_ms: 60_000)
      assert Process.alive?(pid)

      GenServer.stop(pid, :normal, 1000)
    end
  end

  describe "get_health/0" do
    setup do
      case GenServer.whereis(HealthMonitor) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 1000)
      end

      {:ok, pid} = HealthMonitor.start_link(check_interval_ms: 60_000)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 1000) end)
      %{pid: pid}
    end

    test "returns initial health state" do
      health = HealthMonitor.get_health()

      assert health.status == :unknown
      assert health.consecutive_failures == 0
      assert health.check_count == 0
      assert health.uptime_percent == 0.0
      assert health.tunnel_pid_alive == false
    end
  end

  describe "status/0" do
    setup do
      case GenServer.whereis(HealthMonitor) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 1000)
      end

      {:ok, pid} = HealthMonitor.start_link(check_interval_ms: 60_000)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 1000) end)
      %{pid: pid}
    end

    test "returns current status atom" do
      status = HealthMonitor.status()
      assert status in [:healthy, :degraded, :unhealthy, :unknown]
    end
  end

  describe "history/1" do
    setup do
      case GenServer.whereis(HealthMonitor) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 1000)
      end

      {:ok, pid} = HealthMonitor.start_link(check_interval_ms: 60_000)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 1000) end)
      %{pid: pid}
    end

    test "returns empty list initially" do
      assert [] = HealthMonitor.history()
    end

    test "respects limit parameter" do
      assert history = HealthMonitor.history(10)
      assert is_list(history)
      assert length(history) <= 10
    end
  end

  describe "check_now/0" do
    setup do
      case GenServer.whereis(HealthMonitor) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 1000)
      end

      {:ok, pid} = HealthMonitor.start_link(check_interval_ms: 60_000)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 1000) end)
      %{pid: pid}
    end

    test "performs immediate health check and returns state" do
      health = HealthMonitor.check_now()

      assert is_map(health)
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :last_check)
      assert Map.has_key?(health, :latency_ms)
      assert Map.has_key?(health, :consecutive_failures)
    end

    test "updates check count after check" do
      _health = HealthMonitor.check_now()
      updated = HealthMonitor.get_health()

      assert updated.check_count >= 1
    end
  end
end
