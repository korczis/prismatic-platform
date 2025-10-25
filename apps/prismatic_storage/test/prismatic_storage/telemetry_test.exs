defmodule PrismaticStorage.TelemetryTest do
  use ExUnit.Case, async: true

  alias PrismaticStorage.Telemetry

  describe "emit_health_check/4" do
    test "emits telemetry event" do
      handler_id = "test-health-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:prismatic_storage, :adapter, :health_check],
        fn event, measurements, metadata, acc ->
          send(self(), {:telemetry_event, event, measurements, metadata, acc})
        end,
        :test_config
      )

      Telemetry.emit_health_check(:test_adapter, :healthy, %{details: true}, 1000)

      assert_receive {:telemetry_event, [:prismatic_storage, :adapter, :health_check],
                      measurements, metadata, :test_config}

      assert measurements.duration == 1000
      assert measurements.healthy == true
      assert metadata.adapter == :test_adapter
      assert metadata.status == :healthy
      assert metadata.details == %{details: true}

      :telemetry.detach(handler_id)
    end
  end

  describe "collect_system_metrics/0" do
    test "emits system metrics event" do
      handler_id = "test-system-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:prismatic_storage, :system, :metrics],
        fn event, measurements, metadata, acc ->
          send(self(), {:telemetry_event, event, measurements, metadata, acc})
        end,
        :test_config
      )

      Telemetry.collect_system_metrics()

      assert_receive {:telemetry_event, [:prismatic_storage, :system, :metrics], measurements,
                      metadata, :test_config}

      assert is_integer(measurements.total_adapters)
      assert is_integer(measurements.healthy_adapters)
      assert is_integer(measurements.total_memory)
      assert is_integer(measurements.total_operations)
      assert is_map(metadata.adapters)
      assert %DateTime{} = metadata.timestamp

      :telemetry.detach(handler_id)
    end
  end

  describe "instrument_operation/4" do
    test "wraps function with telemetry events" do
      handler_id = "test-operation-handler-#{System.unique_integer()}"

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

      result =
        Telemetry.instrument_operation(:test_adapter, :get, "test_key", fn ->
          Process.sleep(1)
          {{:ok, "test_value"}, %{result: {:ok, "test_value"}}}
        end)

      assert {:ok, "test_value"} = result

      assert_receive {:telemetry_event, [:prismatic_storage, :operation, :start],
                      start_measurements, start_metadata, :test_config}

      assert is_integer(start_measurements.system_time)
      assert start_metadata.adapter == :test_adapter
      assert start_metadata.operation == :get
      assert start_metadata.key == "test_key"

      assert_receive {:telemetry_event, [:prismatic_storage, :operation, :stop],
                      stop_measurements, stop_metadata, :test_config}

      assert is_integer(stop_measurements.duration)
      assert stop_metadata.result == {:ok, "test_value"}

      :telemetry.detach(handler_id)
    end

    test "handles exceptions and emits exception event" do
      handler_id = "test-exception-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:prismatic_storage, :operation, :exception],
        fn event, measurements, metadata, acc ->
          send(self(), {:telemetry_event, event, measurements, metadata, acc})
        end,
        :test_config
      )

      assert_raise RuntimeError, "test error", fn ->
        Telemetry.instrument_operation(:test_adapter, :get, "test_key", fn ->
          raise "test error"
        end)
      end

      assert_receive {:telemetry_event, [:prismatic_storage, :operation, :exception],
                      measurements, metadata, :test_config}

      assert is_integer(measurements.duration)
      assert metadata.kind == :error
      assert %RuntimeError{} = metadata.reason

      :telemetry.detach(handler_id)
    end
  end

  describe "attach_default_handlers/0 and detach_default_handlers/0" do
    test "attaches and detaches handlers successfully" do
      Telemetry.attach_default_handlers()
      attached_handlers = :telemetry.list_handlers([])
      handler_ids = Enum.map(attached_handlers, & &1.id)
      assert "prismatic-storage-console-logger" in handler_ids
      assert "prismatic-storage-health-logger" in handler_ids
      assert "prismatic-storage-migration-logger" in handler_ids

      Telemetry.detach_default_handlers()
      attached_handlers = :telemetry.list_handlers([])
      handler_ids = Enum.map(attached_handlers, & &1.id)
      refute "prismatic-storage-console-logger" in handler_ids
      refute "prismatic-storage-health-logger" in handler_ids
      refute "prismatic-storage-migration-logger" in handler_ids
    end
  end
end
