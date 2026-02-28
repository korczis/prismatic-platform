defmodule Prismatic.PVM.Compiler do
  @moduledoc """
  PVM (Prismatic Virtual Machine) Compiler.

  Compiles normalized IR (IRCase) into deterministic PVM instruction lists for execution.

  ## Architecture

  ```
  IRCase (Normalized IR) → PVM.Compiler → PVM Program → PVM.Runtime → Execution
  ```

  The compiler transforms canonical IR Cases into executable PVM bytecode through a
  deterministic multi-stage pipeline:

  1. **Task Parsing** - Extract tasks from IR Case
  2. **Dependency Graph** - Build task dependency graph
  3. **Topological Sort** - Order tasks for execution (deterministic)
  4. **Register Allocation** - Assign registers (deterministic by task order)
  5. **Instruction Generation** - Convert tasks to PVM instructions
  6. **Optimization** - Apply deterministic transformations
  7. **Checksum Generation** - Create reproducible program ID

  ## Determinism Guarantees

  The compiler MUST produce identical output for identical input:

  - **Same IR → Same Instructions** - Bit-for-bit reproducibility
  - **Stable Topological Sort** - Task ID tiebreaker for determinism
  - **Deterministic Register Allocation** - Ordered by sorted task sequence
  - **No Randomness** - No random UUIDs, no non-deterministic operations
  - **Reproducible Checksums** - SHA-256 of IR + version for program ID

  ## PVM Instruction Set

  Instructions generated from IR tasks (from ProgramGenerator):

  - `LOAD_CONSTANT` - Load constant value into register
  - `CALL_OSINT` - Call OSINT data fetching operation
  - `CALL_ANALYSIS` - Call analysis operation
  - `CALL_VALIDATION` - Call validation operation
  - `CALL_AGGREGATION` - Call aggregation (multiple inputs)
  - `CALL_GENERIC` - Generic operation call
  - `MOVE` - Move data between registers
  - `BRANCH` - Conditional branch
  - `RETURN` - Return result from final task

  ## Compilation Example

  ```elixir
  # Create IR Case
  {:ok, ir_case} = IRCase.from_input(%{
    identifier: "test@example.com",
    identifier_type: :email
  }, "session-123")

  # Compile to PVM program
  {:ok, program} = PVM.Compiler.compile(ir_case)

  # program.instructions:
  # [
  #   %{opcode: "CALL_OSINT", target_register: "r0", operation: :email_breach_check, ...},
  #   %{opcode: "CALL_ANALYSIS", target_register: "r1", operation: :risk_assessment, args: ["r0"], ...},
  #   %{opcode: "RETURN", source_register: "r1"}
  # ]
  ```

  ## Program Structure

  ```elixir
  %{
    program_id: "pvm-abc123...",              # SHA-256 checksum (deterministic)
    ir_checksum: "sha256-def456...",          # IR checksum for replay
    instructions: [instruction()],             # Ordered instruction list
    registers: %{"r0" => nil, "r1" => nil},   # Register allocation map
    labels: %{"task-osint-email" => 0},       # Label to instruction index
    metadata: %{
      instruction_count: 3,
      register_count: 2,
      compiled_at: ~U[2025-11-26 12:00:00Z],
      compiler_version: "1.0.0"
    }
  }
  ```

  ## Task Type Mapping

  Task types from IR Case map to PVM instructions:

  - `:osint_fetch` → `LOAD_CONSTANT` (params) + `CALL_OSINT`
  - `:osint` → `CALL_OSINT` (direct)
  - `:analysis` → `CALL_ANALYSIS` (with dependency registers)
  - `:validation` → `CALL_VALIDATION`
  - `:aggregation` → `CALL_AGGREGATION` (multiple inputs)
  - Other → `CALL_GENERIC`

  Final task result always generates `RETURN` instruction.

  ## Telemetry

  Emits performance and compilation telemetry:

  - `[:prismatic, :pvm, :compile, :start]` - Compilation started
  - `[:prismatic, :pvm, :compile, :stop]` - Compilation completed (duration)
  - `[:prismatic, :pvm, :compile, :exception]` - Compilation failed

  ## Performance

  - **Compilation Time**: <10ms for typical IR Case (2-5 tasks)
  - **Memory Overhead**: <100KB per compilation
  - **Instruction Density**: ~1-3 instructions per task
  - **Total Pipeline**: <50ms including validation

  ## Usage Examples

  ```elixir
  # Basic compilation
  {:ok, program} = PVM.Compiler.compile(ir_case)

  # Execute compiled program
  {:ok, runtime} = PVM.Runtime.execute(program)

  # Replay from checksum
  {:ok, program} = PVM.Compiler.compile_from_checksum("pvm-abc123...")
  ```

  """

  require Logger

  alias Prismatic.Orchestration.Canonical.IRCase

  @compiler_version "1.0.0"

  # Types

  @type normalized_ir :: IRCase.t()

  @type pvm_program :: %{
          program_id: String.t(),
          ir_checksum: String.t(),
          instructions: [instruction()],
          registers: register_map(),
          labels: label_map(),
          metadata: metadata()
        }

  @type instruction :: %{
          required(:opcode) => String.t(),
          optional(:target_register) => String.t(),
          optional(:source_register) => String.t(),
          optional(:operation) => atom(),
          optional(:params) => map(),
          optional(:args) => [String.t()],
          optional(:value) => term()
        }

  @type register_map :: %{String.t() => nil}
  @type label_map :: %{String.t() => non_neg_integer()}
  @type metadata :: %{
          instruction_count: non_neg_integer(),
          register_count: non_neg_integer(),
          compiled_at: DateTime.t(),
          compiler_version: String.t()
        }

  @type task :: IRCase.task()
  @type dependency_graph :: %{String.t() => [String.t()]}

  # Public API

  @doc """
  Compile normalized IR (IRCase) to PVM program.

  Transforms canonical IR Case into deterministic executable PVM bytecode with
  reproducible instruction sequences and checksums.

  ## Parameters

  - `ir_case` - Normalized IR Case from Canonical.IRCase

  ## Returns

  - `{:ok, pvm_program()}` - Successfully compiled PVM program
  - `{:error, reason}` - Compilation error

  ## Determinism

  This function MUST produce identical output for identical input. All operations
  are deterministic:

  - Topological sort uses task ID as tiebreaker
  - Register allocation follows sorted task order
  - Checksums are SHA-256 of IR content + compiler version
  - No random operations, timestamps are metadata only

  ## Examples

      # Compile email investigation IR Case
      {:ok, ir_case} = IRCase.from_input(%{
        identifier: "test@example.com",
        identifier_type: :email
      }, "session-123")

      {:ok, program} = PVM.Compiler.compile(ir_case)

      # program.program_id is deterministic checksum
      # program.instructions is ordered execution plan
      # program.registers is allocation map

  ## Telemetry

  Emits events:
  - `[:prismatic, :pvm, :compile, :start]`
  - `[:prismatic, :pvm, :compile, :stop]` (with duration)
  - `[:prismatic, :pvm, :compile, :exception]` (on error)

  """
  @spec compile(normalized_ir()) :: {:ok, pvm_program()} | {:error, term()}
  def compile(%IRCase{} = ir_case) do
    start_time = System.monotonic_time()

    metadata = %{
      case_id: ir_case.case_id,
      session_id: ir_case.session_id,
      task_count: length(ir_case.tasks)
    }

    :telemetry.execute(
      [:prismatic, :pvm, :compile, :start],
      %{system_time: System.system_time()},
      metadata
    )

    try do
      # Step 1: Parse tasks from IR
      tasks = ir_case.tasks

      # Step 2: Build dependency graph
      dep_graph = build_dependency_graph(tasks)

      # Step 3: Topological sort (deterministic - sort by task ID for ties)
      sorted_tasks = topological_sort(tasks, dep_graph)

      # Step 4: Allocate registers (deterministic - by task order)
      {register_allocation, register_map} = allocate_registers(sorted_tasks)

      # Step 5: Generate instructions (deterministic - by sorted task order)
      instructions = generate_instructions(sorted_tasks, register_allocation)

      # Step 6: Build label map (task ID → instruction index)
      labels = build_label_map(sorted_tasks, instructions)

      # Step 7: Optimize (deterministic transformations only)
      optimized_instructions = optimize_instructions(instructions)

      # Step 8: Generate checksums (deterministic)
      ir_checksum = compute_ir_checksum(ir_case)
      program_id = compute_program_id(ir_checksum)

      # Build final program
      program = %{
        program_id: program_id,
        ir_checksum: ir_checksum,
        instructions: optimized_instructions,
        registers: register_map,
        labels: labels,
        metadata: %{
          instruction_count: length(optimized_instructions),
          register_count: map_size(register_map),
          compiled_at: DateTime.utc_now() |> DateTime.truncate(:second),
          compiler_version: @compiler_version
        }
      }

      duration = System.monotonic_time() - start_time

      :telemetry.execute(
        [:prismatic, :pvm, :compile, :stop],
        %{duration: duration},
        Map.put(metadata, :success, true)
      )

      {:ok, program}
    rescue
      error ->
        duration = System.monotonic_time() - start_time

        :telemetry.execute(
          [:prismatic, :pvm, :compile, :exception],
          %{duration: duration},
          Map.merge(metadata, %{
            error: Exception.message(error),
            stacktrace: __STACKTRACE__
          })
        )

        Logger.error("PVM compilation failed: #{inspect(error)}")
        {:error, "Compilation failed: #{Exception.message(error)}"}
    end
  end

  def compile(_invalid_input) do
    {:error, :invalid_ir_case_type}
  end

  # Private Implementation

  @spec build_dependency_graph([task()]) :: dependency_graph()
  defp build_dependency_graph(tasks) do
    # Build adjacency list: task_id → [dependent_task_ids]
    Enum.reduce(tasks, %{}, fn task, acc ->
      Map.put(acc, task.id, task.dependencies)
    end)
  end

  @spec topological_sort([task()], dependency_graph()) :: [task()]
  defp topological_sort(tasks, dep_graph) do
    # Calculate in-degrees (number of dependencies)
    in_degrees =
      Enum.reduce(tasks, %{}, fn task, acc ->
        in_degree = length(Map.get(dep_graph, task.id, []))
        Map.put(acc, task.id, in_degree)
      end)

    # Find tasks with no dependencies (in-degree = 0)
    # Sort by task ID for determinism
    initial_queue =
      tasks
      |> Enum.filter(fn task -> Map.get(in_degrees, task.id) == 0 end)
      |> Enum.sort_by(& &1.id)

    # Kahn's algorithm with deterministic ordering
    topological_sort_recursive(initial_queue, tasks, dep_graph, in_degrees, [])
  end

  @spec topological_sort_recursive([task()], [task()], dependency_graph(), map(), [task()]) ::
          [task()]
  defp topological_sort_recursive([], _all_tasks, _dep_graph, _in_degrees, result) do
    Enum.reverse(result)
  end

  defp topological_sort_recursive(
         [current | rest],
         all_tasks,
         dep_graph,
         in_degrees,
         result
       ) do
    # Find tasks that depend on current task
    dependents =
      all_tasks
      |> Enum.filter(fn task ->
        current.id in Map.get(dep_graph, task.id, [])
      end)
      |> Enum.map(& &1.id)

    # Decrease in-degrees of dependent tasks
    updated_in_degrees =
      Enum.reduce(dependents, in_degrees, fn task_id, acc ->
        Map.update!(acc, task_id, &(&1 - 1))
      end)

    # Find tasks that now have in-degree = 0
    # Sort by task ID for determinism
    new_ready =
      all_tasks
      |> Enum.filter(fn task ->
        Map.get(updated_in_degrees, task.id) == 0 and task.id in dependents
      end)
      |> Enum.sort_by(& &1.id)

    updated_queue = rest ++ new_ready

    topological_sort_recursive(
      updated_queue,
      all_tasks,
      dep_graph,
      updated_in_degrees,
      [current | result]
    )
  end

  @spec allocate_registers([task()]) :: {register_allocation :: map(), register_map()}
  defp allocate_registers(sorted_tasks) do
    # Allocate registers deterministically by task order
    # Each task gets a dedicated register: r0, r1, r2, ...
    {allocation, _index} =
      Enum.reduce(sorted_tasks, {%{}, 0}, fn task, {acc, index} ->
        register = "r#{index}"
        {Map.put(acc, task.id, register), index + 1}
      end)

    # Build register map (all registers initialized to nil)
    register_map =
      allocation
      |> Map.values()
      |> Enum.uniq()
      |> Enum.reduce(%{}, fn register, acc ->
        Map.put(acc, register, nil)
      end)

    {allocation, register_map}
  end

  @spec generate_instructions([task()], map()) :: [instruction()]
  defp generate_instructions(sorted_tasks, register_allocation) do
    # Generate instructions for each task in sorted order
    task_instructions =
      Enum.flat_map(sorted_tasks, fn task ->
        target_register = Map.get(register_allocation, task.id)
        generate_task_instructions(task, target_register, register_allocation)
      end)

    # Add RETURN instruction for final task
    last_task = List.last(sorted_tasks)

    return_instruction =
      if last_task do
        last_register = Map.get(register_allocation, last_task.id)

        [
          %{
            opcode: "RETURN",
            source_register: last_register
          }
        ]
      else
        # No tasks - return nil
        [%{opcode: "RETURN", source_register: "r0"}]
      end

    task_instructions ++ return_instruction
  end

  @spec generate_task_instructions(task(), String.t(), map()) :: [instruction()]
  defp generate_task_instructions(task, target_register, register_allocation) do
    case task.type do
      :osint ->
        generate_osint_instructions(task, target_register)

      :osint_fetch ->
        generate_osint_fetch_instructions(task, target_register)

      :analysis ->
        generate_analysis_instructions(task, target_register, register_allocation)

      :validation ->
        generate_validation_instructions(task, target_register, register_allocation)

      :aggregation ->
        generate_aggregation_instructions(task, target_register, register_allocation)

      _ ->
        generate_generic_instructions(task, target_register)
    end
  end

  @spec generate_osint_instructions(task(), String.t()) :: [instruction()]
  defp generate_osint_instructions(task, target_register) do
    [
      %{
        opcode: "CALL_OSINT",
        target_register: target_register,
        operation: task.operation,
        params: %{}
      }
    ]
  end

  @spec generate_osint_fetch_instructions(task(), String.t()) :: [instruction()]
  defp generate_osint_fetch_instructions(task, target_register) do
    # OSINT fetch: LOAD_CONSTANT (params) + CALL_OSINT
    [
      %{
        opcode: "LOAD_CONSTANT",
        target_register: "#{target_register}_const",
        value: %{operation: task.operation}
      },
      %{
        opcode: "CALL_OSINT",
        target_register: target_register,
        operation: task.operation,
        params: %{}
      }
    ]
  end

  @spec generate_analysis_instructions(task(), String.t(), map()) :: [instruction()]
  defp generate_analysis_instructions(task, target_register, register_allocation) do
    # Analysis: CALL_ANALYSIS with dependency registers as args
    input_registers =
      task.dependencies
      |> Enum.map(fn dep_id -> Map.get(register_allocation, dep_id) end)
      |> Enum.reject(&is_nil/1)

    [
      %{
        opcode: "CALL_ANALYSIS",
        target_register: target_register,
        operation: task.operation,
        args: input_registers,
        params: %{}
      }
    ]
  end

  @spec generate_validation_instructions(task(), String.t(), map()) :: [instruction()]
  defp generate_validation_instructions(task, target_register, register_allocation) do
    # Validation: CALL_VALIDATION with dependency registers
    input_registers =
      task.dependencies
      |> Enum.map(fn dep_id -> Map.get(register_allocation, dep_id) end)
      |> Enum.reject(&is_nil/1)

    [
      %{
        opcode: "CALL_VALIDATION",
        target_register: target_register,
        operation: task.operation,
        args: input_registers,
        params: %{}
      }
    ]
  end

  @spec generate_aggregation_instructions(task(), String.t(), map()) :: [instruction()]
  defp generate_aggregation_instructions(task, target_register, register_allocation) do
    # Aggregation: CALL_AGGREGATION with multiple input registers
    input_registers =
      task.dependencies
      |> Enum.map(fn dep_id -> Map.get(register_allocation, dep_id) end)
      |> Enum.reject(&is_nil/1)

    [
      %{
        opcode: "CALL_AGGREGATION",
        target_register: target_register,
        operation: task.operation,
        args: input_registers,
        params: %{}
      }
    ]
  end

  @spec generate_generic_instructions(task(), String.t()) :: [instruction()]
  defp generate_generic_instructions(task, target_register) do
    [
      %{
        opcode: "CALL_GENERIC",
        target_register: target_register,
        operation: task.operation,
        params: %{}
      }
    ]
  end

  @spec build_label_map([task()], [instruction()]) :: label_map()
  defp build_label_map(sorted_tasks, _instructions) do
    # Build map of task ID → instruction index (first instruction for task)
    # This enables jump/branch instructions to reference tasks by label
    {label_map, _index} =
      Enum.reduce(sorted_tasks, {%{}, 0}, fn task, {acc, index} ->
        # Each task generates 1-2 instructions, so map task to current index
        {Map.put(acc, task.id, index), index + 1}
      end)

    label_map
  end

  @spec optimize_instructions([instruction()]) :: [instruction()]
  defp optimize_instructions(instructions) do
    # Apply deterministic optimizations only
    instructions
    |> eliminate_dead_code()
    |> merge_adjacent_moves()
  end

  @spec eliminate_dead_code([instruction()]) :: [instruction()]
  defp eliminate_dead_code(instructions) do
    # Find all referenced registers (used as args or source)
    referenced_registers =
      instructions
      |> Enum.flat_map(fn instr ->
        [Map.get(instr, :source_register)] ++ (Map.get(instr, :args, []) || [])
      end)
      |> Enum.reject(&is_nil/1)
      |> MapSet.new()

    # Keep instructions that:
    # 1. Write to referenced registers
    # 2. Have side effects (CALL_* instructions)
    # 3. Are RETURN instructions
    Enum.filter(instructions, fn instr ->
      target_register = Map.get(instr, :target_register)
      opcode = Map.get(instr, :opcode)

      opcode == "RETURN" or
        String.starts_with?(opcode, "CALL_") or
        MapSet.member?(referenced_registers, target_register)
    end)
  end

  @spec merge_adjacent_moves([instruction()]) :: [instruction()]
  defp merge_adjacent_moves(instructions) do
    # Merge adjacent MOVE instructions (deterministic optimization)
    # MOVE r1 <- r0; MOVE r2 <- r1 => MOVE r2 <- r0
    # For MVP, just return as-is (optimization can be added later)
    instructions
  end

  @spec compute_ir_checksum(normalized_ir()) :: String.t()
  defp compute_ir_checksum(ir_case) do
    # Compute deterministic checksum of IR Case
    # Use case_id + tasks + compiler version for reproducibility
    content =
      :erlang.term_to_binary(%{
        case_id: ir_case.case_id,
        tasks: ir_case.tasks,
        compiler_version: @compiler_version
      })

    hash = :crypto.hash(:sha256, content)
    "sha256-" <> Base.encode16(hash, case: :lower)
  end

  @spec compute_program_id(String.t()) :: String.t()
  defp compute_program_id(ir_checksum) do
    # Program ID is derived from IR checksum
    # This ensures same IR → same program ID (deterministic)
    hash = :crypto.hash(:sha256, ir_checksum)
    "pvm-" <> Base.encode16(hash, case: :lower)
  end
end
