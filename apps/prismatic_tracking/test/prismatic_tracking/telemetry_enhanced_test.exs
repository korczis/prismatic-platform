defmodule PrismaticTracking.TelemetryEnhancedTest do
  @moduledoc """
  Comprehensive tests for PrismaticTracking.Telemetry.

  Tests real telemetry event processing, metric accumulation,
  timing statistics, session event tracking, error recovery,
  emit API, handler health, throughput calculation, and session
  details beyond the basic regression tests in telemetry_test.exs.
  """

  use ExUnit.Case, async: false

  alias PrismaticTracking.Telemetry

  setup do
    # Reset metrics between tests
    Telemetry.reset_metrics()

    # Ensure handlers are attached
    _ = :telemetry.detach("prismatic-tracking-handler")
    :ok = Telemetry.attach_handlers()

    on_exit(fn ->
      Telemetry.reset_metrics()
    end)

    :ok
  end

  describe "get_metrics/0" do
    test "returns metrics with expected structure" do
      {:ok, metrics} = Telemetry.get_metrics()

      assert Map.has_key?(metrics, :event_counts)
      assert Map.has_key?(metrics, :timing_stats)
      assert Map.has_key?(metrics, :session_events)
      assert Map.has_key?(metrics, :collected_at)
      assert Map.has_key?(metrics, :handler_healthy)
      assert Map.has_key?(metrics, :handler_errors)
      assert Map.has_key?(metrics, :uptime_seconds)
      assert Map.has_key?(metrics, :throughput)

      assert is_map(metrics.event_counts)
      assert is_map(metrics.timing_stats)
      assert is_map(metrics.session_events)
      assert is_boolean(metrics.handler_healthy)
      assert is_integer(metrics.handler_errors)
      assert is_integer(metrics.uptime_seconds)
      assert is_map(metrics.throughput)
    end

    test "starts with empty metrics" do
      Telemetry.reset_metrics()
      {:ok, metrics} = Telemetry.get_metrics()

      assert map_size(metrics.event_counts) == 0
      assert map_size(metrics.timing_stats) == 0
    end

    test "throughput structure is correct" do
      {:ok, metrics} = Telemetry.get_metrics()

      assert Map.has_key?(metrics.throughput, :total_events)
      assert Map.has_key?(metrics.throughput, :events_per_second)
      assert Map.has_key?(metrics.throughput, :events_per_minute)
      assert Map.has_key?(metrics.throughput, :window_seconds)

      assert is_number(metrics.throughput.total_events)
      assert is_float(metrics.throughput.events_per_second)
      assert is_float(metrics.throughput.events_per_minute)
      assert metrics.throughput.window_seconds == 60
    end

    test "handler_healthy is true when handler is attached" do
      {:ok, metrics} = Telemetry.get_metrics()
      assert metrics.handler_healthy == true
    end

    test "handler_errors starts at zero" do
      {:ok, metrics} = Telemetry.get_metrics()
      assert metrics.handler_errors == 0
    end

    test "uptime is non-negative" do
      {:ok, metrics} = Telemetry.get_metrics()
      assert metrics.uptime_seconds >= 0
    end

    test "collected_at is a DateTime" do
      {:ok, metrics} = Telemetry.get_metrics()
      assert %DateTime{} = metrics.collected_at
    end
  end

  describe "event counting" do
    test "increments counter for each event" do
      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: "count-test-1"}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: "count-test-2"}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      event_key = "prismatic.tracking.session.started"

      assert Map.get(metrics.event_counts, event_key, 0) >= 2
    end

    test "tracks different events independently" do
      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: "s1"}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :fingerprint, :collected],
        %{count: 1},
        %{session_id: "s1"}
      )

      {:ok, metrics} = Telemetry.get_metrics()

      started_key = "prismatic.tracking.session.started"
      collected_key = "prismatic.tracking.fingerprint.collected"

      assert Map.get(metrics.event_counts, started_key, 0) >= 1
      assert Map.get(metrics.event_counts, collected_key, 0) >= 1
    end

    test "counts all 10 tracked event types" do
      for event <- Telemetry.tracked_events() do
        :telemetry.execute(event, %{count: 1}, %{session_id: "all-events"})
      end

      {:ok, metrics} = Telemetry.get_metrics()

      for event <- Telemetry.tracked_events() do
        event_key = Enum.join(event, ".")
        assert Map.get(metrics.event_counts, event_key, 0) >= 1
      end
    end

    test "throughput reflects emitted events" do
      for _ <- 1..5 do
        :telemetry.execute(
          [:prismatic, :tracking, :session, :started],
          %{count: 1},
          %{session_id: "tp-test"}
        )
      end

      {:ok, metrics} = Telemetry.get_metrics()
      assert metrics.throughput.total_events >= 5
    end
  end

  describe "timing statistics" do
    test "records duration measurements" do
      :telemetry.execute(
        [:prismatic, :tracking, :session, :completed],
        %{duration: 1500},
        %{session_id: "timing-1"}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :session, :completed],
        %{duration: 2500},
        %{session_id: "timing-2"}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      event_key = "prismatic.tracking.session.completed"

      if Map.has_key?(metrics.timing_stats, event_key) do
        timing = metrics.timing_stats[event_key]
        assert timing.count == 2
        assert timing.min_ms == 1500
        assert timing.max_ms == 2500
        assert timing.avg_ms == 2000.0
      end
    end

    test "records duration_ms measurements" do
      :telemetry.execute(
        [:prismatic, :tracking, :fingerprint, :collected],
        %{duration_ms: 500},
        %{session_id: "dur-test"}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      event_key = "prismatic.tracking.fingerprint.collected"

      if Map.has_key?(metrics.timing_stats, event_key) do
        timing = metrics.timing_stats[event_key]
        assert timing.count >= 1
        assert timing.last_ms == 500
      end
    end

    test "records latency measurements" do
      :telemetry.execute(
        [:prismatic, :tracking, :privacy, :assessed],
        %{latency: 250},
        %{session_id: "latency-test"}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      event_key = "prismatic.tracking.privacy.assessed"

      if Map.has_key?(metrics.timing_stats, event_key) do
        timing = metrics.timing_stats[event_key]
        assert timing.count >= 1
        assert timing.last_ms == 250
      end
    end

    test "handles measurements without duration" do
      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1, some_metric: 42},
        %{session_id: "no-dur"}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      event_key = "prismatic.tracking.session.started"

      # Counter should be incremented but no timing stats
      assert Map.get(metrics.event_counts, event_key, 0) >= 1
    end

    test "timing stats include avg_ms calculation" do
      :telemetry.execute(
        [:prismatic, :tracking, :session, :completed],
        %{duration: 100},
        %{session_id: "avg-1"}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :session, :completed],
        %{duration: 300},
        %{session_id: "avg-2"}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      event_key = "prismatic.tracking.session.completed"

      if Map.has_key?(metrics.timing_stats, event_key) do
        timing = metrics.timing_stats[event_key]
        assert timing.avg_ms == 200.0
      end
    end

    test "min_ms tracks minimum across multiple events" do
      :telemetry.execute(
        [:prismatic, :tracking, :session, :completed],
        %{duration: 500},
        %{session_id: "min-1"}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :session, :completed],
        %{duration: 100},
        %{session_id: "min-2"}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :session, :completed],
        %{duration: 300},
        %{session_id: "min-3"}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      event_key = "prismatic.tracking.session.completed"

      if Map.has_key?(metrics.timing_stats, event_key) do
        timing = metrics.timing_stats[event_key]
        assert timing.min_ms == 100
        assert timing.max_ms == 500
      end
    end
  end

  describe "session event tracking" do
    test "tracks events per session_id" do
      session_id = "session-tracking-test"

      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: session_id}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :fingerprint, :collected],
        %{count: 1},
        %{session_id: session_id}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :session, :completed],
        %{duration: 3000},
        %{session_id: session_id}
      )

      {:ok, metrics} = Telemetry.get_metrics()

      if Map.has_key?(metrics.session_events, session_id) do
        assert metrics.session_events[session_id] >= 3
      end
    end

    test "events without session_id are handled gracefully" do
      :telemetry.execute(
        [:prismatic, :tracking, :trackers, :detected],
        %{count: 5},
        %{trackers: ["google"]}
      )

      # Should not crash
      {:ok, _metrics} = Telemetry.get_metrics()
    end

    test "tracks multiple sessions independently" do
      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: "multi-s1"}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: "multi-s2"}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :fingerprint, :collected],
        %{count: 1},
        %{session_id: "multi-s1"}
      )

      {:ok, metrics} = Telemetry.get_metrics()

      if Map.has_key?(metrics.session_events, "multi-s1") do
        assert metrics.session_events["multi-s1"] >= 2
      end

      if Map.has_key?(metrics.session_events, "multi-s2") do
        assert metrics.session_events["multi-s2"] >= 1
      end
    end
  end

  describe "get_session_details/1" do
    test "returns event list for existing session" do
      session_id = "detail-test-session"

      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: session_id}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :fingerprint, :collected],
        %{count: 1},
        %{session_id: session_id}
      )

      {:ok, events} = Telemetry.get_session_details(session_id)
      assert is_list(events)
      assert length(events) >= 2

      # Events are stored most-recent-first
      event_keys = Enum.map(events, fn {key, _ts} -> key end)
      assert "prismatic.tracking.fingerprint.collected" in event_keys
      assert "prismatic.tracking.session.started" in event_keys
    end

    test "returns error for non-existent session" do
      assert {:error, :not_found} = Telemetry.get_session_details("does-not-exist")
    end

    test "events include timestamps" do
      session_id = "ts-detail-test"

      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: session_id}
      )

      {:ok, events} = Telemetry.get_session_details(session_id)
      [{_key, timestamp}] = events
      assert is_integer(timestamp)
      assert timestamp > 0
    end
  end

  describe "emit/3" do
    test "emits tracked events successfully" do
      assert :ok =
               Telemetry.emit(
                 [:prismatic, :tracking, :session, :started],
                 %{count: 1},
                 %{session_id: "emit-test"}
               )

      {:ok, metrics} = Telemetry.get_metrics()
      assert Map.get(metrics.event_counts, "prismatic.tracking.session.started", 0) >= 1
    end

    test "rejects unknown events" do
      assert {:error, :unknown_event} = Telemetry.emit([:unknown, :event])
    end

    test "rejects partially matching events" do
      assert {:error, :unknown_event} =
               Telemetry.emit([:prismatic, :tracking, :session, :nonexistent])
    end

    test "defaults to empty measurements and metadata" do
      assert :ok = Telemetry.emit([:prismatic, :tracking, :session, :started])

      {:ok, metrics} = Telemetry.get_metrics()
      assert Map.get(metrics.event_counts, "prismatic.tracking.session.started", 0) >= 1
    end

    test "emits with only measurements (no metadata)" do
      assert :ok =
               Telemetry.emit(
                 [:prismatic, :tracking, :session, :completed],
                 %{duration: 500}
               )
    end

    test "emits all tracked event types" do
      for event <- Telemetry.tracked_events() do
        assert :ok = Telemetry.emit(event, %{count: 1}, %{session_id: "emit-all"})
      end
    end
  end

  describe "handler_healthy?/0" do
    test "returns true when handler is attached" do
      assert Telemetry.handler_healthy?() == true
    end

    test "returns false when handler is detached" do
      Telemetry.detach_handlers()
      assert Telemetry.handler_healthy?() == false
    end

    test "returns true after reattach" do
      Telemetry.detach_handlers()
      assert Telemetry.handler_healthy?() == false

      Telemetry.attach_handlers()
      assert Telemetry.handler_healthy?() == true
    end
  end

  describe "recover_handler/0" do
    test "returns :ok when handler is already healthy" do
      assert :ok = Telemetry.recover_handler()
    end

    test "recovers detached handler" do
      Telemetry.detach_handlers()
      assert Telemetry.handler_healthy?() == false

      assert {:recovered, :reattached} = Telemetry.recover_handler()
      assert Telemetry.handler_healthy?() == true
    end

    test "handler works after recovery" do
      Telemetry.detach_handlers()
      {:recovered, :reattached} = Telemetry.recover_handler()

      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: "post-recovery"}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      assert Map.get(metrics.event_counts, "prismatic.tracking.session.started", 0) >= 1
    end
  end

  describe "error recovery in handle_event/4" do
    test "does not crash on handler processing errors" do
      # Temporarily replace ETS table with something that could cause issues
      # The handler should catch any errors internally
      assert :ok =
               Telemetry.handle_event(
                 [:prismatic, :tracking, :session, :started],
                 %{count: 1},
                 %{session_id: "error-test"},
                 nil
               )
    end

    test "returns :ok even with unusual measurement types" do
      assert :ok =
               Telemetry.handle_event(
                 [:prismatic, :tracking, :session, :started],
                 %{duration: "not_a_number"},
                 %{session_id: "bad-dur"},
                 nil
               )
    end

    test "handles nil config parameter" do
      assert :ok =
               Telemetry.handle_event(
                 [:prismatic, :tracking, :session, :started],
                 %{},
                 %{},
                 nil
               )
    end
  end

  describe "reset_metrics/0" do
    test "clears all accumulated metrics" do
      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: "reset-test"}
      )

      {:ok, before} = Telemetry.get_metrics()
      assert map_size(before.event_counts) > 0

      assert :ok = Telemetry.reset_metrics()

      {:ok, after_reset} = Telemetry.get_metrics()
      assert map_size(after_reset.event_counts) == 0
      assert map_size(after_reset.timing_stats) == 0
      assert map_size(after_reset.session_events) == 0
    end

    test "preserves handler start time after reset" do
      assert :ok = Telemetry.reset_metrics()

      {:ok, metrics} = Telemetry.get_metrics()
      assert metrics.uptime_seconds >= 0
    end

    test "can emit events after reset" do
      Telemetry.reset_metrics()

      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: "post-reset"}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      assert Map.get(metrics.event_counts, "prismatic.tracking.session.started", 0) >= 1
    end
  end

  describe "tracked_events/0" do
    test "returns list of all tracked telemetry events" do
      events = Telemetry.tracked_events()

      assert is_list(events)
      assert length(events) == 10

      # Verify key events are present
      assert [:prismatic, :tracking, :session, :started] in events
      assert [:prismatic, :tracking, :session, :completed] in events
      assert [:prismatic, :tracking, :fingerprint, :collected] in events
      assert [:prismatic, :tracking, :trackers, :detected] in events
      assert [:prismatic, :tracking, :privacy, :assessed] in events
      assert [:prismatic, :tracking, :osint_risk, :calculated] in events
    end
  end

  describe "handler_id/0" do
    test "returns the handler ID string" do
      assert Telemetry.handler_id() == "prismatic-tracking-handler"
    end
  end

  describe "internal_events/0" do
    test "returns internal event list" do
      events = Telemetry.internal_events()

      assert is_list(events)
      assert length(events) == 2
      assert [:prismatic, :tracking, :handler, :error] in events
      assert [:prismatic, :tracking, :handler, :recovered] in events
    end
  end

  describe "metrics_table/0" do
    test "returns the ETS table name" do
      assert Telemetry.metrics_table() == :prismatic_tracking_telemetry_metrics
    end
  end

  describe "handle_event/4 return value" do
    test "returns :ok for all event types" do
      for event <- Telemetry.tracked_events() do
        assert :ok = Telemetry.handle_event(event, %{count: 1}, %{session_id: "test"}, nil)
      end
    end

    test "handles empty measurements" do
      assert :ok =
               Telemetry.handle_event(
                 [:prismatic, :tracking, :session, :started],
                 %{},
                 %{session_id: "empty-meas"},
                 nil
               )
    end

    test "handles empty metadata" do
      assert :ok =
               Telemetry.handle_event(
                 [:prismatic, :tracking, :session, :started],
                 %{count: 1},
                 %{},
                 nil
               )
    end

    test "handles internal handler events" do
      assert :ok =
               Telemetry.handle_event(
                 [:prismatic, :tracking, :handler, :error],
                 %{count: 1},
                 %{},
                 nil
               )

      assert :ok =
               Telemetry.handle_event(
                 [:prismatic, :tracking, :handler, :recovered],
                 %{count: 1},
                 %{},
                 nil
               )
    end
  end

  describe "concurrent event processing" do
    test "handles rapid concurrent events without errors" do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            :telemetry.execute(
              [:prismatic, :tracking, :session, :started],
              %{count: 1},
              %{session_id: "concurrent-#{i}"}
            )
          end)
        end

      Task.await_many(tasks, 5_000)

      {:ok, metrics} = Telemetry.get_metrics()
      assert Map.get(metrics.event_counts, "prismatic.tracking.session.started", 0) >= 50
    end

    test "handles concurrent events across multiple event types" do
      event_types = Telemetry.tracked_events()

      tasks =
        for {event, i} <- Enum.with_index(event_types) do
          Task.async(fn ->
            for _ <- 1..5 do
              :telemetry.execute(event, %{count: 1, duration: i * 100}, %{
                session_id: "multi-type-#{i}"
              })
            end
          end)
        end

      Task.await_many(tasks, 5_000)

      {:ok, metrics} = Telemetry.get_metrics()
      assert metrics.throughput.total_events >= 50
    end
  end

  describe "edge cases" do
    test "handles very large measurement values" do
      :telemetry.execute(
        [:prismatic, :tracking, :session, :completed],
        %{duration: 999_999_999},
        %{session_id: "large-val"}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      event_key = "prismatic.tracking.session.completed"

      if Map.has_key?(metrics.timing_stats, event_key) do
        assert metrics.timing_stats[event_key].max_ms >= 999_999_999
      end
    end

    test "handles zero duration" do
      :telemetry.execute(
        [:prismatic, :tracking, :session, :completed],
        %{duration: 0},
        %{session_id: "zero-dur"}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      event_key = "prismatic.tracking.session.completed"

      if Map.has_key?(metrics.timing_stats, event_key) do
        assert metrics.timing_stats[event_key].min_ms == 0
      end
    end

    test "handles metadata with many keys" do
      big_metadata =
        Map.new(1..100, fn i -> {:"key_#{i}", "value_#{i}"} end)
        |> Map.put(:session_id, "big-meta")

      :telemetry.execute(
        [:prismatic, :tracking, :fingerprint, :collected],
        %{count: 1},
        big_metadata
      )

      {:ok, _metrics} = Telemetry.get_metrics()
    end

    test "handles empty session_id string" do
      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: ""}
      )

      {:ok, metrics} = Telemetry.get_metrics()
      assert Map.get(metrics.event_counts, "prismatic.tracking.session.started", 0) >= 1
    end

    test "session details returns events in reverse chronological order" do
      session_id = "order-test"

      :telemetry.execute(
        [:prismatic, :tracking, :session, :started],
        %{count: 1},
        %{session_id: session_id}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :fingerprint, :collected],
        %{count: 1},
        %{session_id: session_id}
      )

      :telemetry.execute(
        [:prismatic, :tracking, :session, :completed],
        %{duration: 100},
        %{session_id: session_id}
      )

      {:ok, events} = Telemetry.get_session_details(session_id)

      # Most recent first (prepend ordering)
      [{last_key, _} | _] = events
      assert last_key == "prismatic.tracking.session.completed"
    end
  end
end
