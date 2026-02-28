defmodule PrismaticWeb.MCP.TelemetryTest do
  use ExUnit.Case, async: true

  import PrismaticWeb.MCP.Telemetry

  describe "emit_start/2" do
    test "emits start event and returns start time" do
      # Attach test handler
      :telemetry.attach(
        "test-start",
        [:prismatic, :mcp, :test_action, :start],
        fn _event, _measurements, metadata, _config ->
          send(self(), {:telemetry_event, :start, metadata})
        end,
        nil
      )

      start_time = emit_start(:test_action, %{param: "value"})

      assert is_integer(start_time)
      assert_receive {:telemetry_event, :start, %{param: "value"}}

      :telemetry.detach("test-start")
    end

    test "emits start event with empty metadata when none provided" do
      :telemetry.attach(
        "test-start-empty",
        [:prismatic, :mcp, :test_action, :start],
        fn _event, measurements, metadata, _config ->
          send(self(), {:telemetry_event, measurements, metadata})
        end,
        nil
      )

      emit_start(:test_action)

      assert_receive {:telemetry_event, %{}, %{}}

      :telemetry.detach("test-start-empty")
    end
  end

  describe "emit_stop/3" do
    test "emits stop event with calculated duration" do
      :telemetry.attach(
        "test-stop",
        [:prismatic, :mcp, :test_action, :stop],
        fn _event, measurements, metadata, _config ->
          send(self(), {:telemetry_event, :stop, measurements, metadata})
        end,
        nil
      )

      start_time = System.monotonic_time()
      # Small delay to ensure measurable duration
      :timer.sleep(10)

      emit_stop(:test_action, start_time, %{success: true})

      assert_receive {:telemetry_event, :stop, measurements, metadata}
      assert measurements.duration > 0
      assert metadata.success == true

      :telemetry.detach("test-stop")
    end
  end

  describe "emit_exception/4" do
    test "emits exception event with error information and duration" do
      :telemetry.attach(
        "test-exception",
        [:prismatic, :mcp, :test_action, :exception],
        fn _event, measurements, metadata, _config ->
          send(self(), {:telemetry_event, :exception, measurements, metadata})
        end,
        nil
      )

      start_time = System.monotonic_time()
      error = %RuntimeError{message: "test error"}

      emit_exception(:test_action, start_time, error, %{context: "test"})

      assert_receive {:telemetry_event, :exception, measurements, metadata}
      assert measurements.duration > 0
      assert metadata.error == error
      assert metadata.context == "test"

      :telemetry.detach("test-exception")
    end

    test "emits exception event without duration when start_time is nil" do
      :telemetry.attach(
        "test-exception-no-duration",
        [:prismatic, :mcp, :test_action, :exception],
        fn _event, measurements, metadata, _config ->
          send(self(), {:telemetry_event, measurements, metadata})
        end,
        nil
      )

      error = %RuntimeError{message: "test error"}

      emit_exception(:test_action, nil, error, %{})

      assert_receive {:telemetry_event, measurements, metadata}
      assert measurements == %{}
      assert metadata.error == error

      :telemetry.detach("test-exception-no-duration")
    end
  end

  describe "emit_client_connected/3" do
    test "emits client connected event with client info" do
      :telemetry.attach(
        "test-client-connected",
        [:prismatic, :mcp, :events, :client_connected],
        fn _event, _measurements, metadata, _config ->
          send(self(), {:client_connected, metadata})
        end,
        nil
      )

      emit_client_connected("client_123", "event_456", %{filter: "system.*"})

      assert_receive {:client_connected, metadata}
      assert metadata.client_id == "client_123"
      assert metadata.last_event_id == "event_456"
      assert metadata.filter == "system.*"

      :telemetry.detach("test-client-connected")
    end
  end

  describe "emit_client_disconnected/2" do
    test "emits client disconnected event" do
      :telemetry.attach(
        "test-client-disconnected",
        [:prismatic, :mcp, :events, :client_disconnected],
        fn _event, _measurements, metadata, _config ->
          send(self(), {:client_disconnected, metadata})
        end,
        nil
      )

      emit_client_disconnected("client_123", %{duration_ms: 30_000})

      assert_receive {:client_disconnected, metadata}
      assert metadata.client_id == "client_123"
      assert metadata.duration_ms == 30_000

      :telemetry.detach("test-client-disconnected")
    end
  end

  describe "emit_custom/3" do
    test "emits custom telemetry event" do
      :telemetry.attach(
        "test-custom",
        [:prismatic, :mcp, :custom, :test],
        fn _event, measurements, metadata, _config ->
          send(self(), {:custom_event, measurements, metadata})
        end,
        nil
      )

      emit_custom([:mcp, :custom, :test], %{count: 5}, %{source: "test"})

      assert_receive {:custom_event, measurements, metadata}
      assert measurements.count == 5
      assert metadata.source == "test"

      :telemetry.detach("test-custom")
    end
  end

  describe "with_telemetry/3" do
    test "wraps function execution with telemetry events" do
      :telemetry.attach_many(
        "test-with-telemetry",
        [
          [:prismatic, :mcp, :wrapped_action, :start],
          [:prismatic, :mcp, :wrapped_action, :stop]
        ],
        fn event, _measurements, _metadata, _config ->
          send(self(), {:telemetry, event})
        end,
        nil
      )

      result =
        with_telemetry(:wrapped_action, %{test: true}, fn ->
          "success"
        end)

      assert result == "success"
      assert_receive {:telemetry, [:prismatic, :mcp, :wrapped_action, :start]}
      assert_receive {:telemetry, [:prismatic, :mcp, :wrapped_action, :stop]}

      :telemetry.detach("test-with-telemetry")
    end

    test "emits exception event on function failure" do
      :telemetry.attach_many(
        "test-with-telemetry-error",
        [
          [:prismatic, :mcp, :failing_action, :start],
          [:prismatic, :mcp, :failing_action, :exception]
        ],
        fn event, _measurements, metadata, _config ->
          send(self(), {:telemetry, event, metadata})
        end,
        nil
      )

      assert_raise RuntimeError, "test error", fn ->
        with_telemetry(:failing_action, %{}, fn ->
          raise "test error"
        end)
      end

      assert_receive {:telemetry, [:prismatic, :mcp, :failing_action, :start], _}
      assert_receive {:telemetry, [:prismatic, :mcp, :failing_action, :exception], metadata}
      assert %RuntimeError{} = metadata.error

      :telemetry.detach("test-with-telemetry-error")
    end
  end

  describe "calculate_duration/1" do
    test "calculates duration from monotonic start time" do
      start_time = System.monotonic_time()
      :timer.sleep(10)

      duration = calculate_duration(start_time)

      assert duration > 0
      assert is_integer(duration)
    end
  end

  describe "duration_to_ms/1" do
    test "converts native duration to milliseconds" do
      duration_native = System.convert_time_unit(5, :millisecond, :native)

      ms = duration_to_ms(duration_native)

      # Allow for small conversion error
      assert ms >= 4.0 and ms <= 6.0
      assert is_float(ms)
    end
  end

  describe "duration_to_s/1" do
    test "converts native duration to seconds" do
      duration_native = System.convert_time_unit(2, :second, :native)

      seconds = duration_to_s(duration_native)

      # Allow for small conversion error
      assert seconds >= 1.9 and seconds <= 2.1
      assert is_float(seconds)
    end
  end
end
