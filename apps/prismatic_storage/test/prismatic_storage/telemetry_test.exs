defmodule PrismaticStorage.TelemetryTest do
  use ExUnit.Case, async: true

  alias PrismaticStorage.Telemetry

  describe "telemetry events" do
    test "emit_health_check/4 emits telemetry event" do
      # Setup telemetry handler to capture events
      _events = []
      handler_id = "test-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:prismatic_storage, :adapter, :health_check],
        fn event, measurements, metadata, acc ->
          send(self(), {:telemetry_event, event, measurements, metadata, acc})
        end,
        :test_config
      )

      # Emit telemetry event
      Telemetry.emit_health_check(:test_adapter, :healthy, %{details: true}, 1000)

      # Verify event was emitted
      assert_receive {:telemetry_event, [:prismatic_storage, :adapter, :health_check],
                      measurements, metadata, :test_config}

      assert measurements.duration == 1000
      assert measurements.healthy == true
      assert metadata.adapter == :test_adapter
      assert metadata.status == :healthy
      assert metadata.details == %{details: true}

      # Cleanup
      :telemetry.detach(handler_id)
    end

    test "collect_system_metrics/0 emits system metrics" do
      handler_id = "test-system-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:prismatic_storage, :system, :metrics],
        fn event, measurements, metadata, acc ->
          send(self(), {:telemetry_event, event, measurements, metadata, acc})
        end,
        :test_config
      )

      # Collect system metrics
      Telemetry.collect_system_metrics()

      # Verify event was emitted
      assert_receive {:telemetry_event, [:prismatic_storage, :system, :metrics], measurements,
                      metadata, :test_config}

      assert is_integer(measurements.total_adapters)
      assert is_integer(measurements.healthy_adapters)
      assert is_integer(measurements.total_memory)
      assert is_integer(measurements.total_operations)
      assert is_map(metadata.adapters)
      assert %DateTime{} = metadata.timestamp

      # Cleanup
      :telemetry.detach(handler_id)
    end

    test "instrument_operation/4 wraps function with telemetry" do
      handler_id = "test-operation-handler-#{System.unique_integer()}"

      # Attach handlers for start and stop events
      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic_storage, :operation, :start],
          [:prismatic_storage, :operation, :stop]
        ],
        fn event, measurements, metadata, acc ->
          send(self(), {:telemetry_event, event, measurements, metadata, acc})
        end,
        :test_config
      )

      # Execute instrumented operation
      result =
        Telemetry.instrument_operation(:test_adapter, :get, "test_key", fn ->
          # Simulate some work
          Process.sleep(1)
          {{:ok, "test_value"}, %{result: {:ok, "test_value"}}}
        end)

      # Verify result
      assert {:ok, "test_value"} = result

      # Verify start event
      assert_receive {:telemetry_event, [:prismatic_storage, :operation, :start],
                      start_measurements, start_metadata, :test_config}

      assert is_integer(start_measurements.system_time)
      assert start_metadata.adapter == :test_adapter
      assert start_metadata.operation == :get
      assert start_metadata.key == "test_key"

      # Verify stop event
      assert_receive {:telemetry_event, [:prismatic_storage, :operation, :stop],
                      stop_measurements, stop_metadata, :test_config}

      assert is_integer(stop_measurements.duration)
      # The span context merges metadata, so we check for the result we added
      assert stop_metadata.result == {:ok, "test_value"}

      # Cleanup
      :telemetry.detach(handler_id)
    end

    test "instrument_operation/4 handles exceptions" do
      handler_id = "test-exception-handler-#{System.unique_integer()}"

      # Attach handler for exception events
      :telemetry.attach(
        handler_id,
        [:prismatic_storage, :operation, :exception],
        fn event, measurements, metadata, acc ->
          send(self(), {:telemetry_event, event, measurements, metadata, acc})
        end,
        :test_config
      )

      # Execute instrumented operation that raises
      assert_raise RuntimeError, "test error", fn ->
        Telemetry.instrument_operation(:test_adapter, :get, "test_key", fn ->
          raise "test error"
        end)
      end

      # Verify exception event
      assert_receive {:telemetry_event, [:prismatic_storage, :operation, :exception],
                      measurements, metadata, :test_config}

      assert is_integer(measurements.duration)
      # The span context may merge metadata, so check basic exception properties
      assert metadata.kind == :error
      assert %RuntimeError{} = metadata.reason

      # Cleanup
      :telemetry.detach(handler_id)
    end
  end

  describe "telemetry handlers" do
    test "attach_default_handlers/0 attaches handlers successfully" do
      # This should not raise
      Telemetry.attach_default_handlers()

      # Verify handlers are attached by checking telemetry list
      attached_handlers = :telemetry.list_handlers([])
      handler_ids = Enum.map(attached_handlers, & &1.id)

      assert "prismatic-storage-console-logger" in handler_ids
      assert "prismatic-storage-health-logger" in handler_ids
      assert "prismatic-storage-migration-logger" in handler_ids

      # Cleanup
      Telemetry.detach_default_handlers()
    end

    test "detach_default_handlers/0 detaches handlers successfully" do
      # Attach first
      Telemetry.attach_default_handlers()

      # Then detach
      Telemetry.detach_default_handlers()

      # Verify handlers are detached
      attached_handlers = :telemetry.list_handlers([])
      handler_ids = Enum.map(attached_handlers, & &1.id)

      refute "prismatic-storage-console-logger" in handler_ids
      refute "prismatic-storage-health-logger" in handler_ids
      refute "prismatic-storage-migration-logger" in handler_ids
    end
  end
end
