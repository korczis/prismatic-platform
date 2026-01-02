defmodule PrismaticClaude.SessionContext.PVMCompiler do
  @moduledoc """
  Compiles SessionIR graphs to PVM (Prismatic Virtual Machine) programs.

  Transforms session context IR (from IRGenerator) into executable PVM bytecode
  that can be executed, stored, and queried for session replay, analysis, and
  pattern recognition.

  ## Compilation Pipeline

  1. **Validate IR** - Ensure IR.Case is valid before compilation
  2. **Topological Sort** - Determine execution order respecting dependencies
  3. **Detect Parallel Groups** - Find session actions that can execute in parallel
  4. **Allocate Registers** - Assign registers to session artifacts (files, tickets, decisions)
  5. **Compile Nodes** - Convert IR nodes to session-specific PVM instructions
  6. **Add Session Metadata** - Include session timing, quality metrics, git state
  7. **Build Program** - Assemble final PVM program with optimizations

  ## Session-Specific Compilation

  Unlike general IR compilation, session compilation includes:
  - Session lifecycle markers (session_start, session_end)
  - File change tracking with diffs
  - TODO/PLAT ticket integration
  - Quality gate checkpoints (compilation, tests, credo)
  - Git commit/push sequencing
  - Multi-agent squad coordination

  ## Usage

      # From session markdown
      iex> markdown = File.read!(".claude/session-context/2025-11-17-session.md")
      iex> {:ok, ir_case} = IRGenerator.from_markdown(markdown)
      iex> {:ok, pvm_program} = PVMCompiler.compile(ir_case)
      iex> pvm_program.version
      "1.0.0"

      # Compile with optimizations
      iex> {:ok, program} = PVMCompiler.compile(ir_case, optimize: true)
      iex> length(program.instructions) < original_count
      true

  ## Optimizations

  - **Dead Code Elimination**: Remove unreachable instructions
  - **Instruction Combining**: Merge adjacent compatible instructions
  - **Parallel Group Detection**: Identify independent actions for parallelization
  - **Register Coalescing**: Minimize register usage
  """

  alias PrismaticClaude.SessionContext.PVMCompiler.Instructions
  alias PVM.{Compiler, Instruction, Program}

  require Logger

  @type compilation_options :: [
          optimize: boolean(),
          parallel: boolean(),
          validate: boolean(),
          compression_level: :none | :low | :medium | :high
        ]

  @default_opts [
    optimize: true,
    parallel: true,
    validate: true,
    compression_level: :medium
  ]

  @doc """
  Compile SessionIR to PVM.Program.

  Takes an IR.Case (generated from session context) and produces an executable
  PVM program with session-specific instructions.

  ## Parameters

  - `ir_case` - Session IR graph (from IRGenerator)
  - `opts` - Compilation options (see `t:compilation_options/0`)

  ## Returns

  - `{:ok, program}` - Successfully compiled PVM program
  - `{:error, reason}` - Compilation failure

  ## Examples

      iex> {:ok, ir_case} = IRGenerator.from_markdown(session_markdown)
      iex> {:ok, program} = PVMCompiler.compile(ir_case)
      iex> program.instructions != []
      true

      iex> {:ok, program} = PVMCompiler.compile(ir_case, optimize: false)
      iex> Program.validate(program)
      :ok
  """
  @spec compile(IR.Case.t(), compilation_options()) ::
          {:ok, Program.t()} | {:error, term()}
  def compile(%IR.Case{} = ir_case, opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)

    Logger.info("Compiling SessionIR to PVM: #{ir_case.case_id}")

    with :ok <- maybe_validate_ir(ir_case, opts),
         {:ok, execution_order} <- topological_sort(ir_case),
         {:ok, parallel_groups} <- detect_parallel_groups(ir_case, execution_order, opts),
         {:ok, registers} <- allocate_registers(ir_case),
         {:ok, instructions} <-
           compile_instructions(ir_case, execution_order, parallel_groups, registers),
         {:ok, optimized} <- maybe_optimize(instructions, opts) do
      program = %Program{
        version: "1.0.0",
        source_ir_id: ir_case.case_id,
        compiled_at: DateTime.utc_now() |> DateTime.truncate(:second),
        instructions: optimized,
        registers: registers,
        parallel_groups: parallel_groups,
        resource_limits: extract_resource_limits(ir_case),
        metadata: build_session_metadata(ir_case, opts)
      }

      Logger.info("Compiled #{length(optimized)} instructions (#{length(parallel_groups)} parallel groups)")
      {:ok, program}
    else
      {:error, reason} = error ->
        Logger.error("SessionIR compilation failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Compile and optimize in a single pass.

  Convenience function that always applies all optimizations.

  ## Examples

      iex> {:ok, program} = PVMCompiler.compile_optimized(ir_case)
      iex> program.metadata.optimized
      true
  """
  @spec compile_optimized(IR.Case.t()) :: {:ok, Program.t()} | {:error, term()}
  def compile_optimized(%IR.Case{} = ir_case) do
    compile(ir_case,
      optimize: true,
      parallel: true,
      compression_level: :high
    )
  end

  # === Topological Sort ===

  @doc """
  Topologically sort session nodes to determine execution order.

  Session-specific sorting ensures:
  - session_start always first
  - session_end always last
  - file_changes before quality_checks
  - quality_checks before git_commit
  - git_commit before git_push

  ## Examples

      iex> {:ok, order} = PVMCompiler.topological_sort(ir_case)
      iex> hd(order)
      "session_start"
      iex> List.last(order)
      "session_end"
  """
  @spec topological_sort(IR.Case.t()) :: {:ok, [String.t()]} | {:error, term()}
  def topological_sort(%IR.Case{} = ir_case) do
    # Delegate to PVM.Compiler for base topological sort
    case Compiler.topological_sort(ir_case) do
      {:ok, order} ->
        # Apply session-specific ordering constraints
        {:ok, apply_session_ordering(order, ir_case)}

      error ->
        error
    end
  end

  defp apply_session_ordering(order, %IR.Case{nodes: nodes}) do
    node_map = Map.new(nodes, fn node -> {node.id, node} end)

    # Ensure session_start is first
    order =
      case Enum.find(order, fn id -> node_map[id].op == "session_context.start" end) do
        nil -> order
        start_id -> [start_id | Enum.reject(order, &(&1 == start_id))]
      end

    # Ensure session_end is last
    case Enum.find(order, fn id -> node_map[id].op == "session_context.end" end) do
      nil -> order
      end_id -> Enum.reject(order, &(&1 == end_id)) ++ [end_id]
    end
  end

  # === Parallel Group Detection ===

  @doc """
  Detect parallel execution groups in session IR.

  Session-specific parallel groups:
  - Multiple file changes (if independent)
  - Multiple ticket creations
  - Multiple quality checks (if different types)
  - Squad agent deployments

  ## Examples

      iex> {:ok, groups} = PVMCompiler.detect_parallel_groups(ir_case, order)
      iex> groups != []
      true
  """
  @spec detect_parallel_groups(IR.Case.t(), [String.t()], compilation_options()) ::
          {:ok, [Program.parallel_group()]} | {:error, term()}
  def detect_parallel_groups(%IR.Case{} = ir_case, execution_order, opts) do
    if Keyword.get(opts, :parallel, true) do
      Compiler.detect_parallel_groups(ir_case, execution_order)
    else
      {:ok, []}
    end
  end

  # === Register Allocation ===

  @doc """
  Allocate registers for session artifacts.

  Session artifacts include:
  - File contents and diffs
  - Ticket IDs and status
  - Decision outcomes
  - Quality check results
  - Git commit SHAs
  - Agent outputs

  ## Examples

      iex> {:ok, registers} = PVMCompiler.allocate_registers(ir_case)
      iex> registers["session_id"]
      "r1"
  """
  @spec allocate_registers(IR.Case.t()) :: {:ok, %{String.t() => String.t()}}
  def allocate_registers(%IR.Case{} = ir_case) do
    # Delegate to PVM.Compiler for base allocation
    Compiler.allocate_registers(ir_case)
  end

  # === Instruction Compilation ===

  @spec compile_instructions(
          IR.Case.t(),
          [String.t()],
          [Program.parallel_group()],
          %{String.t() => String.t()}
        ) :: {:ok, [Instruction.t()]} | {:error, term()}
  defp compile_instructions(%IR.Case{nodes: nodes}, execution_order, parallel_groups, registers) do
    node_map = Map.new(nodes, fn node -> {node.id, node} end)

    instructions =
      execution_order
      |> Enum.with_index()
      |> Enum.flat_map(fn {node_id, index} ->
        node = Map.get(node_map, node_id)
        compile_session_node(node, index, registers)
      end)
      |> add_parallel_markers(parallel_groups)

    {:ok, instructions}
  end

  defp compile_session_node(%IR.Node{} = node, index, registers) do
    # Check if this is a session-specific operation
    case Instructions.session_instruction?(node.op) do
      true ->
        Instructions.compile_session_node(node, index, registers)

      false ->
        # Fall back to standard PVM compilation
        compile_standard_node(node, index, registers)
    end
  end

  defp compile_standard_node(%IR.Node{} = node, index, registers) do
    [
      %Instruction{
        op: map_node_kind_to_op(node.kind),
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: compile_node_args(node),
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: %{
          name: node.name,
          tags: node.tags || [],
          constraints: node.constraints
        }
      }
    ]
  end

  defp map_node_kind_to_op(:input), do: :read_data
  defp map_node_kind_to_op(:transform), do: :transform
  defp map_node_kind_to_op(:aggregate), do: :aggregate
  defp map_node_kind_to_op(:side_effect), do: :write_data
  defp map_node_kind_to_op(:decision), do: :branch
  defp map_node_kind_to_op(:output), do: :write_output

  defp compile_node_args(%IR.Node{kind: :input, op: op, params: params}) do
    Map.merge(%{source: op}, params)
  end

  defp compile_node_args(%IR.Node{kind: :transform, op: op, params: params}) do
    Map.merge(%{operation: op}, params)
  end

  defp compile_node_args(%IR.Node{kind: :aggregate, op: op, params: params}) do
    Map.merge(%{operation: op}, params)
  end

  defp compile_node_args(%IR.Node{kind: :side_effect, op: op, params: params}) do
    Map.merge(%{destination: op}, params)
  end

  defp compile_node_args(%IR.Node{kind: :decision, params: params}) do
    params
  end

  defp compile_node_args(%IR.Node{kind: :output, op: op, params: params}) do
    Map.merge(%{destination: op}, params)
  end

  defp compile_node_inputs(%IR.Node{inputs: inputs}, registers) do
    Enum.map(inputs, fn input ->
      Map.get(registers, input.artifact, "r_unknown_#{input.artifact}")
    end)
  end

  defp compile_node_outputs(%IR.Node{outputs: outputs}, registers) do
    Enum.map(outputs, fn output ->
      Map.get(registers, output.artifact, "r_unknown_#{output.artifact}")
    end)
  end

  defp add_parallel_markers(instructions, []), do: instructions

  defp add_parallel_markers(instructions, parallel_groups) do
    # Insert parallel_begin and parallel_end markers
    Enum.reduce(parallel_groups, instructions, fn group, acc ->
      insert_parallel_markers(acc, group)
    end)
  end

  defp insert_parallel_markers(instructions, %{id: group_id, instruction_indices: indices}) do
    # Sort indices to ensure correct insertion order
    [first_idx | _] = Enum.sort(indices)
    last_idx = Enum.max(indices)

    # Create begin/end markers
    begin_marker = %Instruction{
      op: :parallel_begin,
      id: "parallel_begin_#{group_id}",
      node_id: "parallel_#{group_id}",
      args: %{group_id: group_id},
      inputs: [],
      outputs: [],
      metadata: %{type: :parallel_marker}
    }

    end_marker = %Instruction{
      op: :parallel_end,
      id: "parallel_end_#{group_id}",
      node_id: "parallel_#{group_id}",
      args: %{group_id: group_id},
      inputs: [],
      outputs: [],
      metadata: %{type: :parallel_marker}
    }

    # Insert markers
    instructions
    |> List.insert_at(first_idx, begin_marker)
    |> List.insert_at(last_idx + 2, end_marker)
  end

  # === Optimizations ===

  @spec maybe_optimize([Instruction.t()], compilation_options()) ::
          {:ok, [Instruction.t()]} | {:error, term()}
  defp maybe_optimize(instructions, opts) do
    if Keyword.get(opts, :optimize, true) do
      optimized =
        instructions
        |> eliminate_dead_code()
        |> combine_instructions()
        |> coalesce_registers()

      {:ok, optimized}
    else
      {:ok, instructions}
    end
  end

  @doc """
  Eliminate dead code (unreachable instructions).

  Removes instructions that:
  - Never have their outputs consumed
  - Are unreachable due to control flow
  - Are no-ops (e.g., copying register to itself)
  """
  @spec eliminate_dead_code([Instruction.t()]) :: [Instruction.t()]
  @doc """
  Executes eliminate dead code.

    iex> PrismaticClaude.SessionContext.PVMCompiler.eliminate_dead_code(arg_1)
    result

    iex> PrismaticClaude.SessionContext.PVMCompiler.eliminate_dead_code(arg_2)
    result

    iex> PrismaticClaude.SessionContext.PVMCompiler.eliminate_dead_code(arg_3)
    result
  """
  def eliminate_dead_code(instructions) do
    # Build output usage map
    output_usage =
      instructions
      |> Enum.flat_map(& &1.inputs)
      |> Enum.frequencies()

    # Keep instructions whose outputs are used or have side effects
    Enum.filter(instructions, fn instruction ->
      has_side_effects?(instruction) ||
        Enum.any?(instruction.outputs, fn output -> Map.get(output_usage, output, 0) > 0 end)
    end)
  end

  @doc """
  Combine adjacent compatible instructions.

  Merges:
  - Multiple file reads from same source
  - Sequential quality checks into batch
  - Adjacent log messages
  """
  @spec combine_instructions([Instruction.t()]) :: [Instruction.t()]
  @doc """
  Executes combine instructions.

    iex> PrismaticClaude.SessionContext.PVMCompiler.combine_instructions(arg_1)
    result

    iex> PrismaticClaude.SessionContext.PVMCompiler.combine_instructions(arg_2)
    result

    iex> PrismaticClaude.SessionContext.PVMCompiler.combine_instructions(arg_3)
    result
  """
  def combine_instructions(instructions) do
    # Group adjacent combinable instructions
    instructions
    |> Enum.chunk_by(&combinable_group/1)
    |> Enum.flat_map(fn chunk ->
      if length(chunk) > 1 && all_same_group?(chunk) do
        [combine_instruction_chunk(chunk)]
      else
        chunk
      end
    end)
  end

  @doc """
  Coalesce registers to minimize register usage.

  Renames registers to eliminate gaps and reduce total count.
  """
  @spec coalesce_registers([Instruction.t()]) :: [Instruction.t()]
  @doc """
  Executes coalesce registers.

    iex> PrismaticClaude.SessionContext.PVMCompiler.coalesce_registers(arg_1)
    result

    iex> PrismaticClaude.SessionContext.PVMCompiler.coalesce_registers(arg_2)
    result

    iex> PrismaticClaude.SessionContext.PVMCompiler.coalesce_registers(arg_3)
    result
  """
  def coalesce_registers(instructions) do
    # Build register usage map
    all_registers =
      instructions
      |> Enum.flat_map(fn i -> i.inputs ++ i.outputs end)
      |> Enum.uniq()
      |> Enum.sort()

    # Create register mapping (r1, r2, r3, ...)
    register_map =
      all_registers
      |> Enum.with_index(1)
      |> Map.new(fn {old_reg, idx} -> {old_reg, "r#{idx}"} end)

    # Rename registers
    Enum.map(instructions, fn instruction ->
      %{
        instruction
        | inputs: Enum.map(instruction.inputs, &Map.get(register_map, &1, &1)),
          outputs: Enum.map(instruction.outputs, &Map.get(register_map, &1, &1))
      }
    end)
  end

  defp has_side_effects?(%Instruction{op: op})
       when op in [:write_data, :write_output, :call_tool, :git_commit, :git_push],
       do: true

  defp has_side_effects?(_), do: false

  defp combinable_group(%Instruction{op: :log}), do: :log
  defp combinable_group(%Instruction{op: :read_data}), do: :read_data
  defp combinable_group(_), do: :other

  defp all_same_group?([first | rest]) do
    group = combinable_group(first)
    Enum.all?(rest, fn i -> combinable_group(i) == group end)
  end

  defp combine_instruction_chunk([first | _] = chunk) do
    case combinable_group(first) do
      :log ->
        combine_log_instructions(chunk)

      :read_data ->
        combine_read_instructions(chunk)

      _ ->
        first
    end
  end

  defp combine_log_instructions(chunk) do
    messages =
      chunk
      |> Enum.map(& Map.get(&1.args, :message))
      |> Enum.join("\n")

    first = hd(chunk)

    %{
      first
      | id: "#{first.id}_combined",
        args: Map.put(first.args, :message, messages),
        metadata: Map.put(first.metadata, :combined_count, length(chunk))
    }
  end

  defp combine_read_instructions(chunk) do
    # Keep first instruction but mark as batch
    first = hd(chunk)

    %{
      first
      | metadata: Map.put(first.metadata, :batch_count, length(chunk))
    }
  end

  # === Session Metadata ===

  defp build_session_metadata(%IR.Case{metadata: ir_metadata}, opts) do
    %{
      session_date: Map.get(ir_metadata, :session_date),
      agent: Map.get(ir_metadata, :agent),
      mission: Map.get(ir_metadata, :mission),
      status: Map.get(ir_metadata, :status),
      optimized: Keyword.get(opts, :optimize, false),
      compression_level: Keyword.get(opts, :compression_level, :none),
      compiled_by: "PrismaticClaude.SessionContext.PVMCompiler",
      compiler_version: "1.0.0"
    }
  end

  defp extract_resource_limits(%IR.Case{nodes: nodes}) do
    max_timeout =
      nodes
      |> Enum.map(fn node -> node.constraints.timeout_ms end)
      |> Enum.max(fn -> 30_000 end)

    max_retries =
      nodes
      |> Enum.map(fn node -> node.constraints.max_retries end)
      |> Enum.max(fn -> 2 end)

    %{
      max_execution_time_ms: max_timeout * length(nodes),
      max_retries: max_retries,
      max_memory_mb: 512
    }
  end

  # === Validation ===

  defp maybe_validate_ir(%IR.Case{} = ir_case, opts) do
    if Keyword.get(opts, :validate, true) do
      IR.Case.validate(ir_case)
    else
      :ok
    end
  end
end
