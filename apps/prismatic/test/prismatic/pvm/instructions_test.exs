defmodule Prismatic.PVM.InstructionsTest do
  @moduledoc """
  Tests for PVM extended instruction set.
  """

  use ExUnit.Case, async: true

  alias Prismatic.PVM.Instructions

  # Test engine struct helper
  defp make_engine(registers, labels \\ %{}) do
    %{
      registers: registers,
      program: %{"labels" => labels}
    }
  end

  describe "execute_branch/2" do
    test "branches to target_pc" do
      engine = make_engine(%{"r0" => 42})
      instruction = %{"opcode" => "BRANCH", "target_pc" => 5}

      assert {:branch, 5} = Instructions.execute_branch(engine, instruction)
    end

    test "branches to target_label" do
      engine = make_engine(%{"r0" => 42}, %{"loop_start" => 10})
      instruction = %{"opcode" => "BRANCH", "target_label" => "loop_start"}

      assert {:branch, 10} = Instructions.execute_branch(engine, instruction)
    end

    test "returns error for missing label" do
      engine = make_engine(%{"r0" => 42}, %{})
      instruction = %{"opcode" => "BRANCH", "target_label" => "nonexistent"}

      assert {:error, {:label_not_found, "nonexistent"}} =
               Instructions.execute_branch(engine, instruction)
    end

    test "returns error for invalid target_pc" do
      engine = make_engine(%{"r0" => 42})
      instruction = %{"opcode" => "BRANCH", "target_pc" => -1}

      assert {:error, {:invalid_target_pc, -1}} =
               Instructions.execute_branch(engine, instruction)
    end

    test "returns error for missing branch target" do
      engine = make_engine(%{"r0" => 42})
      instruction = %{"opcode" => "BRANCH"}

      assert {:error, :missing_branch_target} =
               Instructions.execute_branch(engine, instruction)
    end
  end

  describe "execute_branch_if_true/2" do
    test "branches when condition is true" do
      engine = make_engine(%{"r0" => true}, %{"target" => 15})

      instruction = %{
        "opcode" => "BRANCH_IF_TRUE",
        "condition_register" => "r0",
        "target_label" => "target"
      }

      assert {:branch, 15} = Instructions.execute_branch_if_true(engine, instruction)
    end

    test "branches when condition is truthy (non-nil, non-false)" do
      engine = make_engine(%{"r0" => "some_value"}, %{"target" => 15})

      instruction = %{
        "opcode" => "BRANCH_IF_TRUE",
        "condition_register" => "r0",
        "target_label" => "target"
      }

      assert {:branch, 15} = Instructions.execute_branch_if_true(engine, instruction)
    end

    test "does not branch when condition is false" do
      engine = make_engine(%{"r0" => false}, %{"target" => 15})

      instruction = %{
        "opcode" => "BRANCH_IF_TRUE",
        "condition_register" => "r0",
        "target_label" => "target"
      }

      assert {:ok, %{"r0" => false}, :no_branch} =
               Instructions.execute_branch_if_true(engine, instruction)
    end

    test "does not branch when condition is nil" do
      engine = make_engine(%{"r0" => nil}, %{"target" => 15})

      instruction = %{
        "opcode" => "BRANCH_IF_TRUE",
        "condition_register" => "r0",
        "target_label" => "target"
      }

      assert {:ok, %{"r0" => nil}, :no_branch} =
               Instructions.execute_branch_if_true(engine, instruction)
    end
  end

  describe "execute_branch_if_false/2" do
    test "branches when condition is false" do
      engine = make_engine(%{"r0" => false}, %{"target" => 20})

      instruction = %{
        "opcode" => "BRANCH_IF_FALSE",
        "condition_register" => "r0",
        "target_label" => "target"
      }

      assert {:branch, 20} = Instructions.execute_branch_if_false(engine, instruction)
    end

    test "branches when condition is nil" do
      engine = make_engine(%{"r0" => nil}, %{"target" => 20})

      instruction = %{
        "opcode" => "BRANCH_IF_FALSE",
        "condition_register" => "r0",
        "target_label" => "target"
      }

      assert {:branch, 20} = Instructions.execute_branch_if_false(engine, instruction)
    end

    test "does not branch when condition is true" do
      engine = make_engine(%{"r0" => true}, %{"target" => 20})

      instruction = %{
        "opcode" => "BRANCH_IF_FALSE",
        "condition_register" => "r0",
        "target_label" => "target"
      }

      assert {:ok, %{"r0" => true}, :no_branch} =
               Instructions.execute_branch_if_false(engine, instruction)
    end

    test "does not branch when condition is truthy" do
      engine = make_engine(%{"r0" => 42}, %{"target" => 20})

      instruction = %{
        "opcode" => "BRANCH_IF_FALSE",
        "condition_register" => "r0",
        "target_label" => "target"
      }

      assert {:ok, %{"r0" => 42}, :no_branch} =
               Instructions.execute_branch_if_false(engine, instruction)
    end
  end

  describe "execute_branch_if_eq/2" do
    test "branches when values are equal" do
      engine = make_engine(%{"r0" => 42, "r1" => 42}, %{"equal" => 25})

      instruction = %{
        "opcode" => "BRANCH_IF_EQ",
        "operand_a" => "r0",
        "operand_b" => "r1",
        "target_label" => "equal"
      }

      assert {:branch, 25} = Instructions.execute_branch_if_eq(engine, instruction)
    end

    test "does not branch when values are not equal" do
      engine = make_engine(%{"r0" => 42, "r1" => 100}, %{"equal" => 25})

      instruction = %{
        "opcode" => "BRANCH_IF_EQ",
        "operand_a" => "r0",
        "operand_b" => "r1",
        "target_label" => "equal"
      }

      assert {:ok, _, :no_branch} = Instructions.execute_branch_if_eq(engine, instruction)
    end
  end

  describe "execute_branch_if_gt/2" do
    test "branches when first value is greater" do
      engine = make_engine(%{"r0" => 100, "r1" => 42}, %{"greater" => 30})

      instruction = %{
        "opcode" => "BRANCH_IF_GT",
        "operand_a" => "r0",
        "operand_b" => "r1",
        "target_label" => "greater"
      }

      assert {:branch, 30} = Instructions.execute_branch_if_gt(engine, instruction)
    end

    test "does not branch when values are equal" do
      engine = make_engine(%{"r0" => 42, "r1" => 42}, %{"greater" => 30})

      instruction = %{
        "opcode" => "BRANCH_IF_GT",
        "operand_a" => "r0",
        "operand_b" => "r1",
        "target_label" => "greater"
      }

      assert {:ok, _, :no_branch} = Instructions.execute_branch_if_gt(engine, instruction)
    end

    test "does not branch when first value is less" do
      engine = make_engine(%{"r0" => 10, "r1" => 42}, %{"greater" => 30})

      instruction = %{
        "opcode" => "BRANCH_IF_GT",
        "operand_a" => "r0",
        "operand_b" => "r1",
        "target_label" => "greater"
      }

      assert {:ok, _, :no_branch} = Instructions.execute_branch_if_gt(engine, instruction)
    end
  end

  describe "execute_branch_if_lt/2" do
    test "branches when first value is less" do
      engine = make_engine(%{"r0" => 10, "r1" => 42}, %{"less" => 35})

      instruction = %{
        "opcode" => "BRANCH_IF_LT",
        "operand_a" => "r0",
        "operand_b" => "r1",
        "target_label" => "less"
      }

      assert {:branch, 35} = Instructions.execute_branch_if_lt(engine, instruction)
    end

    test "does not branch when values are equal" do
      engine = make_engine(%{"r0" => 42, "r1" => 42}, %{"less" => 35})

      instruction = %{
        "opcode" => "BRANCH_IF_LT",
        "operand_a" => "r0",
        "operand_b" => "r1",
        "target_label" => "less"
      }

      assert {:ok, _, :no_branch} = Instructions.execute_branch_if_lt(engine, instruction)
    end

    test "does not branch when first value is greater" do
      engine = make_engine(%{"r0" => 100, "r1" => 42}, %{"less" => 35})

      instruction = %{
        "opcode" => "BRANCH_IF_LT",
        "operand_a" => "r0",
        "operand_b" => "r1",
        "target_label" => "less"
      }

      assert {:ok, _, :no_branch} = Instructions.execute_branch_if_lt(engine, instruction)
    end
  end

  describe "execute_compare/2" do
    test "compares equal numbers" do
      engine = make_engine(%{"r0" => 42, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare(engine, instruction)

      assert result == :eq
      assert registers["r2"] == :eq
    end

    test "compares less than numbers" do
      engine = make_engine(%{"r0" => 10, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare(engine, instruction)

      assert result == :lt
      assert registers["r2"] == :lt
    end

    test "compares greater than numbers" do
      engine = make_engine(%{"r0" => 100, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare(engine, instruction)

      assert result == :gt
      assert registers["r2"] == :gt
    end

    test "compares strings" do
      engine = make_engine(%{"r0" => "apple", "r1" => "banana", "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare(engine, instruction)

      assert result == :lt
      assert registers["r2"] == :lt
    end

    test "compares atoms" do
      engine = make_engine(%{"r0" => :apple, "r1" => :banana, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare(engine, instruction)

      assert result == :lt
      assert registers["r2"] == :lt
    end

    test "compares nil values" do
      engine = make_engine(%{"r0" => nil, "r1" => nil, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare(engine, instruction)

      assert result == :eq
      assert registers["r2"] == :eq
    end

    test "nil is less than any value" do
      engine = make_engine(%{"r0" => nil, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare(engine, instruction)

      assert result == :lt
      assert registers["r2"] == :lt
    end
  end

  describe "execute_compare_eq/2" do
    test "returns true when equal" do
      engine = make_engine(%{"r0" => 42, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE_EQ",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare_eq(engine, instruction)

      assert result == true
      assert registers["r2"] == true
    end

    test "returns false when not equal" do
      engine = make_engine(%{"r0" => 42, "r1" => 100, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE_EQ",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare_eq(engine, instruction)

      assert result == false
      assert registers["r2"] == false
    end
  end

  describe "execute_compare_gt/2" do
    test "returns true when greater" do
      engine = make_engine(%{"r0" => 100, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE_GT",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare_gt(engine, instruction)

      assert result == true
      assert registers["r2"] == true
    end

    test "returns false when not greater" do
      engine = make_engine(%{"r0" => 10, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE_GT",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare_gt(engine, instruction)

      assert result == false
      assert registers["r2"] == false
    end
  end

  describe "execute_compare_lt/2" do
    test "returns true when less" do
      engine = make_engine(%{"r0" => 10, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE_LT",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare_lt(engine, instruction)

      assert result == true
      assert registers["r2"] == true
    end

    test "returns false when not less" do
      engine = make_engine(%{"r0" => 100, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE_LT",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare_lt(engine, instruction)

      assert result == false
      assert registers["r2"] == false
    end
  end

  describe "execute_compare_nil/2" do
    test "returns true when value is nil" do
      engine = make_engine(%{"r0" => nil, "r1" => nil})

      instruction = %{
        "opcode" => "COMPARE_NIL",
        "target_register" => "r1",
        "source_register" => "r0"
      }

      {:ok, registers, result} = Instructions.execute_compare_nil(engine, instruction)

      assert result == true
      assert registers["r1"] == true
    end

    test "returns false when value is not nil" do
      engine = make_engine(%{"r0" => 42, "r1" => nil})

      instruction = %{
        "opcode" => "COMPARE_NIL",
        "target_register" => "r1",
        "source_register" => "r0"
      }

      {:ok, registers, result} = Instructions.execute_compare_nil(engine, instruction)

      assert result == false
      assert registers["r1"] == false
    end
  end

  describe "execute_noop/2" do
    test "returns registers unchanged" do
      engine = make_engine(%{"r0" => 42, "r1" => "test"})
      instruction = %{"opcode" => "NOOP"}

      {:ok, registers, result} = Instructions.execute_noop(engine, instruction)

      assert result == :noop
      assert registers == %{"r0" => 42, "r1" => "test"}
    end
  end

  describe "execute_halt/2" do
    test "returns halt with default reason" do
      engine = make_engine(%{"r0" => 42})
      instruction = %{"opcode" => "HALT"}

      assert {:halt, :explicit_halt} = Instructions.execute_halt(engine, instruction)
    end

    test "returns halt with custom reason" do
      engine = make_engine(%{"r0" => 42})
      instruction = %{"opcode" => "HALT", "reason" => :user_interrupt}

      assert {:halt, :user_interrupt} = Instructions.execute_halt(engine, instruction)
    end
  end

  describe "execute_debug/2" do
    test "logs debug message and returns unchanged registers" do
      engine = make_engine(%{"r0" => 42, "r1" => "test"})

      instruction = %{
        "opcode" => "DEBUG",
        "message" => "Test debug message",
        "registers" => ["r0", "r1"]
      }

      {:ok, registers, result} = Instructions.execute_debug(engine, instruction)

      assert result == :debug_logged
      assert registers == %{"r0" => 42, "r1" => "test"}
    end

    test "handles missing message and registers" do
      engine = make_engine(%{"r0" => 42})
      instruction = %{"opcode" => "DEBUG"}

      {:ok, registers, result} = Instructions.execute_debug(engine, instruction)

      assert result == :debug_logged
      assert registers == %{"r0" => 42}
    end
  end

  describe "dispatch/2" do
    test "dispatches BRANCH" do
      engine = make_engine(%{}, %{"target" => 10})
      instruction = %{"opcode" => "BRANCH", "target_label" => "target"}

      assert {:branch, 10} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches BRANCH_IF_TRUE" do
      engine = make_engine(%{"r0" => true}, %{"target" => 10})

      instruction = %{
        "opcode" => "BRANCH_IF_TRUE",
        "condition_register" => "r0",
        "target_label" => "target"
      }

      assert {:branch, 10} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches BRANCH_IF_FALSE" do
      engine = make_engine(%{"r0" => false}, %{"target" => 10})

      instruction = %{
        "opcode" => "BRANCH_IF_FALSE",
        "condition_register" => "r0",
        "target_label" => "target"
      }

      assert {:branch, 10} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches BRANCH_IF_EQ" do
      engine = make_engine(%{"r0" => 42, "r1" => 42}, %{"target" => 10})

      instruction = %{
        "opcode" => "BRANCH_IF_EQ",
        "operand_a" => "r0",
        "operand_b" => "r1",
        "target_label" => "target"
      }

      assert {:branch, 10} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches BRANCH_IF_GT" do
      engine = make_engine(%{"r0" => 100, "r1" => 42}, %{"target" => 10})

      instruction = %{
        "opcode" => "BRANCH_IF_GT",
        "operand_a" => "r0",
        "operand_b" => "r1",
        "target_label" => "target"
      }

      assert {:branch, 10} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches BRANCH_IF_LT" do
      engine = make_engine(%{"r0" => 10, "r1" => 42}, %{"target" => 10})

      instruction = %{
        "opcode" => "BRANCH_IF_LT",
        "operand_a" => "r0",
        "operand_b" => "r1",
        "target_label" => "target"
      }

      assert {:branch, 10} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches COMPARE" do
      engine = make_engine(%{"r0" => 42, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      assert {:ok, %{"r2" => :eq}, :eq} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches COMPARE_EQ" do
      engine = make_engine(%{"r0" => 42, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE_EQ",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      assert {:ok, %{"r2" => true}, true} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches COMPARE_GT" do
      engine = make_engine(%{"r0" => 100, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE_GT",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      assert {:ok, %{"r2" => true}, true} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches COMPARE_LT" do
      engine = make_engine(%{"r0" => 10, "r1" => 42, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE_LT",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      assert {:ok, %{"r2" => true}, true} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches COMPARE_NIL" do
      engine = make_engine(%{"r0" => nil, "r1" => nil})

      instruction = %{
        "opcode" => "COMPARE_NIL",
        "target_register" => "r1",
        "source_register" => "r0"
      }

      assert {:ok, %{"r1" => true}, true} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches NOOP" do
      engine = make_engine(%{"r0" => 42})
      instruction = %{"opcode" => "NOOP"}

      assert {:ok, %{"r0" => 42}, :noop} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches HALT" do
      engine = make_engine(%{"r0" => 42})
      instruction = %{"opcode" => "HALT", "reason" => :test_halt}

      assert {:halt, :test_halt} = Instructions.dispatch(engine, instruction)
    end

    test "dispatches DEBUG" do
      engine = make_engine(%{"r0" => 42})
      instruction = %{"opcode" => "DEBUG", "message" => "test"}

      assert {:ok, %{"r0" => 42}, :debug_logged} = Instructions.dispatch(engine, instruction)
    end

    test "returns error for unknown opcode" do
      engine = make_engine(%{"r0" => 42})
      instruction = %{"opcode" => "UNKNOWN_INSTRUCTION"}

      assert {:error, {:unknown_extended_opcode, "UNKNOWN_INSTRUCTION"}} =
               Instructions.dispatch(engine, instruction)
    end
  end

  describe "edge cases" do
    test "handles floating point comparisons" do
      engine = make_engine(%{"r0" => 3.14, "r1" => 2.71, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare(engine, instruction)

      assert result == :gt
      assert registers["r2"] == :gt
    end

    test "handles mixed numeric types" do
      engine = make_engine(%{"r0" => 42, "r1" => 42.0, "r2" => nil})

      instruction = %{
        "opcode" => "COMPARE_EQ",
        "target_register" => "r2",
        "operand_a" => "r0",
        "operand_b" => "r1"
      }

      {:ok, registers, result} = Instructions.execute_compare_eq(engine, instruction)

      # Elixir's == returns true for 42 == 42.0
      assert result == true
      assert registers["r2"] == true
    end

    test "branch with zero target_pc is valid" do
      engine = make_engine(%{"r0" => 42})
      instruction = %{"opcode" => "BRANCH", "target_pc" => 0}

      assert {:branch, 0} = Instructions.execute_branch(engine, instruction)
    end

    test "handles empty labels map" do
      engine = %{
        registers: %{"r0" => 42},
        program: %{}
      }

      instruction = %{"opcode" => "BRANCH", "target_label" => "test"}

      assert {:error, {:label_not_found, "test"}} =
               Instructions.execute_branch(engine, instruction)
    end
  end
end
