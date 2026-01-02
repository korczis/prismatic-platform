defmodule PVM.Compiler do
  @moduledoc """
  Compiler that transforms IR (Intermediate Representation) to PVM (Program Verifiable Model).

  The compilation process:
  1. **Validate IR** - Ensure IR is valid before compilation
  2. **Topological Sort** - Determine execution order respecting dependencies
  3. **Detect Parallel Groups** - Find nodes that can execute in parallel
  4. **Allocate Registers** - Assign registers to artifacts
  5. **Compile Nodes** - Convert each IR node to PVM instructions
  6. **Compile Guards** - Convert guards to conditional branches
  7. **Add Parallelism Markers** - Insert parallel_begin/parallel_end
  8. **Build Program** - Assemble final PVM program

  ## Example

      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      {:ok, pvm_program} = PVM.Compiler.compile(ir_case)

  ## Compilation Strategy

  ### Sequential Execution Order
  - Uses topological sort to respect data dependencies
  - Ensures producers execute before consumers

  ### Parallel Execution Groups
  - Identifies nodes at same "level" in DAG
  - Groups independent nodes for parallel execution
  - Marks groups with parallel_begin/parallel_end

  ### Register Allocation
  - Assigns unique register to each artifact
  - Format: "r1", "r2", "r3", etc.
  - Maintains artifact_name → register_name mapping
  """

  alias IR.{Case, Node, Validator}
  alias PVM.{Instruction, Program}

  @doc """
  Compiles an IR case to a PVM program.

  Returns `{:ok, program}` on success, or `{:error, reason}` on failure.
  """
  @spec compile(Case.t()) :: {:ok, Program.t()} | {:error, String.t()}
  @doc """
  Executes compile.

    iex> PVM.Compiler.compile(match_1)
    result

    iex> PVM.Compiler.compile(match_2)
    result

    iex> PVM.Compiler.compile(match_3)
    result
  """
  def compile(%Case{} = ir_case) do
    with :ok <- Validator.validate_comprehensive(ir_case),
         {:ok, execution_order} <- topological_sort(ir_case),
         {:ok, parallel_groups} <- detect_parallel_groups(ir_case, execution_order),
         {:ok, registers} <- allocate_registers(ir_case),
         {:ok, instructions} <-
           compile_instructions(ir_case, execution_order, parallel_groups, registers) do
      program = %Program{
        version: "1.0.0",
        source_ir_id: ir_case.case_id,
        compiled_at: PrismaticStorage.Core.DeterministicIds.compiled_at(ir_case),
        instructions: instructions,
        registers: registers,
        parallel_groups: parallel_groups,
        resource_limits: extract_resource_limits(ir_case),
        metadata: %{
          pilot_scenario: ir_case.pilot_scenario,
          node_count: length(ir_case.nodes),
          edge_count: length(ir_case.edges)
        }
      }

      # Attach cost estimate to program metadata (PVM 3.0)
      program_with_cost = attach_cost_estimate(program)

      {:ok, program_with_cost}
    else
      {:error, errors} when is_list(errors) ->
        {:error, "IR validation failed: #{Enum.join(errors, ", ")}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # === Topological Sort ===

  @doc """
  Performs topological sort on IR nodes to determine execution order.

  Returns list of node IDs in execution order.
  """
  @spec topological_sort(Case.t()) :: {:ok, [String.t()]} | {:error, String.t()}
  def topological_sort(%Case{nodes: nodes, edges: edges}) do
    # Build adjacency map and in-degree map
    adj_map = build_adjacency_map(edges)
    in_degree = build_in_degree_map(nodes, edges)

    # Kahn's algorithm for topological sort
    sorted = kahns_algorithm(nodes, adj_map, in_degree)

    if length(sorted) == length(nodes) do
      {:ok, sorted}
    else
      {:error, "Topological sort failed - cycle detected"}
    end
  end

  defp build_adjacency_map(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      Map.update(acc, edge.from, [edge.to], fn neighbors -> [edge.to | neighbors] end)
    end)
  end

  defp build_in_degree_map(nodes, edges) do
    # Initialize all nodes with in-degree 0
    initial = Map.new(nodes, fn node -> {node.id, 0} end)

    # Increment in-degree for each incoming edge
    Enum.reduce(edges, initial, fn edge, acc ->
      Map.update(acc, edge.to, 1, &(&1 + 1))
    end)
  end

  defp kahns_algorithm(nodes, adj_map, in_degree) do
    # Start with nodes that have no dependencies
    queue = Enum.filter(nodes, fn node -> in_degree[node.id] == 0 end)

    # Create node lookup map
    node_map = Map.new(nodes, fn node -> {node.id, node} end)

    kahns_loop(queue, adj_map, in_degree, [], node_map)
  end

  defp kahns_loop([], _adj_map, _in_degree, sorted, _node_map), do: Enum.reverse(sorted)

  defp kahns_loop([node | queue], adj_map, in_degree, sorted, node_map) do
    # Process current node
    sorted = [node.id | sorted]

    # Get neighbors and decrement their in-degree
    neighbors = Map.get(adj_map, node.id, [])

    {new_queue, new_in_degree} =
      Enum.reduce(neighbors, {queue, in_degree}, fn neighbor_id, {q, deg} ->
        new_deg = Map.update!(deg, neighbor_id, &(&1 - 1))

        # If in-degree becomes 0, add to queue
        if new_deg[neighbor_id] == 0 do
          neighbor_node = Map.get(node_map, neighbor_id)
          {q ++ [neighbor_node], new_deg}
        else
          {q, new_deg}
        end
      end)

    kahns_loop(new_queue, adj_map, new_in_degree, sorted, node_map)
  end

  # === Parallel Group Detection ===

  @doc """
  Detects parallel execution groups in IR case.

  Groups are nodes at the same "level" in the DAG that have no dependencies on each other.
  """
  @spec detect_parallel_groups(Case.t(), [String.t()]) ::
          {:ok, [Program.parallel_group()]} | {:error, String.t()}
  def detect_parallel_groups(%Case{nodes: nodes, edges: edges}, execution_order) do
    # Build level map (distance from source nodes)
    level_map = compute_levels(nodes, edges)

    # Group nodes by level
    nodes_by_level =
      execution_order
      |> Enum.group_by(fn node_id -> level_map[node_id] end)
      |> Enum.sort_by(fn {level, _nodes} -> level end)

    # Convert to parallel groups with instruction indices
    parallel_groups =
      nodes_by_level
      |> Enum.with_index()
      |> Enum.flat_map(fn {{level, node_ids}, group_index} ->
        # Only create parallel group if there are 2+ nodes at this level
        if length(node_ids) >= 2 do
          # Find instruction indices for these nodes
          instruction_indices =
            node_ids
            |> Enum.with_index()
            |> Enum.map(fn {_node_id, idx} ->
              # Calculate actual instruction index based on execution order
              Enum.find_index(execution_order, fn id -> id in node_ids end) + idx
            end)

          [
            %{
              id: "pg_level_#{level}_#{group_index}",
              instruction_indices: instruction_indices
            }
          ]
        else
          []
        end
      end)

    {:ok, parallel_groups}
  end

  defp compute_levels(nodes, edges) do
    # Source nodes have level 0
    source_node_ids =
      nodes
      |> Enum.filter(&Node.source_node?/1)
      |> Enum.map(& &1.id)
      |> MapSet.new()

    initial_levels = Map.new(source_node_ids, fn id -> {id, 0} end)

    # Build adjacency map
    adj_map = build_adjacency_map(edges)

    # BFS to compute levels
    compute_levels_bfs(source_node_ids, adj_map, initial_levels)
  end

  defp compute_levels_bfs(queue, adj_map, levels) do
    queue_list = MapSet.to_list(queue)

    if queue_list == [] do
      levels
    else
      {new_queue, new_levels} =
        Enum.reduce(queue_list, {MapSet.new(), levels}, fn node_id, {q, lvls} ->
          current_level = Map.get(lvls, node_id, 0)
          neighbors = Map.get(adj_map, node_id, [])

          Enum.reduce(neighbors, {q, lvls}, fn neighbor_id, {inner_q, inner_lvls} ->
            new_level = current_level + 1
            existing_level = Map.get(inner_lvls, neighbor_id, -1)

            if new_level > existing_level do
              {MapSet.put(inner_q, neighbor_id), Map.put(inner_lvls, neighbor_id, new_level)}
            else
              {inner_q, inner_lvls}
            end
          end)
        end)

      compute_levels_bfs(new_queue, adj_map, new_levels)
    end
  end

  # === Register Allocation ===

  @doc """
  Allocates registers for all artifacts in IR case.

  Returns map of artifact_name → register_name.
  """
  @spec allocate_registers(Case.t()) :: {:ok, %{String.t() => String.t()}}
  @doc """
  Executes allocate registers.

    iex> PVM.Compiler.allocate_registers(%Case{})
    result

    iex> PVM.Compiler.allocate_registers(%Case{})
    result

    iex> PVM.Compiler.allocate_registers(%Case{})
    result
  """
  def allocate_registers(%Case{nodes: nodes}) do
    registers =
      nodes
      |> Enum.flat_map(fn node -> Enum.map(node.outputs, & &1.artifact) end)
      |> Enum.uniq()
      |> Enum.with_index(1)
      |> Map.new(fn {artifact, index} -> {artifact, "r#{index}"} end)

    {:ok, registers}
  end

  # === Instruction Compilation ===

  @spec compile_instructions(
          Case.t(),
          [String.t()],
          [Program.parallel_group()],
          %{String.t() => String.t()}
        ) ::
          {:ok, [Instruction.t()]} | {:error, String.t()}
  defp compile_instructions(%Case{nodes: nodes}, execution_order, _parallel_groups, registers) do
    node_map = Map.new(nodes, fn node -> {node.id, node} end)

    instructions =
      execution_order
      |> Enum.with_index()
      |> Enum.flat_map(fn {node_id, index} ->
        node = Map.get(node_map, node_id)
        compile_node(node, index, registers)
      end)

    {:ok, instructions}
  end

  defp compile_node(%Node{} = node, index, registers) do
    base_instruction = %Instruction{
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

    # Add guard compilation if guards present
    instructions = [base_instruction]

    if node.guards && node.guards != [] do
      # Prepend guard checks before main instruction
      guard_instructions = compile_guards(node, index, registers)
      guard_instructions ++ instructions
    else
      instructions
    end
  end

  defp map_node_kind_to_op(:input), do: :read_data
  defp map_node_kind_to_op(:transform), do: :transform
  defp map_node_kind_to_op(:aggregate), do: :aggregate
  defp map_node_kind_to_op(:side_effect), do: :write_data
  defp map_node_kind_to_op(:decision), do: :branch
  defp map_node_kind_to_op(:output), do: :write_output

  defp compile_node_args(%Node{kind: :input, op: op, params: params}) do
    Map.merge(%{source: op}, params)
  end

  defp compile_node_args(%Node{kind: :transform, op: op, params: params}) do
    Map.merge(%{operation: op}, params)
  end

  defp compile_node_args(%Node{kind: :aggregate, op: op, params: params}) do
    Map.merge(%{operation: op}, params)
  end

  defp compile_node_args(%Node{kind: :side_effect, op: op, params: params}) do
    Map.merge(%{destination: op}, params)
  end

  defp compile_node_args(%Node{kind: :decision, params: params}) do
    params
  end

  defp compile_node_args(%Node{kind: :output, op: op, params: params}) do
    Map.merge(%{destination: op}, params)
  end

  defp compile_node_inputs(%Node{inputs: inputs}, registers) do
    Enum.map(inputs, fn input ->
      Map.get(registers, input.artifact, "r_unknown_#{input.artifact}")
    end)
  end

  defp compile_node_outputs(%Node{outputs: outputs}, registers) do
    Enum.map(outputs, fn output ->
      Map.get(registers, output.artifact, "r_unknown_#{output.artifact}")
    end)
  end

  # === Guard Compilation ===

  defp compile_guards(%Node{guards: guards, id: node_id}, index, _registers) do
    guards
    |> Enum.with_index()
    |> Enum.map(fn {guard, guard_index} ->
      %Instruction{
        op: :branch,
        id: "i#{index}_#{node_id}_guard#{guard_index}",
        node_id: node_id,
        args: %{
          condition: guard.condition,
          on_true: "continue",
          on_false: guard.on_fail
        },
        inputs: [],
        outputs: [],
        metadata: %{type: :guard_check}
      }
    end)
  end

  # === Resource Limits ===

  defp extract_resource_limits(%Case{nodes: nodes}) do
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
      max_retries: max_retries
    }
  end

  # === Cost Estimation (PVM 3.0) ===

  # Attaches cost estimate to program metadata.
  # This enables compile-time cost prediction for resource planning
  # and budget validation before execution.
  defp attach_cost_estimate(%Program{} = program) do
    {:ok, estimate} = PVM.CostModel.estimate_program(program)

    cost_metadata = %{
      estimated_time_ms: estimate.time_ms,
      estimated_cost_usd: estimate.financial_usd,
      estimated_api_calls: estimate.api_calls,
      estimated_llm_tokens: estimate.llm_tokens,
      cost_confidence: estimate.confidence,
      cost_breakdown: estimate.breakdown
    }

    updated_metadata = Map.merge(program.metadata, %{cost_estimate: cost_metadata})
    %{program | metadata: updated_metadata}
  end

  @doc """
  Compiles IR case and returns both program and cost estimate.

  Convenience function for when cost estimate is needed separately.

  ## Examples

      {:ok, program, estimate} = PVM.Compiler.compile_with_estimate(ir_case)
  """
  @spec compile_with_estimate(Case.t()) ::
          {:ok, Program.t(), PVM.CostModel.Estimate.t()} | {:error, String.t()}
  def compile_with_estimate(%Case{} = ir_case) do
    case compile(ir_case) do
      {:ok, program} ->
        {:ok, estimate} = PVM.CostModel.estimate_program(program)
        {:ok, program, estimate}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Validates that program cost is within budget.

  ## Examples

      :ok = PVM.Compiler.validate_budget(program, max_cost_usd: 1.0, max_time_ms: 60_000)
      {:error, :budget_exceeded} = PVM.Compiler.validate_budget(program, max_cost_usd: 0.001)
  """
  @spec validate_budget(Program.t(), keyword()) :: :ok | {:error, atom()}
  @doc """
  Validates budget given constraints.

    iex> PVM.Compiler.validate_budget(match_1, arg_1)
    {:ok, validated}

    iex> PVM.Compiler.validate_budget(match_2, arg_2)
    {:ok, validated}

    iex> PVM.Compiler.validate_budget(match_3, arg_3)
    {:ok, validated}
  """
  def validate_budget(%Program{} = program, constraints) do
    {:ok, estimate} = PVM.CostModel.estimate_program(program)

    max_cost = Keyword.get(constraints, :max_cost_usd, :infinity)
    max_time = Keyword.get(constraints, :max_time_ms, :infinity)

    cond do
      max_cost != :infinity and estimate.financial_usd > max_cost ->
        {:error, :cost_budget_exceeded}

      max_time != :infinity and estimate.time_ms > max_time ->
        {:error, :time_budget_exceeded}

      true ->
        :ok
    end
  end
end
