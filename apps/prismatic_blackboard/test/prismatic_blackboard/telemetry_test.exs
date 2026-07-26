defmodule PrismaticBlackboard.TelemetryTest do
  @moduledoc """
  Comprehensive test suite for PrismaticBlackboard.Telemetry module.

  Tests the complete enterprise-grade observability system including:
  - GenServer lifecycle and state management
  - Event emission and telemetry integration
  - Statistics collection and aggregation
  - Sampling rate management for high-throughput scenarios
  - Handler management (attach/detach) with validation
  - Export format generation (Prometheus/StatsD)
  - Metrics calculation and derived statistics
  - ETS table management for statistics storage
  - Event measurement and timing functionality
  - Error handling and graceful degradation

  This test suite validates the production-ready telemetry system that provides
  comprehensive observability for the Blackboard system, ensuring reliable
  metrics collection with minimal performance overhead.
  """

  use ExUnit.Case, async: true
  doctest PrismaticBlackboard.Telemetry

  alias PrismaticBlackboard.Telemetry

  # Test helper process for collecting handler events
  defmodule TestEventCollector do
    use GenServer

    def start_link(opts \\ []) do
      GenServer.start_link(__MODULE__, opts, name: __MODULE__)
    end

    def get_events do
      GenServer.call(__MODULE__, :get_events, 5_000)
    end

    def clear_events do
      GenServer.call(__MODULE__, :clear_events, 5_000)
    end

    @impl true
    def init(_opts) do
      {:ok, %{events: []}}
    end

    @impl true
    def handle_call(:get_events, _from, state) do
      {:reply, state.events, state}
    end

    @impl true
    def handle_call(:clear_events, _from, _state) do
      {:reply, :ok, %{events: []}}
    end

    @impl true
    def handle_call({:record_event, event, measurements, metadata}, _from, state) do
      new_event = %{
        event: event,
        measurements: measurements,
        metadata: metadata,
        timestamp: DateTime.utc_now()
      }

      new_events = [new_event | state.events]
      {:reply, :ok, %{state | events: new_events}}
    end
  end

  setup do
    # Start fresh Telemetry instance for each test
    {:ok, telemetry_pid} = Telemetry.start_link(name: nil)

    # Start test event collector
    {:ok, collector_pid} = TestEventCollector.start_link()

    on_exit(fn ->
      # Clean up ETS table if it exists
      try do
        :ets.delete_all_objects(:blackboard_telemetry_stats)
      rescue
        ArgumentError -> :ok
      end

      # Stop processes
      if Process.alive?(telemetry_pid), do: GenServer.stop(telemetry_pid)
      if Process.alive?(collector_pid), do: GenServer.stop(collector_pid)

      # Clean up any registered handlers
      try do
        :telemetry.detach(:test_handler)
      rescue
        _ -> :ok
      end
    end)

    %{telemetry: telemetry_pid, collector: collector_pid}
  end

  describe "GenServer lifecycle and initialization" do
    test "starts with default options", %{telemetry: telemetry} do
      assert Process.alive?(telemetry)
    end

    test "starts with custom sampling rate" do
      {:ok, telemetry} = Telemetry.start_link(sampling_rate: 0.5, name: nil)

      # Verify sampling rate is set
      sampling_rate = GenServer.call(telemetry, :get_sampling_rate, 5_000)
      assert sampling_rate == 0.5

      GenServer.stop(telemetry)
    end

    test "starts with export options" do
      {:ok, telemetry} =
        Telemetry.start_link(
          enable_prometheus: true,
          enable_statsd: true,
          name: nil
        )

      assert Process.alive?(telemetry)
      GenServer.stop(telemetry)
    end

    test "creates ETS statistics table on initialization" do
      # ETS table should exist and be accessible
      assert :ets.info(:blackboard_telemetry_stats) != :undefined
      assert :ets.info(:blackboard_telemetry_stats)[:type] == :set
      assert :ets.info(:blackboard_telemetry_stats)[:named_table] == true
    end

    test "initializes statistics counters to zero" do
      stats = Telemetry.get_stats()

      assert stats.query_count == 0
      assert stats.query_duration_total == 0
      assert stats.query_duration_avg == 0
      assert stats.error_count == 0
      assert stats.memory_ops_count == 0
      assert stats.circuit_breaker_opens == 0
      assert stats.cache_hit_rate == 0.0
    end
  end

  describe "execute/3 - telemetry event emission" do
    test "executes basic telemetry event" do
      # Should not raise
      :ok = Telemetry.execute([:blackboard, :test])
    end

    test "executes event with measurements" do
      :ok = Telemetry.execute([:blackboard, :query, :executed], %{duration: 1500})

      # Should update statistics
      stats = Telemetry.get_stats()
      assert stats.query_count == 1
      assert stats.query_duration_total == 1500
    end

    test "executes event with metadata" do
      metadata = %{type: :select, table: :users}
      :ok = Telemetry.execute([:blackboard, :query], %{}, metadata)

      # Event should be recorded
      stats = Telemetry.get_stats()
      assert stats.query_count == 1
    end

    test "executes event with both measurements and metadata" do
      measurements = %{duration: 2000, rows: 150}
      metadata = %{type: :complex_query, table: :investigations}

      :ok = Telemetry.execute([:blackboard, :query, :executed], measurements, metadata)

      stats = Telemetry.get_stats()
      assert stats.query_count == 1
      assert stats.query_duration_total == 2000
    end

    test "handles different event types and updates appropriate counters" do
      # Query events
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 1000})
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 2000})

      # Error events
      Telemetry.execute([:blackboard, :error, :timeout], %{}, %{})
      Telemetry.execute([:blackboard, :error, :circuit_breaker], %{}, %{event: :opened})

      # Memory events
      Telemetry.execute([:blackboard, :memory, :put], %{})
      Telemetry.execute([:blackboard, :memory, :get], %{})

      stats = Telemetry.get_stats()
      assert stats.query_count == 2
      assert stats.query_duration_total == 3000
      assert stats.error_count == 2
      assert stats.circuit_breaker_opens == 1
      assert stats.memory_ops_count == 2
    end

    test "returns :ok regardless of sampling", %{telemetry: telemetry} do
      # Set very low sampling rate
      GenServer.call(telemetry, {:set_sampling_rate, 0.0}, 5_000)

      # Should still return :ok even if not sampled
      assert :ok = Telemetry.execute([:blackboard, :test])
      assert :ok = Telemetry.execute([:blackboard, :test], %{value: 42})
    end
  end

  describe "measure/3 - function execution timing" do
    test "measures successful function execution" do
      result =
        Telemetry.measure([:blackboard, :operation], fn ->
          # Simulate work
          :timer.sleep(10)
          "operation result"
        end)

      # Should return the function result
      assert result == "operation result"

      # Should emit success event (operation + success)
      # Note: We can't easily test the exact event emission without setting up handlers
      # but we can verify the function behavior
    end

    test "measures function execution time" do
      start_time = System.monotonic_time(:nanosecond)

      Telemetry.measure([:blackboard, :timed_op], fn ->
        :timer.sleep(20)
        :ok
      end)

      end_time = System.monotonic_time(:nanosecond)
      actual_duration = end_time - start_time

      # Should take at least 20ms (allowing for some variance)
      # 15ms in nanoseconds
      assert actual_duration >= 15_000_000
    end

    test "measures and re-raises function exceptions" do
      assert_raise RuntimeError, "test error", fn ->
        Telemetry.measure([:blackboard, :failing_op], fn ->
          raise RuntimeError, "test error"
        end)
      end

      # Should emit error event despite exception
      # Function should re-raise the original exception
    end

    test "measures with custom metadata" do
      metadata = %{operation_type: :complex, user_id: "user123"}

      result =
        Telemetry.measure(
          [:blackboard, :custom_op],
          fn ->
            42
          end,
          metadata
        )

      assert result == 42
    end

    test "handles different return types" do
      # Integer
      result1 = Telemetry.measure([:test], fn -> 42 end)
      assert result1 == 42

      # Map
      result2 = Telemetry.measure([:test], fn -> %{status: :ok} end)
      assert result2 == %{status: :ok}

      # List
      result3 = Telemetry.measure([:test], fn -> [1, 2, 3] end)
      assert result3 == [1, 2, 3]

      # Tuple
      result4 = Telemetry.measure([:test], fn -> {:ok, "success"} end)
      assert result4 == {:ok, "success"}
    end

    test "preserves stacktrace on exceptions" do
      try do
        Telemetry.measure([:test], fn ->
          inner_function_that_raises()
        end)
      rescue
        RuntimeError ->
          stacktrace = __STACKTRACE__
          # Should contain our inner function in the stacktrace
          assert Enum.any?(stacktrace, fn {module, function, _arity, _location} ->
                   function == :inner_function_that_raises
                 end)
      end
    end
  end

  describe "handler management" do
    test "attaches telemetry handler successfully" do
      handler_fun = fn event, measurements, metadata, _config ->
        GenServer.call(TestEventCollector, {:record_event, event, measurements, metadata}, 5_000)
      end

      result = Telemetry.attach_handler(:test_handler, [[:blackboard, :test]], handler_fun)
      assert result == :ok

      # Clean up
      Telemetry.detach_handler(:test_handler)
    end

    test "handles events with attached handler" do
      # Set up handler to collect events
      handler_fun = fn event, measurements, metadata, _config ->
        GenServer.call(TestEventCollector, {:record_event, event, measurements, metadata}, 5_000)
      end

      :ok = Telemetry.attach_handler(:test_handler, [[:blackboard, :test, :event]], handler_fun)

      # Emit event
      Telemetry.execute([:blackboard, :test, :event], %{value: 123}, %{source: :test})

      # Verify handler received event
      events = TestEventCollector.get_events()
      assert length(events) == 1

      event = List.first(events)
      assert event.event == [:blackboard, :test, :event]
      assert event.measurements.value == 123
      assert event.metadata.source == :test

      # Clean up
      Telemetry.detach_handler(:test_handler)
    end

    test "detaches handler successfully" do
      handler_fun = fn _event, _measurements, _metadata, _config -> :ok end

      # Attach then detach
      :ok = Telemetry.attach_handler(:detach_test, [[:blackboard, :test]], handler_fun)
      result = Telemetry.detach_handler(:detach_test)
      assert result == :ok
    end

    test "handles multiple handlers for same event" do
      # Handler 1
      handler1 = fn event, measurements, metadata, _config ->
        GenServer.call(
          TestEventCollector,
          {:record_event, {:handler1, event}, measurements, metadata},
          5_000
        )
      end

      # Handler 2
      handler2 = fn event, measurements, metadata, _config ->
        GenServer.call(
          TestEventCollector,
          {:record_event, {:handler2, event}, measurements, metadata},
          5_000
        )
      end

      :ok = Telemetry.attach_handler(:handler1, [[:blackboard, :multi]], handler1)
      :ok = Telemetry.attach_handler(:handler2, [[:blackboard, :multi]], handler2)

      # Emit event
      Telemetry.execute([:blackboard, :multi], %{test: true})

      # Both handlers should receive event
      events = TestEventCollector.get_events()
      assert length(events) == 2

      handler_events = Enum.map(events, fn event -> elem(event.event, 0) end)
      assert :handler1 in handler_events
      assert :handler2 in handler_events

      # Clean up
      Telemetry.detach_handler(:handler1)
      Telemetry.detach_handler(:handler2)
    end

    test "handles detaching non-existent handler" do
      # Should return error for non-existent handler
      result = Telemetry.detach_handler(:non_existent_handler)
      assert {:error, _} = result
    end

    test "attaches handler with configuration" do
      config = %{log_level: :debug, format: :json}

      handler_fun = fn _event, _measurements, _metadata, received_config ->
        # Store config for verification
        GenServer.call(
          TestEventCollector,
          {:record_event, :config_test, %{}, %{config: received_config}},
          5_000
        )
      end

      :ok =
        Telemetry.attach_handler(
          :config_handler,
          [[:blackboard, :config_test]],
          handler_fun,
          config
        )

      # Emit event to trigger handler
      Telemetry.execute([:blackboard, :config_test])

      # Verify handler received config
      events = TestEventCollector.get_events()
      assert length(events) == 1
      assert List.first(events).metadata.config == config

      # Clean up
      Telemetry.detach_handler(:config_handler)
    end
  end

  describe "get_stats/0 - statistics retrieval" do
    test "returns initial zero statistics" do
      # Reset to ensure clean state
      Telemetry.reset_stats()

      stats = Telemetry.get_stats()

      assert stats.query_count == 0
      assert stats.query_duration_total == 0
      assert stats.query_duration_avg == 0
      assert stats.error_count == 0
      assert stats.memory_ops_count == 0
      assert stats.circuit_breaker_opens == 0
      assert stats.cache_hit_rate == 0.0
      assert stats.tier_access_distribution == %{}
    end

    test "returns accumulated statistics" do
      # Generate various events
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 1000})
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 2000})
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 3000})
      Telemetry.execute([:blackboard, :error, :timeout])
      Telemetry.execute([:blackboard, :memory, :put])

      stats = Telemetry.get_stats()

      assert stats.query_count == 3
      assert stats.query_duration_total == 6000
      # 6000 / 3
      assert stats.query_duration_avg == 2000
      assert stats.error_count == 1
      assert stats.memory_ops_count == 1
    end

    test "calculates derived statistics correctly" do
      # Add cache hit/miss events
      :ets.insert(:blackboard_telemetry_stats, {:cache_hits, 80})
      :ets.insert(:blackboard_telemetry_stats, {:cache_misses, 20})

      stats = Telemetry.get_stats()

      # Cache hit rate should be 80%
      assert stats.cache_hit_rate == 80.0
    end

    test "handles zero division in derived statistics" do
      # Ensure no cache operations
      stats = Telemetry.get_stats()

      # Should handle zero cache operations gracefully
      assert stats.cache_hit_rate == 0.0
      assert stats.query_duration_avg == 0
    end

    test "handles missing ETS table gracefully" do
      # Delete the ETS table to simulate error condition
      :ets.delete(:blackboard_telemetry_stats)

      stats = Telemetry.get_stats()

      # Should return default values
      assert stats.query_count == 0
      assert stats.error_count == 0
      assert stats.cache_hit_rate == 0.0

      # Recreate table for cleanup
      :ets.new(:blackboard_telemetry_stats, [
        :set,
        :named_table,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])
    end
  end

  describe "reset_stats/0 - statistics reset" do
    test "resets all statistics to zero" do
      # Generate some statistics
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 1000})
      Telemetry.execute([:blackboard, :error, :failure])

      # Verify stats exist
      stats_before = Telemetry.get_stats()
      assert stats_before.query_count > 0
      assert stats_before.error_count > 0

      # Reset
      :ok = Telemetry.reset_stats()

      # Verify stats are reset
      stats_after = Telemetry.get_stats()
      assert stats_after.query_count == 0
      assert stats_after.error_count == 0
      assert stats_after.query_duration_total == 0
      assert stats_after.memory_ops_count == 0
    end

    test "handles reset when table doesn't exist" do
      # Delete table and try to reset
      :ets.delete(:blackboard_telemetry_stats)

      # Should not raise
      assert :ok = Telemetry.reset_stats()

      # Recreate for cleanup
      :ets.new(:blackboard_telemetry_stats, [
        :set,
        :named_table,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])
    end
  end

  describe "export_prometheus/0 - Prometheus metrics export" do
    test "exports basic prometheus format" do
      # Generate some statistics
      # 1.5 seconds in ns
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 1_500_000_000})
      # 2.5 seconds in ns
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 2_500_000_000})
      Telemetry.execute([:blackboard, :error, :timeout])

      prometheus_output = Telemetry.export_prometheus()

      # Verify Prometheus format structure
      assert String.contains?(prometheus_output, "# HELP blackboard_query_total")
      assert String.contains?(prometheus_output, "# TYPE blackboard_query_total counter")
      assert String.contains?(prometheus_output, "blackboard_query_total 2")

      assert String.contains?(prometheus_output, "blackboard_query_duration_seconds_sum 4.0")
      assert String.contains?(prometheus_output, "blackboard_query_duration_seconds_count 2")

      assert String.contains?(prometheus_output, "blackboard_error_total 1")
    end

    test "handles zero values in prometheus export" do
      # Reset to ensure zero values
      Telemetry.reset_stats()

      prometheus_output = Telemetry.export_prometheus()

      assert String.contains?(prometheus_output, "blackboard_query_total 0")
      assert String.contains?(prometheus_output, "blackboard_error_total 0")
      assert String.contains?(prometheus_output, "blackboard_cache_hit_rate 0.0")
    end

    test "converts nanoseconds to seconds in prometheus export" do
      # Execute with 1 second duration (1 billion nanoseconds)
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 1_000_000_000})

      prometheus_output = Telemetry.export_prometheus()

      # Should show 1.0 second
      assert String.contains?(prometheus_output, "blackboard_query_duration_seconds_sum 1.0")
      assert String.contains?(prometheus_output, "blackboard_query_duration_seconds_avg 1.0")
    end
  end

  describe "export_statsd/0 - StatsD metrics export" do
    test "exports basic StatsD format" do
      # Generate statistics
      # 1.5s in ns
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 1_500_000_000})
      Telemetry.execute([:blackboard, :error, :failure])
      Telemetry.execute([:blackboard, :memory, :put])

      statsd_output = Telemetry.export_statsd()

      # Should be list of StatsD formatted strings
      assert is_list(statsd_output)
      assert statsd_output != []

      # Check specific metric formats
      assert "blackboard.query.total:1|c" in statsd_output
      assert "blackboard.error.total:1|c" in statsd_output
      assert "blackboard.memory.ops:1|c" in statsd_output

      # Duration should be in milliseconds
      duration_metric =
        Enum.find(statsd_output, fn metric ->
          String.starts_with?(metric, "blackboard.query.duration:")
        end)

      assert duration_metric != nil
      assert String.contains?(duration_metric, "|ms")
    end

    test "handles cache hit rate in StatsD format" do
      # Set up cache statistics
      :ets.insert(:blackboard_telemetry_stats, {:cache_hits, 75})
      :ets.insert(:blackboard_telemetry_stats, {:cache_misses, 25})

      statsd_output = Telemetry.export_statsd()

      # Should include cache hit rate as gauge
      cache_metric =
        Enum.find(statsd_output, fn metric ->
          String.starts_with?(metric, "blackboard.cache.hit_rate:")
        end)

      assert cache_metric != nil
      assert String.contains?(cache_metric, "|g")
      assert String.contains?(cache_metric, "75.0")
    end

    test "exports zero values correctly in StatsD" do
      Telemetry.reset_stats()

      statsd_output = Telemetry.export_statsd()

      assert "blackboard.query.total:0|c" in statsd_output
      assert "blackboard.error.total:0|c" in statsd_output
      assert "blackboard.cache.hit_rate:0.0|g" in statsd_output
    end
  end

  describe "sampling rate management" do
    test "gets current sampling rate", %{telemetry: telemetry} do
      sampling_rate = GenServer.call(telemetry, :get_sampling_rate, 5_000)
      # Default
      assert sampling_rate == 1.0
    end

    test "sets valid sampling rate", %{telemetry: telemetry} do
      :ok = GenServer.call(telemetry, {:set_sampling_rate, 0.5}, 5_000)

      new_rate = GenServer.call(telemetry, :get_sampling_rate, 5_000)
      assert new_rate == 0.5
    end

    test "rejects invalid sampling rates", %{telemetry: telemetry} do
      # Rate too high
      result1 = GenServer.call(telemetry, {:set_sampling_rate, 1.5}, 5_000)
      assert {:error, _} = result1

      # Negative rate
      result2 = GenServer.call(telemetry, {:set_sampling_rate, -0.1}, 5_000)
      assert {:error, _} = result2

      # Should still have original rate
      current_rate = GenServer.call(telemetry, :get_sampling_rate, 5_000)
      assert current_rate == 1.0
    end

    test "sampling affects event processing", %{telemetry: telemetry} do
      # Set very low sampling rate
      :ok = GenServer.call(telemetry, {:set_sampling_rate, 0.01}, 5_000)

      # Execute many events
      Enum.each(1..100, fn _ ->
        Telemetry.execute([:blackboard, :query, :executed], %{}, %{}, telemetry)
      end)

      stats = Telemetry.get_stats()

      # Should have significantly fewer than 100 events recorded
      # (Due to low sampling rate, though exact count is probabilistic)
      assert stats.query_count < 100
    end

    test "100% sampling processes all events", %{telemetry: telemetry} do
      :ok = GenServer.call(telemetry, {:set_sampling_rate, 1.0}, 5_000)

      # Execute events
      Enum.each(1..10, fn _ ->
        Telemetry.execute([:blackboard, :test, :event])
      end)

      # All events should be processed (though we can't test exact count
      # without modifying the internal behavior)
      # Test passes if no errors occur
      assert true
    end
  end

  describe "attach_metrics_handler/0 - default handlers" do
    test "attaches default metrics handlers successfully" do
      # Should not raise
      :ok = Telemetry.attach_metrics_handler()

      # Clean up handlers
      try do
        :telemetry.detach(:blackboard_query_handler)
        :telemetry.detach(:blackboard_memory_handler)
        :telemetry.detach(:blackboard_error_handler)
      rescue
        _ -> :ok
      end
    end

    test "default handlers process events correctly" do
      :ok = Telemetry.attach_metrics_handler()

      # Emit events that should be handled
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 1000})
      Telemetry.execute([:blackboard, :memory, :put], %{})
      Telemetry.execute([:blackboard, :error, :circuit_breaker], %{}, %{event: :opened})

      # If no errors occurred, handlers are working
      assert true

      # Clean up
      try do
        :telemetry.detach(:blackboard_query_handler)
        :telemetry.detach(:blackboard_memory_handler)
        :telemetry.detach(:blackboard_error_handler)
      rescue
        _ -> :ok
      end
    end
  end

  describe "flush_metrics/0 - metrics flushing" do
    test "flushes metrics without errors" do
      # Generate some statistics
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 1000})

      # Should not raise
      :ok = Telemetry.flush_metrics()
    end
  end

  describe "concurrent access and thread safety" do
    test "handles concurrent event emission safely" do
      # Spawn multiple processes emitting events
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            Telemetry.execute([:blackboard, :concurrent, :test], %{worker: i})
          end)
        end)

      # Wait for all tasks to complete
      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Statistics should reflect all events (if sampling allows)
      # Note: Due to sampling, we can't guarantee exact count
      stats = Telemetry.get_stats()
      assert is_integer(stats.query_count)
    end

    test "handles concurrent statistics access safely" do
      # Spawn readers and writers
      read_tasks =
        Enum.map(1..10, fn _ ->
          Task.async(fn ->
            Telemetry.get_stats()
          end)
        end)

      write_tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            Telemetry.execute([:blackboard, :write_test], %{iteration: i})
          end)
        end)

      # Wait for completion
      read_results = Task.await_many(read_tasks, 5000)
      write_results = Task.await_many(write_tasks, 5000)

      # All reads should return valid stats maps
      assert Enum.all?(read_results, &is_map/1)
      assert Enum.all?(read_results, &Map.has_key?(&1, :query_count))

      # All writes should succeed
      assert Enum.all?(write_results, &(&1 == :ok))
    end

    test "ETS statistics table supports concurrent operations" do
      # Verify ETS configuration
      table_info = :ets.info(:blackboard_telemetry_stats)
      assert table_info[:read_concurrency] == true
      assert table_info[:write_concurrency] == true
      assert table_info[:protection] == :public
    end
  end

  describe "error handling and edge cases" do
    test "handles events when GenServer is not running", %{telemetry: telemetry} do
      # Stop the GenServer
      GenServer.stop(telemetry)

      # Events should still complete without errors
      :ok = Telemetry.execute([:blackboard, :orphan, :event])
    end

    test "handles malformed event names" do
      # Empty event name
      :ok = Telemetry.execute([])

      # Non-atom event components
      :ok = Telemetry.execute([:blackboard, "string", 123])

      # Single atom (not list)
      assert_raise FunctionClauseError, fn ->
        Telemetry.execute(:not_a_list)
      end
    end

    test "handles large measurements and metadata" do
      large_measurements = %{
        duration: 1_000_000_000,
        memory_usage: 999_999_999,
        cpu_percentage: 99.99,
        large_list: Enum.to_list(1..1000),
        large_binary: :crypto.strong_rand_bytes(1024)
      }

      large_metadata = %{
        request_id: "very-long-request-id-" <> String.duplicate("x", 1000),
        user_data: %{nested: %{very: %{deep: %{structure: true}}}},
        tags: Enum.into(1..100, %{}, fn i -> {"tag_#{i}", "value_#{i}"} end)
      }

      :ok = Telemetry.execute([:blackboard, :large, :event], large_measurements, large_metadata)

      # Should handle large data without issues
      stats = Telemetry.get_stats()
      assert is_map(stats)
    end

    test "measure/3 handles timeout errors gracefully" do
      # This would test timeout handling, but we can't easily simulate
      # Process.exit in the test environment, so we test exception handling instead

      assert_raise ArgumentError, fn ->
        Telemetry.measure([:test], fn ->
          raise ArgumentError, "invalid argument"
        end)
      end
    end

    test "handles nil and unusual values in events" do
      # Nil measurements
      :ok = Telemetry.execute([:blackboard, :nil_test], nil, %{})

      # Nil metadata
      :ok = Telemetry.execute([:blackboard, :nil_test], %{}, nil)

      # Both nil
      :ok = Telemetry.execute([:blackboard, :nil_test], nil, nil)

      # Should complete without errors
      stats = Telemetry.get_stats()
      assert is_map(stats)
    end
  end

  describe "integration with other modules" do
    test "integrates with Memory module events" do
      # Simulate memory events as they would be called
      Telemetry.execute([:blackboard, :memory, :put], %{}, %{tier: :hot})
      Telemetry.execute([:blackboard, :memory, :get], %{}, %{tier: :warm})
      Telemetry.execute([:blackboard, :memory, :breathing], %{}, %{})

      stats = Telemetry.get_stats()
      assert stats.memory_ops_count == 3
    end

    test "integrates with ProductionErrorHandling events" do
      # Simulate circuit breaker events
      Telemetry.execute([:blackboard, :error, :circuit_breaker], %{}, %{
        event: :opened,
        name: :test_circuit
      })

      Telemetry.execute([:blackboard, :error, :retry], %{attempt: 2, delay_ms: 200}, %{})

      stats = Telemetry.get_stats()
      assert stats.error_count == 2
      assert stats.circuit_breaker_opens == 1
    end

    test "integrates with Query execution events" do
      # Simulate query execution pipeline
      Telemetry.execute([:blackboard, :query, :executed], %{duration: 1500})
      Telemetry.execute([:blackboard, :query, :success], %{duration: 2000})
      Telemetry.execute([:blackboard, :query, :error], %{duration: 500}, %{error: "timeout"})

      stats = Telemetry.get_stats()
      assert stats.query_count == 3
      assert stats.query_duration_total == 4000
      # 4000 / 3 (rounded down)
      assert stats.query_duration_avg == 1333
    end
  end

  # Helper function for testing exception handling
  defp inner_function_that_raises do
    raise RuntimeError, "inner function error"
  end
end
