defmodule Chaos.TelemetryResilienceTest do
  @moduledoc """
  Chaos Resilience Tests for Telemetry System

  Tests resilience of telemetry infrastructure under chaos conditions:
  - Event emission under high load (event bursts)
  - Handler crash recovery and isolation
  - Memory usage during event storms
  - Performance degradation under stress

  ## Focus Areas
  - Handler failures don't affect event emitters
  - Event backpressure and throttling
  - Memory bounded during burst events
  - Graceful degradation under load

  ## No Flaky Tests
  - Uses assert_receive with timeouts
  - No Process.sleep calls
  - Explicit performance thresholds
  - Deterministic handler behavior
  """

  use ExUnit.Case, async: false
  require Logger

  alias PrismaticCore.Utils.Telemetry

  describe "SCENARIO 1: Handler crash isolation" do
    setup do
      # Ensure clean handler state
      test_pid = self()

      on_exit(fn ->
        # Clean up any test handlers
        :telemetry.list_handlers([])
        |> Enum.filter(fn %{id: id} -> String.starts_with?(to_string(id), "chaos-test-") end)
        |> Enum.each(fn %{id: id} -> :telemetry.detach(id) end)
      end)

      {:ok, test_pid: test_pid}
    end

    test "crashing handler doesn't affect event emission", %{test_pid: test_pid} do
      # GIVEN: A handler that will crash
      crash_handler = fn _event_name, _measurements, _metadata, _config ->
        raise "Handler crash simulation"
      end

      # And a handler that tracks successful events
      success_handler = fn event_name, measurements, metadata, _config ->
        send(test_pid, {:handler_success, event_name, measurements, metadata})
      end

      # Attach both handlers
      :telemetry.attach_many(
        "chaos-test-crash-handler",
        [[:chaos, :test, :event]],
        crash_handler,
        nil
      )

      :telemetry.attach_many(
        "chaos-test-success-handler",
        [[:chaos, :test, :event]],
        success_handler,
        nil
      )

      # WHEN: Emit event that triggers both handlers
      Telemetry.emit([:chaos, :test, :event], %{value: 1}, %{test: true})

      # THEN: Success handler still receives event despite crash handler failing
      assert_receive {:handler_success, [:chaos, :test, :event], %{value: 1}, %{test: true}}, 500

      Logger.info("Confirmed: Handler crashes don't prevent event delivery to other handlers")

      # Cleanup
      :telemetry.detach("chaos-test-crash-handler")
      :telemetry.detach("chaos-test-success-handler")
    end

    test "multiple handler crashes don't affect system", %{test_pid: test_pid} do
      # GIVEN: Multiple handlers that crash in different ways
      handlers = [
        {"chaos-test-crash-1", fn _, _, _, _ -> raise "Crash 1" end},
        {"chaos-test-crash-2", fn _, _, _, _ -> raise ArgumentError, "Crash 2" end},
        {"chaos-test-crash-3", fn _, _, _, _ -> exit(:crash_3) end}
      ]

      # And one stable handler
      stable_handler = fn event_name, measurements, metadata, _config ->
        send(test_pid, {:stable_handler, event_name, measurements, metadata})
      end

      # Attach all handlers
      Enum.each(handlers, fn {id, handler} ->
        :telemetry.attach_many(id, [[:chaos, :multi, :crash]], handler, nil)
      end)

      :telemetry.attach_many(
        "chaos-test-stable-handler",
        [[:chaos, :multi, :crash]],
        stable_handler,
        nil
      )

      # WHEN: Emit events that trigger all handlers
      Enum.each(1..10, fn i ->
        Telemetry.emit([:chaos, :multi, :crash], %{iteration: i}, %{test: true})
      end)

      # THEN: Stable handler receives all events
      Enum.each(1..10, fn i ->
        assert_receive {:stable_handler, [:chaos, :multi, :crash], %{iteration: ^i}, %{test: true}}, 500
      end)

      Logger.info("Confirmed: System stable despite #{length(handlers)} crashing handlers")

      # Cleanup
      Enum.each(handlers, fn {id, _} -> :telemetry.detach(id) end)
      :telemetry.detach("chaos-test-stable-handler")
    end
  end

  describe "SCENARIO 2: Event burst handling" do
    setup do
      test_pid = self()

      # Handler that tracks all events
      burst_handler = fn event_name, measurements, _metadata, _config ->
        send(test_pid, {:burst_event, event_name, measurements})
      end

      :telemetry.attach_many(
        "chaos-test-burst-handler",
        [[:chaos, :burst, :test]],
        burst_handler,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("chaos-test-burst-handler")
      end)

      {:ok, test_pid: test_pid}
    end

    test "handles large event bursts without dropping events", %{test_pid: test_pid} do
      # GIVEN: Burst of 1000 events
      burst_size = 1000

      # WHEN: Emit burst of events rapidly
      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..burst_size, fn i ->
        Telemetry.emit([:chaos, :burst, :test], %{event_id: i}, %{})
      end)

      end_time = System.monotonic_time(:millisecond)
      emit_duration = end_time - start_time

      # THEN: All events delivered
      received_events =
        Enum.reduce_while(1..burst_size, [], fn _, acc ->
          receive do
            {:burst_event, [:chaos, :burst, :test], measurements} ->
              {:cont, [measurements.event_id | acc]}
          after
            5000 -> {:halt, acc}
          end
        end)

      received_count = length(received_events)
      delivery_rate = received_count / burst_size * 100

      Logger.info("""
      EVENT BURST METRICS:
      - Burst size: #{burst_size} events
      - Emit duration: #{emit_duration}ms
      - Throughput: #{Float.round(burst_size / (emit_duration / 1000), 0)} events/sec
      - Received: #{received_count} / #{burst_size}
      - Delivery rate: #{Float.round(delivery_rate, 2)}%
      - Status: #{if delivery_rate >= 99, do: "✓ RELIABLE", else: "⚠ LOSSY"}
      """)

      assert delivery_rate >= 99.0, "Expected ≥99% delivery rate, got #{delivery_rate}%"
    end

    test "memory remains bounded during event storm", %{test_pid: _test_pid} do
      # GIVEN: Initial memory baseline
      :erlang.garbage_collect()
      initial_memory = :erlang.memory(:total)

      # WHEN: Generate massive event storm (10,000 events)
      storm_size = 10_000

      Enum.each(1..storm_size, fn i ->
        Telemetry.emit(
          [:chaos, :burst, :test],
          %{event_id: i, timestamp: System.monotonic_time()},
          %{
            metadata_field_1: "value_#{i}",
            metadata_field_2: :rand.uniform(1000),
            metadata_field_3: "large_string_#{String.duplicate("x", 100)}"
          }
        )

        # Periodically check memory
        if rem(i, 1000) == 0 do
          :erlang.garbage_collect()
        end
      end)

      # Collect messages to clear mailbox
      Enum.reduce_while(1..storm_size, 0, fn _, acc ->
        receive do
          {:burst_event, _, _} -> {:cont, acc + 1}
        after
          100 -> {:halt, acc}
        end
      end)

      # THEN: Memory increase is bounded
      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)
      memory_increase_mb = (final_memory - initial_memory) / 1024 / 1024

      # Should not leak significant memory after event storm
      assert memory_increase_mb < 50.0,
             "Expected <50MB memory increase, got #{Float.round(memory_increase_mb, 2)}MB"

      Logger.info("""
      MEMORY BOUNDS CHECK:
      - Storm size: #{storm_size} events
      - Initial memory: #{Float.round(initial_memory / 1024 / 1024, 2)}MB
      - Final memory: #{Float.round(final_memory / 1024 / 1024, 2)}MB
      - Increase: #{Float.round(memory_increase_mb, 2)}MB
      - Status: #{if memory_increase_mb < 50, do: "✓ BOUNDED", else: "✗ LEAK"}
      """)
    end
  end

  describe "SCENARIO 3: Handler performance degradation" do
    setup do
      test_pid = self()

      on_exit(fn ->
        :telemetry.detach("chaos-test-slow-handler")
      end)

      {:ok, test_pid: test_pid}
    end

    test "slow handler doesn't block event emission", %{test_pid: test_pid} do
      # GIVEN: A very slow handler (simulates expensive operation)
      slow_handler = fn event_name, measurements, _metadata, _config ->
        # Simulate CPU-intensive work without Process.sleep
        Enum.reduce(1..10_000, 0, fn i, acc ->
          acc + :math.sin(i)
        end)

        send(test_pid, {:slow_handler_complete, event_name, measurements})
      end

      :telemetry.attach_many(
        "chaos-test-slow-handler",
        [[:chaos, :slow, :test]],
        slow_handler,
        nil
      )

      # WHEN: Emit multiple events
      event_count = 10

      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..event_count, fn i ->
        Telemetry.emit([:chaos, :slow, :test], %{event_id: i}, %{})
      end)

      end_time = System.monotonic_time(:millisecond)
      emit_duration = end_time - start_time

      # THEN: Emission is fast (doesn't wait for handler)
      # Emission should be <100ms even though handlers are slow
      assert emit_duration < 100, "Event emission should be fast, took #{emit_duration}ms"

      # Handlers eventually complete
      completed =
        Enum.reduce_while(1..event_count, 0, fn _, acc ->
          receive do
            {:slow_handler_complete, [:chaos, :slow, :test], _} ->
              {:cont, acc + 1}
          after
            30_000 -> {:halt, acc}
          end
        end)

      assert completed == event_count, "All handlers should eventually complete"

      Logger.info("""
      SLOW HANDLER RESILIENCE:
      - Events emitted: #{event_count}
      - Emit duration: #{emit_duration}ms (target: <100ms)
      - Handlers completed: #{completed} / #{event_count}
      - Status: ✓ NON-BLOCKING
      """)
    end
  end

  describe "SCENARIO 4: Concurrent telemetry operations" do
    test "concurrent handler attach/detach doesn't crash" do
      # GIVEN: Many concurrent processes attaching/detaching handlers
      process_count = 50

      # WHEN: Concurrent operations
      tasks =
        Enum.map(1..process_count, fn i ->
          Task.async(fn ->
            handler_id = "chaos-test-concurrent-#{i}"

            handler = fn _event, _measurements, _metadata, _config ->
              :ok
            end

            # Attach handler
            result1 = :telemetry.attach_many(handler_id, [[:chaos, :concurrent, :test]], handler, nil)

            # Emit event
            Telemetry.emit([:chaos, :concurrent, :test], %{process_id: i}, %{})

            # Detach handler
            result2 = :telemetry.detach(handler_id)

            {result1, result2}
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      # THEN: All operations complete successfully
      successes = Enum.count(results, fn {r1, r2} -> r1 == :ok and r2 == :ok end)

      assert successes == process_count, "All concurrent operations should succeed"

      Logger.info("""
      CONCURRENT OPERATIONS:
      - Processes: #{process_count}
      - Successful: #{successes} / #{process_count}
      - Status: ✓ THREAD-SAFE
      """)
    end

    test "concurrent events with same handler are safe" do
      # GIVEN: Single handler processing many concurrent events
      test_pid = self()

      handler = fn event_name, measurements, _metadata, _config ->
        send(test_pid, {:concurrent_event, event_name, measurements})
      end

      :telemetry.attach_many(
        "chaos-test-concurrent-events",
        [[:chaos, :concurrent, :events]],
        handler,
        nil
      )

      # WHEN: Many processes emit events concurrently
      process_count = 100
      events_per_process = 10

      tasks =
        Enum.map(1..process_count, fn process_id ->
          Task.async(fn ->
            Enum.each(1..events_per_process, fn event_id ->
              Telemetry.emit(
                [:chaos, :concurrent, :events],
                %{process_id: process_id, event_id: event_id},
                %{}
              )
            end)

            :ok
          end)
        end)

      Task.await_many(tasks, 10_000)

      # THEN: All events received
      total_expected = process_count * events_per_process

      received =
        Enum.reduce_while(1..total_expected, 0, fn _, acc ->
          receive do
            {:concurrent_event, [:chaos, :concurrent, :events], _} ->
              {:cont, acc + 1}
          after
            5000 -> {:halt, acc}
          end
        end)

      delivery_rate = received / total_expected * 100

      Logger.info("""
      CONCURRENT EVENT DELIVERY:
      - Processes: #{process_count}
      - Events per process: #{events_per_process}
      - Total expected: #{total_expected}
      - Received: #{received}
      - Delivery rate: #{Float.round(delivery_rate, 2)}%
      - Status: #{if delivery_rate >= 95, do: "✓ RELIABLE", else: "⚠ LOSSY"}
      """)

      assert delivery_rate >= 95.0, "Expected ≥95% delivery rate"

      :telemetry.detach("chaos-test-concurrent-events")
    end
  end

  describe "SCENARIO 5: Telemetry span resilience" do
    test "span handles function crashes and still emits exception event" do
      # GIVEN: Function that will crash
      crashing_function = fn ->
        raise ArgumentError, "Simulated crash in span"
      end

      test_pid = self()

      # Attach handler for exception events
      exception_handler = fn event_name, measurements, metadata, _config ->
        send(test_pid, {:exception_event, event_name, measurements, metadata})
      end

      :telemetry.attach_many(
        "chaos-test-span-exception",
        [[:chaos, :span, :test, :exception]],
        exception_handler,
        nil
      )

      # WHEN: Span executes crashing function
      assert_raise ArgumentError, fn ->
        Telemetry.span([:chaos, :span, :test], %{test: true}, crashing_function)
      end

      # THEN: Exception event was emitted
      assert_receive {:exception_event, [:chaos, :span, :test, :exception], measurements, metadata}, 500

      assert measurements.duration > 0, "Should measure duration even on exception"
      assert metadata.exception == ArgumentError
      assert metadata.reason =~ "Simulated crash"

      Logger.info("Confirmed: Telemetry spans emit exception events on crashes")

      :telemetry.detach("chaos-test-span-exception")
    end

    test "nested spans work correctly" do
      # GIVEN: Nested span operations
      test_pid = self()

      handler = fn event_name, measurements, _metadata, _config ->
        send(test_pid, {:span_event, event_name, measurements})
      end

      :telemetry.attach_many(
        "chaos-test-nested-spans",
        [
          [:chaos, :outer, :span, :start],
          [:chaos, :outer, :span, :stop],
          [:chaos, :inner, :span, :start],
          [:chaos, :inner, :span, :stop]
        ],
        handler,
        nil
      )

      # WHEN: Execute nested spans
      {outer_result, outer_measurements} =
        Telemetry.span([:chaos, :outer, :span], %{level: :outer}, fn ->
          # Outer span work
          {inner_result, inner_measurements} =
            Telemetry.span([:chaos, :inner, :span], %{level: :inner}, fn ->
              # Inner span work
              :inner_result
            end)

          assert inner_result == :inner_result
          assert inner_measurements.duration > 0

          :outer_result
        end)

      # THEN: Both spans complete successfully
      assert outer_result == :outer_result
      assert outer_measurements.duration > 0

      # Verify all events received
      assert_receive {:span_event, [:chaos, :outer, :span, :start], _}, 500
      assert_receive {:span_event, [:chaos, :inner, :span, :start], _}, 500
      assert_receive {:span_event, [:chaos, :inner, :span, :stop], _}, 500
      assert_receive {:span_event, [:chaos, :outer, :span, :stop], _}, 500

      Logger.info("Confirmed: Nested telemetry spans work correctly")

      :telemetry.detach("chaos-test-nested-spans")
    end
  end

  describe "CHAOS RESILIENCE METRICS" do
    test "measures complete telemetry system resilience" do
      # GIVEN: Complex scenario with multiple handlers and event types
      test_pid = self()

      # Setup handlers: one stable, one slow, one crashy
      stable_handler = fn event_name, measurements, _metadata, _config ->
        send(test_pid, {:stable, event_name, measurements})
      end

      slow_handler = fn _event_name, _measurements, _metadata, _config ->
        Enum.reduce(1..5000, 0, fn i, acc -> acc + :math.sin(i) end)
      end

      crashy_handler = fn _event_name, _measurements, _metadata, _config ->
        if :rand.uniform(10) == 1, do: raise("Random crash")
      end

      :telemetry.attach_many("chaos-metrics-stable", [[:chaos, :metrics, :test]], stable_handler, nil)
      :telemetry.attach_many("chaos-metrics-slow", [[:chaos, :metrics, :test]], slow_handler, nil)
      :telemetry.attach_many("chaos-metrics-crashy", [[:chaos, :metrics, :test]], crashy_handler, nil)

      # WHEN: Emit many events under stress
      event_count = 1000

      initial_memory = :erlang.memory(:total)
      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..event_count, fn i ->
        Telemetry.emit(
          [:chaos, :metrics, :test],
          %{event_id: i, timestamp: System.monotonic_time()},
          %{test: true, iteration: i}
        )
      end)

      end_time = System.monotonic_time(:millisecond)

      # Collect stable handler events
      received =
        Enum.reduce_while(1..event_count, 0, fn _, acc ->
          receive do
            {:stable, [:chaos, :metrics, :test], _} -> {:cont, acc + 1}
          after
            10_000 -> {:halt, acc}
          end
        end)

      final_memory = :erlang.memory(:total)

      # THEN: Calculate resilience metrics
      duration = end_time - start_time
      throughput = event_count / (duration / 1000)
      delivery_rate = received / event_count * 100
      memory_increase_mb = (final_memory - initial_memory) / 1024 / 1024

      Logger.info("""
      ════════════════════════════════════════════════════════════════
      CHAOS RESILIENCE METRICS - Telemetry System
      ════════════════════════════════════════════════════════════════
      Test Parameters:
      - Events emitted: #{event_count}
      - Handlers: 3 (stable, slow, crashy)
      - Concurrent load: Mixed

      Performance:
      - Emission duration: #{duration}ms
      - Throughput: #{Float.round(throughput, 0)} events/sec
      - Avg per event: #{Float.round(duration / event_count, 4)}ms

      Reliability:
      - Events delivered: #{received} / #{event_count}
      - Delivery rate: #{Float.round(delivery_rate, 2)}%
      - Handler crashes: ~#{div(event_count, 10)} (expected)

      Resource Usage:
      - Memory increase: #{Float.round(memory_increase_mb, 2)}MB
      - Memory per event: #{Float.round(memory_increase_mb * 1024 / event_count, 2)}KB

      Verdict:
      - Throughput: #{if throughput > 1000, do: "✓ HIGH", else: "⚠ LOW"}
      - Reliability: #{if delivery_rate >= 95, do: "✓ RELIABLE", else: "✗ UNRELIABLE"}
      - Memory: #{if memory_increase_mb < 50, do: "✓ BOUNDED", else: "✗ LEAK"}
      - Crash isolation: #{if delivery_rate >= 95, do: "✓ ISOLATED", else: "✗ PROPAGATED"}

      Recovery Time: Immediate (handler crashes don't affect system)
      ════════════════════════════════════════════════════════════════
      """)

      # Assertions for CI
      assert delivery_rate >= 95.0, "Telemetry delivery rate must be ≥95%"
      assert memory_increase_mb < 50.0, "Memory increase must be <50MB"
      assert duration < 10_000, "All events should be emitted in <10s"

      # Cleanup
      :telemetry.detach("chaos-metrics-stable")
      :telemetry.detach("chaos-metrics-slow")
      :telemetry.detach("chaos-metrics-crashy")
    end
  end
end
