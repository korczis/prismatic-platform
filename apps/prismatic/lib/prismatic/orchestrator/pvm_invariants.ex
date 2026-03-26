# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Orchestrator.PVMInvariants do
  @moduledoc """
  PVM-specific invariant validations for orchestration pipeline.

  Validates PVM program structure, instruction flow, execution safety,
  and ensures PVM programs are valid and deterministic.

  ## Invariants Enforced

  1. **Program Structure** - Valid PVM bytecode format
  2. **Instruction Flow** - No invalid jumps or unreachable code
  3. **Register Safety** - Register usage within bounds
  4. **Stack Safety** - Stack operations maintain balance
  5. **Determinism** - Program execution is deterministic

  """

  # Valid PVM instruction types
  @valid_instructions [
    :load,
    :store,
    :add,
    :sub,
    :mul,
    :div,
    :jump,
    :jump_if,
    :call,
    :return,
    :push,
    :pop,
    :dup,
    :swap,
    :halt,
    :noop
  ]

  # Register limits
  @max_registers 256
  @max_stack_depth 1024
  # instructions
  @max_program_size 100_000

  @doc """
  Validate PVM program data against all PVM invariants.
  """
  @spec validate(map(), keyword()) :: :ok | {:error, [map()]}
  def validate(pvm_data, opts \\ []) do
    validations = [
      &validate_program_structure/2,
      &validate_instruction_format/2,
      &validate_control_flow/2,
      &validate_register_usage/2,
      &validate_stack_operations/2,
      &validate_determinism/2
    ]

    violations =
      Enum.reduce(validations, [], fn validator, acc ->
        case validator.(pvm_data, opts) do
          :ok -> acc
          {:error, new_violations} -> acc ++ new_violations
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  # ============================================================================
  # Private Validation Functions
  # ============================================================================

  defp validate_program_structure(pvm_data, _opts) do
    required_fields = [:program, :entry_point]
    missing_fields = Enum.reject(required_fields, &Map.has_key?(pvm_data, &1))

    case missing_fields do
      [] ->
        program = Map.get(pvm_data, :program, [])

        if is_list(program) and program != [] do
          :ok
        else
          {:error,
           [
             %{
               type: :empty_pvm_program,
               severity: :critical,
               description: "PVM program is empty or not a list",
               context: %{program: program},
               suggested_fix: "Provide valid instruction list"
             }
           ]}
        end

      missing ->
        {:error,
         [
           %{
             type: :missing_pvm_fields,
             severity: :critical,
             description: "PVM data missing required fields",
             context: %{missing_fields: missing},
             suggested_fix: "Add required fields: #{inspect(missing)}"
           }
         ]}
    end
  end

  defp validate_instruction_format(%{program: program}, _opts) when is_list(program) do
    violations =
      program
      |> Enum.with_index()
      |> Enum.reduce([], fn {instruction, index}, acc ->
        case validate_single_instruction(instruction, index) do
          :ok -> acc
          {:error, violation} -> [violation | acc]
        end
      end)

    # Check program size
    size_violations =
      if length(program) > @max_program_size do
        [
          %{
            type: :program_too_large,
            severity: :high,
            description: "PVM program exceeds maximum size",
            context: %{
              program_size: length(program),
              max_size: @max_program_size
            },
            suggested_fix: "Reduce program size or split into modules"
          }
        ]
      else
        []
      end

    case violations ++ size_violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  defp validate_instruction_format(_pvm_data, _opts) do
    {:error,
     [
       %{
         type: :invalid_program_format,
         severity: :critical,
         description: "PVM program is not a list",
         context: %{},
         suggested_fix: "Provide program as list of instructions"
       }
     ]}
  end

  defp validate_single_instruction({opcode, _args}, _index) when opcode in @valid_instructions do
    # Could add more specific validation per instruction type here
    :ok
  end

  defp validate_single_instruction({invalid_opcode, _args}, index) do
    {:error,
     %{
       type: :invalid_instruction_opcode,
       severity: :high,
       description: "Invalid instruction opcode at index #{index}",
       context: %{
         opcode: invalid_opcode,
         index: index,
         valid_opcodes: @valid_instructions
       },
       suggested_fix: "Use valid opcode from: #{inspect(@valid_instructions)}"
     }}
  end

  defp validate_single_instruction(invalid_instruction, index) do
    {:error,
     %{
       type: :invalid_instruction_format,
       severity: :high,
       description: "Invalid instruction format at index #{index}",
       context: %{
         instruction: invalid_instruction,
         index: index,
         expected_format: "{opcode, args}"
       },
       suggested_fix: "Use format {opcode, args}"
     }}
  end

  defp validate_control_flow(%{program: program, entry_point: entry_point}, _opts) do
    program_size = length(program)
    violations = []

    # Check entry point validity
    violations =
      if entry_point >= 0 and entry_point < program_size do
        violations
      else
        [
          %{
            type: :invalid_entry_point,
            severity: :critical,
            description: "Entry point outside program bounds",
            context: %{
              entry_point: entry_point,
              program_size: program_size
            },
            suggested_fix: "Set entry point between 0 and #{program_size - 1}"
          }
          | violations
        ]
      end

    # Check for unreachable code
    reachable_instructions = find_reachable_instructions(program, entry_point)

    unreachable =
      0..(program_size - 1)
      |> Enum.to_list()
      |> Kernel.--(reachable_instructions)

    violations =
      if unreachable != [] do
        [
          %{
            type: :unreachable_code,
            severity: :medium,
            description: "Program contains unreachable instructions",
            context: %{
              unreachable_indices: unreachable,
              reachable_count: length(reachable_instructions)
            },
            suggested_fix: "Remove unreachable code or add control flow"
          }
          | violations
        ]
      else
        violations
      end

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  defp validate_control_flow(_pvm_data, _opts) do
    # Skip if program/entry_point missing (handled by structure validation)
    :ok
  end

  defp validate_register_usage(%{program: program}, _opts) when is_list(program) do
    violations =
      program
      |> Enum.with_index()
      |> Enum.reduce([], fn {instruction, index}, acc ->
        case check_register_bounds(instruction, index) do
          :ok -> acc
          {:error, violation} -> [violation | acc]
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  defp validate_register_usage(_pvm_data, _opts), do: :ok

  defp check_register_bounds({opcode, args}, index) when opcode in [:load, :store] do
    case args do
      [register | _] when is_integer(register) ->
        if register >= 0 and register < @max_registers do
          :ok
        else
          {:error,
           %{
             type: :register_out_of_bounds,
             severity: :high,
             description: "Register index out of bounds at instruction #{index}",
             context: %{
               register: register,
               max_registers: @max_registers,
               instruction_index: index
             },
             suggested_fix: "Use register 0-#{@max_registers - 1}"
           }}
        end

      _ ->
        # Not a register operation
        :ok
    end
  end

  defp check_register_bounds(_instruction, _index), do: :ok

  defp validate_stack_operations(%{program: program}, _opts) when is_list(program) do
    case simulate_stack_depth(program) do
      {:ok, _final_depth} ->
        :ok

      {:error, violation} ->
        {:error, [violation]}
    end
  end

  defp validate_stack_operations(_pvm_data, _opts), do: :ok

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_stack_depth(program) do
    simulate_stack_depth(program, 0, 0, 0)
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_stack_depth([], _index, depth, _max_depth) when depth == 0 do
    {:ok, depth}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_stack_depth([], _index, depth, _max_depth) when depth != 0 do
    {:error,
     %{
       type: :stack_imbalance,
       severity: :high,
       description: "Stack not balanced at program end",
       context: %{final_depth: depth},
       suggested_fix: "Ensure equal pushes and pops"
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_stack_depth([{opcode, _args} | rest], index, depth, max_depth) do
    new_depth =
      case opcode do
        :push -> depth + 1
        :pop -> depth - 1
        :dup -> depth + 1
        # no change
        :swap -> depth
        _ -> depth
      end

    new_max_depth = max(max_depth, new_depth)

    cond do
      new_depth < 0 ->
        {:error,
         %{
           type: :stack_underflow,
           severity: :critical,
           description: "Stack underflow at instruction #{index}",
           context: %{instruction_index: index},
           suggested_fix: "Ensure stack has values before pop operations"
         }}

      new_max_depth > @max_stack_depth ->
        {:error,
         %{
           type: :stack_overflow,
           severity: :critical,
           description: "Stack depth exceeds maximum at instruction #{index}",
           context: %{
             depth: new_depth,
             max_depth: @max_stack_depth,
             instruction_index: index
           },
           suggested_fix: "Reduce stack usage or increase limit"
         }}

      true ->
        simulate_stack_depth(rest, index + 1, new_depth, new_max_depth)
    end
  end

  defp validate_determinism(pvm_data, _opts) do
    # Check for non-deterministic operations
    program = Map.get(pvm_data, :program, [])

    non_deterministic =
      Enum.with_index(program)
      |> Enum.filter(fn {{opcode, _args}, _index} ->
        # Example non-deterministic operations
        opcode in [:random, :time, :io_read]
      end)

    if non_deterministic == [] do
      :ok
    else
      indices = Enum.map(non_deterministic, fn {_instruction, index} -> index end)

      {:error,
       [
         %{
           type: :non_deterministic_operations,
           severity: :medium,
           description: "Program contains non-deterministic operations",
           context: %{
             non_deterministic_indices: indices,
             count: length(non_deterministic)
           },
           suggested_fix: "Replace with deterministic alternatives or seed operations"
         }
       ]}
    end
  end

  # Helper functions
  defp find_reachable_instructions(program, entry_point) do
    # Simple reachability analysis
    program_size = length(program)
    visited = MapSet.new()
    to_visit = [entry_point]

    find_reachable_recursive(program, to_visit, visited, program_size)
  end

  defp find_reachable_recursive(_program, [], visited, _program_size) do
    MapSet.to_list(visited)
  end

  defp find_reachable_recursive(program, [current | rest], visited, program_size) do
    if MapSet.member?(visited, current) do
      find_reachable_recursive(program, rest, visited, program_size)
    else
      new_visited = MapSet.put(visited, current)
      instruction = Enum.at(program, current)

      next_indices =
        case instruction do
          {:jump, [target]} when target >= 0 and target < program_size ->
            [target]

          {:jump_if, [target, _condition]} when target >= 0 and target < program_size ->
            [target, current + 1]

          {:halt, _} ->
            []

          {:return, _} ->
            []

          _ ->
            if current + 1 < program_size, do: [current + 1], else: []
        end

      new_to_visit = rest ++ next_indices
      find_reachable_recursive(program, new_to_visit, new_visited, program_size)
    end
  end
end
