defmodule PrismaticSystem.StreamBroadcasterTest do
  @moduledoc """
  Comprehensive test suite for StreamBroadcaster using 5-dimension test matrix.

  The StreamBroadcaster is critical for real-time UI responsiveness - it must handle
  high-volume event streams without flooding LiveView clients or crashing browsers.
  This test suite ensures bulletproof performance across all dimensions:

  1. Error Conditions - Malformed events, PubSub failures, buffer overflow
  2. Fault Tolerance - Process crashes, memory pressure, network issues
  3. Concurrency - High-volume concurrent broadcasts, rate limiting, backpressure
  4. Property-Based Testing - Buffer invariants, rate limiting mathematics
  5. System Integration - PubSub integration, LiveView compatibility

  All tests use real GenServer instances and actual PubSub messaging - no mocks
  or stubs to ensure production-level verification of streaming behavior.
  """

  use ExUnit.Case, async: false # StreamBroadcaster is a singleton
  use ExUnitProperties

  alias PrismaticSystem.StreamBroadcaster
  alias PrismaticSystem.Events.SystemEvent

  @moduletag :integration

  setup_all do
    # Start the entire application for integration testing
    {:ok, _} = Application.ensure_all_started(:prismatic_system)
    on_exit(fn -> Application.stop(:prismatic_system) end)
    :ok
  end

  setup do
    # Reset broadcaster statistics before each test
    StreamBroadcaster.reset_stats()

    # Subscribe to events for testing
    :ok = StreamBroadcaster.subscribe()

    on_exit(fn ->
      # Clean up subscription
      StreamBroadcaster.unsubscribe()
    end)

    :ok
  end

  # ============================================================================
  # DIMENSION 1: ERROR CONDITIONS
  # ============================================================================

  describe "error conditions - malformed events" do
    test "broadcast/1 handles events with nil fields gracefully" do
      malformed_event = %SystemEvent{
        id: nil,
        ts: nil,
        level: :info,
        kind: :log,
        message: nil,
        source: nil,
        metadata: nil
      }

      # Should not crash the broadcaster
      :ok = StreamBroadcaster.broadcast(malformed_event)

      # Allow processing
      Process.sleep(100)

      # Broadcaster should still be responsive
      stats = StreamBroadcaster.get_stats()
      assert is_map(stats)
    end

    test "broadcast/1 handles events with invalid data types" do
      invalid_events = [
        %SystemEvent{
          id: "test",
          ts: System.system_time(:millisecond),
          level: :invalid_level,
          kind: :log,
          message: "test",
          metadata: "not_a_map"
        },
        %SystemEvent{
          id: 123, # Should be string
          ts: "not_a_number",
          level: :info,
          kind: :invalid_kind,
          message: ["not", "a", "string"]
        }
      ]

      initial_stats = StreamBroadcaster.get_stats()

      Enum.each(invalid_events, fn event ->
        try do
          StreamBroadcaster.broadcast(event)
        rescue
          _ -> :ok # Some invalid data should cause specific errors
        end
      end)

      Process.sleep(200)

      # Broadcaster should remain functional
      final_stats = StreamBroadcaster.get_stats()
      assert is_map(final_stats)

      # Test responsiveness with valid event
      valid_event = create_test_event()
      StreamBroadcaster.broadcast(valid_event)

      # Should receive PubSub message
      assert_receive {:system_event, _event_data}, 1000
    end

    test "handles PubSub broadcast failures gracefully" do
      # Create event that might cause PubSub issues
      problematic_event = %SystemEvent{
        id: "pubsub_test",
        ts: System.system_time(:millisecond),
        level: :info,
        kind: :log,
        message: String.duplicate("Large message content ", 1000), # Large message
        metadata: %{large_data: :binary.copy(<<0>>, 100_000)} # 100KB of data
      }

      initial_stats = StreamBroadcaster.get_stats()

      # Should handle gracefully
      StreamBroadcaster.broadcast(problematic_event)

      Process.sleep(200)

      # Broadcaster should remain operational
      final_stats = StreamBroadcaster.get_stats()
      assert final_stats.events_received >= initial_stats.events_received
    end

    test "rate limiting prevents UI flooding" do
      # Get current rate limit
      initial_stats = StreamBroadcaster.get_stats()
      rate_limit = initial_stats.rate_limit || 10

      # Send events rapidly (exceed rate limit)
      rapid_events = for i <- 1..(rate_limit * 2) do
        %SystemEvent{
          id: "rate_test_#{i}",
          ts: System.system_time(:millisecond),
          level: :info,
          kind: :log,
          message: "Rate limit test #{i}"
        }
      end

      # Send all events quickly
      Enum.each(rapid_events, &StreamBroadcaster.broadcast/1)

      Process.sleep(100)

      # Check that some events were dropped due to rate limiting
      final_stats = StreamBroadcaster.get_stats()
      events_dropped = final_stats.events_dropped_rate_limit || 0

      # Should have dropped some events
      assert events_dropped > 0
    end

    test "buffer overflow protection" do
      # Get current buffer size
      config_stats = StreamBroadcaster.get_stats()
      buffer_size = config_stats.max_buffer_size || 500

      # Create more events than buffer can hold
      overflow_events = for i <- 1..(buffer_size + 100) do
        %SystemEvent{
          id: "overflow_test_#{i}",
          ts: System.system_time(:millisecond),
          level: :info,
          kind: :log,
          message: "Overflow test #{i}"
        }
      end

      initial_stats = StreamBroadcaster.get_stats()

      # Send all events
      Enum.each(overflow_events, &StreamBroadcaster.broadcast/1)

      Process.sleep(500) # Allow processing

      final_stats = StreamBroadcaster.get_stats()

      # Buffer should not exceed max size
      assert final_stats.buffer_size <= buffer_size

      # Should have recorded buffer overflows
      buffer_overflows = final_stats.buffer_overflows || 0
      assert buffer_overflows > 0
    end
  end

  describe "error conditions - resource constraints" do
    test "handles memory pressure during high-volume broadcasting" do
      # Create many large events to test memory behavior
      large_events = for i <- 1..200 do
        %SystemEvent{
          id: "memory_test_#{i}",
          ts: System.system_time(:millisecond),
          level: :info,
          kind: :log,
          message: String.duplicate("Memory pressure test ", 100),
          metadata: %{large_data: String.duplicate("x", 5000)}
        }
      end

      broadcaster_pid = Process.whereis(StreamBroadcaster)
      initial_memory = elem(:erlang.process_info(broadcaster_pid, :memory), 1)

      # Broadcast all events
      Enum.each(large_events, &StreamBroadcaster.broadcast/1)

      Process.sleep(1000) # Allow processing

      # Check memory usage
      current_memory = elem(:erlang.process_info(broadcaster_pid, :memory), 1)
      memory_growth = current_memory - initial_memory

      # Memory growth should be reasonable (allow 20MB growth for 200 events)
      assert memory_growth < 20_000_000

      # Broadcaster should still be responsive
      test_event = create_test_event()
      StreamBroadcaster.broadcast(test_event)

      assert_receive {:system_event, _event_data}, 1000
    end

    test "graceful degradation under extreme concurrent load" do
      # Spawn many concurrent broadcasting processes
      num_processes = 50
      events_per_process = 20

      initial_stats = StreamBroadcaster.get_stats()

      tasks = for proc_id <- 1..num_processes do
        Task.async(fn ->
          for event_id <- 1..events_per_process do
            event = %SystemEvent{
              id: "concurrent_#{proc_id}_#{event_id}",
              ts: System.system_time(:millisecond),
              level: :info,
              kind: :log,
              message: "Concurrent test #{proc_id}-#{event_id}"
            }

            StreamBroadcaster.broadcast(event)

            # Small random delay to vary timing
            :timer.sleep(:rand.uniform(5))
          end

          :completed
        end)
      end

      # Wait for all processes to complete
      results = Enum.map(tasks, &Task.await(&1, 10_000))
      assert Enum.all?(results, &(&1 == :completed))

      Process.sleep(1000) # Allow final processing

      final_stats = StreamBroadcaster.get_stats()

      # Should have processed events (though some may be dropped due to rate limiting)
      total_events_sent = num_processes * events_per_process
      events_received = final_stats.events_received - initial_stats.events_received

      # Should have received all events (rate limiting may affect broadcasting)
      assert events_received >= total_events_sent * 0.5 # Allow for heavy rate limiting

      # System should still be responsive
      test_event = create_test_event()
      StreamBroadcaster.broadcast(test_event)

      assert_receive {:system_event, _event_data}, 2000
    end
  end

  # ============================================================================
  # DIMENSION 2: FAULT TOLERANCE
  # ============================================================================

  describe "fault tolerance - process resilience" do
    test "StreamBroadcaster survives invalid PubSub operations" do
      initial_pid = Process.whereis(StreamBroadcaster)
      assert is_pid(initial_pid)

      # Try operations that might cause PubSub issues
      problematic_operations = [
        fn ->
          # Very large event that might exceed message limits
          huge_event = %SystemEvent{
            id: "huge_test",
            ts: System.system_time(:millisecond),
            level: :info,
            kind: :log,
            message: String.duplicate("x", 1_000_000), # 1MB message
            metadata: %{}
          }
          StreamBroadcaster.broadcast(huge_event)
        end,
        fn ->
          # Rapid succession of events
          for i <- 1..100 do
            event = create_test_event("rapid_#{i}")
            StreamBroadcaster.broadcast(event)
          end
        end
      ]

      # Execute potentially problematic operations
      Enum.each(problematic_operations, fn operation ->
        try do
          operation.()
        rescue
          _ -> :ok # Some operations may fail gracefully
        end
      end)

      Process.sleep(500)

      # StreamBroadcaster should still be running with same PID
      current_pid = Process.whereis(StreamBroadcaster)
      assert current_pid == initial_pid

      # Should still be responsive
      test_event = create_test_event()
      StreamBroadcaster.broadcast(test_event)

      assert_receive {:system_event, _event_data}, 1000
    end

    test "recovers gracefully from temporary PubSub unavailability" do
      # This is a challenging test - simulate PubSub issues
      initial_stats = StreamBroadcaster.get_stats()

      # Send event during normal operation
      normal_event = create_test_event("before_issue")
      StreamBroadcaster.broadcast(normal_event)

      # Try to cause PubSub stress by unsubscribing/resubscribing rapidly
      for _i <- 1..10 do
        StreamBroadcaster.unsubscribe()
        Process.sleep(5)
        StreamBroadcaster.subscribe()
      end

      Process.sleep(200)

      # Send event after potential PubSub issues
      recovery_event = create_test_event("after_issue")
      StreamBroadcaster.broadcast(recovery_event)

      # Should eventually receive event (may take longer due to issues)
      assert_receive {:system_event, _event_data}, 3000

      final_stats = StreamBroadcaster.get_stats()

      # Statistics should still be reasonable
      assert final_stats.events_received > initial_stats.events_received
    end

    test "maintains statistics accuracy despite processing errors" do
      # Mix of valid and problematic events
      mixed_events = [
        create_test_event("valid_1"),
        %SystemEvent{
          id: "problematic_1",
          ts: System.system_time(:millisecond),
          level: :invalid_level,
          kind: :log,
          message: "problematic event"
        },
        create_test_event("valid_2"),
        %SystemEvent{
          id: "problematic_2",
          ts: "invalid_timestamp",
          level: :info,
          kind: :log,
          message: "another problematic event"
        },
        create_test_event("valid_3")
      ]

      initial_stats = StreamBroadcaster.get_stats()

      # Send mixed events
      Enum.each(mixed_events, fn event ->
        try do
          StreamBroadcaster.broadcast(event)
        rescue
          _ -> :ok # Some may fail
        end
      end)

      Process.sleep(300)

      final_stats = StreamBroadcaster.get_stats()

      # Statistics should be internally consistent
      assert final_stats.events_received >= initial_stats.events_received
      assert final_stats.events_broadcast >= initial_stats.events_broadcast
      assert final_stats.buffer_size >= 0
      assert final_stats.buffer_size <= (final_stats.max_buffer_size || 500)
    end
  end

  describe "fault tolerance - configuration resilience" do
    test "handles invalid configuration updates gracefully" do
      initial_config = StreamBroadcaster.get_stats()

      # Try invalid configurations
      invalid_configs = [
        [buffer_size: -1],
        [rate_limit: 0],
        [grouping_window: -1000],
        [invalid_key: "invalid_value"],
        [buffer_size: "not_a_number"]
      ]

      Enum.each(invalid_configs, fn config ->
        try do
          StreamBroadcaster.update_config(config)
        rescue
          _ -> :ok # Some configs should raise errors
        end
      end)

      # Should still be functional
      test_event = create_test_event()
      StreamBroadcaster.broadcast(test_event)

      assert_receive {:system_event, _event_data}, 1000

      # Configuration should remain reasonable
      final_config = StreamBroadcaster.get_stats()
      assert final_config.max_buffer_size > 0
      assert final_config.rate_limit > 0
    end

    test "maintains service during configuration changes" do
      # Start broadcasting events
      broadcast_task = Task.async(fn ->
        for i <- 1..50 do
          event = create_test_event("config_change_#{i}")
          StreamBroadcaster.broadcast(event)
          Process.sleep(50)
        end
      end)

      # Change configuration while broadcasting
      Process.sleep(100)
      StreamBroadcaster.update_config(buffer_size: 1000)

      Process.sleep(100)
      StreamBroadcaster.update_config(rate_limit: 20)

      Process.sleep(100)
      StreamBroadcaster.update_config(grouping_window: 2000)

      # Wait for broadcasting to complete
      Task.await(broadcast_task, 5000)

      # Should have received events throughout the configuration changes
      received_events = receive_all_events([], 1000)
      assert length(received_events) > 0
    end
  end

  # ============================================================================
  # DIMENSION 3: CONCURRENCY
  # ============================================================================

  describe "concurrency - high-volume concurrent broadcasting" do
    test "handles concurrent broadcasts from multiple processes" do
      num_processes = 25
      events_per_process = 40
      total_expected = num_processes * events_per_process

      initial_stats = StreamBroadcaster.get_stats()

      # Spawn concurrent broadcasters
      tasks = for proc_id <- 1..num_processes do
        Task.async(fn ->
          for event_id <- 1..events_per_process do
            event = %SystemEvent{
              id: "concurrent_#{proc_id}_#{event_id}",
              ts: System.system_time(:millisecond),
              level: :info,
              kind: :log,
              message: "Concurrent broadcast #{proc_id}-#{event_id}",
              metadata: %{proc_id: proc_id, event_id: event_id}
            }

            StreamBroadcaster.broadcast(event)

            # Vary timing to create realistic concurrency patterns
            if rem(event_id, 5) == 0, do: Process.sleep(1)
          end

          :completed
        end)
      end

      # Wait for all broadcasting to complete
      results = Enum.map(tasks, &Task.await(&1, 15_000))
      assert Enum.all?(results, &(&1 == :completed))

      # Allow final processing
      Process.sleep(1000)

      final_stats = StreamBroadcaster.get_stats()

      # Verify statistics
      events_received = final_stats.events_received - initial_stats.events_received

      # Should have received all events (though some may be rate-limited)
      assert events_received <= total_expected # Can't exceed sent
      assert events_received >= total_expected * 0.3 # Should process reasonable percentage

      # Collect received PubSub messages
      received_messages = receive_all_events([], 2000)

      # Should have received some messages (rate limiting may affect broadcast count)
      assert length(received_messages) > 0
      assert length(received_messages) <= events_received
    end

    test "concurrent statistics access doesn't cause race conditions" do
      # Start background broadcasting
      broadcast_task = Task.async(fn ->
        for i <- 1..200 do
          event = create_test_event("stats_race_#{i}")
          StreamBroadcaster.broadcast(event)

          # Small delay to allow stats updates
          if rem(i, 10) == 0, do: Process.sleep(5)
        end
      end)

      # Concurrently access statistics
      stats_tasks = for i <- 1..20 do
        Task.async(fn ->
          for _j <- 1..10 do
            stats = StreamBroadcaster.get_stats()

            # Statistics should be internally consistent
            assert is_integer(stats.events_received)
            assert is_integer(stats.events_broadcast)
            assert is_integer(stats.buffer_size)
            assert stats.buffer_size >= 0
            assert stats.events_broadcast <= stats.events_received

            # Small delay
            Process.sleep(10)
          end

          :completed
        end)
      end

      # Wait for all tasks
      Task.await(broadcast_task, 10_000)
      stats_results = Enum.map(stats_tasks, &Task.await(&1, 5_000))

      assert Enum.all?(stats_results, &(&1 == :completed))
    end

    test "stress test - massive concurrent event creation and broadcasting" do
      # This is an extreme stress test
      num_spawned = 100
      events_per_spawn = 25

      start_time = System.system_time(:millisecond)
      initial_stats = StreamBroadcaster.get_stats()

      # Spawn many processes simultaneously
      spawn_pids = for i <- 1..num_spawned do
        spawn_link(fn ->
          for j <- 1..events_per_spawn do
            event = %SystemEvent{
              id: "stress_#{i}_#{j}",
              ts: System.system_time(:millisecond),
              level: Enum.random([:info, :warn, :error]),
              kind: Enum.random([:log, :crash]),
              message: "Stress test event #{i}-#{j}",
              metadata: %{stress_id: i, event_id: j}
            }

            StreamBroadcaster.broadcast(event)
          end
        end)
      end

      # Wait for processes to complete (with timeout)
      Process.sleep(10_000) # 10 second max

      end_time = System.system_time(:millisecond)
      duration = end_time - start_time

      # Should complete within reasonable time
      assert duration < 12_000 # 12 seconds max

      # Verify broadcaster is still responsive
      test_event = create_test_event("post_stress_test")
      StreamBroadcaster.broadcast(test_event)

      assert_receive {:system_event, _event_data}, 3000

      final_stats = StreamBroadcaster.get_stats()

      # Should have processed significant number of events
      events_processed = final_stats.events_received - initial_stats.events_received
      assert events_processed > 0
    end
  end

  describe "concurrency - race condition prevention" do
    test "buffer management is thread-safe under concurrent access" do
      # Concurrent buffer operations
      buffer_tasks = for i <- 1..15 do
        Task.async(fn ->
          # Each task sends events and gets recent events
          for j <- 1..20 do
            # Send event
            event = create_test_event("buffer_race_#{i}_#{j}")
            StreamBroadcaster.broadcast(event)

            # Get recent events
            recent = StreamBroadcaster.get_recent_events(10)

            # Verify recent events list is valid
            assert is_list(recent)
            assert length(recent) <= 10

            # Verify each event in recent list is valid
            Enum.each(recent, fn event ->
              assert is_map(event)
              assert Map.has_key?(event, :id)
              assert Map.has_key?(event, :level)
            end)
          end

          :completed
        end)
      end

      results = Enum.map(buffer_tasks, &Task.await(&1, 10_000))
      assert Enum.all?(results, &(&1 == :completed))

      # Final buffer state should be consistent
      final_recent = StreamBroadcaster.get_recent_events(50)
      assert is_list(final_recent)
      assert length(final_recent) <= 50
    end

    test "rate limiting is consistent under concurrent load" do
      # Get rate limit configuration
      stats = StreamBroadcaster.get_stats()
      rate_limit = stats.rate_limit || 10

      # Send exactly rate_limit events from multiple processes simultaneously
      rate_tasks = for i <- 1..5 do
        Task.async(fn ->
          # Each process sends rate_limit/5 events simultaneously
          events_per_task = div(rate_limit, 5)

          for j <- 1..events_per_task do
            event = create_test_event("rate_concurrent_#{i}_#{j}")
            StreamBroadcaster.broadcast(event)
          end

          :completed
        end)
      end

      # All tasks send events simultaneously
      results = Enum.map(rate_tasks, &Task.await(&1, 5_000))
      assert Enum.all?(results, &(&1 == :completed))

      Process.sleep(100) # Allow processing

      # Check rate limiting behavior
      final_stats = StreamBroadcaster.get_stats()

      # Rate limiting should have been applied consistently
      # (Exact numbers depend on timing, but behavior should be predictable)
      assert is_integer(final_stats.events_dropped_rate_limit)
      assert final_stats.rate_counter <= rate_limit
    end
  end

  # ============================================================================
  # DIMENSION 4: PROPERTY-BASED TESTING
  # ============================================================================

  describe "property-based testing - buffer invariants" do
    property "buffer size never exceeds configured maximum" do
      check all events <- list_of(
                  fixed_map(%{
                    id: binary(min_length: 1, max_length: 50),
                    level: member_of([:debug, :info, :warn, :error, :critical]),
                    message: binary(min_length: 1, max_length: 200)
                  }),
                  min_length: 1,
                  max_length: 100
                ),
                max_runs: 20 do

        # Reset broadcaster state
        StreamBroadcaster.reset_stats()

        # Get buffer size configuration
        initial_stats = StreamBroadcaster.get_stats()
        max_buffer_size = initial_stats.max_buffer_size || 500

        # Convert property inputs to SystemEvents and broadcast
        system_events = Enum.map(events, fn event_data ->
          %SystemEvent{
            id: event_data.id,
            ts: System.system_time(:millisecond),
            level: event_data.level,
            kind: :log,
            message: event_data.message
          }
        end)

        Enum.each(system_events, &StreamBroadcaster.broadcast/1)

        Process.sleep(200) # Allow processing

        # Buffer size invariant
        final_stats = StreamBroadcaster.get_stats()
        assert final_stats.buffer_size <= max_buffer_size
        assert final_stats.buffer_size >= 0
      end
    end

    property "rate limiting mathematics are consistent" do
      check all rate_limit <- integer(1..50),
                num_events <- integer(1..200),
                max_runs: 15 do

        # Update rate limit configuration
        StreamBroadcaster.update_config(rate_limit: rate_limit)
        StreamBroadcaster.reset_stats()

        # Send events rapidly
        events = for i <- 1..num_events do
          %SystemEvent{
            id: "rate_prop_#{i}",
            ts: System.system_time(:millisecond),
            level: :info,
            kind: :log,
            message: "Rate property test #{i}"
          }
        end

        Enum.each(events, &StreamBroadcaster.broadcast/1)

        Process.sleep(100) # Allow processing

        stats = StreamBroadcaster.get_stats()

        # Rate limiting invariants
        assert stats.rate_counter <= rate_limit
        assert stats.events_received >= 0
        assert stats.events_broadcast >= 0
        assert stats.events_broadcast <= stats.events_received
        assert stats.events_dropped_rate_limit >= 0

        # Mathematical consistency
        total_handled = stats.events_broadcast + stats.events_dropped_rate_limit
        assert total_handled <= stats.events_received
      end
    end

    property "event grouping preserves essential information" do
      check all base_message <- binary(min_length: 1, max_length: 100),
                group_size <- integer(2..20),
                max_runs: 10 do

        StreamBroadcaster.reset_stats()

        # Create events with similar characteristics that should be grouped
        similar_events = for i <- 1..group_size do
          %SystemEvent{
            id: "group_prop_#{i}",
            ts: System.system_time(:millisecond),
            level: :info, # Same level for grouping
            kind: :log,   # Same kind for grouping
            message: base_message,
            source: TestModule # Same source for grouping
          }
        end

        # Send events rapidly to trigger grouping
        Enum.each(similar_events, &StreamBroadcaster.broadcast/1)

        Process.sleep(200) # Allow grouping

        # Get recent events to check grouping
        recent = StreamBroadcaster.get_recent_events(10)

        # Should have some events (grouping may reduce count)
        assert length(recent) > 0
        assert length(recent) <= group_size

        # Each event should be valid
        Enum.each(recent, fn event ->
          assert is_map(event)
          assert Map.has_key?(event, :id)
          assert Map.has_key?(event, :message)
          assert Map.has_key?(event, :level)

          # If grouped, should have count > 1
          if Map.has_key?(event, :is_grouped) and event.is_grouped do
            assert event.count > 1
          end
        end)
      end
    end
  end

  describe "property-based testing - PubSub message integrity" do
    property "all broadcast events produce valid PubSub messages" do
      check all event_data <- fixed_map(%{
                  id: binary(min_length: 1, max_length: 100),
                  level: member_of([:info, :warn, :error]),
                  kind: member_of([:log, :crash, :supervisor]),
                  message: binary(min_length: 1, max_length: 500)
                }),
                max_runs: 25 do

        # Create system event
        system_event = %SystemEvent{
          id: event_data.id,
          ts: System.system_time(:millisecond),
          level: event_data.level,
          kind: event_data.kind,
          message: event_data.message,
          source: TestModule
        }

        # Clear any previous messages
        flush_messages()

        # Broadcast event
        StreamBroadcaster.broadcast(system_event)

        # Should receive PubSub message
        assert_receive {:system_event, ui_event}, 1000

        # PubSub message should be valid
        assert is_map(ui_event)
        assert Map.has_key?(ui_event, :id)
        assert Map.has_key?(ui_event, :level)
        assert Map.has_key?(ui_event, :kind)
        assert Map.has_key?(ui_event, :message)
        assert Map.has_key?(ui_event, :timestamp)

        # Essential data should be preserved
        assert ui_event.id == system_event.id
        assert ui_event.level == system_event.level
        assert ui_event.kind == system_event.kind
        assert ui_event.message == system_event.message
      end
    end

    property "statistics remain mathematically consistent under all operations" do
      check all operations <- list_of(
                  one_of([
                    map(binary(min_length: 1, max_length: 50), fn b -> {:broadcast, b} end),
                    constant({:get_stats}),
                    map(integer(1..20), fn n -> {:get_recent, n} end),
                    constant({:reset_stats})
                  ]),
                  min_length: 1,
                  max_length: 50
                ),
                max_runs: 10 do

        # Execute sequence of operations
        final_stats = Enum.reduce(operations, StreamBroadcaster.get_stats(), fn
          {:broadcast, message}, acc_stats ->
            event = %SystemEvent{
              id: "prop_#{:rand.uniform(10000)}",
              ts: System.system_time(:millisecond),
              level: :info,
              kind: :log,
              message: message
            }

            StreamBroadcaster.broadcast(event)
            Process.sleep(5) # Allow processing
            StreamBroadcaster.get_stats()

          {:get_stats}, _acc_stats ->
            StreamBroadcaster.get_stats()

          {:get_recent, limit}, acc_stats ->
            recent = StreamBroadcaster.get_recent_events(limit)
            assert is_list(recent)
            assert length(recent) <= limit
            acc_stats

          {:reset_stats}, _acc_stats ->
            StreamBroadcaster.reset_stats()
            StreamBroadcaster.get_stats()
        end)

        # Final statistics should be mathematically consistent
        assert final_stats.events_received >= 0
        assert final_stats.events_broadcast >= 0
        assert final_stats.events_dropped_rate_limit >= 0
        assert final_stats.events_dropped_buffer_full >= 0
        assert final_stats.buffer_overflows >= 0
        assert final_stats.buffer_size >= 0
        assert final_stats.buffer_size <= (final_stats.max_buffer_size || 500)

        # Logical relationships
        assert final_stats.events_broadcast <= final_stats.events_received
      end
    end
  end

  # ============================================================================
  # DIMENSION 5: SYSTEM INTEGRATION
  # ============================================================================

  describe "system integration - PubSub compatibility" do
    test "integrates properly with Phoenix.PubSub" do
      # Test multiple subscribers
      subscriber_pids = for i <- 1..3 do
        spawn_link(fn ->
          :ok = StreamBroadcaster.subscribe()

          receive do
            {:system_event, event_data} ->
              send(self(), {:received_event, i, event_data})
          after
            2000 -> send(self(), {:timeout, i})
          end
        end)
      end

      # Send test event
      test_event = create_test_event("pubsub_integration")
      StreamBroadcaster.broadcast(test_event)

      # All subscribers should receive the event
      for pid <- subscriber_pids do
        assert_receive {:received_event, _subscriber_id, event_data}
        assert event_data.id == test_event.id
      end
    end

    test "handles PubSub subscriber failures gracefully" do
      # Create subscriber that will crash
      crashing_subscriber = spawn_link(fn ->
        :ok = StreamBroadcaster.subscribe()

        receive do
          {:system_event, _event_data} ->
            # Crash after receiving event
            raise "Subscriber crash simulation"
        end
      end)

      # Create normal subscriber
      normal_subscriber = spawn_link(fn ->
        :ok = StreamBroadcaster.subscribe()

        receive do
          {:system_event, event_data} ->
            send(self(), {:normal_received, event_data})
        after
          2000 -> send(self(), :timeout)
        end
      end)

      # Send event that will crash the first subscriber
      test_event = create_test_event("crash_test")
      StreamBroadcaster.broadcast(test_event)

      # Normal subscriber should still receive event
      assert_receive {:normal_received, event_data}
      assert event_data.id == test_event.id

      # StreamBroadcaster should remain functional
      another_event = create_test_event("post_crash")
      StreamBroadcaster.broadcast(another_event)

      # Should still be able to receive from our test process
      assert_receive {:system_event, another_event_data}, 1000
      assert another_event_data.id == another_event.id
    end

    test "maintains compatibility with LiveView expectations" do
      # LiveView expects specific event format
      test_event = %SystemEvent{
        id: "liveview_test",
        ts: System.system_time(:millisecond),
        level: :warn,
        kind: :crash,
        message: "LiveView compatibility test",
        source: TestModule,
        classification: :child_start_failure
      }

      StreamBroadcaster.broadcast(test_event)

      # Should receive formatted event suitable for LiveView
      assert_receive {:system_event, ui_event}, 1000

      # Should have all required fields for LiveView rendering
      required_fields = [:id, :level, :kind, :message, :timestamp, :source, :classification, :can_autoheal]

      Enum.each(required_fields, fn field ->
        assert Map.has_key?(ui_event, field), "Missing field: #{field}"
      end)

      # Fields should have appropriate types for template rendering
      assert is_binary(ui_event.id)
      assert is_atom(ui_event.level)
      assert is_atom(ui_event.kind)
      assert is_binary(ui_event.message)
      assert is_binary(ui_event.timestamp)
      assert is_binary(ui_event.source)
      assert is_atom(ui_event.classification)
      assert is_boolean(ui_event.can_autoheal)
    end

    test "performance under realistic LiveView load patterns" do
      # Simulate realistic web application event patterns
      web_event_patterns = [
        # Regular user activity (info level)
        {:user_activity, :info, 60}, # 60% of events
        # System warnings (warn level)
        {:system_warning, :warn, 25}, # 25% of events
        # Error conditions (error level)
        {:error_condition, :error, 12}, # 12% of events
        # Critical issues (critical level)
        {:critical_issue, :critical, 3} # 3% of events
      ]

      total_events = 500
      events_by_pattern = Enum.map(web_event_patterns, fn {pattern, level, percentage} ->
        count = div(total_events * percentage, 100)
        {pattern, level, count}
      end)

      start_time = System.system_time(:millisecond)
      initial_stats = StreamBroadcaster.get_stats()

      # Generate realistic event stream
      events = events_by_pattern
      |> Enum.flat_map(fn {pattern, level, count} ->
        for i <- 1..count do
          %SystemEvent{
            id: "realistic_#{pattern}_#{i}",
            ts: System.system_time(:millisecond),
            level: level,
            kind: pattern_to_kind(pattern),
            message: "#{pattern} event #{i}",
            source: pattern_to_source(pattern)
          }
        end
      end)
      |> Enum.shuffle() # Randomize order to simulate real patterns

      # Stream events at realistic rate (100 events/second)
      Task.async(fn ->
        Enum.each(events, fn event ->
          StreamBroadcaster.broadcast(event)
          Process.sleep(10) # 10ms between events = 100 events/second
        end)
      end)
      |> Task.await(10_000)

      end_time = System.system_time(:millisecond)
      duration = end_time - start_time

      # Should process at reasonable speed
      assert duration < 8_000 # Should complete within 8 seconds

      final_stats = StreamBroadcaster.get_stats()

      # Should have processed all events
      events_processed = final_stats.events_received - initial_stats.events_received
      assert events_processed >= total_events * 0.8 # Allow for some rate limiting

      # Collect received events
      received_events = receive_all_events([], 2000)

      # Should have received events with correct distribution
      assert length(received_events) > 0

      # Verify event quality
      Enum.each(received_events, fn event ->
        assert is_map(event)
        assert Map.has_key?(event, :level)
        assert event.level in [:info, :warn, :error, :critical]
      end)
    end

    test "end-to-end workflow with EventRouter integration" do
      # This tests the complete pipeline: EventRouter -> StreamBroadcaster -> UI
      test_scenarios = [
        # Logger event scenario
        {:logger_event, {:info, self(), {Logger, "Integration test log", System.system_time(:millisecond), %{}}}},

        # Crash report scenario
        {:crash_report, %{
          initial_call: {TestModule, :test_function, 0},
          reason: {:badmatch, :integration_test},
          pid: self()
        }},

        # Supervisor report scenario
        {:supervisor_report, %{
          supervisor: {self(), TestSupervisor},
          context: :child_terminated,
          reason: :normal
        }}
      ]

      # Test each scenario end-to-end
      Enum.each(test_scenarios, fn {scenario_type, event_data} ->
        # Clear any previous messages
        flush_messages()

        # Route through EventRouter (which should reach StreamBroadcaster)
        case scenario_type do
          :logger_event ->
            PrismaticSystem.EventRouter.route_logger(event_data)

          :crash_report ->
            PrismaticSystem.EventRouter.route_crash(event_data)

          :supervisor_report ->
            PrismaticSystem.EventRouter.route_supervisor(event_data)
        end

        # Should receive PubSub message from StreamBroadcaster
        assert_receive {:system_event, ui_event}, 2000

        # Event should be properly formatted for UI
        assert is_map(ui_event)
        assert Map.has_key?(ui_event, :id)
        assert Map.has_key?(ui_event, :level)
        assert Map.has_key?(ui_event, :message)

        # Should be able to get this event from recent events
        recent_events = StreamBroadcaster.get_recent_events(10)
        matching_event = Enum.find(recent_events, &(&1.id == ui_event.id))
        assert matching_event != nil
      end)
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS AND UTILITIES
  # ============================================================================

  defp create_test_event(suffix \\ nil) do
    id = if suffix, do: "test_#{suffix}", else: "test_#{:rand.uniform(10000)}"

    %SystemEvent{
      id: id,
      ts: System.system_time(:millisecond),
      level: :info,
      kind: :log,
      message: "Test event #{id}",
      source: TestModule,
      metadata: %{test: true}
    }
  end

  defp flush_messages do
    receive do
      _ -> flush_messages()
    after
      0 -> :ok
    end
  end

  defp receive_all_events(acc, timeout) do
    receive do
      {:system_event, event_data} ->
        receive_all_events([event_data | acc], timeout)
    after
      timeout -> Enum.reverse(acc)
    end
  end

  defp pattern_to_kind(:user_activity), do: :log
  defp pattern_to_kind(:system_warning), do: :log
  defp pattern_to_kind(:error_condition), do: :crash
  defp pattern_to_kind(:critical_issue), do: :supervisor

  defp pattern_to_source(:user_activity), do: UserModule
  defp pattern_to_source(:system_warning), do: SystemModule
  defp pattern_to_source(:error_condition), do: ErrorModule
  defp pattern_to_source(:critical_issue), do: CriticalModule
end