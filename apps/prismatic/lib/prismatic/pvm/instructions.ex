defmodule Prismatic.PVM.Instructions do
  @moduledoc """
  Extended instruction set for the PVM execution engine.

  This module provides implementations for extended instructions beyond the
  basic instruction set, including:

  - **BRANCH**: Unconditional and conditional jumps
  - **COMPARE**: Comparison operations for conditions
  - **JUMP_IF_TRUE/JUMP_IF_FALSE**: Conditional control flow
  - **NOOP**: No-operation placeholder
  - **HALT**: Explicit execution stop

  ## Instruction Categories

  ### Control Flow Instructions

  | Opcode | Description | Format |
  |--------|-------------|--------|
  | `BRANCH` | Unconditional jump | `{target_label}` |
  | `BRANCH_IF_TRUE` | Jump if register is truthy | `{condition_reg, target_label}` |
  | `BRANCH_IF_FALSE` | Jump if register is falsy | `{condition_reg, target_label}` |
  | `BRANCH_IF_EQ` | Jump if comparison equal | `{reg_a, reg_b, target_label}` |
  | `BRANCH_IF_GT` | Jump if greater than | `{reg_a, reg_b, target_label}` |
  | `BRANCH_IF_LT` | Jump if less than | `{reg_a, reg_b, target_label}` |

  ### Comparison Instructions

  | Opcode | Description | Format |
  |--------|-------------|--------|
  | `COMPARE` | Compare two values | `{target_reg, reg_a, reg_b}` |
  | `COMPARE_EQ` | Equality comparison | `{target_reg, reg_a, reg_b}` |
  | `COMPARE_GT` | Greater than | `{target_reg, reg_a, reg_b}` |
  | `COMPARE_LT` | Less than | `{target_reg, reg_a, reg_b}` |
  | `COMPARE_NIL` | Nil check | `{target_reg, source_reg}` |

  ### Utility Instructions

  | Opcode | Description | Format |
  |--------|-------------|--------|
  | `NOOP` | No operation | `{}` |
  | `HALT` | Stop execution | `{reason}` |
  | `DEBUG` | Debug output | `{message, registers}` |

  ## Usage

      # Execute a branch instruction
      {:branch, new_pc} = Instructions.execute_branch(engine, instruction)

      # Execute a comparison
      {:ok, registers, result} = Instructions.execute_compare(engine, instruction)

  ## Integration with Engine

  These instructions are designed to integrate with the main PVM engine
  through pattern matching on the opcode. The engine should handle the
  special return values for control flow instructions.

  """

  require Logger

  alias Prismatic.PVM.Engine

  @typedoc "Instruction execution result"
  @type exec_result ::
          {:ok, map(), term()}
          | {:branch, non_neg_integer()}
          | {:halt, atom()}
          | {:error, term()}

  @typedoc "Branch instruction"
  @type branch_instruction :: %{
          opcode: String.t(),
          target_label: String.t() | nil,
          target_pc: non_neg_integer() | nil,
          condition_register: String.t() | nil
        }

  @typedoc "Compare instruction"
  @type compare_instruction :: %{
          opcode: String.t(),
          target_register: String.t(),
          operand_a: String.t(),
          operand_b: String.t() | nil
        }

  # Branch Instructions

  @doc """
  Execute BRANCH instruction (unconditional jump).

  ## Parameters

  - `engine` - Current engine state
  - `instruction` - Branch instruction with target_label or target_pc

  ## Returns

  - `{:branch, new_pc}` - Jump to new program counter
  - `{:error, reason}` - Branch failed

  ## Example

      instruction = %{opcode: "BRANCH", target_label: "loop_start"}
      {:branch, 5} = Instructions.execute_branch(engine, instruction)

  """
  @spec execute_branch(Engine.t(), map()) :: {:branch, non_neg_integer()} | {:error, term()}
  def execute_branch(engine, instruction) do
    target = get_branch_target(engine, instruction)

    case target do
      {:ok, pc} -> {:branch, pc}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Execute BRANCH_IF_TRUE instruction (conditional jump).

  Jumps to target if the condition register contains a truthy value.

  ## Parameters

  - `engine` - Current engine state
  - `instruction` - Branch instruction with condition_register and target

  ## Returns

  - `{:branch, new_pc}` - Jump (condition true)
  - `{:ok, registers, :no_branch}` - Continue (condition false)
  - `{:error, reason}` - Error

  """
  @spec execute_branch_if_true(Engine.t(), map()) ::
          {:branch, non_neg_integer()} | {:ok, map(), atom()} | {:error, term()}
  def execute_branch_if_true(engine, instruction) do
    condition_reg = instruction["condition_register"]
    condition_value = Map.get(engine.registers, condition_reg)

    if truthy?(condition_value) do
      execute_branch(engine, instruction)
    else
      {:ok, engine.registers, :no_branch}
    end
  end

  @doc """
  Execute BRANCH_IF_FALSE instruction (conditional jump).

  Jumps to target if the condition register contains a falsy value.

  ## Parameters

  - `engine` - Current engine state
  - `instruction` - Branch instruction with condition_register and target

  ## Returns

  - `{:branch, new_pc}` - Jump (condition false)
  - `{:ok, registers, :no_branch}` - Continue (condition true)
  - `{:error, reason}` - Error

  """
  @spec execute_branch_if_false(Engine.t(), map()) ::
          {:branch, non_neg_integer()} | {:ok, map(), atom()} | {:error, term()}
  def execute_branch_if_false(engine, instruction) do
    condition_reg = instruction["condition_register"]
    condition_value = Map.get(engine.registers, condition_reg)

    if falsy?(condition_value) do
      execute_branch(engine, instruction)
    else
      {:ok, engine.registers, :no_branch}
    end
  end

  @doc """
  Execute BRANCH_IF_EQ instruction (branch if equal).

  Jumps to target if two register values are equal.

  """
  @spec execute_branch_if_eq(Engine.t(), map()) ::
          {:branch, non_neg_integer()} | {:ok, map(), atom()} | {:error, term()}
  def execute_branch_if_eq(engine, instruction) do
    reg_a = instruction["operand_a"]
    reg_b = instruction["operand_b"]
    value_a = Map.get(engine.registers, reg_a)
    value_b = Map.get(engine.registers, reg_b)

    if value_a == value_b do
      execute_branch(engine, instruction)
    else
      {:ok, engine.registers, :no_branch}
    end
  end

  @doc """
  Execute BRANCH_IF_GT instruction (branch if greater than).

  """
  @spec execute_branch_if_gt(Engine.t(), map()) ::
          {:branch, non_neg_integer()} | {:ok, map(), atom()} | {:error, term()}
  def execute_branch_if_gt(engine, instruction) do
    reg_a = instruction["operand_a"]
    reg_b = instruction["operand_b"]
    value_a = Map.get(engine.registers, reg_a)
    value_b = Map.get(engine.registers, reg_b)

    if compare_values(value_a, value_b) == :gt do
      execute_branch(engine, instruction)
    else
      {:ok, engine.registers, :no_branch}
    end
  end

  @doc """
  Execute BRANCH_IF_LT instruction (branch if less than).

  """
  @spec execute_branch_if_lt(Engine.t(), map()) ::
          {:branch, non_neg_integer()} | {:ok, map(), atom()} | {:error, term()}
  def execute_branch_if_lt(engine, instruction) do
    reg_a = instruction["operand_a"]
    reg_b = instruction["operand_b"]
    value_a = Map.get(engine.registers, reg_a)
    value_b = Map.get(engine.registers, reg_b)

    if compare_values(value_a, value_b) == :lt do
      execute_branch(engine, instruction)
    else
      {:ok, engine.registers, :no_branch}
    end
  end

  # Comparison Instructions

  @doc """
  Execute COMPARE instruction.

  Compares two values and stores result (:lt, :eq, :gt) in target register.

  ## Parameters

  - `engine` - Current engine state
  - `instruction` - Compare instruction

  ## Returns

  - `{:ok, registers, comparison_result}` - Comparison complete

  ## Example

      instruction = %{
        opcode: "COMPARE",
        target_register: "r3",
        operand_a: "r1",
        operand_b: "r2"
      }
      {:ok, registers, :gt} = Instructions.execute_compare(engine, instruction)

  """
  @spec execute_compare(Engine.t(), map()) :: {:ok, map(), atom()} | {:error, term()}
  def execute_compare(engine, instruction) do
    target = instruction["target_register"]
    reg_a = instruction["operand_a"]
    reg_b = instruction["operand_b"]

    value_a = Map.get(engine.registers, reg_a)
    value_b = Map.get(engine.registers, reg_b)

    result = compare_values(value_a, value_b)
    updated_registers = Map.put(engine.registers, target, result)

    {:ok, updated_registers, result}
  end

  @doc """
  Execute COMPARE_EQ instruction.

  Compares two values for equality and stores boolean in target register.

  """
  @spec execute_compare_eq(Engine.t(), map()) :: {:ok, map(), boolean()} | {:error, term()}
  def execute_compare_eq(engine, instruction) do
    target = instruction["target_register"]
    reg_a = instruction["operand_a"]
    reg_b = instruction["operand_b"]

    value_a = Map.get(engine.registers, reg_a)
    value_b = Map.get(engine.registers, reg_b)

    result = value_a == value_b
    updated_registers = Map.put(engine.registers, target, result)

    {:ok, updated_registers, result}
  end

  @doc """
  Execute COMPARE_GT instruction.

  Tests if first operand is greater than second.

  """
  @spec execute_compare_gt(Engine.t(), map()) :: {:ok, map(), boolean()} | {:error, term()}
  def execute_compare_gt(engine, instruction) do
    target = instruction["target_register"]
    reg_a = instruction["operand_a"]
    reg_b = instruction["operand_b"]

    value_a = Map.get(engine.registers, reg_a)
    value_b = Map.get(engine.registers, reg_b)

    result = compare_values(value_a, value_b) == :gt
    updated_registers = Map.put(engine.registers, target, result)

    {:ok, updated_registers, result}
  end

  @doc """
  Execute COMPARE_LT instruction.

  Tests if first operand is less than second.

  """
  @spec execute_compare_lt(Engine.t(), map()) :: {:ok, map(), boolean()} | {:error, term()}
  def execute_compare_lt(engine, instruction) do
    target = instruction["target_register"]
    reg_a = instruction["operand_a"]
    reg_b = instruction["operand_b"]

    value_a = Map.get(engine.registers, reg_a)
    value_b = Map.get(engine.registers, reg_b)

    result = compare_values(value_a, value_b) == :lt
    updated_registers = Map.put(engine.registers, target, result)

    {:ok, updated_registers, result}
  end

  @doc """
  Execute COMPARE_NIL instruction.

  Tests if operand is nil.

  """
  @spec execute_compare_nil(Engine.t(), map()) :: {:ok, map(), boolean()} | {:error, term()}
  def execute_compare_nil(engine, instruction) do
    target = instruction["target_register"]
    source = instruction["source_register"]

    value = Map.get(engine.registers, source)
    result = is_nil(value)
    updated_registers = Map.put(engine.registers, target, result)

    {:ok, updated_registers, result}
  end

  # Utility Instructions

  @doc """
  Execute NOOP instruction.

  No operation - advances PC without side effects.

  """
  @spec execute_noop(Engine.t(), map()) :: {:ok, map(), :noop}
  def execute_noop(engine, _instruction) do
    {:ok, engine.registers, :noop}
  end

  @doc """
  Execute HALT instruction.

  Explicitly stops execution with optional reason.

  """
  @spec execute_halt(Engine.t(), map()) :: {:halt, atom()}
  def execute_halt(_engine, instruction) do
    reason = instruction["reason"] || :explicit_halt
    {:halt, reason}
  end

  @doc """
  Execute DEBUG instruction.

  Logs debug information without affecting execution.

  """
  @spec execute_debug(Engine.t(), map()) :: {:ok, map(), :debug_logged}
  def execute_debug(engine, instruction) do
    message = instruction["message"] || "Debug"
    registers_to_log = instruction["registers"] || []

    logged_values =
      Enum.map(registers_to_log, fn reg ->
        {reg, Map.get(engine.registers, reg)}
      end)

    Logger.debug("[PVM DEBUG] #{message}: #{inspect(logged_values)}")

    {:ok, engine.registers, :debug_logged}
  end

  # Dispatch function for extended instructions

  @doc """
  Dispatch extended instruction execution.

  Called by the engine for instructions not in the core set.

  ## Parameters

  - `engine` - Current engine state
  - `instruction` - Instruction to execute

  ## Returns

  Execution result specific to the instruction type

  """
  @spec dispatch(Engine.t(), map()) :: exec_result()
  def dispatch(engine, instruction) do
    case instruction["opcode"] do
      # Branch instructions
      "BRANCH" -> execute_branch(engine, instruction)
      "BRANCH_IF_TRUE" -> execute_branch_if_true(engine, instruction)
      "BRANCH_IF_FALSE" -> execute_branch_if_false(engine, instruction)
      "BRANCH_IF_EQ" -> execute_branch_if_eq(engine, instruction)
      "BRANCH_IF_GT" -> execute_branch_if_gt(engine, instruction)
      "BRANCH_IF_LT" -> execute_branch_if_lt(engine, instruction)
      # Comparison instructions
      "COMPARE" -> execute_compare(engine, instruction)
      "COMPARE_EQ" -> execute_compare_eq(engine, instruction)
      "COMPARE_GT" -> execute_compare_gt(engine, instruction)
      "COMPARE_LT" -> execute_compare_lt(engine, instruction)
      "COMPARE_NIL" -> execute_compare_nil(engine, instruction)
      # Utility instructions
      "NOOP" -> execute_noop(engine, instruction)
      "HALT" -> execute_halt(engine, instruction)
      "DEBUG" -> execute_debug(engine, instruction)
      # Unknown
      opcode -> {:error, {:unknown_extended_opcode, opcode}}
    end
  end

  # Private helpers

  @spec get_branch_target(Engine.t(), map()) :: {:ok, non_neg_integer()} | {:error, term()}
  defp get_branch_target(engine, instruction) do
    cond do
      # Direct PC target
      instruction["target_pc"] != nil ->
        pc = instruction["target_pc"]

        if is_integer(pc) and pc >= 0 do
          {:ok, pc}
        else
          {:error, {:invalid_target_pc, pc}}
        end

      # Label target
      instruction["target_label"] != nil ->
        label = instruction["target_label"]
        labels = engine.program["labels"] || %{}

        case Map.get(labels, label) do
          nil -> {:error, {:label_not_found, label}}
          pc -> {:ok, pc}
        end

      true ->
        {:error, :missing_branch_target}
    end
  end

  @spec truthy?(term()) :: boolean()
  defp truthy?(nil), do: false
  defp truthy?(false), do: false
  defp truthy?(_), do: true

  @spec falsy?(term()) :: boolean()
  defp falsy?(value), do: not truthy?(value)

  @spec compare_values(term(), term()) :: :lt | :eq | :gt
  defp compare_values(a, b) when is_number(a) and is_number(b) do
    cond do
      a < b -> :lt
      a > b -> :gt
      true -> :eq
    end
  end

  defp compare_values(a, b) when is_binary(a) and is_binary(b) do
    cond do
      a < b -> :lt
      a > b -> :gt
      true -> :eq
    end
  end

  defp compare_values(a, b) when is_atom(a) and is_atom(b) do
    a_str = Atom.to_string(a)
    b_str = Atom.to_string(b)

    cond do
      a_str < b_str -> :lt
      a_str > b_str -> :gt
      true -> :eq
    end
  end

  defp compare_values(nil, nil), do: :eq
  defp compare_values(nil, _), do: :lt
  defp compare_values(_, nil), do: :gt

  defp compare_values(a, b) do
    # For other types, use Erlang term ordering
    cond do
      a < b -> :lt
      a > b -> :gt
      true -> :eq
    end
  end
end
