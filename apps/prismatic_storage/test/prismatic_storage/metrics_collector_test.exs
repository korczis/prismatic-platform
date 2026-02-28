defmodule PrismaticStorage.MetricsCollectorTest do
  # Changed to false since MetricsCollector might be a singleton
  use ExUnit.Case, async: false

  alias PrismaticStorage.MetricsCollector

  setup do
    # Start MetricsCollector for tests since it's not started by the application in test
    case GenServer.start_link(MetricsCollector, [], name: MetricsCollector) do
      {:ok, pid} -> {:ok, pid: pid}
      {:error, {:already_started, pid}} -> {:ok, pid: pid}
    end
  end

  describe "GenServer lifecycle" do
    test "MetricsCollector is running", %{pid: pid} do
      # MetricsCollector is started in setup
      assert pid != nil
      assert Process.alive?(pid)
      assert Process.whereis(MetricsCollector) == pid
    end
  end

  describe "get_stats/0" do
    test "returns stats from running collector" do
      # Use the already-running collector
      stats = MetricsCollector.get_stats()
      assert is_map(stats)
    end
  end

  describe "collect_now/0" do
    test "triggers immediate collection" do
      # Trigger collection on the running collector
      :ok = MetricsCollector.collect_now()
      # No crash, collection should be handled
    end
  end

  describe "set_collection_interval/1" do
    test "updates collection interval" do
      :ok = MetricsCollector.set_collection_interval(60_000)
      # Restore default
      :ok = MetricsCollector.set_collection_interval(60_000)
    end
  end

  describe "handle_info/2" do
    test "handles :collect_metrics message", %{pid: pid} do
      send(pid, :collect_metrics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Should not crash
      assert Process.alive?(pid)
    end

    test "handles :DOWN message", %{pid: pid} do
      send(pid, {:DOWN, make_ref(), :process, self(), :normal})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Should not crash
      assert Process.alive?(pid)
    end
  end

  # Add more tests for error handling, telemetry, and edge cases as needed
end
