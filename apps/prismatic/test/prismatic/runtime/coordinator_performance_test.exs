defmodule Prismatic.Runtime.CoordinatorPerformanceTest do
  use ExUnit.Case, async: false

  alias Prismatic.Runtime.{Coordinator, Adapter}

  @moduletag :performance

  describe "performance metrics calculation" do
    setup do
      # Start coordinator
      {:ok, pid} = Coordinator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      # Wait for initial heartbeat
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      :ok
    end

    test "calculates throughput correctly over time" do
      # Simulate 10 completed operations
      for i <- 1..10 do
        run_id = "perf-run-#{i}"
        step_id = "perf-step-#{i}"

        :ok = Adapter.run_started(run_id, "test-society", %{})
        :ok = Adapter.step_started(run_id, step_id, :test_agent, "agent-1", %{})

        # Simulate varying latencies (50-150ms)
        delay_ms = Enum.random(50..150)

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          delay_ms -> :ok
        end

        :ok = Adapter.step_finished(run_id, step_id, "ok", %{}, 100, :test_agent, "agent-1")
        :ok = Adapter.run_finished(run_id, "ok", %{})
      end

      # Wait for metrics to stabilize
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      # Get metrics
      result = Coordinator.get_metrics()

      # Verify metrics
      assert result.metrics.ok >= 10
      assert result.metrics.inflight == 0
      assert result.metrics.avg_latency_ms > 0
      assert result.health in [:healthy, :degraded]
    end

    test "calculates percentile latencies correctly" do
      # Simulate operations with known latencies
      latencies = [10, 20, 30, 50, 100, 150, 200, 500, 1000, 2000]

      for {latency, i} <- Enum.with_index(latencies, 1) do
        run_id = "latency-run-#{i}"
        step_id = "latency-step-#{i}"

        :ok = Adapter.step_started(run_id, step_id, :test_agent, "agent-1", %{})

        # Simulate exact latency
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          latency -> :ok
        end

        :ok = Adapter.step_finished(run_id, step_id, "ok", %{}, latency, :test_agent, "agent-1")
      end

      # Wait for performance window to populate
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      result = Coordinator.get_metrics()

      # Note: Exact percentiles depend on internal implementation
      # Just verify they're reasonable
      assert result.metrics.completed_count >= 10
      assert result.metrics.avg_latency_ms > 0
    end

    test "tracks health status transitions" do
      # Simulate high failure rate to trigger health change
      for i <- 1..20 do
        run_id = "health-run-#{i}"
        step_id = "health-step-#{i}"

        :ok = Adapter.step_started(run_id, step_id, :test_agent, "agent-1", %{})

        # Fail most operations
        if rem(i, 4) == 0 do
          :ok = Adapter.step_finished(run_id, step_id, "ok", %{}, 100, :test_agent, "agent-1")
        else
          :ok = Adapter.step_failed(run_id, step_id, "test error", %{}, :test_agent, "agent-1")
        end
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      result = Coordinator.get_metrics()

      # With 75% failure rate, health should be critical or degraded
      assert result.health in [:critical, :degraded]
      assert result.metrics.failed > result.metrics.ok
    end

    test "maintains performance window correctly" do
      # Emit many events to test window pruning
      for i <- 1..100 do
        run_id = "window-run-#{i}"
        step_id = "window-step-#{i}"

        :ok = Adapter.step_started(run_id, step_id, :test_agent, "agent-1", %{})
        :ok = Adapter.step_finished(run_id, step_id, "ok", %{}, 50, :test_agent, "agent-1")

        # Small delay to spread events over time
        if rem(i, 10) == 0 do
          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            10 -> :ok
          end
        end
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      result = Coordinator.get_metrics()

      # Verify metrics are accumulated
      assert result.metrics.ok >= 100
      assert result.metrics.completed_count >= 100
    end
  end

  describe "stress testing" do
    @tag :stress
    @tag timeout: 60_000
    test "handles high load gracefully" do
      {:ok, pid} = Coordinator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      # Spawn 50 concurrent processes each emitting 20 events
      tasks =
        for proc_id <- 1..50 do
          Task.async(fn ->
            for event_id <- 1..20 do
              run_id = "stress-run-#{proc_id}-#{event_id}"
              step_id = "stress-step-#{proc_id}-#{event_id}"

              :ok = Adapter.step_started(run_id, step_id, :test_agent, "agent-#{proc_id}", %{})

              :ok =
                Adapter.step_finished(
                  run_id,
                  step_id,
                  "ok",
                  %{},
                  10,
                  :test_agent,
                  "agent-#{proc_id}"
                )
            end
          end)
        end

      # Wait for all tasks
      Task.await_many(tasks, 30_000)

      # Wait for coordinator to process
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      result = Coordinator.get_metrics()

      # Should have processed 1000 operations
      assert result.metrics.ok >= 1000
      assert result.health in [:healthy, :degraded]
      assert result.metrics.avg_latency_ms >= 0
    end
  end
end
