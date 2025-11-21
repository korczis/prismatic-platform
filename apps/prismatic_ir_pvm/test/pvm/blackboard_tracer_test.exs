defmodule PVM.BlackboardTracerTest do
  use ExUnit.Case, async: false

  alias PVM.BlackboardTracer
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @test_frame "pvm_traces_test"

  setup do
    # Start tracer for tests
    session_id = "test-session-#{:rand.uniform(100_000)}"

    {:ok, pid} = BlackboardTracer.start_link(session_id: session_id)

    on_exit(fn ->
      if Process.alive?(pid) do
        Process.exit(pid, :kill)
      end
    end)

    {:ok, tracer: pid, session_id: session_id}
  end

  describe "trace_event/3" do
    test "records instruction execution event", %{tracer: tracer, session_id: session_id} do
      :ok = BlackboardTracer.trace_event(tracer, :instruction_executed, %{
        instruction_id: "i1",
        op: :read_data,
        duration_ms: 150,
        status: :completed,
        inputs: %{"r1" => "data"},
        outputs: %{"r2" => "result"}
      })

      # Flush to ensure write
      :ok = BlackboardTracer.flush(tracer)

      # Verify trace was stored
      {:ok, traces} = BlackboardTracer.get_traces(session_id)

      assert length(traces) == 1
      [trace] = traces

      assert trace["event_type"] == "instruction_executed" or trace[:event_type] == :instruction_executed
      assert trace["data"]["instruction_id"] == "i1" or trace[:data][:instruction_id] == "i1"
    end

    test "records fault recovery event", %{tracer: tracer} do
      :ok = BlackboardTracer.trace_event(tracer, :fault_recovered, %{
        instruction_id: "i2",
        fault_category: :recoverable,
        retry_count: 2,
        recovered: true
      })

      :ok = BlackboardTracer.flush(tracer)

      # Event should be buffered
      assert Process.alive?(tracer)
    end

    test "records skip occurred event", %{tracer: tracer} do
      :ok = BlackboardTracer.trace_event(tracer, :skip_occurred, %{
        instruction_id: "i3",
        reason: "degraded_mode",
        confidence: 0.85
      })

      :ok = BlackboardTracer.flush(tracer)

      assert Process.alive?(tracer)
    end
  end

  describe "get_traces/1" do
    test "returns all traces for session", %{tracer: tracer, session_id: session_id} do
      # Record multiple events
      for i <- 1..5 do
        BlackboardTracer.trace_event(tracer, :instruction_executed, %{
          instruction_id: "i#{i}",
          duration_ms: i * 50,
          status: :completed
        })
      end

      # Flush to blackboard
      :ok = BlackboardTracer.flush(tracer)

      {:ok, traces} = BlackboardTracer.get_traces(session_id)

      assert length(traces) == 5
    end

    test "returns empty list for session with no traces", %{} do
      non_existent_session = "non-existent-session-id"

      {:ok, traces} = BlackboardTracer.get_traces(non_existent_session)

      assert traces == []
    end

    test "preserves trace order (oldest first)", %{tracer: tracer, session_id: session_id} do
      # Record events in order
      for i <- 1..3 do
        BlackboardTracer.trace_event(tracer, :instruction_executed, %{
          instruction_id: "i#{i}",
          sequence: i
        })

        # Small delay to ensure distinct timestamps
        Process.sleep(10)
      end

      :ok = BlackboardTracer.flush(tracer)

      {:ok, traces} = BlackboardTracer.get_traces(session_id)

      # Check sequence is preserved
      sequences = Enum.map(traces, fn trace ->
        data = trace["data"] || trace[:data]
        data["sequence"] || data[:sequence]
      end)

      assert sequences == [1, 2, 3]
    end
  end

  describe "query_by_performance/1" do
    setup %{tracer: tracer, session_id: session_id} do
      # Create traces with different performance characteristics
      # Fast (p50): <100ms
      BlackboardTracer.trace_event(tracer, :instruction_executed, %{
        instruction_id: "fast-1",
        duration_ms: 50,
        status: :completed
      })

      # Moderate (p95): 100-500ms
      BlackboardTracer.trace_event(tracer, :instruction_executed, %{
        instruction_id: "moderate-1",
        duration_ms: 250,
        status: :completed
      })

      # Slow (p99): >500ms
      BlackboardTracer.trace_event(tracer, :instruction_executed, %{
        instruction_id: "slow-1",
        duration_ms: 750,
        status: :completed
      })

      :ok = BlackboardTracer.flush(tracer)

      {:ok, session_id: session_id}
    end

    test "returns fast executions (p50)" do
      {:ok, fast_traces} = BlackboardTracer.query_by_performance(:p50)

      # Should include fast execution
      assert length(fast_traces) >= 1
      assert Enum.any?(fast_traces, fn trace ->
        duration = trace["duration_ms"] || trace[:duration_ms]
        duration != nil and duration < 100
      end)
    end

    test "returns moderate executions (p95)" do
      {:ok, moderate_traces} = BlackboardTracer.query_by_performance(:p95)

      # Should include moderate execution
      assert length(moderate_traces) >= 1
      assert Enum.any?(moderate_traces, fn trace ->
        duration = trace["duration_ms"] || trace[:duration_ms]
        duration != nil and duration >= 100 and duration < 500
      end)
    end

    test "returns slow executions (p99)" do
      {:ok, slow_traces} = BlackboardTracer.query_by_performance(:p99)

      # Should include slow execution
      assert length(slow_traces) >= 1
      assert Enum.any?(slow_traces, fn trace ->
        duration = trace["duration_ms"] || trace[:duration_ms]
        duration != nil and duration >= 500
      end)
    end
  end

  describe "analyze_patterns/1" do
    setup %{tracer: tracer, session_id: session_id} do
      # Create diverse trace set
      events = [
        {:instruction_executed, %{instruction_id: "i1", op: "read_data", duration_ms: 100}},
        {:instruction_executed, %{instruction_id: "i2", op: "transform", duration_ms: 200}},
        {:instruction_executed, %{instruction_id: "i3", op: "read_data", duration_ms: 150}},
        {:fault_occurred, %{instruction_id: "i4", fault_category: :recoverable}},
        {:instruction_executed, %{instruction_id: "i5", op: "write_result", duration_ms: 300}}
      ]

      for {event_type, data} <- events do
        BlackboardTracer.trace_event(tracer, event_type, data)
      end

      :ok = BlackboardTracer.flush(tracer)

      {:ok, session_id: session_id}
    end

    test "computes total traces", %{session_id: session_id} do
      {:ok, patterns} = BlackboardTracer.analyze_patterns(session_id)

      assert patterns["total_traces"] == 5
    end

    test "computes average duration", %{session_id: session_id} do
      {:ok, patterns} = BlackboardTracer.analyze_patterns(session_id)

      # Average of [100, 200, 150, 300] = 187.5 (rounded to 187)
      avg_duration = patterns["avg_duration_ms"]
      assert avg_duration >= 150 and avg_duration <= 200
    end

    test "computes percentiles", %{session_id: session_id} do
      {:ok, patterns} = BlackboardTracer.analyze_patterns(session_id)

      assert patterns["p50_ms"] != nil
      assert patterns["p95_ms"] != nil
      assert patterns["p99_ms"] != nil

      # Verify percentile ordering: p50 <= p95 <= p99
      assert patterns["p50_ms"] <= patterns["p95_ms"]
      assert patterns["p95_ms"] <= patterns["p99_ms"]
    end

    test "computes fault rate", %{session_id: session_id} do
      {:ok, patterns} = BlackboardTracer.analyze_patterns(session_id)

      # 1 fault out of 5 events = 0.2 (20%)
      assert patterns["fault_count"] == 1
      assert patterns["fault_rate"] == 0.2
    end

    test "identifies top operations", %{session_id: session_id} do
      {:ok, patterns} = BlackboardTracer.analyze_patterns(session_id)

      top_ops = patterns["top_operations"]
      assert is_list(top_ops)

      # read_data appears twice, should be first
      assert "read_data" in top_ops
    end
  end

  describe "buffering" do
    test "auto-flushes when buffer is full", %{tracer: tracer, session_id: session_id} do
      # Record 101 events (buffer size is 100)
      for i <- 1..101 do
        BlackboardTracer.trace_event(tracer, :instruction_executed, %{
          instruction_id: "i#{i}",
          duration_ms: 100
        })
      end

      # Wait for auto-flush
      Process.sleep(100)

      # Should have at least 100 traces flushed
      {:ok, traces} = BlackboardTracer.get_traces(session_id)
      assert length(traces) >= 100
    end

    test "flushes on interval", %{tracer: tracer, session_id: session_id} do
      # Record 50 events (below buffer size)
      for i <- 1..50 do
        BlackboardTracer.trace_event(tracer, :instruction_executed, %{
          instruction_id: "i#{i}"
        })
      end

      # Wait for flush interval (5 seconds + margin)
      Process.sleep(6_000)

      # Should be flushed by now
      {:ok, traces} = BlackboardTracer.get_traces(session_id)
      assert length(traces) == 50
    end

    test "manual flush works immediately", %{tracer: tracer, session_id: session_id} do
      # Record events
      for i <- 1..10 do
        BlackboardTracer.trace_event(tracer, :instruction_executed, %{
          instruction_id: "i#{i}"
        })
      end

      # Manual flush
      :ok = BlackboardTracer.flush(tracer)

      # Should be available immediately
      {:ok, traces} = BlackboardTracer.get_traces(session_id)
      assert length(traces) == 10
    end
  end

  describe "performance" do
    @tag :performance
    test "records trace event in <1ms", %{tracer: tracer} do
      {duration_us, :ok} = :timer.tc(fn ->
        BlackboardTracer.trace_event(tracer, :instruction_executed, %{
          instruction_id: "perf-test",
          duration_ms: 100
        })
      end)

      duration_ms = div(duration_us, 1000)

      # Async operation should be very fast
      assert duration_ms < 1, "Trace event took #{duration_ms}ms (target: <1ms)"
    end

    @tag :performance
    test "handles high-frequency events", %{tracer: tracer} do
      # Simulate 100 events/sec for 1 second
      start_time = System.monotonic_time(:millisecond)

      for _i <- 1..100 do
        BlackboardTracer.trace_event(tracer, :instruction_executed, %{
          instruction_id: "high-freq",
          duration_ms: 50
        })
      end

      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Should handle 100 events in well under 1 second
      assert duration_ms < 500, "High-frequency tracing took #{duration_ms}ms"
    end

    @tag :performance
    test "flush operation completes in <50ms", %{tracer: tracer} do
      # Record 50 events
      for i <- 1..50 do
        BlackboardTracer.trace_event(tracer, :instruction_executed, %{
          instruction_id: "i#{i}",
          duration_ms: 100
        })
      end

      # Measure flush time
      {duration_us, :ok} = :timer.tc(fn ->
        BlackboardTracer.flush(tracer)
      end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < 50, "Flush took #{duration_ms}ms (target: <50ms)"
    end
  end

  describe "concurrent tracing" do
    @tag :concurrent
    test "handles concurrent trace events", %{tracer: tracer, session_id: session_id} do
      # Create 20 concurrent tracing tasks
      tasks = for i <- 1..20 do
        Task.async(fn ->
          BlackboardTracer.trace_event(tracer, :instruction_executed, %{
            instruction_id: "concurrent-#{i}",
            duration_ms: 100
          })
        end)
      end

      # Wait for all
      results = Task.await_many(tasks, 5_000)

      # All should succeed
      assert Enum.all?(results, fn result -> result == :ok end)

      # Flush and verify
      :ok = BlackboardTracer.flush(tracer)

      {:ok, traces} = BlackboardTracer.get_traces(session_id)
      assert length(traces) == 20
    end
  end

  describe "process lifecycle" do
    test "flushes traces on termination", %{session_id: session_id} do
      # Start new tracer
      {:ok, pid} = BlackboardTracer.start_link(session_id: session_id)

      # Record events
      for i <- 1..10 do
        BlackboardTracer.trace_event(pid, :instruction_executed, %{
          instruction_id: "terminate-#{i}"
        })
      end

      # Terminate process
      Process.exit(pid, :normal)

      # Wait for termination
      Process.sleep(100)

      # Traces should be flushed
      {:ok, traces} = BlackboardTracer.get_traces(session_id)
      assert length(traces) >= 10
    end

    test "survives tracer crash by restarting", %{session_id: session_id} do
      # In production, tracer would be supervised
      # This test verifies that traces are persisted even if process crashes

      {:ok, pid1} = BlackboardTracer.start_link(session_id: session_id)

      # Record events
      for i <- 1..5 do
        BlackboardTracer.trace_event(pid1, :instruction_executed, %{
          instruction_id: "crash-#{i}"
        })
      end

      :ok = BlackboardTracer.flush(pid1)

      # Simulate crash
      Process.exit(pid1, :kill)
      Process.sleep(50)

      # Start new tracer with same session
      {:ok, pid2} = BlackboardTracer.start_link(session_id: session_id)

      # Old traces should still be available
      {:ok, traces} = BlackboardTracer.get_traces(session_id)
      assert length(traces) == 5

      # New tracer can add more traces
      BlackboardTracer.trace_event(pid2, :instruction_executed, %{
        instruction_id: "after-crash"
      })

      :ok = BlackboardTracer.flush(pid2)

      {:ok, updated_traces} = BlackboardTracer.get_traces(session_id)
      assert length(updated_traces) == 6

      # Clean up
      Process.exit(pid2, :kill)
    end
  end
end
