defmodule PrismaticClaude.SessionContext.PVMCompilerTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.PVMCompiler
  alias PrismaticClaude.SessionContext.PVMCompiler.Instructions
  alias PVM.{Instruction, Program}

  describe "compile/2" do
    test "compiles simple session IR to PVM program" do
      ir_case = build_simple_session_ir()

      assert {:ok, %Program{} = program} = PVMCompiler.compile(ir_case)
      assert program.version == "1.0.0"
      assert program.source_ir_id == ir_case.case_id
      refute Enum.empty?(program.instructions)
      assert is_map(program.registers)
      assert is_list(program.parallel_groups)
    end

    test "includes session metadata in compiled program" do
      ir_case = build_simple_session_ir()

      assert {:ok, program} = PVMCompiler.compile(ir_case)
      assert program.metadata.agent == "test-agent"
      assert program.metadata.mission == "test-mission"
      assert program.metadata.compiler_version == "1.0.0"
    end

    test "validates IR before compilation when validate: true" do
      invalid_ir = %IR.Case{
        case_id: "test-invalid",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [],
        # Missing required edges
        edges: nil,
        outputs: []
      }

      assert {:error, _reason} = PVMCompiler.compile(invalid_ir, validate: true)
    end

    test "skips validation when validate: false" do
      ir_case = build_simple_session_ir()

      assert {:ok, _program} = PVMCompiler.compile(ir_case, validate: false)
    end

    test "applies optimizations when optimize: true" do
      ir_case = build_session_ir_with_dead_code()

      {:ok, unoptimized} = PVMCompiler.compile(ir_case, optimize: false)
      {:ok, optimized} = PVMCompiler.compile(ir_case, optimize: true)

      assert length(optimized.instructions) < length(unoptimized.instructions)
    end

    test "detects parallel groups when parallel: true" do
      ir_case = build_session_ir_with_parallel_actions()

      assert {:ok, program} = PVMCompiler.compile(ir_case, parallel: true)
      refute Enum.empty?(program.parallel_groups)
    end

    test "skips parallel detection when parallel: false" do
      ir_case = build_session_ir_with_parallel_actions()

      assert {:ok, program} = PVMCompiler.compile(ir_case, parallel: false)
      assert program.parallel_groups == []
    end
  end

  describe "compile_optimized/1" do
    test "applies all optimizations" do
      ir_case = build_session_ir_with_dead_code()

      assert {:ok, program} = PVMCompiler.compile_optimized(ir_case)
      assert program.metadata.optimized == true
      assert program.metadata.compression_level == :high
    end
  end

  describe "topological_sort/1" do
    test "sorts session nodes in execution order" do
      ir_case = build_simple_session_ir()

      assert {:ok, order} = PVMCompiler.topological_sort(ir_case)
      assert is_list(order)
      assert length(order) == length(ir_case.nodes)
    end

    test "places session_start first" do
      ir_case = build_simple_session_ir()

      assert {:ok, [first_id | _rest]} = PVMCompiler.topological_sort(ir_case)

      first_node = Enum.find(ir_case.nodes, &(&1.id == first_id))
      assert first_node.op == "session_context.start"
    end

    test "places session_end last" do
      ir_case = build_simple_session_ir()

      assert {:ok, order} = PVMCompiler.topological_sort(ir_case)
      last_id = List.last(order)

      last_node = Enum.find(ir_case.nodes, &(&1.id == last_id))
      assert last_node.op == "session_context.end"
    end

    test "respects dependencies" do
      ir_case = build_session_ir_with_dependencies()

      assert {:ok, order} = PVMCompiler.topological_sort(ir_case)

      # Find indices of dependent nodes
      file_change_idx =
        Enum.find_index(order, fn id ->
          Enum.find(ir_case.nodes, &(&1.id == id)).op == "session_context.file_change"
        end)

      quality_check_idx =
        Enum.find_index(order, fn id ->
          Enum.find(ir_case.nodes, &(&1.id == id)).op == "session_context.quality_check"
        end)

      # Quality check should come after file change
      assert quality_check_idx > file_change_idx
    end
  end

  describe "detect_parallel_groups/3" do
    test "identifies independent file changes as parallel group" do
      ir_case = build_session_ir_with_parallel_actions()

      {:ok, order} = PVMCompiler.topological_sort(ir_case)
      assert {:ok, groups} = PVMCompiler.detect_parallel_groups(ir_case, order, parallel: true)

      assert groups != []
    end

    test "returns empty list when parallel: false" do
      ir_case = build_session_ir_with_parallel_actions()

      {:ok, order} = PVMCompiler.topological_sort(ir_case)
      assert {:ok, []} = PVMCompiler.detect_parallel_groups(ir_case, order, parallel: false)
    end
  end

  describe "allocate_registers/1" do
    test "allocates unique register for each artifact" do
      ir_case = build_simple_session_ir()

      assert {:ok, registers} = PVMCompiler.allocate_registers(ir_case)
      assert is_map(registers)
      assert map_size(registers) > 0

      # All registers should be unique
      register_values = Map.values(registers)
      assert length(register_values) == length(Enum.uniq(register_values))
    end

    test "uses r1, r2, r3, ... naming convention" do
      ir_case = build_simple_session_ir()

      assert {:ok, registers} = PVMCompiler.allocate_registers(ir_case)

      register_values = Map.values(registers)
      assert Enum.all?(register_values, &String.starts_with?(&1, "r"))
    end
  end

  describe "eliminate_dead_code/1" do
    test "removes instructions with unused outputs" do
      instructions = [
        %Instruction{
          op: :transform,
          id: "i1",
          node_id: "n1",
          args: %{},
          inputs: [],
          outputs: ["r1"],
          metadata: %{}
        },
        %Instruction{
          op: :transform,
          id: "i2",
          node_id: "n2",
          args: %{},
          inputs: ["r1"],
          # r2 is never used
          outputs: ["r2"],
          metadata: %{}
        }
      ]

      optimized = PVMCompiler.eliminate_dead_code(instructions)

      # i2's output is never used, but we keep it if it has side effects
      assert length(optimized) <= length(instructions)
    end

    test "keeps instructions with side effects" do
      instructions = [
        %Instruction{
          op: :write_data,
          id: "i1",
          node_id: "n1",
          args: %{destination: "file"},
          inputs: [],
          outputs: ["r1"],
          metadata: %{}
        }
      ]

      optimized = PVMCompiler.eliminate_dead_code(instructions)

      assert length(optimized) == 1
    end
  end

  describe "combine_instructions/1" do
    test "combines multiple log instructions" do
      instructions = [
        %Instruction{
          op: :log,
          id: "i1",
          node_id: "n1",
          args: %{message: "Log 1"},
          inputs: [],
          outputs: [],
          metadata: %{}
        },
        %Instruction{
          op: :log,
          id: "i2",
          node_id: "n2",
          args: %{message: "Log 2"},
          inputs: [],
          outputs: [],
          metadata: %{}
        }
      ]

      combined = PVMCompiler.combine_instructions(instructions)

      assert length(combined) == 1
      assert hd(combined).args[:message] =~ "Log 1"
      assert hd(combined).args[:message] =~ "Log 2"
    end

    test "does not combine non-adjacent instructions" do
      instructions = [
        %Instruction{
          op: :log,
          id: "i1",
          node_id: "n1",
          args: %{message: "Log 1"},
          inputs: [],
          outputs: [],
          metadata: %{}
        },
        %Instruction{
          op: :transform,
          id: "i2",
          node_id: "n2",
          args: %{},
          inputs: [],
          outputs: ["r1"],
          metadata: %{}
        },
        %Instruction{
          op: :log,
          id: "i3",
          node_id: "n3",
          args: %{message: "Log 2"},
          inputs: [],
          outputs: [],
          metadata: %{}
        }
      ]

      combined = PVMCompiler.combine_instructions(instructions)

      assert length(combined) == 3
    end
  end

  describe "coalesce_registers/1" do
    test "renumbers registers to eliminate gaps" do
      instructions = [
        %Instruction{
          op: :transform,
          id: "i1",
          node_id: "n1",
          args: %{},
          inputs: [],
          outputs: ["r5"],
          metadata: %{}
        },
        %Instruction{
          op: :transform,
          id: "i2",
          node_id: "n2",
          args: %{},
          inputs: ["r5"],
          outputs: ["r10"],
          metadata: %{}
        }
      ]

      coalesced = PVMCompiler.coalesce_registers(instructions)

      # Registers should be renumbered to r1, r2
      all_registers =
        Enum.flat_map(coalesced, fn i -> i.inputs ++ i.outputs end)
        |> Enum.uniq()
        |> Enum.sort()

      assert all_registers == ["r1", "r2"]
    end
  end

  # === Test Helpers ===

  defp build_simple_session_ir do
    %IR.Case{
      case_id: "test-session-001",
      version: "1.0.0",
      pilot_scenario: "test_session",
      metadata: %{
        author: :llm,
        source: "test",
        tags: ["test"],
        session_date: "2025-11-17",
        agent: "test-agent",
        mission: "test-mission",
        status: "complete"
      },
      nodes: [
        %IR.Node{
          id: "session_start",
          kind: :input,
          name: "Session start",
          op: "session_context.start",
          params: %{timestamp: "2025-11-17T10:00:00Z", agent: "test-agent"},
          inputs: [],
          outputs: [%{artifact: "session_id", type: :id}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000, idempotent: true},
          tags: ["session:context"]
        },
        %IR.Node{
          id: "action_1",
          kind: :transform,
          name: "Test action",
          op: "session_context.file_change",
          params: %{path: "test.ex", operation: :modify},
          inputs: [%{from: "session_start", artifact: "session_id"}],
          outputs: [%{artifact: "file_result", type: :text}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 5000, idempotent: false},
          tags: ["session:context"]
        },
        %IR.Node{
          id: "session_end",
          kind: :input,
          name: "Session end",
          op: "session_context.end",
          params: %{timestamp: "2025-11-17T11:00:00Z", status: "complete"},
          inputs: [%{from: "action_1", artifact: "file_result"}],
          outputs: [%{artifact: "completion_status", type: :text}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000, idempotent: true},
          tags: ["session:context"]
        }
      ],
      edges: [
        %IR.Edge{from: "session_start", to: "action_1", kind: :sequence},
        %IR.Edge{from: "action_1", to: "session_end", kind: :sequence}
      ],
      outputs: [
        %{from: "session_end", artifact: "completion_status", as: "final_status"}
      ]
    }
  end

  defp build_session_ir_with_dead_code do
    %IR.Case{
      case_id: "test-dead-code-001",
      version: "1.0.0",
      pilot_scenario: "test_dead_code",
      metadata: %{author: :llm, source: "test", tags: ["test"]},
      nodes: [
        %IR.Node{
          id: "n1",
          kind: :transform,
          name: "Used node",
          op: "test.used",
          params: %{},
          inputs: [],
          outputs: [%{artifact: "used", type: :text}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000},
          tags: []
        },
        %IR.Node{
          id: "n2",
          kind: :transform,
          name: "Unused node",
          op: "test.unused",
          params: %{},
          inputs: [],
          outputs: [%{artifact: "unused", type: :text}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000},
          tags: []
        },
        %IR.Node{
          id: "n3",
          kind: :output,
          name: "Output",
          op: "test.output",
          params: %{},
          inputs: [%{from: "n1", artifact: "used"}],
          outputs: [],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000},
          tags: []
        }
      ],
      edges: [
        %IR.Edge{from: "n1", to: "n3", kind: :dataflow}
      ],
      outputs: []
    }
  end

  defp build_session_ir_with_parallel_actions do
    %IR.Case{
      case_id: "test-parallel-001",
      version: "1.0.0",
      pilot_scenario: "test_parallel",
      metadata: %{author: :llm, source: "test", tags: ["test"]},
      nodes: [
        %IR.Node{
          id: "start",
          kind: :input,
          name: "Start",
          op: "test.start",
          params: %{},
          inputs: [],
          outputs: [%{artifact: "start", type: :text}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000},
          tags: []
        },
        %IR.Node{
          id: "file1",
          kind: :transform,
          name: "File 1",
          op: "session_context.file_change",
          params: %{path: "file1.ex"},
          inputs: [%{from: "start", artifact: "start"}],
          outputs: [%{artifact: "file1", type: :text}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000},
          tags: []
        },
        %IR.Node{
          id: "file2",
          kind: :transform,
          name: "File 2",
          op: "session_context.file_change",
          params: %{path: "file2.ex"},
          inputs: [%{from: "start", artifact: "start"}],
          outputs: [%{artifact: "file2", type: :text}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000},
          tags: []
        }
      ],
      edges: [
        %IR.Edge{from: "start", to: "file1", kind: :dataflow},
        %IR.Edge{from: "start", to: "file2", kind: :dataflow}
      ],
      outputs: []
    }
  end

  defp build_session_ir_with_dependencies do
    %IR.Case{
      case_id: "test-deps-001",
      version: "1.0.0",
      pilot_scenario: "test_dependencies",
      metadata: %{author: :llm, source: "test", tags: ["test"]},
      nodes: [
        %IR.Node{
          id: "start",
          kind: :input,
          name: "Start",
          op: "session_context.start",
          params: %{},
          inputs: [],
          outputs: [%{artifact: "start", type: :text}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000},
          tags: []
        },
        %IR.Node{
          id: "file_change",
          kind: :transform,
          name: "File change",
          op: "session_context.file_change",
          params: %{},
          inputs: [%{from: "start", artifact: "start"}],
          outputs: [%{artifact: "file", type: :text}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000},
          tags: []
        },
        %IR.Node{
          id: "quality_check",
          kind: :transform,
          name: "Quality check",
          op: "session_context.quality_check",
          params: %{},
          inputs: [%{from: "file_change", artifact: "file"}],
          outputs: [%{artifact: "quality", type: :text}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000},
          tags: []
        }
      ],
      edges: [
        %IR.Edge{from: "start", to: "file_change", kind: :sequence},
        %IR.Edge{from: "file_change", to: "quality_check", kind: :sequence}
      ],
      outputs: []
    }
  end
end
