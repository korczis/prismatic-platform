defmodule PrismaticStorage.Telemetry.StreamAggregatorTest do
  use ExUnit.Case, async: true

  alias PrismaticStorage.Telemetry.StreamAggregator

  setup do
    # Use a unique name for each test to avoid conflicts with the supervisor-started instance
    test_name = :"test_aggregator_#{:erlang.unique_integer([:positive])}"
    {:ok, pid} = StreamAggregator.start_link(name: test_name)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    %{pid: pid}
  end

  describe "get_current_metrics/1" do
    test "returns a map of metrics", %{pid: pid} do
      metrics = StreamAggregator.get_current_metrics(pid)
      assert is_map(metrics)
      assert Map.has_key?(metrics, :operations_per_second)
      assert Map.has_key?(metrics, :avg_latency_ms)
      assert Map.has_key?(metrics, :error_rate_percent)
      assert Map.has_key?(metrics, :system_health_score)
    end
  end

  describe "get_historical_data/3" do
    test "returns a list of historical data", %{pid: pid} do
      data = StreamAggregator.get_historical_data(:operations, 5, pid)
      assert is_list(data)
    end
  end

  describe "get_processing_stats/1" do
    test "returns a map of processing stats", %{pid: pid} do
      stats = StreamAggregator.get_processing_stats(pid)
      assert is_map(stats)
      assert Map.has_key?(stats, :events_processed)
      assert Map.has_key?(stats, :events_aggregated)
      assert Map.has_key?(stats, :broadcasts_sent)
    end
  end

  describe "trigger_broadcast/1" do
    test "does not crash when called", %{pid: pid} do
      assert :ok = StreamAggregator.trigger_broadcast(pid)
    end
  end

  describe "edge and error cases" do
    test "handles malformed telemetry event", %{pid: pid} do
      send(pid, {:telemetry_event, :bad_event, %{}, %{}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert Process.alive?(pid)
    end

    test "handles :broadcast_dashboard info message", %{pid: pid} do
      send(pid, :broadcast_dashboard)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert Process.alive?(pid)
    end

    test "handles terminate/2 gracefully" do
      # Use a unique name for this test since we're terminating the process
      test_name = :"test_aggregator_terminate_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = StreamAggregator.start_link(name: test_name)
      ref = Process.monitor(pid)

      # Use GenStage.stop/1 for graceful shutdown
      GenStage.stop(pid, :normal)

      # Wait for the process to actually terminate
      receive do
        {:DOWN, ^ref, :process, ^pid, _reason} -> :ok
      after
        1000 -> flunk("Process did not terminate")
      end

      refute Process.alive?(pid)
    end
  end
end
