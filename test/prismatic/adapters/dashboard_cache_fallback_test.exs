defmodule Prismatic.Adapters.DashboardCacheFallbackTest do
  @moduledoc """
  Regression test for DashboardCache GenServer failure scenarios.

  ROOT CAUSE: DashboardLive crashed when DashboardCache GenServer existed
  but was unresponsive/crashed. Process.whereis/1 returned PID but GenServer
  calls failed → timeout/crash → WebSocket reconnect loop.

  FIX: Added defensive try/rescue around DashboardCache calls with fallback
  to uncached queries. Ensures dashboard always works even if cache fails.

  This test verifies the defensive fallback behavior works correctly.
  """
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias Prismatic.Adapters
  alias Prismatic.Adapters.DashboardCache

  describe "dashboard cache fallback behavior" do
    test "get_dashboard_stats/0 falls back to uncached when cache GenServer crashes" do
      # Start cache process
      {:ok, cache_pid} = DashboardCache.start_link([])

      # Verify cache is initially working by checking process exists
      assert Process.alive?(cache_pid)

      # Force crash the cache GenServer (simulates production crash scenario)
      Process.exit(cache_pid, :kill)

      # Brief sleep to ensure process is fully terminated
      Process.sleep(10)
      refute Process.alive?(cache_pid)

      # But Process.whereis might still return stale PID briefly
      # This simulates the race condition that caused the bug

      # Call get_dashboard_stats - should gracefully fall back to uncached
      log_output = capture_log(fn ->
        stats = Adapters.get_dashboard_stats()

        # Verify we get valid stats structure (from uncached fallback)
        assert is_map(stats)
        assert Map.has_key?(stats, :total_adapters)
        assert Map.has_key?(stats, :healthy_adapters)
        assert Map.has_key?(stats, :current_ops_per_second)
      end)

      # Verify defensive fallback was triggered (should log the failure)
      assert log_output =~ "DashboardCache call failed, falling back to uncached query"
    end

    test "list_adapters_for_dashboard/0 falls back to direct query when cache unavailable" do
      # Start cache process
      {:ok, cache_pid} = DashboardCache.start_link([])

      # Kill the cache process
      Process.exit(cache_pid, :kill)
      Process.sleep(10)

      # Call list_adapters_for_dashboard - should fall back gracefully
      log_output = capture_log(fn ->
        adapters = Adapters.list_adapters_for_dashboard()

        # Verify we get valid adapter list structure (from direct query fallback)
        assert is_list(adapters)

        # If there are adapters in test DB, verify structure
        if not Enum.empty?(adapters) do
          adapter = List.first(adapters)
          assert Map.has_key?(adapter, :id)
          assert Map.has_key?(adapter, :name)
          assert Map.has_key?(adapter, :healthy)
        end
      end)

      # Verify defensive fallback was triggered
      assert log_output =~ "DashboardCache.get_adapter_list() failed, falling back to direct query"
    end

    test "defensive fallback works when cache process exists but is unresponsive" do
      # Start cache but suspend it (simulates unresponsive GenServer)
      {:ok, cache_pid} = DashboardCache.start_link([])
      :sys.suspend(cache_pid)

      try do
        # Calls to suspended GenServer should timeout and fall back
        log_output = capture_log(fn ->
          # This should timeout and fall back to uncached
          stats = Adapters.get_dashboard_stats()
          assert is_map(stats)
        end)

        # Should have logged the defensive fallback
        assert log_output =~ "DashboardCache call failed, falling back to uncached query"
      after
        # Clean up - resume and stop the process
        :sys.resume(cache_pid)
        GenServer.stop(cache_pid)
      end
    end

    test "normal cache operation works without fallback" do
      # Start fresh cache
      {:ok, cache_pid} = DashboardCache.start_link([])

      try do
        # Normal operation - no logs should indicate fallback
        log_output = capture_log(fn ->
          stats = Adapters.get_dashboard_stats()
          assert is_map(stats)

          adapters = Adapters.list_adapters_for_dashboard()
          assert is_list(adapters)
        end)

        # Should NOT have fallback logs when cache is working
        refute log_output =~ "DashboardCache call failed"
        refute log_output =~ "falling back to uncached query"
        refute log_output =~ "falling back to direct query"
      after
        GenServer.stop(cache_pid)
      end
    end
  end

  describe "NMND compliance validation" do
    test "defensive pattern prevents dashboard crashes" do
      # This test documents that the fix prevents the original crash scenario:
      # 1. DashboardLive.mount/3 calls load_initial_data/1
      # 2. load_initial_data/1 calls Adapters.get_dashboard_stats/0
      # 3. If DashboardCache crashes → graceful fallback instead of crash

      # Kill any existing cache
      if pid = Process.whereis(DashboardCache) do
        Process.exit(pid, :kill)
      end

      # These calls should NOT crash even without cache
      assert {:ok, stats} = safe_get_stats()
      assert is_map(stats)

      assert {:ok, adapters} = safe_get_adapters()
      assert is_list(adapters)
    end
  end

  # Helper functions to safely test the fallback behavior
  defp safe_get_stats do
    try do
      stats = Adapters.get_dashboard_stats()
      {:ok, stats}
    rescue
      e -> {:error, e}
    end
  end

  defp safe_get_adapters do
    try do
      adapters = Adapters.list_adapters_for_dashboard()
      {:ok, adapters}
    rescue
      e -> {:error, e}
    end
  end
end
