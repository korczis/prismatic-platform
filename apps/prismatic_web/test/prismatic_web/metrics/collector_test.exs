defmodule PrismaticWeb.Metrics.CollectorTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Metrics.Collector

  setup do
    # Start a test collector process
    {:ok, pid} = GenServer.start_link(Collector, [])
    %{collector: pid}
  end

  describe "latency metrics collection" do
    test "records latency measurements", %{collector: collector} do
      operation = "test_operation"
      duration_ms = 150
      metadata = %{endpoint: "/api/test"}

      GenServer.cast(collector, {:record_latency, operation, duration_ms, metadata})

      # Give it a moment to process
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      metrics = GenServer.call(collector, :get_latency_metrics, 5_000)
      assert metrics.avg > 0
    end

    test "calculates percentiles correctly", %{collector: collector} do
      operation = "test_operation"

      # Record multiple measurements
      durations = [100, 200, 300, 400, 500, 600, 700, 800, 900, 1000]

      Enum.each(durations, fn duration ->
        GenServer.cast(collector, {:record_latency, operation, duration, %{}})
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = GenServer.call(collector, :get_latency_metrics, 5_000)

      assert metrics.avg == 550.0
      assert metrics.p50 == 500
      assert metrics.p95 == 950
      assert metrics.p99 == 990
    end

    test "maintains time series history", %{collector: collector} do
      operation = "test_operation"

      GenServer.cast(collector, {:record_latency, operation, 100, %{}})
      GenServer.cast(collector, {:record_latency, operation, 200, %{}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      metrics = GenServer.call(collector, :get_latency_metrics, 5_000)
      refute Enum.empty?(metrics.history)
      assert Enum.all?(metrics.history, &(is_map(&1) and Map.has_key?(&1, :timestamp)))
    end
  end

  describe "throughput metrics collection" do
    test "records throughput measurements", %{collector: collector} do
      operation = "http_requests"
      count = 5

      GenServer.cast(collector, {:record_throughput, operation, count, %{}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      metrics = GenServer.call(collector, :get_throughput_metrics, 5_000)
      assert metrics.current >= 0
      assert metrics.total >= count
    end

    test "calculates requests per second", %{collector: collector} do
      operation = "http_requests"

      # Record multiple throughput measurements
      Enum.each(1..10, fn _ ->
        GenServer.cast(collector, {:record_throughput, operation, 1, %{}})
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      metrics = GenServer.call(collector, :get_throughput_metrics, 5_000)
      assert metrics.current > 0
      assert metrics.total == 10
    end

    test "handles empty throughput metrics without crashing", %{collector: collector} do
      # This is a regression test for the Float.round/2 bug
      # When there are no throughput measurements, requests_per_second should be 0.0 (float)
      # not 0 (integer), to avoid FunctionClauseError in Float.round/2

      # Don't record any throughput measurements - start with empty state
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # This should not crash with FunctionClauseError
      metrics = GenServer.call(collector, :get_throughput_metrics, 5_000)

      # Verify the metrics are properly calculated with zero values
      # Should be float, not integer
      assert metrics.current == 0.0
      assert metrics.total == 0
      assert is_list(metrics.history)
    end
  end

  describe "error metrics collection" do
    test "records error measurements", %{collector: collector} do
      operation = "api_calls"
      error_type = "http_500"

      GenServer.cast(collector, {:record_error, operation, error_type, %{}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      metrics = GenServer.call(collector, :get_error_metrics, 5_000)
      assert metrics.total >= 1
      refute Enum.empty?(metrics.breakdown)
    end

    test "calculates error rate correctly", %{collector: collector} do
      operation = "api_calls"

      # Record some errors
      GenServer.cast(collector, {:record_error, operation, "http_500", %{}})
      GenServer.cast(collector, {:record_error, operation, "http_404", %{}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      metrics = GenServer.call(collector, :get_error_metrics, 5_000)
      assert metrics.rate >= 0
      assert is_list(metrics.breakdown)
    end
  end

  describe "circuit breaker status" do
    test "updates circuit breaker status", %{collector: collector} do
      breaker_name = "test_breaker"
      state = "open"
      metadata = %{reason: "high_error_rate"}

      GenServer.cast(collector, {:update_circuit_breaker, breaker_name, state, metadata})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      status = GenServer.call(collector, :get_circuit_breaker_status, 5_000)
      assert status.total_count >= 1

      breaker = Enum.find(status.breakers, &(&1.name == breaker_name))
      assert breaker.state == state
    end

    test "tracks healthy vs unhealthy breakers", %{collector: collector} do
      GenServer.cast(collector, {:update_circuit_breaker, "healthy_breaker", "closed", %{}})
      GenServer.cast(collector, {:update_circuit_breaker, "unhealthy_breaker", "open", %{}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      status = GenServer.call(collector, :get_circuit_breaker_status, 5_000)
      assert status.healthy_count >= 1
      assert status.total_count >= 2
    end
  end

  describe "all metrics aggregation" do
    test "returns comprehensive metrics", %{collector: collector} do
      # Record some test data
      GenServer.cast(collector, {:record_latency, "test_op", 100, %{}})
      GenServer.cast(collector, {:record_throughput, "test_op", 5, %{}})
      GenServer.cast(collector, {:record_error, "test_op", "http_500", %{}})
      GenServer.cast(collector, {:update_circuit_breaker, "test_breaker", "closed", %{}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      metrics = GenServer.call(collector, :get_all_metrics, 5_000)

      assert Map.has_key?(metrics, :latency)
      assert Map.has_key?(metrics, :throughput)
      assert Map.has_key?(metrics, :errors)
      assert Map.has_key?(metrics, :circuit_breakers)
      assert Map.has_key?(metrics, :timestamp)
      assert %DateTime{} = metrics.timestamp
    end
  end

  describe "HistoryManager timeout regression" do
    test "record_throughput does not crash when HistoryManager is unavailable", %{collector: collector} do
      # Regression: Collector crashed with (exit) timeout when HistoryManager.record_metric
      # used GenServer.call. Now uses GenServer.cast to avoid blocking.
      GenServer.cast(collector, {:record_throughput, "http_requests", 1, %{status: 200, path: "/health/live"}})
      Process.sleep(50)
      assert Process.alive?(collector)
    end

    test "record_latency does not crash when HistoryManager is unavailable", %{collector: collector} do
      GenServer.cast(collector, {:record_latency, "db_query", 150, %{table: "users"}})
      Process.sleep(50)
      assert Process.alive?(collector)
    end

    test "record_error does not crash when HistoryManager is unavailable", %{collector: collector} do
      GenServer.cast(collector, {:record_error, "api_call", "timeout", %{endpoint: "/api/test"}})
      Process.sleep(50)
      assert Process.alive?(collector)
    end
  end
end
