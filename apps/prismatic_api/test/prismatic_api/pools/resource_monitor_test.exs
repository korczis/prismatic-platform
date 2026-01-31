defmodule PrismaticApi.Pools.ResourceMonitorTest do
  use ExUnit.Case, async: false

  alias PrismaticApi.Pools.ResourceMonitor

  describe "can_accept_work?/0" do
    test "returns true when circuit is closed" do
      # Ensure circuit is closed
      ResourceMonitor.reset_circuit()
      :timer.sleep(50)

      assert ResourceMonitor.can_accept_work?()
    end
  end

  describe "circuit_state/0" do
    test "returns current circuit state" do
      state = ResourceMonitor.circuit_state()
      assert state in [:closed, :open, :half_open]
    end

    test "returns :closed initially" do
      ResourceMonitor.reset_circuit()
      :timer.sleep(50)
      assert :closed = ResourceMonitor.circuit_state()
    end
  end

  describe "stats/0" do
    test "returns resource statistics" do
      stats = ResourceMonitor.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :memory_mb)
      assert Map.has_key?(stats, :cpu_percent)
      assert Map.has_key?(stats, :circuit_state)
      assert Map.has_key?(stats, :process_count)
    end
  end

  describe "trip_circuit/1" do
    test "opens the circuit" do
      ResourceMonitor.trip_circuit(:test)
      :timer.sleep(50)

      assert :open = ResourceMonitor.circuit_state()

      # Clean up
      ResourceMonitor.reset_circuit()
    end
  end

  describe "reset_circuit/0" do
    test "closes the circuit" do
      ResourceMonitor.trip_circuit(:test)
      :timer.sleep(50)
      assert :open = ResourceMonitor.circuit_state()

      ResourceMonitor.reset_circuit()
      :timer.sleep(50)
      assert :closed = ResourceMonitor.circuit_state()
    end
  end
end
