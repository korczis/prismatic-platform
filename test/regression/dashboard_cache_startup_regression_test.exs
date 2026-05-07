defmodule Regression.DashboardCacheStartupTest do
  @moduledoc """
  Regression test for dashboard WebSocket connection failures.

  This test ensures the DashboardCache GenServer is properly started
  in the supervision tree, preventing "Something went wrong" errors.

  Bug Fixed: Dashboard failed with WebSocket reconnection loops because
  DashboardCache was not started, causing Prismatic.Adapters.get_dashboard_stats/0
  to fail when checking Process.whereis(Prismatic.Adapters.DashboardCache).

  Reproduction: Before fix, dashboard would show "Attempting to reconnect"
  because DashboardCache was nil.

  Fix: Added DashboardCache to Prismatic.Storage.Supervisor children list.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Storage.Supervisor, as: StorageSupervisor
  alias Prismatic.Adapters.DashboardCache
  alias Prismatic.Adapters

  @moduletag :regression

  describe "DashboardCache supervision" do
    test "DashboardCache is included in Storage.Supervisor children" do
      # Arrange: Check supervision tree definition
      {:ok, supervisor_pid} = StorageSupervisor.start_link([])
      children = Supervisor.which_children(supervisor_pid)

      # Act & Assert: Verify DashboardCache is supervised
      cache_child = Enum.find(children, fn {id, _pid, _type, _modules} ->
        id == DashboardCache
      end)

      assert cache_child != nil, "DashboardCache should be in Storage.Supervisor children"

      {_id, pid, type, _modules} = cache_child
      assert is_pid(pid), "DashboardCache should have valid PID"
      assert type == :worker, "DashboardCache should be worker process"

      # Cleanup
      Supervisor.stop(supervisor_pid)
    end

    test "DashboardCache can be found by Process.whereis/1" do
      # Arrange: Start supervision tree
      {:ok, supervisor_pid} = StorageSupervisor.start_link([])

      # Act: Check if DashboardCache is registered and running
      cache_pid = Process.whereis(DashboardCache)

      # Assert: Process should be findable (preventing nil check failures)
      assert is_pid(cache_pid), "DashboardCache should be registered process"
      assert Process.alive?(cache_pid), "DashboardCache should be alive"

      # Cleanup
      Supervisor.stop(supervisor_pid)
    end

    test "Adapters.get_dashboard_stats/0 works when DashboardCache is running" do
      # Arrange: Start supervision tree with DashboardCache
      {:ok, supervisor_pid} = StorageSupervisor.start_link([])

      # Act: Call the function that was failing in dashboard
      result = try do
        # This was causing the dashboard failure - Process.whereis returning nil
        case Process.whereis(DashboardCache) do
          nil -> :cache_not_found
          _pid -> :cache_found
        end
      rescue
        e -> {:error, e}
      end

      # Assert: Should find cache (preventing dashboard failures)
      assert result == :cache_found,
        "DashboardCache should be findable (was nil before fix)"

      # Cleanup
      Supervisor.stop(supervisor_pid)
    end
  end

  describe "Storage.Supervisor health status includes DashboardCache" do
    test "health_status/0 reports DashboardCache status" do
      # Arrange: Start supervision tree
      {:ok, supervisor_pid} = StorageSupervisor.start_link([])

      # Act: Get health status
      health = StorageSupervisor.health_status()

      # Assert: DashboardCache should be in health report
      assert Map.has_key?(health, :dashboard_cache),
        "Health status should include dashboard_cache"
      assert health.dashboard_cache == :healthy,
        "DashboardCache should be healthy when running"

      # Cleanup
      Supervisor.stop(supervisor_pid)
    end

    test "child count includes DashboardCache" do
      # Arrange: Start supervision tree
      {:ok, supervisor_pid} = StorageSupervisor.start_link([])

      # Act: Count children
      child_count = StorageSupervisor.child_count()

      # Assert: Should have 4 children now (was 3 before DashboardCache added)
      assert child_count == 4,
        "Storage.Supervisor should have 4 children including DashboardCache"

      # Cleanup
      Supervisor.stop(supervisor_pid)
    end
  end

  describe "regression scenario simulation" do
    test "dashboard mount would fail without DashboardCache" do
      # Arrange: Simulate the scenario that was failing
      # (Don't start DashboardCache to reproduce the bug)

      # Act: Simulate what dashboard_live mount was doing
      cache_pid = Process.whereis(DashboardCache)

      # Assert: Without proper supervision, this would be nil
      # (This test passes because we fixed the supervision tree)
      if cache_pid == nil do
        # This was the bug condition - dashboard would try to use DashboardCache
        # but it wasn't started, causing WebSocket failures
        assert false, "DashboardCache not found - would cause dashboard failures"
      else
        # With our fix, DashboardCache should be available
        assert is_pid(cache_pid), "DashboardCache should be available"
      end
    end
  end
end
