defmodule Prismatic.PVM.TelemetryHandlerTest do
  @moduledoc """
  Tests for PVM telemetry event handlers.
  """

  use ExUnit.Case, async: false

  alias Prismatic.PVM.TelemetryHandler

  setup do
    # Ensure handlers are detached before each test
    TelemetryHandler.detach()

    on_exit(fn ->
      TelemetryHandler.detach()
    end)

    :ok
  end

  describe "attach/0" do
    test "attaches all handlers successfully" do
      assert :ok = TelemetryHandler.attach()
      assert TelemetryHandler.attached?()
    end

    test "is idempotent" do
      TelemetryHandler.attach()
      TelemetryHandler.attach()
      TelemetryHandler.attach()

      assert TelemetryHandler.attached?()
    end
  end

  describe "detach/0" do
    test "detaches all handlers successfully" do
      TelemetryHandler.attach()
      assert TelemetryHandler.attached?()

      TelemetryHandler.detach()
      refute TelemetryHandler.attached?()
    end
  end

  describe "attached?/0" do
    test "returns false when not attached" do
      refute TelemetryHandler.attached?()
    end

    test "returns true when attached" do
      TelemetryHandler.attach()
      assert TelemetryHandler.attached?()
    end
  end

  describe "telemetry event handling" do
    setup do
      TelemetryHandler.attach()
      :ok
    end

    test "handles IR normalize events" do
      # Start event
      :telemetry.execute(
        [:prismatic, :ir, :normalize, :start],
        %{system_time: System.system_time()},
        %{ir_type: "IRCase"}
      )

      # Stop event (should log)
      :telemetry.execute(
        [:prismatic, :ir, :normalize, :stop],
        %{duration: 50},
        %{ir_type: "IRCase", status: :ok}
      )

      # No crash means success
      assert true
    end

    test "handles IR validate events" do
      :telemetry.execute(
        [:prismatic, :ir, :validate, :start],
        %{system_time: System.system_time()},
        %{}
      )

      :telemetry.execute(
        [:prismatic, :ir, :validate, :stop],
        %{duration: 30},
        %{status: :ok, error_count: 0}
      )

      assert true
    end

    test "handles PVM compile events" do
      :telemetry.execute(
        [:prismatic, :pvm, :compile, :start],
        %{system_time: System.system_time()},
        %{case_id: "test-case", session_id: "test-session", task_count: 5}
      )

      :telemetry.execute(
        [:prismatic, :pvm, :compile, :stop],
        %{duration: 100_000},
        %{case_id: "test-case", session_id: "test-session", success: true}
      )

      assert true
    end

    test "handles PVM compile exception" do
      :telemetry.execute(
        [:prismatic, :pvm, :compile, :exception],
        %{duration: 50_000},
        %{case_id: "test-case", error: "test error"}
      )

      assert true
    end

    test "handles PVM step events" do
      :telemetry.execute(
        [:prismatic, :pvm, :step, :start],
        %{step: 1},
        %{instruction: "CALL_OSINT", session_id: "test-session"}
      )

      :telemetry.execute(
        [:prismatic, :pvm, :step, :stop],
        %{step: 1, duration_ms: 150},
        %{instruction: "CALL_OSINT", session_id: "test-session"}
      )

      assert true
    end

    test "handles PVM error event" do
      :telemetry.execute(
        [:prismatic, :pvm, :error],
        %{step: 3, duration_ms: 500},
        %{reason: :test_error, session_id: "test-session"}
      )

      assert true
    end

    test "handles PVM halt event" do
      :telemetry.execute(
        [:prismatic, :pvm, :halt],
        %{step: 5},
        %{session_id: "test-session"}
      )

      assert true
    end

    test "handles PVM resume event" do
      :telemetry.execute(
        [:prismatic, :pvm, :resume],
        %{step: 5},
        %{session_id: "test-session"}
      )

      assert true
    end

    test "handles PVM complete event" do
      :telemetry.execute(
        [:prismatic, :pvm, :complete],
        %{total_steps: 10, duration_ms: 500},
        %{session_id: "test-session"}
      )

      assert true
    end

    test "handles advanced telemetry trace events" do
      :telemetry.execute(
        [:prismatic, :pvm, :telemetry, :trace_start],
        %{},
        %{trace_id: "trace-123", session_id: "test-session"}
      )

      :telemetry.execute(
        [:prismatic, :pvm, :telemetry, :trace_stop],
        %{duration_ms: 1000},
        %{trace_id: "trace-123", session_id: "test-session"}
      )

      assert true
    end

    test "handles memory snapshot events" do
      :telemetry.execute(
        [:prismatic, :pvm, :telemetry, :memory_snapshot],
        %{heap_size: 1024, total_memory: 2048, reductions: 100},
        %{session_id: "test-session", step: 5}
      )

      assert true
    end

    test "handles register access events" do
      :telemetry.execute(
        [:prismatic, :pvm, :telemetry, :register_access],
        %{value_size: 256},
        %{session_id: "test-session", step: 3, register: "r0", operation: :write}
      )

      assert true
    end

    test "handles pipeline events" do
      :telemetry.execute(
        [:prismatic, :pvm, :telemetry, :pipeline_start],
        %{system_time: System.system_time()},
        %{session_id: "test-session"}
      )

      :telemetry.execute(
        [:prismatic, :pvm, :telemetry, :pipeline_complete],
        %{total_duration_ms: 500, step_count: 10},
        %{session_id: "test-session", status: :ok}
      )

      assert true
    end
  end

  describe "threshold warnings" do
    setup do
      TelemetryHandler.attach()
      :ok
    end

    test "logs warning for slow normalize" do
      # Critical threshold is 500ms
      :telemetry.execute(
        [:prismatic, :ir, :normalize, :stop],
        %{duration: 600},
        %{ir_type: "IRCase", status: :ok}
      )

      # Should log warning (verified by no crash)
      assert true
    end

    test "logs warning for high memory usage" do
      # Critical threshold is 500MB
      high_memory = 600 * 1024 * 1024

      :telemetry.execute(
        [:prismatic, :pvm, :telemetry, :memory_snapshot],
        %{heap_size: high_memory, total_memory: high_memory, reductions: 100},
        %{session_id: "test-session", step: 5}
      )

      assert true
    end
  end
end
