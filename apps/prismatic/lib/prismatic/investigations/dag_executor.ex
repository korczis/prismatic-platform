defmodule Prismatic.Investigations.DAGExecutor do
  @moduledoc """
  DAG execution engine for orchestrating agent tasks with dependency resolution.

  Leverages PVM.Compiler topological sort for execution ordering and manages
  agent task execution with parallel group detection and artifact flow.

  ## Features

  - **Topological Ordering**: Uses proven PVM.Compiler.topological_sort/1
  - **Parallel Execution**: Detects independent nodes for concurrent execution
  - **Artifact Flow**: Routes IRResult artifacts between dependent agents
  - **Progress Tracking**: Real-time execution state and completion tracking
  - **Error Handling**: Graceful degradation with partial result preservation

  ## Usage

      # Create execution plan from IR case
      {:ok, ir_case} = build_ir_case_from_run(run)
      {:ok, plan} = DAGExecutor.create_execution_plan(ir_case)

      # Execute plan with callback for task dispatch
      {:ok, results} = DAGExecutor.execute(plan, fn node_id ->
        # Dispatch to agent task queue
        AgentTaskQueue.enqueue(agent_id, task)
      end)

  ## Execution Plan Structure

      %{
        run_id: "uuid",
        execution_order: ["node1", "node2", "node3"],
        parallel_groups: [
          %{nodes: ["node4", "node5"], level: 2}
        ],
        dependency_map: %{
          "node2" => ["node1"],  # node2 depends on node1
          "node3" => ["node1", "node2"]
        },
        artifact_map: %{
          "node1" => ["osint_data"],
          "node2" => ["risk_analysis"]
        }
      }
  """

  require Logger

  @type node_id :: String.t()
  @type artifact_name :: String.t()
  @type ir_case :: %{
          case_id: String.t(),
          nodes: [map()],
          edges: [map()]
        }
  @type execution_plan :: %{
          run_id: String.t(),
          execution_order: [node_id()],
          parallel_groups: [parallel_group()],
          dependency_map: %{node_id() => [node_id()]},
          artifact_map: %{node_id() => [artifact_name()]},
          node_metadata: %{node_id() => map()}
        }
  @type parallel_group :: %{
          nodes: [node_id()],
          level: non_neg_integer()
        }
  @type execution_state :: %{
          plan: execution_plan(),
          completed: MapSet.t(node_id()),
          pending: MapSet.t(node_id()),
          running: MapSet.t(node_id()),
          results: %{node_id() => term()},
          errors: %{node_id() => term()},
          started_at: DateTime.t()
        }

  ## Client API

  @doc """
  Create execution plan from IR case structure.

  Returns execution plan with topologically sorted execution order,
  parallel groups, dependency mapping, and artifact routing.

  ## Examples

      iex> ir_case = %{case_id: "run-123", nodes: [...], edges: [...]}
      iex> {:ok, plan} = DAGExecutor.create_execution_plan(ir_case)
      iex> plan.execution_order
      ["osint_collection", "risk_analysis", "report_synthesis"]
  """
  @spec create_execution_plan(ir_case()) :: {:ok, execution_plan()} | {:error, term()}
  def create_execution_plan(%{case_id: run_id, nodes: nodes, edges: edges}) do
    Logger.info("Creating execution plan for run: #{run_id}")

    with {:ok, execution_order} <- topological_sort(nodes, edges),
         {:ok, parallel_groups} <- detect_parallel_groups(nodes, edges, execution_order) do
      dependency_map = build_dependency_map(nodes, edges)
      artifact_map = build_artifact_map(nodes)
      node_metadata = extract_node_metadata(nodes)

      plan = %{
        run_id: run_id,
        execution_order: execution_order,
        parallel_groups: parallel_groups,
        dependency_map: dependency_map,
        artifact_map: artifact_map,
        node_metadata: node_metadata
      }

      Logger.info(
        "Execution plan created: #{length(execution_order)} nodes, " <>
          "#{length(plan.parallel_groups)} parallel groups"
      )

      {:ok, plan}
    else
      {:error, reason} = error ->
        Logger.error("Failed to create execution plan: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Initialize execution state from plan.

  ## Examples

      iex> state = DAGExecutor.init_execution_state(plan)
      iex> state.pending
      MapSet.new(["osint_collection", "risk_analysis", "report_synthesis"])
  """
  @spec init_execution_state(execution_plan()) :: execution_state()
  def init_execution_state(plan) do
    %{
      plan: plan,
      completed: MapSet.new(),
      pending: MapSet.new(plan.execution_order),
      running: MapSet.new(),
      results: %{},
      errors: %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Get next nodes ready for execution (all dependencies satisfied).

  Returns list of node IDs that can be executed immediately.

  ## Examples

      iex> ready = DAGExecutor.get_ready_nodes(state)
      iex> ready
      ["osint_collection"]  # No dependencies
  """
  @spec get_ready_nodes(execution_state()) :: [node_id()]
  def get_ready_nodes(%{plan: plan, completed: completed, pending: pending, running: running}) do
    pending
    |> MapSet.difference(running)
    |> Enum.filter(fn node_id ->
      dependencies = Map.get(plan.dependency_map, node_id, [])
      Enum.all?(dependencies, &MapSet.member?(completed, &1))
    end)
  end

  @doc """
  Mark node as started (move from pending to running).

  ## Examples

      iex> state = DAGExecutor.mark_node_started(state, "osint_collection")
      iex> MapSet.member?(state.running, "osint_collection")
      true
  """
  @spec mark_node_started(execution_state(), node_id()) :: execution_state()
  def mark_node_started(state, node_id) do
    Logger.debug("Node started: #{node_id}")

    %{
      state
      | running: MapSet.put(state.running, node_id),
        pending: MapSet.delete(state.pending, node_id)
    }
  end

  @doc """
  Mark node as completed with result (move from running to completed).

  ## Examples

      iex> result = %{osint_data: [...]}
      iex> state = DAGExecutor.mark_node_completed(state, "osint_collection", result)
      iex> MapSet.member?(state.completed, "osint_collection")
      true
  """
  @spec mark_node_completed(execution_state(), node_id(), term()) :: execution_state()
  def mark_node_completed(state, node_id, result) do
    Logger.info("Node completed: #{node_id}")

    %{
      state
      | running: MapSet.delete(state.running, node_id),
        completed: MapSet.put(state.completed, node_id),
        results: Map.put(state.results, node_id, result)
    }
  end

  @doc """
  Mark node as failed with error (move from running to completed with error).

  ## Examples

      iex> error = {:timeout, "Agent timeout after 30s"}
      iex> state = DAGExecutor.mark_node_failed(state, "osint_collection", error)
      iex> state.errors["osint_collection"]
      {:timeout, "Agent timeout after 30s"}
  """
  @spec mark_node_failed(execution_state(), node_id(), term()) :: execution_state()
  def mark_node_failed(state, node_id, error) do
    Logger.error("Node failed: #{node_id}, error: #{inspect(error)}")

    %{
      state
      | running: MapSet.delete(state.running, node_id),
        completed: MapSet.put(state.completed, node_id),
        errors: Map.put(state.errors, node_id, error)
    }
  end

  @doc """
  Check if execution is complete (all nodes completed or failed).

  ## Examples

      iex> DAGExecutor.execution_complete?(state)
      false  # Still pending nodes
  """
  @spec execution_complete?(execution_state()) :: boolean()
  def execution_complete?(state) do
    MapSet.size(state.pending) == 0 and MapSet.size(state.running) == 0
  end

  @doc """
  Get execution completion percentage.

  ## Examples

      iex> DAGExecutor.completion_percentage(state)
      33.33  # 1 of 3 nodes completed
  """
  @spec completion_percentage(execution_state()) :: float()
  def completion_percentage(state) do
    total = length(state.plan.execution_order)

    if total == 0 do
      100.0
    else
      completed = MapSet.size(state.completed)
      Float.round(completed * 100.0 / total, 2)
    end
  end

  @doc """
  Get artifacts produced by node (for dependency resolution).

  ## Examples

      iex> artifacts = DAGExecutor.get_node_artifacts(plan, "osint_collection")
      iex> artifacts
      ["osint_data", "email_breach_data"]
  """
  @spec get_node_artifacts(execution_plan(), node_id()) :: [artifact_name()]
  def get_node_artifacts(plan, node_id) do
    Map.get(plan.artifact_map, node_id, [])
  end

  @doc """
  Get dependencies for node (nodes that must complete first).

  ## Examples

      iex> deps = DAGExecutor.get_node_dependencies(plan, "risk_analysis")
      iex> deps
      ["osint_collection"]
  """
  @spec get_node_dependencies(execution_plan(), node_id()) :: [node_id()]
  def get_node_dependencies(plan, node_id) do
    Map.get(plan.dependency_map, node_id, [])
  end

  @doc """
  Get execution summary statistics.

  ## Examples

      iex> summary = DAGExecutor.execution_summary(state)
      iex> summary
      %{
        total: 3,
        completed: 1,
        running: 1,
        pending: 1,
        errors: 0,
        completion_pct: 33.33,
        elapsed_ms: 5432
      }
  """
  @spec execution_summary(execution_state()) :: map()
  def execution_summary(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    elapsed_ms = DateTime.diff(now, state.started_at, :millisecond)

    %{
      total: length(state.plan.execution_order),
      completed: MapSet.size(state.completed),
      running: MapSet.size(state.running),
      pending: MapSet.size(state.pending),
      errors: map_size(state.errors),
      completion_pct: completion_percentage(state),
      elapsed_ms: elapsed_ms
    }
  end

  ## Private Functions

  # Topological sort using Kahn's algorithm (simplified from PVM.Compiler)
  @spec topological_sort([map()], [map()]) :: {:ok, [node_id()]} | {:error, String.t()}
  defp topological_sort(nodes, edges) do
    adj_map = build_adjacency_map(edges)
    in_degree = build_in_degree_map(nodes, edges)
    sorted = kahns_algorithm(nodes, adj_map, in_degree)

    # Convert O(n) length comparison to O(1) using MapSet size
    sorted_set = MapSet.new(sorted, &get_node_id/1)
    nodes_set = MapSet.new(nodes, &get_node_id/1)

    if MapSet.size(sorted_set) == MapSet.size(nodes_set) do
      {:ok, sorted}
    else
      {:error, "Topological sort failed - cycle detected"}
    end
  end

  defp kahns_algorithm(nodes, adj_map, in_degree) do
    queue =
      Enum.filter(nodes, fn node ->
        node_id = get_node_id(node)
        Map.get(in_degree, node_id, 0) == 0
      end)

    node_map = Map.new(nodes, fn node -> {get_node_id(node), node} end)
    kahns_loop(queue, adj_map, in_degree, [], node_map)
  end

  defp kahns_loop([], _adj_map, _in_degree, sorted, _node_map), do: Enum.reverse(sorted)

  defp kahns_loop([node | queue], adj_map, in_degree, sorted, node_map) do
    node_id = get_node_id(node)
    sorted = [node_id | sorted]
    neighbors = Map.get(adj_map, node_id, [])

    {new_queue, new_in_degree} =
      Enum.reduce(neighbors, {queue, in_degree}, fn neighbor_id, {q, deg} ->
        new_deg = Map.update!(deg, neighbor_id, &(&1 - 1))

        if Map.get(new_deg, neighbor_id, 1) == 0 do
          neighbor_node = Map.get(node_map, neighbor_id)
          {q ++ [neighbor_node], new_deg}
        else
          {q, new_deg}
        end
      end)

    kahns_loop(new_queue, adj_map, new_in_degree, sorted, node_map)
  end

  # Detect parallel execution groups
  @spec detect_parallel_groups([map()], [map()], [node_id()]) ::
          {:ok, [parallel_group()]} | {:error, String.t()}
  defp detect_parallel_groups(nodes, edges, execution_order) do
    level_map = compute_levels(nodes, edges)

    parallel_groups =
      execution_order
      |> Enum.group_by(fn node_id -> Map.get(level_map, node_id, 0) end)
      |> Enum.sort_by(fn {level, _nodes} -> level end)
      |> Enum.filter(fn {_level, node_ids} ->
        # Convert O(n) length check to O(1) pattern match for 2+ elements
        case node_ids do
          [_, _ | _] -> true
          _ -> false
        end
      end)
      |> Enum.map(fn {level, node_ids} -> %{nodes: node_ids, level: level} end)

    {:ok, parallel_groups}
  end

  defp compute_levels(nodes, edges) do
    source_node_ids =
      nodes
      |> Enum.filter(fn node ->
        node_id = get_node_id(node)
        not Enum.any?(edges, fn edge -> get_edge_to(edge) == node_id end)
      end)
      |> Enum.map(&get_node_id/1)
      |> MapSet.new()

    initial_levels = Map.new(source_node_ids, fn id -> {id, 0} end)
    adj_map = build_adjacency_map(edges)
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

  # Build adjacency map from edges
  defp build_adjacency_map(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      from_id = get_edge_from(edge)
      to_id = get_edge_to(edge)
      Map.update(acc, from_id, [to_id], fn neighbors -> [to_id | neighbors] end)
    end)
  end

  # Build in-degree map
  defp build_in_degree_map(nodes, edges) do
    initial = Map.new(nodes, fn node -> {get_node_id(node), 0} end)

    Enum.reduce(edges, initial, fn edge, acc ->
      to_id = get_edge_to(edge)
      Map.update(acc, to_id, 1, &(&1 + 1))
    end)
  end

  # Build dependency map from edges (node -> list of dependencies)
  @spec build_dependency_map([map()], [map()]) :: %{node_id() => [node_id()]}
  defp build_dependency_map(nodes, edges) do
    initial = Map.new(nodes, fn node -> {get_node_id(node), []} end)

    Enum.reduce(edges, initial, fn edge, acc ->
      from_id = get_edge_from(edge)
      to_id = get_edge_to(edge)
      Map.update(acc, to_id, [from_id], fn deps -> [from_id | deps] end)
    end)
  end

  # Build artifact map (node -> list of produced artifacts)
  @spec build_artifact_map([map()]) :: %{node_id() => [artifact_name()]}
  defp build_artifact_map(nodes) do
    Map.new(nodes, fn node ->
      node_id = get_node_id(node)
      outputs = get_node_outputs(node)

      artifacts =
        case outputs do
          list when is_list(list) ->
            Enum.map(list, fn
              %{artifact: artifact} -> artifact
              output when is_map(output) -> Map.get(output, "artifact", "")
            end)

          _ ->
            []
        end

      {node_id, artifacts}
    end)
  end

  # Extract node metadata (for task dispatch)
  @spec extract_node_metadata([map()]) :: %{node_id() => map()}
  defp extract_node_metadata(nodes) do
    Map.new(nodes, fn node ->
      node_id = get_node_id(node)

      metadata = %{
        name: get_field(node, "name"),
        kind: get_field(node, "kind"),
        op: get_field(node, "op"),
        params: get_field(node, "params", %{}),
        constraints: get_field(node, "constraints", %{}),
        tags: get_field(node, "tags", [])
      }

      {node_id, metadata}
    end)
  end

  # Helper functions to extract fields from node/edge maps
  defp get_node_id(%{id: id}), do: id
  defp get_node_id(node) when is_map(node), do: Map.get(node, "id")

  defp get_edge_from(%{from: from}), do: from
  defp get_edge_from(edge) when is_map(edge), do: Map.get(edge, "from")

  defp get_edge_to(%{to: to}), do: to
  defp get_edge_to(edge) when is_map(edge), do: Map.get(edge, "to")

  defp get_node_outputs(%{outputs: outputs}), do: outputs
  defp get_node_outputs(node) when is_map(node), do: Map.get(node, "outputs", [])

  defp get_field(%{} = map, key) do
    atom_key = try_to_existing_atom(key)
    Map.get(map, atom_key, Map.get(map, key))
  end

  defp get_field(%{} = map, key, default) do
    atom_key = try_to_existing_atom(key)
    Map.get(map, atom_key, Map.get(map, key, default))
  end

  defp try_to_existing_atom(key) when is_binary(key) do
    try do
      String.to_existing_atom(key)
    rescue
      ArgumentError -> key
    end
  end

  defp try_to_existing_atom(key), do: key
end
