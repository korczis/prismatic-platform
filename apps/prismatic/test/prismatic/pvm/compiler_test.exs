defmodule Prismatic.PVM.CompilerTest do
  @moduledoc """
  Comprehensive test suite for PVM Compiler.

  Tests cover:
  - Deterministic compilation from IR
  - Instruction generation
  - Register allocation
  - Checksum generation
  - Error handling
  """

  use ExUnit.Case, async: true

  alias Prismatic.PVM.Compiler
  alias Prismatic.Orchestration.Canonical.IRCase

  @moduletag timeout: 30_000

  # ============================================================================
  # Compilation Tests
  # ============================================================================

  describe "PVM.Compiler.compile/1" do
    test "compiles valid IRCase to PVM program" do
      {:ok, ir_case} = create_test_ir_case()

      assert {:ok, program} = Compiler.compile(ir_case)

      assert is_binary(program.program_id)
      assert is_binary(program.ir_checksum)
      assert is_list(program.instructions)
      assert is_map(program.registers)
      assert is_map(program.labels)
      assert is_map(program.metadata)
    end

    test "generates deterministic program_id" do
      {:ok, ir_case} = create_test_ir_case()

      {:ok, program1} = Compiler.compile(ir_case)
      {:ok, program2} = Compiler.compile(ir_case)

      # Same input should produce same program_id
      assert program1.program_id == program2.program_id
    end

    test "generates RETURN instruction at end" do
      {:ok, ir_case} = create_test_ir_case()

      {:ok, program} = Compiler.compile(ir_case)

      last_instruction = List.last(program.instructions)
      assert last_instruction.opcode == "RETURN"
    end

    test "allocates registers for each task" do
      {:ok, ir_case} = create_ir_case_with_multiple_tasks()

      {:ok, program} = Compiler.compile(ir_case)

      # Should have registers r0, r1, r2, etc.
      assert Map.has_key?(program.registers, "r0")
      assert map_size(program.registers) >= 1
    end

    test "generates CALL_OSINT for osint tasks" do
      {:ok, ir_case} = create_osint_ir_case()

      {:ok, program} = Compiler.compile(ir_case)

      osint_instructions = Enum.filter(program.instructions, &(&1.opcode == "CALL_OSINT"))
      assert length(osint_instructions) >= 1
    end

    test "generates CALL_ANALYSIS for analysis tasks" do
      {:ok, ir_case} = create_analysis_ir_case()

      {:ok, program} = Compiler.compile(ir_case)

      analysis_instructions = Enum.filter(program.instructions, &(&1.opcode == "CALL_ANALYSIS"))
      assert length(analysis_instructions) >= 1
    end

    test "preserves task dependencies in instruction order" do
      {:ok, ir_case} = create_ir_case_with_dependencies()

      {:ok, program} = Compiler.compile(ir_case)

      # Find instruction indices
      instructions = program.instructions
      osint_idx = Enum.find_index(instructions, &(&1.opcode == "CALL_OSINT"))
      analysis_idx = Enum.find_index(instructions, &(&1.opcode == "CALL_ANALYSIS"))

      # OSINT should come before ANALYSIS (since analysis depends on osint)
      if osint_idx && analysis_idx do
        assert osint_idx < analysis_idx
      end
    end

    test "returns error for invalid input" do
      assert {:error, _reason} = Compiler.compile(nil)
      assert {:error, _reason} = Compiler.compile(%{})
      assert {:error, _reason} = Compiler.compile("not an ir case")
    end

    test "includes metadata with instruction count" do
      {:ok, ir_case} = create_test_ir_case()

      {:ok, program} = Compiler.compile(ir_case)

      assert program.metadata.instruction_count == length(program.instructions)
      assert program.metadata.register_count == map_size(program.registers)
      assert is_binary(program.metadata.compiler_version)
      assert %DateTime{} = program.metadata.compiled_at
    end

    test "generates labels for task IDs" do
      {:ok, ir_case} = create_ir_case_with_multiple_tasks()

      {:ok, program} = Compiler.compile(ir_case)

      # Labels should map task IDs to instruction indices
      assert map_size(program.labels) >= 1

      Enum.each(program.labels, fn {_label, index} ->
        assert is_integer(index)
        assert index >= 0
      end)
    end
  end

  # ============================================================================
  # Checksum Tests
  # ============================================================================

  describe "checksum generation" do
    test "ir_checksum is deterministic" do
      {:ok, ir_case} = create_test_ir_case()

      {:ok, program1} = Compiler.compile(ir_case)
      {:ok, program2} = Compiler.compile(ir_case)

      assert program1.ir_checksum == program2.ir_checksum
    end

    test "ir_checksum starts with sha256 prefix" do
      {:ok, ir_case} = create_test_ir_case()

      {:ok, program} = Compiler.compile(ir_case)

      assert String.starts_with?(program.ir_checksum, "sha256-")
    end

    test "program_id starts with pvm prefix" do
      {:ok, ir_case} = create_test_ir_case()

      {:ok, program} = Compiler.compile(ir_case)

      assert String.starts_with?(program.program_id, "pvm-")
    end

    test "different input produces different checksums" do
      {:ok, ir_case1} = create_test_ir_case("test1@example.com")
      {:ok, ir_case2} = create_test_ir_case("test2@example.com")

      {:ok, program1} = Compiler.compile(ir_case1)
      {:ok, program2} = Compiler.compile(ir_case2)

      assert program1.ir_checksum != program2.ir_checksum
      assert program1.program_id != program2.program_id
    end
  end

  # ============================================================================
  # Telemetry Tests
  # ============================================================================

  describe "telemetry" do
    test "emits compile start/stop events" do
      handler_id = make_ref()

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic, :pvm, :compile, :start],
          [:prismatic, :pvm, :compile, :stop]
        ],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      {:ok, ir_case} = create_test_ir_case()
      {:ok, _program} = Compiler.compile(ir_case)

      assert_receive {:telemetry, [:prismatic, :pvm, :compile, :start], _measurements, metadata}
      assert is_binary(metadata.case_id)

      assert_receive {:telemetry, [:prismatic, :pvm, :compile, :stop], measurements, metadata}
      assert is_integer(measurements.duration)
      assert metadata.success == true

      :telemetry.detach(handler_id)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_test_ir_case(identifier \\ "test@example.com") do
    IRCase.from_input(
      %{
        identifier: identifier,
        identifier_type: :email
      },
      "session-" <> Ecto.UUID.generate()
    )
  end

  defp create_ir_case_with_multiple_tasks do
    {:ok, ir_case} =
      IRCase.from_input(
        %{
          identifier: "multi@example.com",
          identifier_type: :email
        },
        "session-multi"
      )

    # Add multiple tasks
    ir_case_with_tasks = %{
      ir_case
      | tasks: [
          %{id: "task-1", type: :osint, operation: :email_breach, dependencies: []},
          %{id: "task-2", type: :osint, operation: :social_lookup, dependencies: []},
          %{
            id: "task-3",
            type: :analysis,
            operation: :risk_assessment,
            dependencies: ["task-1", "task-2"]
          }
        ]
    }

    {:ok, ir_case_with_tasks}
  end

  defp create_osint_ir_case do
    {:ok, ir_case} =
      IRCase.from_input(
        %{
          identifier: "osint@example.com",
          identifier_type: :email
        },
        "session-osint"
      )

    ir_case_with_task = %{
      ir_case
      | tasks: [
          %{id: "osint-task", type: :osint, operation: :email_breach, dependencies: []}
        ]
    }

    {:ok, ir_case_with_task}
  end

  defp create_analysis_ir_case do
    {:ok, ir_case} =
      IRCase.from_input(
        %{
          identifier: "analysis@example.com",
          identifier_type: :email
        },
        "session-analysis"
      )

    ir_case_with_tasks = %{
      ir_case
      | tasks: [
          %{id: "fetch-task", type: :osint, operation: :fetch_data, dependencies: []},
          %{
            id: "analysis-task",
            type: :analysis,
            operation: :analyze,
            dependencies: ["fetch-task"]
          }
        ]
    }

    {:ok, ir_case_with_tasks}
  end

  defp create_ir_case_with_dependencies do
    {:ok, ir_case} =
      IRCase.from_input(
        %{
          identifier: "deps@example.com",
          identifier_type: :email
        },
        "session-deps"
      )

    ir_case_with_deps = %{
      ir_case
      | tasks: [
          %{id: "osint-1", type: :osint, operation: :fetch, dependencies: []},
          %{id: "osint-2", type: :osint, operation: :validate, dependencies: ["osint-1"]},
          %{
            id: "analysis-1",
            type: :analysis,
            operation: :analyze,
            dependencies: ["osint-1", "osint-2"]
          }
        ]
    }

    {:ok, ir_case_with_deps}
  end
end
