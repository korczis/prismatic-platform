defmodule Prismatic.SessionContext.IRPVMIntegrationTest do
  @moduledoc """
  Comprehensive test suite for IR/PVM Session Adapter Integration (M1.2).

  Tests all IR/PVM state management functions in SessionContext:
  - Reasoning lifecycle management
  - State transitions and updates
  - PVM trace recording
  - Error handling and edge cases
  - Integration with existing SessionContext functions
  """

  use Prismatic.DataCase, async: true

  alias Prismatic.SessionContext

  describe "start_reasoning/2" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      %{ctx: ctx}
    end

    test "initializes IR state with correct structure", %{ctx: ctx} do
      {:ok, updated_ctx} =
        SessionContext.start_reasoning(ctx, %{model: "claude-3-5-sonnet-20241022"})

      assert updated_ctx.ir_state["status"] == "initialized"
      assert updated_ctx.ir_state["reasoning_phase"] == "startup"
      assert updated_ctx.ir_state["graph"] == %{"nodes" => [], "edges" => []}
      assert updated_ctx.ir_state["runtime"]["registers"] == %{}
      assert updated_ctx.ir_state["runtime"]["instruction_pointer"] == 0
      assert updated_ctx.ir_state["runtime"]["audit_trail"] == []
      assert updated_ctx.ir_state["runtime"]["errors"] == []
      assert updated_ctx.ir_state["history"] == []
      assert updated_ctx.ir_state["metadata"]["model"] == "claude-3-5-sonnet-20241022"
      assert updated_ctx.ir_state["metadata"]["started_at"] != nil
    end

    test "accepts custom options in metadata", %{ctx: ctx} do
      {:ok, updated_ctx} =
        SessionContext.start_reasoning(ctx, %{
          model: "custom-model",
          temperature: 0.7,
          max_tokens: 4096
        })

      assert updated_ctx.ir_state["metadata"]["model"] == "custom-model"
      assert updated_ctx.ir_state["metadata"]["temperature"] == 0.7
      assert updated_ctx.ir_state["metadata"]["max_tokens"] == 4096
    end

    test "works with default options", %{ctx: ctx} do
      {:ok, updated_ctx} = SessionContext.start_reasoning(ctx)

      assert updated_ctx.ir_state["status"] == "initialized"
      assert updated_ctx.ir_state["metadata"]["model"] == "claude-3-5-sonnet-20241022"
    end

    test "persists to database", %{ctx: ctx} do
      {:ok, updated_ctx} = SessionContext.start_reasoning(ctx)

      # Reload from database
      {:ok, reloaded_ctx} = SessionContext.get(updated_ctx.id)

      assert reloaded_ctx.ir_state == updated_ctx.ir_state
    end
  end

  describe "update_reasoning_state/3" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      {:ok, ctx} = SessionContext.start_reasoning(ctx)
      %{ctx: ctx}
    end

    test "updates reasoning phase and status", %{ctx: ctx} do
      {:ok, updated_ctx} =
        SessionContext.update_reasoning_state(ctx, "ir_construction", %{
          "graph" => %{"nodes" => [%{"id" => "n1"}], "edges" => []},
          "progress" => 25
        })

      assert updated_ctx.ir_state["status"] == "running"
      assert updated_ctx.ir_state["reasoning_phase"] == "ir_construction"
      assert updated_ctx.ir_state["graph"]["nodes"] == [%{"id" => "n1"}]
      assert updated_ctx.ir_state["progress"] == 25
    end

    test "records history entry for each update", %{ctx: ctx} do
      {:ok, ctx} = SessionContext.update_reasoning_state(ctx, "phase1", %{"step" => 1})
      {:ok, ctx} = SessionContext.update_reasoning_state(ctx, "phase2", %{"step" => 2})
      {:ok, ctx} = SessionContext.update_reasoning_state(ctx, "phase3", %{"step" => 3})

      history = ctx.ir_state["history"]
      assert length(history) == 3

      # History is newest first
      assert hd(history)["phase"] == "phase3"
      assert hd(history)["update"]["step"] == 3

      # Verify all phases recorded
      phases = Enum.map(history, & &1["phase"])
      assert phases == ["phase3", "phase2", "phase1"]
    end

    test "deep merges state updates preserving existing data", %{ctx: ctx} do
      # First update
      {:ok, ctx} =
        SessionContext.update_reasoning_state(ctx, "phase1", %{
          "runtime" => %{"registers" => %{"r1" => "data1"}},
          "custom_field" => "value1"
        })

      # Second update - should merge, not replace
      {:ok, ctx} =
        SessionContext.update_reasoning_state(ctx, "phase2", %{
          "runtime" => %{"registers" => %{"r2" => "data2"}},
          "another_field" => "value2"
        })

      assert ctx.ir_state["runtime"]["registers"]["r1"] == "data1"
      assert ctx.ir_state["runtime"]["registers"]["r2"] == "data2"
      assert ctx.ir_state["custom_field"] == "value1"
      assert ctx.ir_state["another_field"] == "value2"
    end

    test "requires phase to be a string", %{ctx: ctx} do
      assert_raise FunctionClauseError, fn ->
        SessionContext.update_reasoning_state(ctx, :not_a_string, %{})
      end
    end

    test "requires state_update to be a map", %{ctx: ctx} do
      assert_raise FunctionClauseError, fn ->
        SessionContext.update_reasoning_state(ctx, "phase", "not_a_map")
      end
    end
  end

  describe "record_pvm_trace/2" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      {:ok, ctx} = SessionContext.start_reasoning(ctx)
      %{ctx: ctx}
    end

    test "appends trace event to audit trail", %{ctx: ctx} do
      {:ok, updated_ctx} =
        SessionContext.record_pvm_trace(ctx, %{
          "instruction_id" => "instr_1",
          "registers" => %{"r1" => "value1"},
          "duration_ms" => 45
        })

      audit_trail = updated_ctx.ir_state["runtime"]["audit_trail"]
      assert length(audit_trail) == 1

      trace = hd(audit_trail)
      assert trace["instruction_id"] == "instr_1"
      assert trace["registers"] == %{"r1" => "value1"}
      assert trace["duration_ms"] == 45
      assert trace["status"] == "completed"
      assert trace["timestamp"] != nil
    end

    test "preserves existing audit trail entries", %{ctx: ctx} do
      {:ok, ctx} = SessionContext.record_pvm_trace(ctx, %{"instruction_id" => "instr_1"})
      {:ok, ctx} = SessionContext.record_pvm_trace(ctx, %{"instruction_id" => "instr_2"})
      {:ok, ctx} = SessionContext.record_pvm_trace(ctx, %{"instruction_id" => "instr_3"})

      audit_trail = ctx.ir_state["runtime"]["audit_trail"]
      assert length(audit_trail) == 3

      # Newest first
      instruction_ids = Enum.map(audit_trail, & &1["instruction_id"])
      assert instruction_ids == ["instr_3", "instr_2", "instr_1"]
    end

    test "adds timestamp if not provided", %{ctx: ctx} do
      {:ok, updated_ctx} =
        SessionContext.record_pvm_trace(ctx, %{
          "instruction_id" => "instr_1"
        })

      trace = hd(updated_ctx.ir_state["runtime"]["audit_trail"])
      assert trace["timestamp"] != nil
    end

    test "preserves custom timestamp if provided", %{ctx: ctx} do
      custom_timestamp = "2025-11-18T10:30:00Z"

      {:ok, updated_ctx} =
        SessionContext.record_pvm_trace(ctx, %{
          "instruction_id" => "instr_1",
          "timestamp" => custom_timestamp
        })

      trace = hd(updated_ctx.ir_state["runtime"]["audit_trail"])
      assert trace["timestamp"] == custom_timestamp
    end

    test "sets default status to 'completed'", %{ctx: ctx} do
      {:ok, updated_ctx} =
        SessionContext.record_pvm_trace(ctx, %{
          "instruction_id" => "instr_1"
        })

      trace = hd(updated_ctx.ir_state["runtime"]["audit_trail"])
      assert trace["status"] == "completed"
    end

    test "preserves custom status if provided", %{ctx: ctx} do
      {:ok, updated_ctx} =
        SessionContext.record_pvm_trace(ctx, %{
          "instruction_id" => "instr_1",
          "status" => "failed"
        })

      trace = hd(updated_ctx.ir_state["runtime"]["audit_trail"])
      assert trace["status"] == "failed"
    end

    test "requires trace_event to be a map", %{ctx: ctx} do
      assert_raise FunctionClauseError, fn ->
        SessionContext.record_pvm_trace(ctx, "not_a_map")
      end
    end
  end

  describe "complete_reasoning/1" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      {:ok, ctx} = SessionContext.start_reasoning(ctx)

      # Simulate some reasoning activity
      {:ok, ctx} =
        SessionContext.update_reasoning_state(ctx, "ir_construction", %{"progress" => 50})

      # Small delay to ensure measurable duration
      :timer.sleep(10)

      %{ctx: ctx}
    end

    test "sets status to completed", %{ctx: ctx} do
      {:ok, updated_ctx} = SessionContext.complete_reasoning(ctx)

      assert updated_ctx.ir_state["status"] == "completed"
      assert updated_ctx.ir_state["reasoning_phase"] == "finished"
    end

    test "records completion timestamp", %{ctx: ctx} do
      {:ok, updated_ctx} = SessionContext.complete_reasoning(ctx)

      assert updated_ctx.ir_state["metadata"]["completed_at"] != nil
    end

    test "calculates duration in milliseconds", %{ctx: ctx} do
      {:ok, updated_ctx} = SessionContext.complete_reasoning(ctx)

      duration_ms = updated_ctx.ir_state["metadata"]["duration_ms"]
      assert is_integer(duration_ms)
      assert duration_ms > 0
      # Should be less than 10 seconds
      assert duration_ms < 10_000
    end

    test "handles missing started_at gracefully", %{ctx: ctx} do
      # Remove started_at
      ctx_without_started = %{ctx | ir_state: Map.delete(ctx.ir_state, "metadata")}

      {:ok, updated_ctx} = SessionContext.complete_reasoning(ctx_without_started)

      assert updated_ctx.ir_state["status"] == "completed"
      assert updated_ctx.ir_state["metadata"]["duration_ms"] == 0
    end

    test "preserves existing IR state fields", %{ctx: ctx} do
      {:ok, updated_ctx} = SessionContext.complete_reasoning(ctx)

      assert updated_ctx.ir_state["graph"] == ctx.ir_state["graph"]
      assert updated_ctx.ir_state["runtime"] == ctx.ir_state["runtime"]
      assert updated_ctx.ir_state["history"] == ctx.ir_state["history"]
    end
  end

  describe "fail_reasoning/2" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      {:ok, ctx} = SessionContext.start_reasoning(ctx)
      %{ctx: ctx}
    end

    test "sets status to failed and records error", %{ctx: ctx} do
      {:ok, updated_ctx} = SessionContext.fail_reasoning(ctx, "PVM execution timeout")

      assert updated_ctx.ir_state["status"] == "failed"
      assert updated_ctx.ir_state["reasoning_phase"] == "error"
      assert updated_ctx.ir_state["metadata"]["error_message"] == "PVM execution timeout"
      assert updated_ctx.error_message == "PVM execution timeout"
    end

    test "records failure timestamp", %{ctx: ctx} do
      {:ok, updated_ctx} = SessionContext.fail_reasoning(ctx, "Error occurred")

      assert updated_ctx.ir_state["metadata"]["failed_at"] != nil
    end

    test "requires error_message to be a string", %{ctx: ctx} do
      assert_raise FunctionClauseError, fn ->
        SessionContext.fail_reasoning(ctx, :not_a_string)
      end
    end

    test "updates both ir_state and top-level error_message", %{ctx: ctx} do
      error_msg = "Critical error in reasoning engine"
      {:ok, updated_ctx} = SessionContext.fail_reasoning(ctx, error_msg)

      assert updated_ctx.ir_state["metadata"]["error_message"] == error_msg
      assert updated_ctx.error_message == error_msg
    end
  end

  describe "get_ir_state/1" do
    test "returns empty map for uninitialized IR state" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert SessionContext.get_ir_state(ctx) == %{}
    end

    test "returns initialized IR state after start_reasoning" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      {:ok, ctx} = SessionContext.start_reasoning(ctx)

      ir_state = SessionContext.get_ir_state(ctx)

      assert ir_state["status"] == "initialized"
      assert ir_state["graph"] != nil
      assert ir_state["runtime"] != nil
    end

    test "returns updated IR state after modifications" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      {:ok, ctx} = SessionContext.start_reasoning(ctx)

      {:ok, ctx} =
        SessionContext.update_reasoning_state(ctx, "custom_phase", %{"custom" => "data"})

      ir_state = SessionContext.get_ir_state(ctx)

      assert ir_state["reasoning_phase"] == "custom_phase"
      assert ir_state["custom"] == "data"
    end
  end

  describe "get_pvm_runtime/1" do
    test "returns empty map for uninitialized runtime" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert SessionContext.get_pvm_runtime(ctx) == %{}
    end

    test "returns runtime state after start_reasoning" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      {:ok, ctx} = SessionContext.start_reasoning(ctx)

      runtime = SessionContext.get_pvm_runtime(ctx)

      assert runtime["registers"] == %{}
      assert runtime["instruction_pointer"] == 0
      assert runtime["audit_trail"] == []
      assert runtime["errors"] == []
    end

    test "returns updated runtime after PVM traces" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      {:ok, ctx} = SessionContext.start_reasoning(ctx)
      {:ok, ctx} = SessionContext.record_pvm_trace(ctx, %{"instruction_id" => "instr_1"})

      runtime = SessionContext.get_pvm_runtime(ctx)

      assert length(runtime["audit_trail"]) == 1
    end
  end

  describe "E2E workflow: Complete IR/PVM reasoning cycle" do
    test "full lifecycle from start to completion" do
      # Step 1: Create investigation
      {:ok, ctx} = SessionContext.create(:email, "target@example.com", tags: ["osint", "ir-pvm"])

      # Step 2: Start reasoning
      {:ok, ctx} = SessionContext.start_reasoning(ctx, %{model: "claude-3-5-sonnet-20241022"})
      assert ctx.ir_state["status"] == "initialized"

      # Step 3: IR construction phase
      {:ok, ctx} =
        SessionContext.update_reasoning_state(ctx, "ir_construction", %{
          "graph" => %{
            "nodes" => [
              %{"id" => "n1", "type" => "osint_fetch"},
              %{"id" => "n2", "type" => "analysis"}
            ],
            "edges" => [%{"from" => "n1", "to" => "n2"}]
          },
          "progress" => 25
        })

      assert ctx.ir_state["reasoning_phase"] == "ir_construction"

      # Step 4: PVM compilation phase
      {:ok, ctx} =
        SessionContext.update_reasoning_state(ctx, "pvm_compilation", %{
          "program" => %{"instructions" => [%{"id" => "instr_1"}]},
          "progress" => 50
        })

      # Step 5: PVM execution with traces
      {:ok, ctx} =
        SessionContext.update_reasoning_state(ctx, "pvm_execution", %{"progress" => 60})

      {:ok, ctx} =
        SessionContext.record_pvm_trace(ctx, %{
          "instruction_id" => "instr_1",
          "registers" => %{"r1" => %{"osint_data" => "..."}},
          "duration_ms" => 120
        })

      {:ok, ctx} =
        SessionContext.record_pvm_trace(ctx, %{
          "instruction_id" => "instr_2",
          "registers" => %{"r2" => %{"analysis_result" => "..."}},
          "duration_ms" => 85
        })

      # Step 6: Result synthesis phase
      {:ok, ctx} =
        SessionContext.update_reasoning_state(ctx, "synthesis", %{
          "progress" => 90,
          "final_result" => %{"confidence" => 0.87, "findings" => ["breach_detected"]}
        })

      # Step 7: Complete reasoning
      # Ensure measurable duration
      :timer.sleep(5)
      {:ok, ctx} = SessionContext.complete_reasoning(ctx)

      # Verify final state
      assert ctx.ir_state["status"] == "completed"
      assert ctx.ir_state["reasoning_phase"] == "finished"
      assert ctx.ir_state["metadata"]["completed_at"] != nil
      assert ctx.ir_state["metadata"]["duration_ms"] > 0

      # Verify history captured all phases
      history = ctx.ir_state["history"]
      # ir_construction, pvm_compilation, pvm_execution, synthesis
      assert length(history) == 4

      # Verify PVM audit trail
      runtime = SessionContext.get_pvm_runtime(ctx)
      assert length(runtime["audit_trail"]) == 2
      assert hd(runtime["audit_trail"])["instruction_id"] == "instr_2"
    end

    test "full lifecycle with failure scenario" do
      # Start investigation and reasoning
      {:ok, ctx} = SessionContext.create(:url, "https://example.com")
      {:ok, ctx} = SessionContext.start_reasoning(ctx)

      # Progress through some phases
      {:ok, ctx} =
        SessionContext.update_reasoning_state(ctx, "ir_construction", %{"progress" => 30})

      {:ok, ctx} =
        SessionContext.update_reasoning_state(ctx, "pvm_execution", %{"progress" => 60})

      # Record some PVM traces
      {:ok, ctx} = SessionContext.record_pvm_trace(ctx, %{"instruction_id" => "instr_1"})

      # Encounter error
      {:ok, ctx} = SessionContext.fail_reasoning(ctx, "Network timeout during OSINT fetch")

      # Verify failure state
      assert ctx.ir_state["status"] == "failed"
      assert ctx.ir_state["reasoning_phase"] == "error"
      assert ctx.ir_state["metadata"]["error_message"] == "Network timeout during OSINT fetch"
      assert ctx.error_message == "Network timeout during OSINT fetch"

      # Verify history preserved
      history = ctx.ir_state["history"]
      assert length(history) == 2

      # Verify PVM trace preserved
      runtime = SessionContext.get_pvm_runtime(ctx)
      assert length(runtime["audit_trail"]) == 1
    end
  end
end
