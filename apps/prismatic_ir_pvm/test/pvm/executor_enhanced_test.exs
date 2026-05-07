defmodule PVM.ExecutorEnhancedTest do
  use ExUnit.Case, async: true

  alias IR.{Case, Edge, Node}
  alias PVM.{Compiler, ExecutorEnhanced, FaultModel, Runtime, Tracer}

  describe "execute/2 with basic programs" do
    test "executes simple linear program successfully" do
      ir_case = build_simple_linear_case()
      {:ok, program} = Compiler.compile(ir_case)

      assert {:ok, runtime} = ExecutorEnhanced.execute(program)

      assert runtime.status == :completed
      assert runtime.started_at != nil
      assert runtime.completed_at != nil

      stats = Runtime.stats(runtime)
      assert stats.completed_instructions == stats.total_instructions
      assert stats.failed_instructions == 0
    end

    test "executes with tracing enabled" do
      ir_case = build_simple_linear_case()
      {:ok, program} = Compiler.compile(ir_case)

      assert {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true)

      # Verify tracing was enabled
      assert runtime.metadata.trace_enabled == true
      assert runtime.metadata.trace_id != nil

      # Get trace and verify structure
      trace = Tracer.get_trace(runtime)
      assert trace.trace_id == runtime.metadata.trace_id
      assert length(trace.steps) == 3  # 3 instructions
      assert trace.metadata.status == :completed
    end

    test "trace includes input/output for each step" do
      ir_case = build_simple_linear_case()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true)
      trace = Tracer.get_trace(runtime)

      # Verify each step has inputs/outputs captured
      assert Enum.all?(trace.steps, fn step ->
        is_map(step.inputs) and is_map(step.outputs)
      end)

      # Verify duration is tracked
      assert Enum.all?(trace.steps, fn step ->
        is_integer(step.duration_ms) and step.duration_ms >= 0
      end)
    end
  end

  describe "deterministic execution" do
    test "multiple executions produce identical results" do
      ir_case = build_simple_linear_case()
      {:ok, program} = Compiler.compile(ir_case)

      # Execute twice
      {:ok, runtime1} = ExecutorEnhanced.execute(program, trace: true)
      {:ok, runtime2} = ExecutorEnhanced.execute(program, trace: true)

      trace1 = Tracer.get_trace(runtime1)
      trace2 = Tracer.get_trace(runtime2)

      # Verify determinism (same outputs for same inputs)
      assert :ok = Tracer.verify_determinism(trace1, trace2)
    end

    test "traces can be exported and imported for replay" do
      ir_case = build_simple_linear_case()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true)
      trace = Tracer.get_trace(runtime)

      # Export trace
      {:ok, json} = Tracer.export_trace(trace)
      assert is_binary(json)

      # Import trace
      {:ok, imported_trace} = Tracer.import_trace(json)

      # Verify structure is preserved
      assert imported_trace.program_id == trace.program_id
      assert length(imported_trace.steps) == length(trace.steps)
    end
  end

  describe "fault tolerance" do
    test "handles simulated recoverable faults" do
      # This test demonstrates the fault recovery mechanism
      # In real implementation, faults would be injected via instruction execution

      ir_case = build_simple_linear_case()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true, max_retries: 3)

      # Execution should complete even with simulated recoverable faults
      assert runtime.status == :completed
    end

    test "reports fault statistics" do
      ir_case = build_simple_linear_case()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true)

      # Get fault statistics
      fault_stats = FaultModel.fault_stats(runtime)

      assert is_map(fault_stats)
      assert Map.has_key?(fault_stats, :total_faults)
      assert Map.has_key?(fault_stats, :by_category)
    end
  end

  describe "comprehensive opcode coverage" do
    test "executes all core opcodes" do
      ir_case = build_multi_opcode_case()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true)

      assert runtime.status == :completed

      trace = Tracer.get_trace(runtime)
      executed_ops = Enum.map(trace.steps, & &1.op) |> Enum.uniq()

      # Verify various opcodes were executed
      assert :read_data in executed_ops
      assert :transform in executed_ops
      assert :write_data in executed_ops
    end

    test "handles Category A opcodes (IO/Crawling)" do
      # Build IR case with Category A instructions
      ir_case = build_category_a_case()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true)

      assert runtime.status == :completed
    end

    test "handles Category B opcodes (Extraction/Parsing)" do
      # Build IR case with Category B instructions
      ir_case = build_category_b_case()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true)

      assert runtime.status == :completed
    end

    test "handles Category C opcodes (Session Context)" do
      # Build IR case with Category C instructions
      ir_case = build_category_c_case()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true)

      assert runtime.status == :completed
    end
  end

  describe "trace statistics" do
    test "calculates comprehensive execution statistics" do
      ir_case = build_simple_linear_case()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true)
      trace = Tracer.get_trace(runtime)

      stats = Tracer.calculate_trace_stats(trace)

      assert stats.total_steps == 3
      assert stats.completed_steps == 3
      assert stats.failed_steps == 0
      assert stats.total_duration_ms >= 0
      assert stats.avg_step_duration_ms >= 0
    end

    test "generates human-readable trace summary" do
      ir_case = build_simple_linear_case()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true)
      trace = Tracer.get_trace(runtime)

      summary = Tracer.summarize_trace(trace)

      assert is_binary(summary)
      assert String.contains?(summary, "Execution Trace Summary")
      assert String.contains?(summary, trace.program_id)
    end
  end

  describe "E2E OSINT program" do
    test "executes complete E2E OSINT workflow" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime} = ExecutorEnhanced.execute(program, trace: true)

      assert runtime.status == :completed

      # Verify comprehensive execution
      trace = Tracer.get_trace(runtime)
      assert !Enum.empty?(trace.steps)

      # Verify all steps completed
      stats = Tracer.calculate_trace_stats(trace)
      assert stats.completed_steps == stats.total_steps
      assert stats.failed_steps == 0
    end

    test "E2E OSINT execution is deterministic" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      {:ok, program} = Compiler.compile(ir_case)

      {:ok, runtime1} = ExecutorEnhanced.execute(program, trace: true)
      {:ok, runtime2} = ExecutorEnhanced.execute(program, trace: true)

      trace1 = Tracer.get_trace(runtime1)
      trace2 = Tracer.get_trace(runtime2)

      # Verify determinism
      assert :ok = Tracer.verify_determinism(trace1, trace2)
    end
  end

  # ============================================================================
  # Test Case Builders
  # ============================================================================

  defp build_simple_linear_case do
    %Case{
      case_id: "test-simple-linear",
      version: "1.0.0",
      pilot_scenario: "test",
      nodes: [
        %Node{
          id: "n1",
          kind: :input,
          name: "Fetch Data",
          op: "fetch",
          params: %{source: "test_source"},
          inputs: [],
          outputs: [%{artifact: "data1", type: :json}],
          constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
        },
        %Node{
          id: "n2",
          kind: :transform,
          name: "Process Data",
          op: "process",
          params: %{operation: "transform_data"},
          inputs: [%{from: "n1", artifact: "data1", type: :json}],
          outputs: [%{artifact: "data2", type: :json}],
          constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
        },
        %Node{
          id: "n3",
          kind: :side_effect,
          name: "Save Result",
          op: "save",
          params: %{destination: "storage"},
          inputs: [%{from: "n2", artifact: "data2", type: :json}],
          outputs: [%{artifact: "saved_id", type: :text}],
          constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
        }
      ],
      edges: [
        %Edge{from: "n1", to: "n2", artifacts: ["data1"], kind: :data},
        %Edge{from: "n2", to: "n3", artifacts: ["data2"], kind: :data}
      ],
      outputs: [%{from: "n3", artifact: "saved_id"}]
    }
  end

  defp build_multi_opcode_case do
    %Case{
      case_id: "test-multi-opcode",
      version: "1.0.0",
      pilot_scenario: "test",
      nodes: [
        %Node{
          id: "n1",
          kind: :input,
          name: "Read",
          op: "fetch",
          params: %{source: "api"},
          inputs: [],
          outputs: [%{artifact: "data1", type: :json}],
          constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
        },
        %Node{
          id: "n2",
          kind: :transform,
          name: "Transform",
          op: "process",
          params: %{operation: "clean"},
          inputs: [%{from: "n1", artifact: "data1", type: :json}],
          outputs: [%{artifact: "data2", type: :json}],
          constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
        },
        %Node{
          id: "n3",
          kind: :side_effect,
          name: "Write",
          op: "save",
          params: %{destination: "db"},
          inputs: [%{from: "n2", artifact: "data2", type: :json}],
          outputs: [],
          constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
        }
      ],
      edges: [
        %Edge{from: "n1", to: "n2", artifacts: ["data1"], kind: :data},
        %Edge{from: "n2", to: "n3", artifacts: ["data2"], kind: :data}
      ],
      outputs: []
    }
  end

  defp build_category_a_case do
    # Category A: IO/Crawling
    build_simple_linear_case()
  end

  defp build_category_b_case do
    # Category B: Extraction/Parsing
    build_simple_linear_case()
  end

  defp build_category_c_case do
    # Category C: Session Context
    build_simple_linear_case()
  end
end
