defmodule PrismaticSupervisor.HealthMonitorTest do
  use ExUnit.Case, async: false

  alias PrismaticSupervisor.HealthMonitor

  setup do
    # Stop existing GenServer if running
    case GenServer.whereis(HealthMonitor) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal, 1_000)
    end

    # Start with periodic checks disabled to avoid interference
    {:ok, pid} = HealthMonitor.start_link(enabled: false)

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 1_000)
      end
    end)

    %{pid: pid}
  end

  describe "start_link/1" do
    test "starts the GenServer", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "registers under the module name" do
      assert GenServer.whereis(HealthMonitor) != nil
    end
  end

  describe "health_check/0" do
    test "returns a map of app health entries" do
      results = HealthMonitor.health_check()
      assert is_map(results)
    end

    test "includes running applications" do
      results = HealthMonitor.health_check()
      # At minimum, :kernel and :stdlib should be running
      assert Map.has_key?(results, :kernel) or map_size(results) > 0
    end

    test "each entry has required fields" do
      results = HealthMonitor.health_check()

      Enum.each(results, fn {_app, health} ->
        assert is_atom(health.app)
        assert health.status in [:healthy, :unhealthy, :degraded, :unknown]
        assert %DateTime{} = health.last_check
        assert is_integer(health.checks_passed)
        assert is_integer(health.checks_failed)
        assert is_float(health.uptime_ratio)
      end)
    end

    test "started apps show as healthy" do
      results = HealthMonitor.health_check()

      # kernel is always started
      if Map.has_key?(results, :kernel) do
        assert results[:kernel].status == :healthy
      end
    end

    test "updates check counters on each run" do
      _results1 = HealthMonitor.health_check()
      results2 = HealthMonitor.health_check()

      Enum.each(results2, fn {_app, health} ->
        total = health.checks_passed + health.checks_failed
        assert total >= 2
      end)
    end
  end

  describe "app_status/1" do
    test "returns {:error, :not_found} before any check" do
      assert {:error, :not_found} = HealthMonitor.app_status(:kernel)
    end

    test "returns {:ok, health} after health check" do
      _results = HealthMonitor.health_check()
      assert {:ok, health} = HealthMonitor.app_status(:kernel)
      assert health.app == :kernel
      assert health.status == :healthy
    end

    test "returns {:error, :not_found} for non-existent app" do
      _results = HealthMonitor.health_check()
      assert {:error, :not_found} = HealthMonitor.app_status(:completely_nonexistent_app)
    end
  end

  describe "register_check/2" do
    test "registers a custom check function" do
      check_fn = fn -> :healthy end
      assert :ok = HealthMonitor.register_check(:custom_app, check_fn)
    end

    test "custom check is used during health check" do
      custom_status = :degraded
      check_fn = fn -> custom_status end
      :ok = HealthMonitor.register_check(:logger, check_fn)

      results = HealthMonitor.health_check()

      if Map.has_key?(results, :logger) do
        assert results[:logger].status == :degraded
      end
    end

    test "custom check that raises returns :unhealthy" do
      check_fn = fn -> raise "boom" end
      :ok = HealthMonitor.register_check(:logger, check_fn)

      results = HealthMonitor.health_check()

      if Map.has_key?(results, :logger) do
        assert results[:logger].status == :unhealthy
      end
    end

    test "custom check returning :healthy increments passed counter" do
      check_fn = fn -> :healthy end
      :ok = HealthMonitor.register_check(:logger, check_fn)

      _results = HealthMonitor.health_check()

      if match?({:ok, _}, HealthMonitor.app_status(:logger)) do
        {:ok, health} = HealthMonitor.app_status(:logger)
        assert health.checks_passed >= 1
      end
    end

    test "custom check returning :unhealthy increments failed counter" do
      check_fn = fn -> :unhealthy end
      :ok = HealthMonitor.register_check(:logger, check_fn)

      _results = HealthMonitor.health_check()

      if match?({:ok, _}, HealthMonitor.app_status(:logger)) do
        {:ok, health} = HealthMonitor.app_status(:logger)
        assert health.checks_failed >= 1
      end
    end
  end

  describe "unregister_check/1" do
    test "removes a custom check" do
      check_fn = fn -> :degraded end
      :ok = HealthMonitor.register_check(:logger, check_fn)
      :ok = HealthMonitor.unregister_check(:logger)

      # After unregister, default check should be used
      results = HealthMonitor.health_check()

      if Map.has_key?(results, :logger) do
        # Logger is started so default check returns :healthy
        assert results[:logger].status == :healthy
      end
    end

    test "is safe for non-registered apps" do
      assert :ok = HealthMonitor.unregister_check(:nonexistent)
    end
  end

  describe "summary/0" do
    test "returns summary with all categories" do
      summary = HealthMonitor.summary()
      assert is_map(summary)
      assert Map.has_key?(summary, :total)
      assert Map.has_key?(summary, :healthy)
      assert Map.has_key?(summary, :unhealthy)
      assert Map.has_key?(summary, :degraded)
      assert Map.has_key?(summary, :unknown)
    end

    test "returns zeros before any check" do
      summary = HealthMonitor.summary()
      assert summary.total == 0
      assert summary.healthy == 0
      assert summary.unhealthy == 0
      assert summary.degraded == 0
      assert summary.unknown == 0
    end

    test "reflects health check results" do
      _results = HealthMonitor.health_check()
      summary = HealthMonitor.summary()
      assert summary.total > 0
      assert summary.healthy > 0
      assert summary.total == summary.healthy + summary.unhealthy + summary.degraded + summary.unknown
    end
  end

  describe "uptime_ratio tracking" do
    test "ratio is 1.0 after all healthy checks" do
      _results = HealthMonitor.health_check()

      if match?({:ok, _}, HealthMonitor.app_status(:kernel)) do
        {:ok, health} = HealthMonitor.app_status(:kernel)
        assert health.uptime_ratio == 1.0
      end
    end

    test "ratio decreases with unhealthy checks" do
      # First check - healthy
      _results1 = HealthMonitor.health_check()

      # Register unhealthy check
      :ok = HealthMonitor.register_check(:logger, fn -> :unhealthy end)
      _results2 = HealthMonitor.health_check()

      if match?({:ok, _}, HealthMonitor.app_status(:logger)) do
        {:ok, health} = HealthMonitor.app_status(:logger)
        assert health.uptime_ratio < 1.0
      end
    end
  end

  describe "periodic checks" do
    test "sends :run_checks message when enabled" do
      # Stop the disabled monitor
      case GenServer.whereis(HealthMonitor) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 1_000)
      end

      # Start with very short interval and enabled
      {:ok, pid} = HealthMonitor.start_link(enabled: true, interval: 100)

      # Wait for initial delay + one check cycle
      Process.sleep(5_200)

      # After periodic check, summary should show results
      summary = HealthMonitor.summary()
      assert summary.total > 0

      GenServer.stop(pid, :normal, 1_000)
    end
  end

  describe "handle_info/2" do
    test "ignores unknown messages", %{pid: pid} do
      send(pid, :unknown_message)
      # Process should still be alive
      Process.sleep(50)
      assert Process.alive?(pid)
    end
  end
end
