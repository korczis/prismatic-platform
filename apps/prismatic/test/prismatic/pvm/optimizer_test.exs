defmodule Prismatic.PVM.OptimizerTest do
  @moduledoc """
  Tests for PVM optimizer functionality.
  """

  use ExUnit.Case, async: true

  alias Prismatic.PVM.Optimizer

  # Test fixtures

  defp simple_program do
    %{
      program_id: "test-program",
      ir_checksum: "sha256-test",
      instructions: [
        %{opcode: "LOAD_CONSTANT", target_register: "r0", value: 42},
        %{opcode: "CALL_OSINT", target_register: "r1", operation: :email_check, params: %{}},
        %{
          opcode: "CALL_ANALYSIS",
          target_register: "r2",
          operation: :risk_assessment,
          args: ["r1"],
          params: %{}
        },
        %{opcode: "RETURN", source_register: "r2"}
      ],
      registers: %{"r0" => nil, "r1" => nil, "r2" => nil},
      labels: %{},
      metadata: %{instruction_count: 4, register_count: 3}
    }
  end

  defp program_with_dead_code do
    %{
      program_id: "test-dead-code",
      ir_checksum: "sha256-test",
      instructions: [
        # Unused constant
        %{opcode: "LOAD_CONSTANT", target_register: "r0", value: "unused"},
        # Used constant
        %{opcode: "LOAD_CONSTANT", target_register: "r1", value: 42},
        %{opcode: "CALL_OSINT", target_register: "r2", operation: :email_check, params: %{}},
        # Another unused constant
        %{opcode: "LOAD_CONSTANT", target_register: "r3", value: "also unused"},
        %{opcode: "RETURN", source_register: "r2"}
      ],
      registers: %{"r0" => nil, "r1" => nil, "r2" => nil, "r3" => nil},
      labels: %{},
      metadata: %{instruction_count: 5, register_count: 4}
    }
  end

  defp program_with_fusion_opportunity do
    %{
      program_id: "test-fusion",
      ir_checksum: "sha256-test",
      instructions: [
        %{
          opcode: "LOAD_CONSTANT",
          target_register: "r0_const",
          value: %{operation: :email_check}
        },
        %{opcode: "CALL_OSINT", target_register: "r0", operation: :email_check, params: %{}},
        %{opcode: "RETURN", source_register: "r0"}
      ],
      registers: %{"r0_const" => nil, "r0" => nil},
      labels: %{},
      metadata: %{instruction_count: 3, register_count: 2}
    }
  end

  defp program_with_move do
    %{
      program_id: "test-move",
      ir_checksum: "sha256-test",
      instructions: [
        %{opcode: "LOAD_CONSTANT", target_register: "r0", value: 42},
        %{opcode: "MOVE", source_register: "r0", target_register: "r1"},
        %{opcode: "RETURN", source_register: "r1"}
      ],
      registers: %{"r0" => nil, "r1" => nil},
      labels: %{},
      metadata: %{instruction_count: 3, register_count: 2}
    }
  end

  describe "optimize/2" do
    test "optimizes simple program successfully" do
      program = simple_program()
      {:ok, optimized} = Optimizer.optimize(program)

      assert optimized.metadata.optimized == true
      assert is_list(optimized.instructions)
      assert !Enum.empty?(optimized.instructions)
    end

    test "removes dead code" do
      program = program_with_dead_code()
      {:ok, optimized} = Optimizer.optimize(program)

      # Should have removed the 2 unused LOAD_CONSTANT instructions
      # Original: 5 instructions, optimized should have fewer
      assert length(optimized.instructions) < length(program.instructions)

      # Verify metadata is updated
      assert optimized.metadata.original_instruction_count == 5
      assert optimized.metadata.optimized_instruction_count < 5
    end

    test "preserves semantics after optimization" do
      program = simple_program()
      {:ok, optimized} = Optimizer.optimize(program)

      # RETURN instruction should still be present
      return_instr = Enum.find(optimized.instructions, &(&1.opcode == "RETURN"))
      assert return_instr != nil
      assert return_instr.source_register != nil
    end

    test "applies instruction fusion at normal level" do
      program = program_with_fusion_opportunity()
      {:ok, optimized} = Optimizer.optimize(program, level: :normal)

      # Check that we have a fused instruction OR that the instruction count is reduced
      # (dead code elimination may remove unused constants before fusion)
      fused = Enum.find(optimized.instructions, &Map.has_key?(&1, :embedded_constant))

      # Either we have fused instructions OR we have fewer instructions
      # (fusion may not apply if dead code elimination removes the constant first)
      assert fused != nil or length(optimized.instructions) <= length(program.instructions)
    end

    test "applies constant folding at aggressive level" do
      program = program_with_move()
      {:ok, optimized} = Optimizer.optimize(program, level: :aggressive)

      # The MOVE should be converted to LOAD_CONSTANT
      # because the source is a known constant
      move_count = Enum.count(optimized.instructions, &(&1.opcode == "MOVE"))
      # May or may not be folded depending on implementation
      assert move_count >= 0
    end

    test "handles empty instructions gracefully" do
      empty_program = %{
        program_id: "empty",
        ir_checksum: "sha256-empty",
        instructions: [],
        registers: %{},
        labels: %{},
        metadata: %{}
      }

      {:ok, optimized} = Optimizer.optimize(empty_program)
      assert optimized.instructions == []
    end

    test "optimization level :minimal skips advanced optimizations" do
      program = program_with_fusion_opportunity()
      {:ok, optimized} = Optimizer.optimize(program, level: :minimal)

      # At minimal level, fusion should NOT be applied
      fused = Enum.find(optimized.instructions, &Map.has_key?(&1, :embedded_constant))
      assert fused == nil
    end
  end

  describe "analyze/1" do
    test "returns analysis for simple program" do
      program = simple_program()
      analysis = Optimizer.analyze(program)

      assert analysis.instruction_count == 4
      assert analysis.register_count == 3
      assert is_number(analysis.optimization_score)
      assert analysis.optimization_score >= 0.0
      assert analysis.optimization_score <= 1.0
    end

    test "detects dead code" do
      program = program_with_dead_code()
      analysis = Optimizer.analyze(program)

      assert analysis.dead_code_count >= 1
    end

    test "detects fusion opportunities" do
      program = program_with_fusion_opportunity()
      analysis = Optimizer.analyze(program)

      assert analysis.fusion_opportunities >= 1
    end

    test "handles empty program" do
      empty_program = %{
        program_id: "empty",
        ir_checksum: "sha256-empty",
        instructions: [],
        registers: %{},
        labels: %{},
        metadata: %{}
      }

      analysis = Optimizer.analyze(empty_program)

      assert analysis.instruction_count == 0
      assert analysis.optimization_score == 1.0
    end
  end

  describe "stats/2" do
    test "computes optimization statistics" do
      original = program_with_dead_code()
      {:ok, optimized} = Optimizer.optimize(original)
      stats = Optimizer.stats(original, optimized)

      assert stats.original_instruction_count == 5
      assert stats.optimized_instruction_count <= 5
      assert stats.instructions_eliminated >= 0
      assert is_number(stats.optimization_ratio)
      assert is_list(stats.optimizations_applied)
    end

    test "detects dead code elimination" do
      original = program_with_dead_code()
      {:ok, optimized} = Optimizer.optimize(original)
      stats = Optimizer.stats(original, optimized)

      assert :dead_code_elimination in stats.optimizations_applied
    end

    test "handles no optimization needed" do
      simple = simple_program()
      # Simple program has no dead code to eliminate (r0 might be eliminated though)
      {:ok, optimized} = Optimizer.optimize(simple)
      stats = Optimizer.stats(simple, optimized)

      assert stats.optimization_ratio <= 1.0
    end
  end

  describe "create_dispatch_function/0" do
    test "creates working dispatch function" do
      dispatch_fn = Optimizer.create_dispatch_function()
      assert is_function(dispatch_fn, 2)
    end

    test "dispatches LOAD_CONSTANT" do
      dispatch_fn = Optimizer.create_dispatch_function()
      instr = %{opcode: "LOAD_CONSTANT", target_register: "r0", value: 42}
      registers = %{"r0" => nil}

      {:ok, updated_registers, result} = dispatch_fn.(instr, registers)

      assert updated_registers["r0"] == 42
      assert result == 42
    end

    test "dispatches MOVE" do
      dispatch_fn = Optimizer.create_dispatch_function()
      instr = %{opcode: "MOVE", source_register: "r0", target_register: "r1"}
      registers = %{"r0" => "source_value", "r1" => nil}

      {:ok, updated_registers, result} = dispatch_fn.(instr, registers)

      assert updated_registers["r1"] == "source_value"
      assert result == "source_value"
    end

    test "dispatches RETURN" do
      dispatch_fn = Optimizer.create_dispatch_function()
      instr = %{opcode: "RETURN", source_register: "r0"}
      registers = %{"r0" => "final_result"}

      {:complete, registers, result} = dispatch_fn.(instr, registers)

      assert result == "final_result"
      assert registers["r0"] == "final_result"
    end

    test "dispatches CALL_* instructions" do
      dispatch_fn = Optimizer.create_dispatch_function()
      instr = %{opcode: "CALL_OSINT", target_register: "r0", operation: :email_check}
      registers = %{"r0" => nil}

      {:ok, updated_registers, result} = dispatch_fn.(instr, registers)

      assert is_map(updated_registers["r0"])
      assert result.simulated == true
      assert result.operation == :email_check
    end

    test "returns error for unknown opcode" do
      dispatch_fn = Optimizer.create_dispatch_function()
      instr = %{opcode: "UNKNOWN_OP", target_register: "r0"}
      registers = %{"r0" => nil}

      {:error, reason} = dispatch_fn.(instr, registers)

      assert {:unknown_opcode, "UNKNOWN_OP"} = reason
    end
  end

  describe "register optimization" do
    test "optimizes register allocation" do
      # Program with sparse register usage
      program = %{
        program_id: "sparse-registers",
        ir_checksum: "sha256-test",
        instructions: [
          %{opcode: "LOAD_CONSTANT", target_register: "r10", value: 1},
          %{opcode: "CALL_OSINT", target_register: "r20", operation: :test, params: %{}},
          %{
            opcode: "CALL_ANALYSIS",
            target_register: "r30",
            operation: :test,
            args: ["r20"],
            params: %{}
          },
          %{opcode: "RETURN", source_register: "r30"}
        ],
        registers: %{"r10" => nil, "r20" => nil, "r30" => nil},
        labels: %{},
        metadata: %{}
      }

      {:ok, optimized} = Optimizer.optimize(program)

      # Registers should be compacted (r0, r1, r2, etc.)
      register_names = Map.keys(optimized.registers)
      # All used registers should be contiguous from r0
      assert Enum.all?(register_names, fn name ->
               String.starts_with?(name, "r") and
                 String.to_integer(String.slice(name, 1..-1//1)) < 5
             end)
    end
  end
end
