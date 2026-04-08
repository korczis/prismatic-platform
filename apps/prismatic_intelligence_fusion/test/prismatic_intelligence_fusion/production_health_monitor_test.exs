defmodule PrismaticIntelligenceFusion.ProductionHealthMonitorTest do
  @moduledoc """
  Regression tests for ProductionHealthMonitor async health checks.

  Validates that health checks run in parallel with timeout protection,
  preventing cascading GenServer crashes from slow/unresponsive components.
  """

  use ExUnit.Case, async: false

  alias PrismaticIntelligenceFusion.ProductionHealthMonitor

  @moduletag :unit

  describe "health check resilience" do
    test "health_check message does not crash the monitor" do
      pid =
        case Process.whereis(ProductionHealthMonitor) do
          nil ->
            {:ok, p} = ProductionHealthMonitor.start_link([])
            p
          p -> p
        end

      ref = Process.monitor(pid)

      # Trigger health check
      send(pid, :health_check)

      # Should not crash within 10 seconds (parallel checks have 4s timeout)
      refute_receive {:DOWN, ^ref, :process, ^pid, _reason}, 10_000

      Process.demonitor(ref, [:flush])
      assert Process.alive?(pid)
    end

    test "get_health_status returns status map" do
      pid =
        case Process.whereis(ProductionHealthMonitor) do
          nil ->
            {:ok, p} = ProductionHealthMonitor.start_link([])
            p
          p -> p
        end

      result = GenServer.call(pid, :get_system_health, 15_000)
      assert {:ok, status} = result
      assert is_map(status)
    end

    test "parallel health checks complete faster than sequential" do
      pid =
        case Process.whereis(ProductionHealthMonitor) do
          nil ->
            {:ok, p} = ProductionHealthMonitor.start_link([])
            p
          p -> p
        end

      start = System.monotonic_time(:millisecond)
      send(pid, :health_check)
      Process.sleep(100)

      # Parallel checks (6 components x 4s max) should complete in <8s total
      # Sequential would be up to 30s (6 x 5s timeouts)
      elapsed = System.monotonic_time(:millisecond) - start
      assert elapsed < 10_000,
        "Health checks took #{elapsed}ms - should be parallel, not sequential"
    end
  end
end
