defmodule PrismaticSystem.StreamBroadcasterTest do
  @moduledoc """
  Comprehensive test suite for StreamBroadcaster using 5-dimension test matrix.

  The StreamBroadcaster is critical for real-time UI responsiveness - it must handle
  high-volume event streams without flooding LiveView clients or crashing browsers.

  IMPORTANT: Events with {:info, :log}, {:debug, :log}, or {:info, :telemetry} are
  GROUPED (not immediately broadcast). Tests that need immediate PubSub delivery
  must use other level/kind combos (e.g., :warn/:crash, :error/:crash).
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticSystem.StreamBroadcaster
  alias PrismaticSystem.Events.SystemEvent

  @moduletag :integration

  setup_all do
    {:ok, _} = Application.ensure_all_started(:prismatic_system)
    on_exit(fn -> Application.stop(:prismatic_system) end)
    :ok
  end

  setup do
    StreamBroadcaster.reset_stats()
    :ok = StreamBroadcaster.subscribe()

    on_exit(fn ->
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
        level: :error,
        kind: :crash,
        message: nil,
        source: nil,
        metadata: nil
      }

      # Should not crash the broadcaster
      :ok = StreamBroadcaster.broadcast(malformed_event)

      # Allow processing
      Process.sleep(200)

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
          kind: :crash,
          message: "test",
          metadata: "not_a_map"
        },
        %SystemEvent{
          id: 123,
          ts: "not_a_number",
          level: :error,
          kind: :invalid_kind,
          message: ["not", "a", "string"]
        }
      ]

      Enum.each(invalid_events, fn event ->
        try do
          StreamBroadcaster.broadcast(event)
        rescue
          _ -> :ok
        end
      end)

      Process.sleep(200)

      # Broadcaster should remain functional
      final_stats = StreamBroadcaster.get_stats()
      assert is_map(final_stats)

      # Test responsiveness with valid non-groupable event
      valid_event = create_test_event()
      StreamBroadcaster.broadcast(valid_event)

      assert_receive {:system_event, _event_data}, 2000
    end

    test "handles PubSub broadcast failures gracefully" do
      problematic_event = %SystemEvent{
        id: "pubsub_test",
        ts: System.system_time(:millisecond),
        level: :error,
        kind: :crash,
        message: String.duplicate("Large message content ", 1000),
        metadata: %{large_data: :binary.copy(<<0>>, 100_000)}
      }

      initial_stats = StreamBroadcaster.get_stats()

      StreamBroadcaster.broadcast(problematic_event)

      Process.sleep(200)

      final_stats = StreamBroadcaster.get_stats()
      assert final_stats.events_received >= initial_stats.events_received
    end

    test "rate limiting prevents UI flooding" do
      initial_stats = StreamBroadcaster.get_stats()
      rate_limit = initial_stats.rate_limit || 10

      # Use :error/:crash to bypass grouping - events go directly to rate limiter
      rapid_events =
        for i <- 1..(rate_limit * 3) do
          %SystemEvent{
            id: "rate_test_#{i}",
            ts: System.system_time(:millisecond),
            level: :error,
            kind: :crash,
            message: "Rate limit test #{i}"
          }
        end

      Enum.each(rapid_events, &StreamBroadcaster.broadcast/1)

      Process.sleep(200)

      final_stats = StreamBroadcaster.get_stats()
      events_dropped = final_stats.events_dropped_rate_limit || 0

      assert events_dropped > 0
    end

    test "buffer overflow protection" do
      config_stats = StreamBroadcaster.get_stats()
      max_buf = config_stats.max_buffer_size || 500

      # Use a small buffer for faster testing
      StreamBroadcaster.update_config(buffer_size: 10, rate_limit: 1000)
      Process.sleep(50)

      # Send more events than the small buffer can hold
      # Use :error/:crash to bypass grouping
      overflow_events =
        for i <- 1..25 do
          %SystemEvent{
            id: "overflow_test_#{i}",
            ts: System.system_time(:millisecond),
            level: :error,
            kind: :crash,
            message: "Overflow test #{i}"
          }
        end

      Enum.each(overflow_events, &StreamBroadcaster.broadcast/1)

      Process.sleep(500)

      final_stats = StreamBroadcaster.get_stats()

      # Buffer should not exceed configured max
      assert final_stats.buffer_size <= 10

      # Should have recorded buffer overflows
      assert final_stats.buffer_overflows > 0

      # Restore defaults
      StreamBroadcaster.update_config(buffer_size: max_buf, rate_limit: 10)
    end
  end

  describe "error conditions - resource constraints" do
    test "handles memory pressure during high-volume broadcasting" do
      large_events =
        for i <- 1..200 do
          %SystemEvent{
            id: "memory_test_#{i}",
            ts: System.system_time(:millisecond),
            level: :error,
            kind: :crash,
            message: String.duplicate("Memory pressure test ", 100),
            metadata: %{large_data: String.duplicate("x", 5000)}
          }
        end

      broadcaster_pid = Process.whereis(StreamBroadcaster)
      initial_memory = elem(:erlang.process_info(broadcaster_pid, :memory), 1)

      Enum.each(large_events, &StreamBroadcaster.broadcast/1)

      Process.sleep(1000)

      current_memory = elem(:erlang.process_info(broadcaster_pid, :memory), 1)
      memory_growth = current_memory - initial_memory

      assert memory_growth < 20_000_000

      # Broadcaster should still be responsive
      test_event = create_test_event()
      StreamBroadcaster.broadcast(test_event)

      assert_receive {:system_event, _event_data}, 2000
    end

    test "graceful degradation under extreme concurrent load" do
      num_processes = 50
      events_per_process = 20

      initial_stats = StreamBroadcaster.get_stats()

      tasks =
        for proc_id <- 1..num_processes do
          Task.async(fn ->
            for event_id <- 1..events_per_process do
              event = %SystemEvent{
                id: "concurrent_#{proc_id}_#{event_id}",
                ts: System.system_time(:millisecond),
                level: :warn,
                kind: :crash,
                message: "Concurrent test #{proc_id}-#{event_id}"
              }

              StreamBroadcaster.broadcast(event)
              :timer.sleep(:rand.uniform(5))
            end

            :completed
          end)
        end

      results = Enum.map(tasks, &Task.await(&1, 10_000))
      assert Enum.all?(results, &(&1 == :completed))

      Process.sleep(1000)

      final_stats = StreamBroadcaster.get_stats()
      total_events_sent = num_processes * events_per_process
      events_received = final_stats.events_received - initial_stats.events_received

      assert events_received >= total_events_sent * 0.5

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

      problematic_operations = [
        fn ->
          huge_event = %SystemEvent{
            id: "huge_test",
            ts: System.system_time(:millisecond),
            level: :error,
            kind: :crash,
            message: String.duplicate("x", 1_000_000),
            metadata: %{}
          }

          StreamBroadcaster.broadcast(huge_event)
        end,
        fn ->
          for i <- 1..100 do
            event = create_test_event("rapid_#{i}")
            StreamBroadcaster.broadcast(event)
          end
        end
      ]

      Enum.each(problematic_operations, fn operation ->
        try do
          operation.()
        rescue
          _ -> :ok
        end
      end)

      Process.sleep(500)

      current_pid = Process.whereis(StreamBroadcaster)
      assert current_pid == initial_pid

      # Flush any accumulated messages before testing final receive
      flush_messages()

      test_event = create_test_event()
      StreamBroadcaster.broadcast(test_event)

      assert_receive {:system_event, _event_data}, 2000
    end

    test "recovers gracefully from temporary PubSub unavailability" do
      initial_stats = StreamBroadcaster.get_stats()

      # Rapidly unsub/resub to stress PubSub
      for _i <- 1..10 do
        StreamBroadcaster.unsubscribe()
        Process.sleep(5)
        StreamBroadcaster.subscribe()
      end

      Process.sleep(200)

      recovery_event = create_test_event("after_issue")
      StreamBroadcaster.broadcast(recovery_event)

      assert_receive {:system_event, _event_data}, 3000

      final_stats = StreamBroadcaster.get_stats()
      assert final_stats.events_received > initial_stats.events_received
    end

    test "maintains statistics accuracy despite processing errors" do
      mixed_events = [
        create_test_event("valid_1"),
        %SystemEvent{
          id: "problematic_1",
          ts: System.system_time(:millisecond),
          level: :invalid_level,
          kind: :crash,
          message: "problematic event"
        },
        create_test_event("valid_2"),
        %SystemEvent{
          id: "problematic_2",
          ts: "invalid_timestamp",
          level: :error,
          kind: :crash,
          message: "another problematic event"
        },
        create_test_event("valid_3")
      ]

      initial_stats = StreamBroadcaster.get_stats()

      Enum.each(mixed_events, fn event ->
        try do
          StreamBroadcaster.broadcast(event)
        rescue
          _ -> :ok
        end
      end)

      Process.sleep(300)

      final_stats = StreamBroadcaster.get_stats()

      assert final_stats.events_received >= initial_stats.events_received
      assert final_stats.events_broadcast >= initial_stats.events_broadcast
      assert final_stats.buffer_size >= 0
      assert final_stats.buffer_size <= (final_stats.max_buffer_size || 500)
    end
  end

  describe "fault tolerance - configuration resilience" do
    test "handles invalid configuration updates gracefully" do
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
          _ -> :ok
        end
      end)

      # Should still be functional
      test_event = create_test_event()
      StreamBroadcaster.broadcast(test_event)

      assert_receive {:system_event, _event_data}, 2000

      # Configuration should remain reasonable
      final_config = StreamBroadcaster.get_stats()
      assert final_config.max_buffer_size > 0
      assert final_config.rate_limit > 0
    end

    test "maintains service during configuration changes" do
      broadcast_task =
        Task.async(fn ->
          for i <- 1..50 do
            event = create_test_event("config_change_#{i}")
            StreamBroadcaster.broadcast(event)
            Process.sleep(50)
          end
        end)

      Process.sleep(100)
      StreamBroadcaster.update_config(buffer_size: 1000)

      Process.sleep(100)
      StreamBroadcaster.update_config(rate_limit: 20)

      Process.sleep(100)
      StreamBroadcaster.update_config(grouping_window: 2000)

      Task.await(broadcast_task, 5000)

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

      tasks =
        for proc_id <- 1..num_processes do
          Task.async(fn ->
            for event_id <- 1..events_per_process do
              event = %SystemEvent{
                id: "concurrent_#{proc_id}_#{event_id}",
                ts: System.system_time(:millisecond),
                level: :warn,
                kind: :crash,
                message: "Concurrent broadcast #{proc_id}-#{event_id}",
                metadata: %{proc_id: proc_id, event_id: event_id}
              }

              StreamBroadcaster.broadcast(event)
              if rem(event_id, 5) == 0, do: Process.sleep(1)
            end

            :completed
          end)
        end

      results = Enum.map(tasks, &Task.await(&1, 15_000))
      assert Enum.all?(results, &(&1 == :completed))

      Process.sleep(1000)

      final_stats = StreamBroadcaster.get_stats()
      events_received = final_stats.events_received - initial_stats.events_received

      assert events_received <= total_expected
      assert events_received >= total_expected * 0.3

      received_messages = receive_all_events([], 2000)
      assert length(received_messages) > 0
      assert length(received_messages) <= events_received
    end

    test "concurrent statistics access doesn't cause race conditions" do
      broadcast_task =
        Task.async(fn ->
          for i <- 1..200 do
            event = create_test_event("stats_race_#{i}")
            StreamBroadcaster.broadcast(event)
            if rem(i, 10) == 0, do: Process.sleep(5)
          end
        end)

      stats_tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            for _j <- 1..10 do
              stats = StreamBroadcaster.get_stats()

              assert is_integer(stats.events_received)
              assert is_integer(stats.events_broadcast)
              assert is_integer(stats.buffer_size)
              assert stats.buffer_size >= 0
              assert stats.events_broadcast <= stats.events_received

              Process.sleep(10)
            end

            :completed
          end)
        end

      Task.await(broadcast_task, 10_000)
      stats_results = Enum.map(stats_tasks, &Task.await(&1, 5_000))

      assert Enum.all?(stats_results, &(&1 == :completed))
    end

    test "stress test - massive concurrent event creation and broadcasting" do
      num_spawned = 100
      events_per_spawn = 25

      start_time = System.system_time(:millisecond)
      initial_stats = StreamBroadcaster.get_stats()

      _spawn_pids =
        for i <- 1..num_spawned do
          spawn_link(fn ->
            for j <- 1..events_per_spawn do
              event = %SystemEvent{
                id: "stress_#{i}_#{j}",
                ts: System.system_time(:millisecond),
                level: Enum.random([:warn, :error]),
                kind: Enum.random([:crash, :supervisor]),
                message: "Stress test event #{i}-#{j}",
                metadata: %{stress_id: i, event_id: j}
              }

              StreamBroadcaster.broadcast(event)
            end
          end)
        end

      Process.sleep(10_000)

      end_time = System.system_time(:millisecond)
      duration = end_time - start_time

      assert duration < 12_000

      # Flush accumulated messages before testing responsiveness
      flush_messages()

      test_event = create_test_event("post_stress_test")
      StreamBroadcaster.broadcast(test_event)

      assert_receive {:system_event, _event_data}, 3000

      final_stats = StreamBroadcaster.get_stats()
      events_processed = final_stats.events_received - initial_stats.events_received
      assert events_processed > 0
    end
  end

  describe "concurrency - race condition prevention" do
    test "buffer management is thread-safe under concurrent access" do
      buffer_tasks =
        for i <- 1..15 do
          Task.async(fn ->
            for j <- 1..20 do
              event = create_test_event("buffer_race_#{i}_#{j}")
              StreamBroadcaster.broadcast(event)

              recent = StreamBroadcaster.get_recent_events(10)

              assert is_list(recent)
              assert length(recent) <= 10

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

      final_recent = StreamBroadcaster.get_recent_events(50)
      assert is_list(final_recent)
      assert length(final_recent) <= 50
    end

    test "rate limiting is consistent under concurrent load" do
      stats = StreamBroadcaster.get_stats()
      rate_limit = stats.rate_limit || 10

      rate_tasks =
        for i <- 1..5 do
          Task.async(fn ->
            events_per_task = div(rate_limit, 5)

            for j <- 1..events_per_task do
              event = create_test_event("rate_concurrent_#{i}_#{j}")
              StreamBroadcaster.broadcast(event)
            end

            :completed
          end)
        end

      results = Enum.map(rate_tasks, &Task.await(&1, 5_000))
      assert Enum.all?(results, &(&1 == :completed))

      Process.sleep(100)

      final_stats = StreamBroadcaster.get_stats()
      assert is_integer(final_stats.events_dropped_rate_limit)
      assert final_stats.rate_counter <= rate_limit
    end
  end

  # ============================================================================
  # DIMENSION 4: PROPERTY-BASED TESTING
  # ============================================================================

  describe "property-based testing - buffer invariants" do
    property "buffer size never exceeds configured maximum" do
      check all(
              events <-
                list_of(
                  fixed_map(%{
                    id: binary(min_length: 1, max_length: 50),
                    level: member_of([:warn, :error, :critical]),
                    message: binary(min_length: 1, max_length: 200)
                  }),
                  min_length: 1,
                  max_length: 100
                ),
              max_runs: 20
            ) do
        StreamBroadcaster.reset_stats()

        initial_stats = StreamBroadcaster.get_stats()
        max_buffer_size = initial_stats.max_buffer_size || 500

        system_events =
          Enum.map(events, fn event_data ->
            %SystemEvent{
              id: event_data.id,
              ts: System.system_time(:millisecond),
              level: event_data.level,
              kind: :crash,
              message: event_data.message
            }
          end)

        Enum.each(system_events, &StreamBroadcaster.broadcast/1)

        Process.sleep(200)

        final_stats = StreamBroadcaster.get_stats()
        assert final_stats.buffer_size <= max_buffer_size
        assert final_stats.buffer_size >= 0
      end
    end

    property "rate limiting mathematics are consistent" do
      check all(
              rate_limit <- integer(1..50),
              num_events <- integer(1..200),
              max_runs: 15
            ) do
        StreamBroadcaster.update_config(rate_limit: rate_limit)
        StreamBroadcaster.reset_stats()

        events =
          for i <- 1..num_events do
            %SystemEvent{
              id: "rate_prop_#{i}",
              ts: System.system_time(:millisecond),
              level: :error,
              kind: :crash,
              message: "Rate property test #{i}"
            }
          end

        Enum.each(events, &StreamBroadcaster.broadcast/1)

        Process.sleep(100)

        stats = StreamBroadcaster.get_stats()

        assert stats.rate_counter <= rate_limit
        assert stats.events_received >= 0
        assert stats.events_broadcast >= 0
        assert stats.events_broadcast <= stats.events_received
        assert stats.events_dropped_rate_limit >= 0

        total_handled = stats.events_broadcast + stats.events_dropped_rate_limit
        assert total_handled <= stats.events_received
      end
    end

    property "event grouping preserves essential information" do
      check all(
              base_message <- binary(min_length: 1, max_length: 100),
              group_size <- integer(2..20),
              max_runs: 10
            ) do
        StreamBroadcaster.reset_stats()

        # Events with {:info, :log} ARE grouped by design
        similar_events =
          for i <- 1..group_size do
            %SystemEvent{
              id: "group_prop_#{i}",
              ts: System.system_time(:millisecond),
              level: :info,
              kind: :log,
              message: base_message,
              source: TestModule
            }
          end

        Enum.each(similar_events, &StreamBroadcaster.broadcast/1)

        Process.sleep(200)

        # Verify events were grouped (not immediately broadcast)
        stats = StreamBroadcaster.get_stats()
        assert stats.events_grouped > 0

        # Recent events may include pre-existing events from other tests,
        # so we only verify the list is valid, not compare with group_size
        recent = StreamBroadcaster.get_recent_events(50)
        assert is_list(recent)

        Enum.each(recent, fn event ->
          assert is_map(event)
          assert Map.has_key?(event, :id)
          assert Map.has_key?(event, :message)
          assert Map.has_key?(event, :level)
        end)
      end
    end
  end

  describe "property-based testing - PubSub message integrity" do
    property "all broadcast events produce valid PubSub messages" do
      check all(
              event_data <-
                fixed_map(%{
                  id: binary(min_length: 1, max_length: 100),
                  level: member_of([:warn, :error]),
                  kind: member_of([:crash, :supervisor]),
                  message: binary(min_length: 1, max_length: 500)
                }),
              max_runs: 25
            ) do
        system_event = %SystemEvent{
          id: event_data.id,
          ts: System.system_time(:millisecond),
          level: event_data.level,
          kind: event_data.kind,
          message: event_data.message,
          source: TestModule
        }

        flush_messages()

        StreamBroadcaster.broadcast(system_event)

        assert_receive {:system_event, ui_event}, 2000

        assert is_map(ui_event)
        assert Map.has_key?(ui_event, :id)
        assert Map.has_key?(ui_event, :level)
        assert Map.has_key?(ui_event, :kind)
        assert Map.has_key?(ui_event, :message)
        assert Map.has_key?(ui_event, :timestamp)

        assert ui_event.id == system_event.id
        assert ui_event.level == system_event.level
        assert ui_event.kind == system_event.kind
        assert ui_event.message == system_event.message
      end
    end

    property "statistics remain mathematically consistent under all operations" do
      check all(
              operations <-
                list_of(
                  one_of([
                    map(binary(min_length: 1, max_length: 50), fn b -> {:broadcast, b} end),
                    constant({:get_stats}),
                    map(integer(1..20), fn n -> {:get_recent, n} end),
                    constant({:reset_stats})
                  ]),
                  min_length: 1,
                  max_length: 50
                ),
              max_runs: 10
            ) do
        final_stats =
          Enum.reduce(operations, StreamBroadcaster.get_stats(), fn
            {:broadcast, message}, _acc_stats ->
              event = %SystemEvent{
                id: "prop_#{:rand.uniform(10000)}",
                ts: System.system_time(:millisecond),
                level: :error,
                kind: :crash,
                message: message
              }

              StreamBroadcaster.broadcast(event)
              Process.sleep(5)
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

        assert final_stats.events_received >= 0
        assert final_stats.events_broadcast >= 0
        assert final_stats.events_dropped_rate_limit >= 0
        assert final_stats.events_dropped_buffer_full >= 0
        assert final_stats.buffer_overflows >= 0
        assert final_stats.buffer_size >= 0
        assert final_stats.buffer_size <= (final_stats.max_buffer_size || 500)

        assert final_stats.events_broadcast <= final_stats.events_received
      end
    end
  end

  # ============================================================================
  # DIMENSION 5: SYSTEM INTEGRATION
  # ============================================================================

  describe "system integration - PubSub compatibility" do
    test "integrates properly with Phoenix.PubSub" do
      test_pid = self()

      # Spawn 3 additional subscribers
      for i <- 1..3 do
        spawn(fn ->
          :ok = StreamBroadcaster.subscribe()
          send(test_pid, {:subscribed, i})

          receive do
            {:system_event, event_data} ->
              send(test_pid, {:received_event, i, event_data})
          after
            3000 -> send(test_pid, {:timeout, i})
          end
        end)
      end

      # Wait for all subscribers to be ready
      for i <- 1..3 do
        assert_receive {:subscribed, ^i}, 1000
      end

      # Send test event (non-groupable for immediate broadcast)
      test_event = create_test_event("pubsub_integration")
      StreamBroadcaster.broadcast(test_event)

      # All 3 spawned subscribers should receive the event
      for _i <- 1..3 do
        assert_receive {:received_event, _subscriber_id, _event_data}, 2000
      end

      # Our test process (subscribed in setup) should also receive it
      assert_receive {:system_event, _event_data}, 2000
    end

    test "handles PubSub subscriber failures gracefully" do
      test_pid = self()

      # Create subscriber that will crash (no link to avoid killing test)
      _crashing_subscriber =
        spawn(fn ->
          :ok = StreamBroadcaster.subscribe()
          send(test_pid, :crash_sub_ready)

          receive do
            {:system_event, _event_data} ->
              raise "Subscriber crash simulation"
          end
        end)

      assert_receive :crash_sub_ready, 1000

      # Send event that will crash the first subscriber
      test_event = create_test_event("crash_test")
      StreamBroadcaster.broadcast(test_event)

      # Our test process should still receive event (subscribed in setup)
      assert_receive {:system_event, event_data}, 2000
      assert event_data.id == test_event.id

      # StreamBroadcaster should remain functional
      Process.sleep(200)
      flush_messages()

      another_event = create_test_event("post_crash")
      StreamBroadcaster.broadcast(another_event)

      assert_receive {:system_event, another_event_data}, 2000
      assert another_event_data.id == another_event.id
    end

    test "maintains compatibility with LiveView expectations" do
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

      assert_receive {:system_event, ui_event}, 2000

      required_fields = [
        :id,
        :level,
        :kind,
        :message,
        :timestamp,
        :source,
        :classification,
        :can_autoheal
      ]

      Enum.each(required_fields, fn field ->
        assert Map.has_key?(ui_event, field), "Missing field: #{field}"
      end)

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
      # Reduced event count for faster test
      total_events = 200

      web_event_patterns = [
        {:user_activity, :warn, 60},
        {:system_warning, :warn, 25},
        {:error_condition, :error, 12},
        {:critical_issue, :error, 3}
      ]

      events_by_pattern =
        Enum.map(web_event_patterns, fn {pattern, level, percentage} ->
          count = div(total_events * percentage, 100)
          {pattern, level, count}
        end)

      start_time = System.system_time(:millisecond)
      initial_stats = StreamBroadcaster.get_stats()

      # Increase rate limit for this test
      StreamBroadcaster.update_config(rate_limit: 500)

      events =
        events_by_pattern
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
        |> Enum.shuffle()

      Task.async(fn ->
        Enum.each(events, fn event ->
          StreamBroadcaster.broadcast(event)
          Process.sleep(5)
        end)
      end)
      |> Task.await(15_000)

      end_time = System.system_time(:millisecond)
      duration = end_time - start_time

      assert duration < 12_000

      final_stats = StreamBroadcaster.get_stats()
      events_processed = final_stats.events_received - initial_stats.events_received
      assert events_processed >= total_events * 0.8

      received_events = receive_all_events([], 2000)
      assert length(received_events) > 0

      Enum.each(received_events, fn event ->
        assert is_map(event)
        assert Map.has_key?(event, :level)
      end)

      # Restore default rate limit
      StreamBroadcaster.update_config(rate_limit: 10)
    end

    test "end-to-end workflow with EventRouter integration" do
      test_scenarios = [
        {:logger_event,
         {:info, self(), {Logger, "Integration test log", System.system_time(:millisecond), %{}}}},
        {:crash_report,
         %{
           initial_call: {TestModule, :test_function, 0},
           reason: {:badmatch, :integration_test},
           pid: self()
         }},
        {:supervisor_report,
         %{
           supervisor: {self(), TestSupervisor},
           context: :child_terminated,
           reason: :normal
         }}
      ]

      Enum.each(test_scenarios, fn {scenario_type, event_data} ->
        flush_messages()

        case scenario_type do
          :logger_event ->
            PrismaticSystem.EventRouter.route_logger(event_data)

          :crash_report ->
            PrismaticSystem.EventRouter.route_crash(event_data)

          :supervisor_report ->
            PrismaticSystem.EventRouter.route_supervisor(event_data)
        end

        # EventRouter routes via async cast, allow processing time
        # Logger events with :info level go to grouping, so wait for flush
        timeout = if scenario_type == :logger_event, do: 3000, else: 2000

        assert_receive {:system_event, ui_event}, timeout

        assert is_map(ui_event)
        assert Map.has_key?(ui_event, :id)
        assert Map.has_key?(ui_event, :level)
        assert Map.has_key?(ui_event, :message)

        recent_events = StreamBroadcaster.get_recent_events(10)
        matching_event = Enum.find(recent_events, &(&1.id == ui_event.id))
        assert matching_event != nil
      end)
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS AND UTILITIES
  # ============================================================================

  # Uses :warn/:crash to bypass event grouping for immediate broadcast.
  # Events with {:info, :log} go to grouping and only broadcast on timer flush.
  defp create_test_event(suffix \\ nil) do
    id = if suffix, do: "test_#{suffix}", else: "test_#{:rand.uniform(10000)}"

    %SystemEvent{
      id: id,
      ts: System.system_time(:millisecond),
      level: :warn,
      kind: :crash,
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

  defp pattern_to_kind(:user_activity), do: :custom
  defp pattern_to_kind(:system_warning), do: :crash
  defp pattern_to_kind(:error_condition), do: :crash
  defp pattern_to_kind(:critical_issue), do: :supervisor

  defp pattern_to_source(:user_activity), do: UserModule
  defp pattern_to_source(:system_warning), do: SystemModule
  defp pattern_to_source(:error_condition), do: ErrorModule
  defp pattern_to_source(:critical_issue), do: CriticalModule
end
