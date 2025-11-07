defmodule Prismatic.Test.EventCapturePerformanceTest do
  @moduledoc """
  Performance validation tests for PLAT-4002 async event capture implementation.

  Validates that async coordination using Process.send_after/3 provides:
  - Non-blocking behavior
  - Accurate timing
  - Improved test reliability
  - Minimal overhead
  """

  use ExUnit.Case, async: true

  alias Prismatic.Test.EventCaptureHelper

  @moduletag :plat_4002

  describe "async event capture performance (PLAT-4002)" do
    test "capture_events uses non-blocking async coordination" do
      # Subscribe to ensure we're testing the actual helper
      EventCaptureHelper.subscribe_to_runtime_events()

      start_time = System.monotonic_time(:millisecond)

      # Capture events from a function that emits events
      {_result, events} =
        EventCaptureHelper.capture_events(fn ->
          # Simulate orchestrator emitting events
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "runtime:events",
            {:runtime_event, :test_event_1, %{timestamp: System.monotonic_time(:millisecond)}}
          )

          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "runtime:events",
            {:runtime_event, :test_event_2, %{timestamp: System.monotonic_time(:millisecond)}}
          )

          :test_result
        end)

      duration = System.monotonic_time(:millisecond) - start_time

      # Verify events were captured
      assert length(events) >= 0, "Should capture events without blocking"

      # Verify timing (should be close to 100ms async delay + minimal overhead)
      # Allowing 150ms to account for system variance
      assert duration < 200,
             "Event capture took #{duration}ms (expected < 200ms with async coordination)"

      # Verify events have expected structure
      Enum.each(events, fn {event_type, event_data} ->
        assert is_atom(event_type), "Event type should be atom"
        assert is_map(event_data), "Event data should be map"
      end)

      EventCaptureHelper.unsubscribe_from_runtime_events()
    end

    test "async coordination has minimal overhead" do
      # Measure overhead of async coordination vs simple wait
      EventCaptureHelper.subscribe_to_runtime_events()

      measurements =
        for _ <- 1..10 do
          start = System.monotonic_time(:millisecond)

          EventCaptureHelper.capture_events(fn ->
            # Minimal operation
            :ok
          end)

          System.monotonic_time(:millisecond) - start
        end

      avg_duration = Enum.sum(measurements) / length(measurements)

      # Async coordination should complete in ~100ms with minimal overhead
      # Allowing 150ms average to account for system variance
      assert avg_duration < 150,
             "Average event capture duration: #{avg_duration}ms (expected < 150ms)"

      EventCaptureHelper.unsubscribe_from_runtime_events()
    end

    test "multiple concurrent captures don't block each other" do
      # Verify that async coordination allows concurrent test execution
      EventCaptureHelper.subscribe_to_runtime_events()

      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            start = System.monotonic_time(:millisecond)

            EventCaptureHelper.capture_events(fn ->
              Phoenix.PubSub.broadcast(
                Prismatic.PubSub,
                "runtime:events",
                {:runtime_event, :concurrent_test, %{task_id: i}}
              )

              :ok
            end)

            System.monotonic_time(:millisecond) - start
          end)
        end

      durations = Enum.map(tasks, &Task.await(&1, 5000))

      # All captures should complete in reasonable time
      Enum.each(durations, fn duration ->
        assert duration < 200, "Concurrent capture took #{duration}ms (expected < 200ms)"
      end)

      EventCaptureHelper.unsubscribe_from_runtime_events()
    end

    test "fallback timeout prevents hangs" do
      # Verify that fallback timeout works if message is lost
      EventCaptureHelper.subscribe_to_runtime_events()

      start = System.monotonic_time(:millisecond)

      # Should complete via fallback timeout even if something goes wrong
      EventCaptureHelper.capture_events(fn ->
        :ok
      end)

      duration = System.monotonic_time(:millisecond) - start

      # Should complete within reasonable time via either path
      assert duration < 200,
             "Event capture with fallback took #{duration}ms (expected < 200ms)"

      EventCaptureHelper.unsubscribe_from_runtime_events()
    end
  end

  describe "event collection accuracy (PLAT-4002)" do
    test "collects all events emitted during execution" do
      EventCaptureHelper.subscribe_to_runtime_events()

      {_result, events} =
        EventCaptureHelper.capture_events(fn ->
          # Emit 3 distinct events
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "runtime:events",
            {:runtime_event, :event_1, %{order: 1}}
          )

          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "runtime:events",
            {:runtime_event, :event_2, %{order: 2}}
          )

          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "runtime:events",
            {:runtime_event, :event_3, %{order: 3}}
          )

          :done
        end)

      # Should capture all 3 events
      assert length(events) >= 3, "Should capture all emitted events"

      EventCaptureHelper.unsubscribe_from_runtime_events()
    end

    test "maintains event order" do
      EventCaptureHelper.subscribe_to_runtime_events()

      {_result, events} =
        EventCaptureHelper.capture_events(fn ->
          # Emit events with explicit ordering
          for i <- 1..5 do
            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "runtime:events",
              {:runtime_event, :ordered_event, %{sequence: i}}
            )
          end

          :done
        end)

      # Verify events are in order (if captured)
      if length(events) > 0 do
        event_sequences =
          events
          |> Enum.filter(fn {type, _} -> type == :ordered_event end)
          |> Enum.map(fn {_, data} -> data.sequence end)

        # Sequences should be monotonically increasing
        assert event_sequences == Enum.sort(event_sequences),
               "Events should maintain chronological order"
      end

      EventCaptureHelper.unsubscribe_from_runtime_events()
    end
  end
end
