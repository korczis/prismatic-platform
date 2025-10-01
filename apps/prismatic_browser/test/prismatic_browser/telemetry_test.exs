defmodule PrismaticBrowser.TelemetryTest do
  use ExUnit.Case, async: true

  alias PrismaticBrowser.Telemetry

  setup do
    # Attach test handler
    handler_id = "test-#{System.unique_integer()}"

    :telemetry.attach_many(
      handler_id,
      [
        [:prismatic_browser, :operation, :start],
        [:prismatic_browser, :operation, :stop],
        [:prismatic_browser, :operation, :exception]
      ],
      fn event, measurements, metadata, _config ->
        send(self(), {:telemetry_event, event, measurements, metadata})
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler_id) end)
    %{handler_id: handler_id}
  end

  describe "emit_start/2" do
    test "emits operation start event" do
      Telemetry.emit_start(:search, %{source: :justice_cz})

      assert_receive {:telemetry_event, event, measurements, metadata}
      assert event == [:prismatic_browser, :operation, :start]
      assert is_integer(measurements.system_time)
      assert metadata.operation == :search
      assert metadata.source == :justice_cz
    end
  end

  describe "emit_stop/3" do
    test "emits operation stop event with duration" do
      start_time = System.monotonic_time()

      Telemetry.emit_stop(:search, start_time, %{source: :justice_cz, result: :ok})

      assert_receive {:telemetry_event, event, measurements, metadata}
      assert event == [:prismatic_browser, :operation, :stop]
      assert is_integer(measurements.duration)
      assert measurements.duration > 0
      assert metadata.operation == :search
      assert metadata.result == :ok
    end
  end

  describe "emit_exception/3" do
    test "emits operation exception event" do
      start_time = System.monotonic_time()
      error = RuntimeError.exception("Test error")
      stacktrace = [{__MODULE__, :test, 1, []}]

      Telemetry.emit_exception(:search, start_time, %{
        kind: :error,
        reason: error,
        stacktrace: stacktrace
      })

      assert_receive {:telemetry_event, event, measurements, metadata}
      assert event == [:prismatic_browser, :operation, :exception]
      assert is_integer(measurements.duration)
      assert metadata.kind == :error
      assert metadata.reason == error
    end
  end

  describe "span/3" do
    test "wraps function execution with telemetry" do
      result = Telemetry.span(:test_operation, %{test: true}, fn ->
        {:ok, "test_result"}
      end)

      assert {:ok, "test_result"} = result

      # Should receive start and stop events
      assert_receive {:telemetry_event, [:prismatic_browser, :operation, :start], _, _}
      assert_receive {:telemetry_event, [:prismatic_browser, :operation, :stop], _, _}
    end

    test "emits exception event when function raises" do
      assert_raise RuntimeError, fn ->
        Telemetry.span(:test_operation, %{}, fn ->
          raise "Test error"
        end)
      end

      assert_receive {:telemetry_event, [:prismatic_browser, :operation, :start], _, _}
      assert_receive {:telemetry_event, [:prismatic_browser, :operation, :exception], _, _}
    end
  end
end
