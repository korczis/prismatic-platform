defmodule PrismaticCore.Utils.TelemetryTest do
  use ExUnit.Case, async: true
  doctest PrismaticCore.Utils.Telemetry
  use ExUnitProperties

  alias PrismaticCore.Utils.Telemetry

  setup do
    # Generate unique handler ID for each test
    handler_id = "test-handler-#{System.unique_integer([:positive])}"

    on_exit(fn ->
      # Clean up any attached handlers
      try do
        Telemetry.detach(handler_id)
      catch
        _, _ -> :ok
      end
    end)

    {:ok, handler_id: handler_id}
  end

  describe "emit/3" do
    test "emits telemetry event with measurements and metadata", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :event]

      # Attach handler to capture event
      :telemetry.attach(
        handler_id,
        event_name,
        fn ^event_name, measurements, metadata, _config ->
          send(parent, {:telemetry_event, measurements, metadata})
        end,
        nil
      )

      # Emit event
      Telemetry.emit(event_name, %{count: 42}, %{source: "test"})

      # Verify event was received
      assert_receive {:telemetry_event, measurements, metadata}
      assert measurements.count == 42
      assert metadata.source == "test"
      assert Map.has_key?(metadata, :timestamp)
      assert Map.has_key?(metadata, :node)

      Telemetry.detach(handler_id)
    end

    test "emits event with default empty measurements and metadata", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :minimal]

      :telemetry.attach(
        handler_id,
        event_name,
        fn ^event_name, measurements, metadata, _config ->
          send(parent, {:event, measurements, metadata})
        end,
        nil
      )

      Telemetry.emit(event_name)

      assert_receive {:event, measurements, metadata}
      assert is_map(measurements)
      assert is_map(metadata)
      assert Map.has_key?(metadata, :timestamp)

      Telemetry.detach(handler_id)
    end

    test "includes timestamp and node in metadata", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :metadata]

      :telemetry.attach(
        handler_id,
        event_name,
        fn ^event_name, _measurements, metadata, _config ->
          send(parent, {:metadata, metadata})
        end,
        nil
      )

      Telemetry.emit(event_name, %{}, %{custom: "value"})

      assert_receive {:metadata, metadata}
      assert is_integer(metadata.timestamp)
      assert metadata.node == Node.self()
      assert metadata.custom == "value"

      Telemetry.detach(handler_id)
    end
  end

  describe "span/3" do
    test "measures execution time and emits start/stop events", %{handler_id: handler_id} do
      parent = self()
      event_prefix = [:test, :span, :operation]

      :telemetry.attach_many(
        handler_id,
        [
          event_prefix ++ [:start],
          event_prefix ++ [:stop]
        ],
        fn event_name, measurements, metadata, _config ->
          send(parent, {:span_event, event_name, measurements, metadata})
        end,
        nil
      )

      {result, measurements} = Telemetry.span(
        event_prefix,
        %{operation: "test"},
        fn ->
          :test_result
        end
      )

      # Verify result
      assert result == :test_result

      # Verify measurements
      assert is_map(measurements)
      assert is_integer(measurements.duration)
      # Duration should be a positive number (at least 0)
      assert measurements.duration >= 0

      # Verify start event
      assert_receive {:span_event, [:test, :span, :operation, :start], start_measurements, start_metadata}
      assert Map.has_key?(start_measurements, :system_time)
      assert start_metadata.operation == "test"

      # Verify stop event
      assert_receive {:span_event, [:test, :span, :operation, :stop], stop_measurements, stop_metadata}
      assert is_integer(stop_measurements.duration)
      assert stop_metadata.operation == "test"

      Telemetry.detach(handler_id)
    end

    test "emits exception event on failure", %{handler_id: handler_id} do
      parent = self()
      event_prefix = [:test, :span, :failing]

      :telemetry.attach(
        handler_id,
        event_prefix ++ [:exception],
        fn event_name, measurements, metadata, _config ->
          send(parent, {:exception_event, event_name, measurements, metadata})
        end,
        nil
      )

      assert_raise RuntimeError, "test error", fn ->
        Telemetry.span(
          event_prefix,
          %{test: "data"},
          fn ->
            raise "test error"
          end
        )
      end

      # Verify exception event
      assert_receive {:exception_event, [:test, :span, :failing, :exception], measurements, metadata}
      assert is_integer(measurements.duration)
      assert metadata.exception == RuntimeError
      assert metadata.reason == "test error"

      Telemetry.detach(handler_id)
    end

    test "returns function result and timing measurements", %{handler_id: handler_id} do
      {result, measurements} = Telemetry.span(
        [:test, :span, :result],
        %{},
        fn -> {:ok, "data"} end
      )

      assert result == {:ok, "data"}
      assert is_map(measurements)
      assert Map.has_key?(measurements, :duration)
      assert Map.has_key?(measurements, :monotonic_time)

      Telemetry.detach(handler_id)
    end

    test "duration is measured in nanoseconds", %{handler_id: handler_id} do
      {_, measurements} = Telemetry.span(
        [:test, :span, :timing],
        %{},
        fn ->
          # Add a small delay to ensure measurable duration
          Process.sleep(1)
          :ok
        end
      )

      # 1ms = 1_000_000 nanoseconds, but allow for timing variance
      # The function should take at least 1ms due to the sleep
      assert measurements.duration >= 100_000  # At least 0.1ms

      Telemetry.detach(handler_id)
    end
  end

  describe "increment/3" do
    test "emits counter event with value", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :counter, :increment]

      :telemetry.attach(
        handler_id,
        event_name,
        fn ^event_name, measurements, metadata, _config ->
          send(parent, {:counter, measurements, metadata})
        end,
        nil
      )

      Telemetry.increment(event_name, %{label: "test"}, 5)

      assert_receive {:counter, measurements, metadata}
      assert measurements.value == 5
      assert metadata.label == "test"

      Telemetry.detach(handler_id)
    end

    test "defaults to increment by 1", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :counter, :default]

      :telemetry.attach(
        handler_id,
        event_name,
        fn ^event_name, measurements, _metadata, _config ->
          send(parent, {:default_counter, measurements})
        end,
        nil
      )

      Telemetry.increment(event_name)

      assert_receive {:default_counter, measurements}
      assert measurements.value == 1

      Telemetry.detach(handler_id)
    end

    test "works without metadata", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :counter, :no_metadata]

      :telemetry.attach(
        handler_id,
        event_name,
        fn ^event_name, measurements, _metadata, _config ->
          send(parent, {:no_metadata_counter, measurements})
        end,
        nil
      )

      Telemetry.increment(event_name, %{}, 3)

      assert_receive {:no_metadata_counter, measurements}
      assert measurements.value == 3

      Telemetry.detach(handler_id)
    end
  end

  describe "gauge/3" do
    test "emits gauge event with value", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :gauge, :memory]

      :telemetry.attach(
        handler_id,
        event_name,
        fn ^event_name, measurements, metadata, _config ->
          send(parent, {:gauge, measurements, metadata})
        end,
        nil
      )

      Telemetry.gauge(event_name, 1024, %{unit: "bytes"})

      assert_receive {:gauge, measurements, metadata}
      assert measurements.value == 1024
      assert metadata.unit == "bytes"

      Telemetry.detach(handler_id)
    end

    test "works without metadata", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :gauge, :simple]

      :telemetry.attach(
        handler_id,
        event_name,
        fn ^event_name, measurements, _metadata, _config ->
          send(parent, {:simple_gauge, measurements})
        end,
        nil
      )

      Telemetry.gauge(event_name, 42)

      assert_receive {:simple_gauge, measurements}
      assert measurements.value == 42

      Telemetry.detach(handler_id)
    end
  end

  describe "histogram/3" do
    test "emits histogram event with value", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :histogram, :duration]

      :telemetry.attach(
        handler_id,
        event_name,
        fn ^event_name, measurements, metadata, _config ->
          send(parent, {:histogram, measurements, metadata})
        end,
        nil
      )

      Telemetry.histogram(event_name, 125.5, %{operation: "query"})

      assert_receive {:histogram, measurements, metadata}
      assert measurements.value == 125.5
      assert metadata.operation == "query"

      Telemetry.detach(handler_id)
    end

    test "works without metadata", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :histogram, :simple]

      :telemetry.attach(
        handler_id,
        event_name,
        fn ^event_name, measurements, _metadata, _config ->
          send(parent, {:simple_histogram, measurements})
        end,
        nil
      )

      Telemetry.histogram(event_name, 99)

      assert_receive {:simple_histogram, measurements}
      assert measurements.value == 99

      Telemetry.detach(handler_id)
    end
  end

  describe "attach/3 and detach/1" do
    test "attaches handler successfully", %{handler_id: handler_id} do
      handler_fun = fn _event, _measurements, _metadata, _config -> :ok end
      event_name = [:test, :attach]

      assert :ok = Telemetry.attach(handler_id, [event_name], handler_fun)
      assert :ok = Telemetry.detach(handler_id)
    end

    test "returns error when attaching duplicate handler", %{handler_id: handler_id} do
      handler_fun = fn _event, _measurements, _metadata, _config -> :ok end
      event_name = [:test, :duplicate]

      assert :ok = Telemetry.attach(handler_id, [event_name], handler_fun)
      assert {:error, :already_exists} = Telemetry.attach(handler_id, [event_name], handler_fun)

      Telemetry.detach(handler_id)
    end

    test "returns error when detaching non-existent handler" do
      assert {:error, :not_found} = Telemetry.detach("non-existent-handler")
    end

    test "handler receives correct arguments", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :handler, :args]

      handler_fun = fn event, measurements, metadata, config ->
        send(parent, {:handler_called, event, measurements, metadata, config})
      end

      Telemetry.attach(handler_id, [event_name], handler_fun)
      Telemetry.emit(event_name, %{value: 42}, %{key: "test"})

      assert_receive {:handler_called, ^event_name, %{value: 42}, metadata, nil}
      assert metadata.key == "test"

      Telemetry.detach(handler_id)
    end
  end

  describe "attach_many/3" do
    test "attaches handler for multiple events", %{handler_id: handler_id} do
      parent = self()

      events = [
        [:test, :multi, :event1],
        [:test, :multi, :event2],
        [:test, :multi, :event3]
      ]

      handler_fun = fn event, _measurements, _metadata, _config ->
        send(parent, {:multi_event, event})
      end

      assert :ok = Telemetry.attach_many(handler_id, events, handler_fun)

      # Emit all events
      Enum.each(events, fn event ->
        Telemetry.emit(event)
      end)

      # Verify all events were handled
      Enum.each(events, fn event ->
        assert_receive {:multi_event, ^event}
      end)

      Telemetry.detach(handler_id)
    end

    test "single handler processes different events", %{handler_id: handler_id} do
      parent = self()

      events = [
        [:test, :category, :action1],
        [:test, :category, :action2]
      ]

      handler_fun = fn event, measurements, _metadata, _config ->
        send(parent, {:processed, event, measurements})
      end

      Telemetry.attach_many(handler_id, events, handler_fun)

      Telemetry.emit([:test, :category, :action1], %{count: 1})
      Telemetry.emit([:test, :category, :action2], %{count: 2})

      assert_receive {:processed, [:test, :category, :action1], %{count: 1}}
      assert_receive {:processed, [:test, :category, :action2], %{count: 2}}

      Telemetry.detach(handler_id)
    end
  end

  describe "list_handlers/0" do
    test "lists all attached handlers", %{handler_id: handler_id} do
      handler_fun = fn _event, _measurements, _metadata, _config -> :ok end
      event_name = [:test, :list]

      initial_count = length(Telemetry.list_handlers())

      Telemetry.attach(handler_id, [event_name], handler_fun)

      handlers = Telemetry.list_handlers()
      assert length(handlers) == initial_count + 1

      # Find our handler
      our_handler = Enum.find(handlers, fn h -> h.id == handler_id end)
      assert our_handler != nil

      Telemetry.detach(handler_id)

      # Should be back to original count
      assert length(Telemetry.list_handlers()) == initial_count
    end

    test "handler list reflects current state" do
      initial_handlers = Telemetry.list_handlers()

      handler1_id = "temp-handler-1-#{System.unique_integer([:positive])}"
      handler2_id = "temp-handler-2-#{System.unique_integer([:positive])}"

      handler_fun = fn _event, _measurements, _metadata, _config -> :ok end

      Telemetry.attach(handler1_id, [[:test, :temp, :one]], handler_fun)
      Telemetry.attach(handler2_id, [[:test, :temp, :two]], handler_fun)

      current_handlers = Telemetry.list_handlers()
      assert length(current_handlers) == length(initial_handlers) + 2

      Telemetry.detach(handler1_id)
      Telemetry.detach(handler2_id)

      final_handlers = Telemetry.list_handlers()
      assert length(final_handlers) == length(initial_handlers)
    end
  end

  describe "middleware/2" do
    test "creates middleware function that wraps operations" do
      middleware = Telemetry.middleware(
        [:test, :middleware, :operation],
        fn [adapter, operation | _] ->
          %{adapter: adapter, operation: operation}
        end
      )

      {result, measurements} = middleware.([":ets", :get, "key"], fn ->
        {:ok, "value"}
      end)

      assert result == {:ok, "value"}
      assert is_map(measurements)
      assert Map.has_key?(measurements, :duration)
    end

    test "middleware extracts metadata from arguments", %{handler_id: handler_id} do
      parent = self()

      :telemetry.attach(
        handler_id,
        [:test, :middleware, :meta, :stop],
        fn _event, _measurements, metadata, _config ->
          send(parent, {:middleware_metadata, metadata})
        end,
        nil
      )

      middleware = Telemetry.middleware(
        [:test, :middleware, :meta],
        fn [type, id] -> %{type: type, id: id} end
      )

      middleware.(["user", 123], fn -> :ok end)

      assert_receive {:middleware_metadata, metadata}
      assert metadata.type == "user"
      assert metadata.id == 123

      Telemetry.detach(handler_id)
    end
  end

  describe "emit_startup/1 and emit_shutdown/1" do
    test "emits startup event with system information", %{handler_id: handler_id} do
      parent = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :test_app, :application, :startup],
        fn _event, measurements, metadata, _config ->
          send(parent, {:startup, measurements, metadata})
        end,
        nil
      )

      Telemetry.emit_startup(:test_app)

      assert_receive {:startup, measurements, metadata}
      assert Map.has_key?(measurements, :timestamp)
      assert Map.has_key?(metadata, :elixir_version)
      assert Map.has_key?(metadata, :otp_release)
      assert Map.has_key?(metadata, :node)
      assert Map.has_key?(metadata, :schedulers)

      Telemetry.detach(handler_id)
    end

    test "emits shutdown event", %{handler_id: handler_id} do
      parent = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :test_app, :application, :shutdown],
        fn _event, measurements, metadata, _config ->
          send(parent, {:shutdown, measurements, metadata})
        end,
        nil
      )

      Telemetry.emit_shutdown(:test_app)

      assert_receive {:shutdown, measurements, metadata}
      assert Map.has_key?(measurements, :timestamp)
      assert metadata.node == Node.self()

      Telemetry.detach(handler_id)
    end
  end

  describe "integration and edge cases" do
    test "multiple handlers for same event all fire", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :multi_handler]

      handler1_id = "#{handler_id}-1"
      handler2_id = "#{handler_id}-2"

      :telemetry.attach(
        handler1_id,
        event_name,
        fn _event, _measurements, _metadata, _config ->
          send(parent, :handler1_fired)
        end,
        nil
      )

      :telemetry.attach(
        handler2_id,
        event_name,
        fn _event, _measurements, _metadata, _config ->
          send(parent, :handler2_fired)
        end,
        nil
      )

      Telemetry.emit(event_name)

      assert_receive :handler1_fired
      assert_receive :handler2_fired

      Telemetry.detach(handler1_id)
      Telemetry.detach(handler2_id)
    end

    test "span handles zero-duration operations", %{handler_id: handler_id} do
      {result, measurements} = Telemetry.span(
        [:test, :zero_duration],
        %{},
        fn -> :instant end
      )

      assert result == :instant
      assert measurements.duration >= 0

      Telemetry.detach(handler_id)
    end

    test "emit handles large metadata maps", %{handler_id: handler_id} do
      parent = self()
      event_name = [:test, :large_metadata]

      :telemetry.attach(
        handler_id,
        event_name,
        fn _event, _measurements, metadata, _config ->
          send(parent, {:large_meta, map_size(metadata)})
        end,
        nil
      )

      large_metadata = Map.new(1..100, fn i -> {:"key#{i}", "value#{i}"} end)
      Telemetry.emit(event_name, %{}, large_metadata)

      assert_receive {:large_meta, size}
      assert size >= 100  # At least our 100 keys plus timestamp and node

      Telemetry.detach(handler_id)
    end

    test "concurrent span operations are independent" do
      tasks = for i <- 1..10 do
        Task.async(fn ->
          Telemetry.span(
            [:test, :concurrent, :span],
            %{task_id: i},
            fn ->
              Process.sleep(Enum.random(1..10))
              i
            end
          )
        end)
      end

      results = Enum.map(tasks, &Task.await/1)

      # Each should have returned correct result and measurements
      Enum.each(results, fn {result, measurements} ->
        assert result >= 1 and result <= 10
        assert is_integer(measurements.duration)
        assert measurements.duration > 0
      end)
    end
  end

  describe "performance" do
    @tag :performance
    test "emit is fast for many events" do
      event_name = [:test, :performance, :emit]

      {time, _} = :timer.tc(fn ->
        for i <- 1..1000 do
          Telemetry.emit(event_name, %{index: i}, %{batch: "perf_test"})
        end
      end)

      # Should complete in less than 100ms for 1000 emissions
      assert time < 100_000, "Emit took #{time}μs for 1000 events"
    end

    @tag :performance
    test "span has minimal overhead" do
      # Measure overhead of span
      {_, span_time} = Telemetry.span(
        [:test, :perf, :span],
        %{},
        fn -> :ok end
      )

      # Span overhead should be less than 100μs (100,000 nanoseconds)
      assert span_time.duration < 100_000
    end

    @tag :performance
    test "concurrent telemetry operations scale well" do
      event_name = [:test, :concurrent, :perf]

      {time, _} = :timer.tc(fn ->
        tasks = for _ <- 1..100 do
          Task.async(fn ->
            Telemetry.emit(event_name, %{value: 1})
          end)
        end

        Enum.each(tasks, &Task.await/1)
      end)

      # Should complete in less than 100ms for 100 concurrent emissions
      assert time < 100_000, "Concurrent emissions took #{time}μs"
    end
  end
end
