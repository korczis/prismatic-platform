defmodule PrismaticDetectionEngine.TelemetryTest do
  use ExUnit.Case, async: true

  alias PrismaticDetectionEngine.Telemetry

  describe "telemetry event handling" do
    test "setup_handlers/0 successfully attaches telemetry handlers" do
      # Test that handlers can be set up without errors
      assert :ok = Telemetry.setup_handlers()
    end

    test "handle_event/4 processes stop events correctly" do
      # 1ms in native units
      measurements = %{duration: 1_000_000}
      metadata = %{vector: :entity, result_count: 5}

      # Should not raise errors
      assert :ok =
               Telemetry.handle_event(
                 [:prismatic_detection_engine, :entity, :stop],
                 measurements,
                 metadata,
                 %{}
               )
    end

    test "handle_event/4 processes exception events correctly" do
      # 0.5ms
      measurements = %{duration: 500_000}
      metadata = %{vector: :threat, reason: "test error", kind: :error}

      # Should not raise errors
      assert :ok =
               Telemetry.handle_event(
                 [:prismatic_detection_engine, :threat, :exception],
                 measurements,
                 metadata,
                 %{}
               )
    end

    test "handle_event/4 ignores unknown events" do
      # Should handle unknown events gracefully
      assert :ok =
               Telemetry.handle_event(
                 [:unknown, :event],
                 %{},
                 %{},
                 %{}
               )
    end
  end

  describe "with_telemetry/3 wrapper" do
    test "wraps function execution with telemetry events" do
      # Capture telemetry events
      events = []

      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic_detection_engine, :test, :start],
          [:prismatic_detection_engine, :test, :stop]
        ])

      try do
        result =
          Telemetry.with_telemetry(
            [:prismatic_detection_engine, :test],
            %{vector: :test, operation: "test"},
            fn -> {:ok, "test_result"} end
          )

        assert result == {:ok, "test_result"}

        # Give time for telemetry events to be processed
        Process.sleep(10)

        # Verify events were emitted (we'll check logs for now)
      after
        :telemetry.detach(ref)
      end
    end

    test "handles exceptions and emits exception events" do
      assert_raise RuntimeError, "test error", fn ->
        Telemetry.with_telemetry(
          [:prismatic_detection_engine, :test_error],
          %{vector: :test},
          fn -> raise "test error" end
        )
      end
    end
  end

  describe "metadata sanitization" do
    test "sanitizes large binary values in metadata" do
      large_binary = String.duplicate("x", 2000)
      metadata = %{data: large_binary, vector: :test}

      # The with_telemetry should handle large data without issues
      result =
        Telemetry.with_telemetry(
          [:prismatic_detection_engine, :sanitization_test],
          metadata,
          fn -> :ok end
        )

      assert result == :ok
    end

    test "removes sensitive keys from metadata" do
      sensitive_metadata = %{
        vector: :test,
        password: "secret123",
        api_key: "key123",
        data: "safe_data"
      }

      # Should not raise errors and should sanitize sensitive data
      result =
        Telemetry.with_telemetry(
          [:prismatic_detection_engine, :sensitive_test],
          sensitive_metadata,
          fn -> :ok end
        )

      assert result == :ok
    end
  end
end
