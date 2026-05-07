defmodule PVM.TracerTest do
  use ExUnit.Case, async: true

  alias PVM.{Instruction, Program, Runtime, Tracer}

  describe "enable/1 and disable/1" do
    test "enables tracing on runtime" do
      runtime = create_test_runtime()

      traced_runtime = Tracer.enable(runtime)

      assert traced_runtime.metadata.trace_enabled == true
      assert traced_runtime.metadata.trace_id != nil
      assert traced_runtime.metadata.step_traces == []
      assert traced_runtime.metadata.started_at != nil
    end

    test "disables tracing on runtime" do
      runtime =
        create_test_runtime()
        |> Tracer.enable()
        |> Tracer.disable()

      refute Map.has_key?(runtime.metadata, :trace_enabled)
    end
  end

  describe "record_step/2" do
    test "records step trace when tracing enabled" do
      runtime = create_test_runtime() |> Tracer.enable()
      instruction = create_test_instruction("i1")

      step_trace = Tracer.create_step_trace(instruction, runtime, :completed, 100)
      updated_runtime = Tracer.record_step(runtime, step_trace)

      traces = Map.get(updated_runtime.metadata, :step_traces, [])
      assert length(traces) == 1
      assert hd(traces) == step_trace
    end

    test "does not record when tracing disabled" do
      runtime = create_test_runtime()
      instruction = create_test_instruction("i1")

      step_trace = Tracer.create_step_trace(instruction, runtime, :completed, 100)
      updated_runtime = Tracer.record_step(runtime, step_trace)

      # Should be unchanged
      assert updated_runtime == runtime
    end

    test "maintains order of step traces" do
      runtime = create_test_runtime() |> Tracer.enable()
      instruction1 = create_test_instruction("i1")
      instruction2 = create_test_instruction("i2")

      step1 = Tracer.create_step_trace(instruction1, runtime, :completed, 50)
      step2 = Tracer.create_step_trace(instruction2, runtime, :completed, 100)

      updated_runtime =
        runtime
        |> Tracer.record_step(step1)
        |> Tracer.record_step(step2)

      traces = Map.get(updated_runtime.metadata, :step_traces, [])
      assert length(traces) == 2
      # Most recent first
      assert hd(traces) == step2
    end
  end

  describe "create_step_trace/5" do
    test "creates complete step trace for completed instruction" do
      runtime =
        create_test_runtime()
        |> Runtime.set_register("r1", "input_data")
        |> Runtime.set_register("r2", "output_data")

      instruction = %Instruction{
        id: "i1",
        op: :transform,
        node_id: "n1",
        args: %{operation: "test"},
        inputs: ["r1"],
        outputs: ["r2"],
        metadata: %{}
      }

      step_trace = Tracer.create_step_trace(instruction, runtime, :completed, 150)

      assert step_trace.step_id != nil
      assert step_trace.instruction_id == "i1"
      assert step_trace.op == :transform
      assert step_trace.status == :completed
      assert step_trace.inputs["r1"] == "input_data"
      assert step_trace.outputs["r2"] == "output_data"
      assert step_trace.duration_ms == 150
      assert step_trace.fault == nil
      assert is_struct(step_trace.timestamp, DateTime)
    end

    test "creates step trace with fault information" do
      runtime = create_test_runtime()
      instruction = create_test_instruction("i1")

      step_trace = Tracer.create_step_trace(instruction, runtime, :failed, 100, "Timeout")

      assert step_trace.status == :failed
      assert step_trace.fault != nil
      assert step_trace.fault.category == :recoverable
      assert step_trace.fault.error == "Timeout"
      assert step_trace.fault.recovered? == false
    end

    test "handles missing input registers gracefully" do
      runtime = create_test_runtime()

      instruction = %Instruction{
        id: "i1",
        op: :transform,
        node_id: "n1",
        args: %{},
        inputs: ["nonexistent_register"],
        outputs: [],
        metadata: %{}
      }

      step_trace = Tracer.create_step_trace(instruction, runtime, :completed, 50)

      assert step_trace.inputs["nonexistent_register"] == nil
    end
  end

  describe "get_trace/1" do
    test "returns complete execution trace" do
      program = create_test_program()
      runtime = Runtime.new(program) |> Runtime.start() |> Tracer.enable()

      instruction1 = create_test_instruction("i1")
      instruction2 = create_test_instruction("i2")

      step1 = Tracer.create_step_trace(instruction1, runtime, :completed, 50)
      step2 = Tracer.create_step_trace(instruction2, runtime, :completed, 100)

      runtime =
        runtime
        |> Tracer.record_step(step1)
        |> Tracer.record_step(step2)
        |> Runtime.complete()

      trace = Tracer.get_trace(runtime)

      assert trace.trace_id != nil
      assert trace.program_id == "test"
      assert length(trace.steps) == 2
      # Steps should be in order (oldest first in final trace)
      assert Enum.at(trace.steps, 0) == step1
      assert Enum.at(trace.steps, 1) == step2
      assert trace.final_registers == runtime.registers
      assert trace.metadata.total_steps == 2
      assert trace.metadata.status == :completed
    end

    test "includes degraded and skipped instructions in metadata" do
      runtime =
        create_test_runtime()
        |> Tracer.enable()
        |> Map.put(:metadata, %{
          trace_enabled: true,
          trace_id: "test",
          step_traces: [],
          degraded_instructions: ["i1", "i2"],
          skipped_instructions: ["i3"]
        })
        |> Runtime.complete()

      trace = Tracer.get_trace(runtime)

      assert trace.metadata.degraded_instructions == ["i1", "i2"]
      assert trace.metadata.skipped_instructions == ["i3"]
    end
  end

  describe "export_trace/1 and import_trace/1" do
    test "exports trace to JSON" do
      trace = %{
        trace_id: "test-123",
        program_id: "program-1",
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        steps: [],
        final_registers: %{},
        metadata: %{}
      }

      assert {:ok, json} = Tracer.export_trace(trace)
      assert is_binary(json)
      assert String.contains?(json, "test-123")
    end

    test "imports trace from JSON" do
      original_trace = %{
        trace_id: "test-456",
        program_id: "program-2",
        started_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        completed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        steps: [],
        final_registers: %{},
        metadata: %{}
      }

      {:ok, json} = Jason.encode(original_trace)
      {:ok, imported_trace} = Tracer.import_trace(json)

      assert imported_trace.trace_id == "test-456"
      assert imported_trace.program_id == "program-2"
    end

    test "roundtrip export and import preserves data" do
      trace = %{
        trace_id: "test-789",
        program_id: "program-3",
        started_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        completed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        steps: [
          %{
            step_id: "step-1",
            instruction_id: "i1",
            op: "transform",
            status: "completed",
            inputs: %{r1: "data"},
            outputs: %{r2: "result"},
            duration_ms: 100,
            fault: nil,
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            metadata: %{}
          }
        ],
        final_registers: %{r1: "data", r2: "result"},
        metadata: %{total_steps: 1}
      }

      {:ok, json} = Tracer.export_trace(trace)
      {:ok, imported} = Tracer.import_trace(json)

      assert imported.trace_id == trace.trace_id
      assert imported.program_id == trace.program_id
      assert length(imported.steps) == 1
    end
  end

  describe "verify_determinism/2" do
    test "returns :ok for identical traces" do
      trace1 = create_sample_trace()
      trace2 = create_sample_trace()

      assert :ok = Tracer.verify_determinism(trace1, trace2)
    end

    test "detects step count mismatch" do
      trace1 = create_sample_trace([create_sample_step("i1")])
      trace2 = create_sample_trace([create_sample_step("i1"), create_sample_step("i2")])

      assert {:error, differences} = Tracer.verify_determinism(trace1, trace2)
      assert length(differences) == 1

      diff = hd(differences)
      assert diff.type == :step_count_mismatch
      assert diff.trace1_steps == 1
      assert diff.trace2_steps == 2
    end

    test "detects output mismatches" do
      step1 = %{create_sample_step("i1") | outputs: %{r1: "result1"}}
      step2 = %{create_sample_step("i1") | outputs: %{r1: "result2"}}

      trace1 = create_sample_trace([step1])
      trace2 = create_sample_trace([step2])

      assert {:error, differences} = Tracer.verify_determinism(trace1, trace2)
      assert length(differences) == 1

      diff = hd(differences)
      assert diff.type == :output_mismatch
      assert diff.trace1_outputs == %{r1: "result1"}
      assert diff.trace2_outputs == %{r1: "result2"}
    end

    test "detects status mismatches" do
      step1 = %{create_sample_step("i1") | status: :completed}
      step2 = %{create_sample_step("i1") | status: :failed}

      trace1 = create_sample_trace([step1])
      trace2 = create_sample_trace([step2])

      assert {:error, differences} = Tracer.verify_determinism(trace1, trace2)
      assert length(differences) == 1

      diff = hd(differences)
      assert diff.type == :status_mismatch
    end
  end

  describe "summarize_trace/1" do
    test "generates human-readable summary" do
      runtime =
        create_test_runtime()
        |> Tracer.enable()
        |> Runtime.start()

      instruction = create_test_instruction("i1")
      step = Tracer.create_step_trace(instruction, runtime, :completed, 150)

      runtime =
        runtime
        |> Tracer.record_step(step)
        |> Runtime.complete()

      trace = Tracer.get_trace(runtime)
      summary = Tracer.summarize_trace(trace)

      assert is_binary(summary)
      assert String.contains?(summary, "Execution Trace Summary")
      assert String.contains?(summary, "Total Steps: 1")
      assert String.contains?(summary, "Completed: 1")
    end
  end

  describe "calculate_trace_stats/1" do
    test "calculates comprehensive statistics" do
      steps = [
        %{create_sample_step("i1") | status: :completed, duration_ms: 100},
        %{create_sample_step("i2") | status: :completed, duration_ms: 200},
        %{create_sample_step("i3") | status: :failed, duration_ms: 50}
      ]

      trace = create_sample_trace(steps)
      stats = Tracer.calculate_trace_stats(trace)

      assert stats.total_steps == 3
      assert stats.completed_steps == 2
      assert stats.failed_steps == 1
      assert stats.skipped_steps == 0
      assert stats.total_duration_ms == 350
      assert stats.avg_step_duration_ms == 116  # (100 + 200 + 50) / 3
      assert stats.slowest_step_ms == 200
      assert stats.slowest_step_id == "i2"
    end

    test "handles trace with no completed steps" do
      steps = [
        %{create_sample_step("i1") | status: :started, duration_ms: nil}
      ]

      trace = create_sample_trace(steps)
      stats = Tracer.calculate_trace_stats(trace)

      assert stats.total_steps == 1
      assert stats.completed_steps == 0
      assert stats.total_duration_ms == 0
      assert stats.avg_step_duration_ms == 0
    end

    test "counts faults correctly" do
      fault_step = %{
        create_sample_step("i1")
        | fault: %{category: :recoverable, error: "Timeout", retry_count: 1, recovered?: true}
      }

      unrecovered_fault = %{
        create_sample_step("i2")
        | fault: %{category: :non_recoverable, error: "Auth failed", retry_count: 0, recovered?: false}
      }

      trace = create_sample_trace([fault_step, unrecovered_fault])
      stats = Tracer.calculate_trace_stats(trace)

      assert stats.total_faults == 2
      assert stats.recovered_faults == 1
      assert stats.unrecovered_faults == 1
    end
  end

  # Helper functions

  defp create_test_runtime do
    program = create_test_program()
    Runtime.new(program)
  end

  defp create_test_program do
    Program.new(
      source_ir_id: "test",
      instructions: [],
      registers: %{"data1" => "r1", "data2" => "r2"}
    )
  end

  defp create_test_instruction(id) do
    %Instruction{
      id: id,
      op: :transform,
      node_id: "n#{id}",
      args: %{operation: "test"},
      inputs: [],
      outputs: [],
      metadata: %{}
    }
  end

  defp create_sample_step(id) do
    %{
      step_id: "step-#{id}",
      instruction_id: id,
      op: :transform,
      status: :completed,
      inputs: %{},
      outputs: %{},
      duration_ms: 100,
      fault: nil,
      timestamp: DateTime.utc_now(),
      metadata: %{}
    }
  end

  defp create_sample_trace(steps \\ []) do
    %{
      trace_id: "trace-test",
      program_id: "program-test",
      started_at: DateTime.utc_now(),
      completed_at: DateTime.utc_now(),
      steps: steps,
      final_registers: %{},
      metadata: %{
        total_steps: length(steps),
        status: :completed,
        errors: [],
        degraded_instructions: [],
        skipped_instructions: []
      }
    }
  end
end
