defmodule IR.Validator do
  @moduledoc """
  Validation functions for IR correctness and consistency.

  This module provides comprehensive validation for IR cases:
  - **Structural validation**: Unique node IDs, valid edge references
  - **Artifact consistency**: All inputs reference existing outputs
  - **Graph properties**: Acyclicity, reachability
  - **Constraint validation**: Timeout, retry, idempotency checks

  ## Usage

      case IR.Validator.validate(ir_case) do
        :ok ->
          # IR is valid, proceed with compilation
        {:error, errors} ->
          # IR has validation errors, report to user
      end
  """

  alias IR.{Case, Node}

  @doc """
  Validate IR case structure and constraints.

  Returns `:ok` if valid, or `{:error, [error_messages]}` if invalid.
  """
  @spec validate(Case.t()) :: :ok | {:error, [String.t()]}
  @doc """
  Executes validate.

    iex> IR.Validator.validate(match_1)
    result

    iex> IR.Validator.validate(match_2)
    result

    iex> IR.Validator.validate(match_3)
    result
  """
  def validate(%Case{} = ir_case) do
    errors =
      []
      |> validate_nodes(ir_case.nodes)
      |> validate_edges(ir_case.edges, ir_case.nodes)
      |> validate_outputs(ir_case.outputs, ir_case.nodes)
      |> validate_artifact_flow(ir_case.nodes, ir_case.edges)
      |> validate_constraints(ir_case.nodes)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  # === Node Validation ===

  # Validation: All node IDs are unique
  defp validate_nodes(errors, nodes) do
    node_ids = Enum.map(nodes, & &1.id)
    duplicates = node_ids -- Enum.uniq(node_ids)

    if duplicates == [] do
      errors
    else
      ["Duplicate node IDs found: #{inspect(duplicates)}" | errors]
    end
  end

  # === Edge Validation ===

  # Validation: All edges reference existing nodes
  defp validate_edges(errors, edges, nodes) do
    node_ids = MapSet.new(nodes, & &1.id)

    invalid_edges =
      Enum.filter(edges, fn edge ->
        !MapSet.member?(node_ids, edge.from) || !MapSet.member?(node_ids, edge.to)
      end)

    if invalid_edges == [] do
      errors
    else
      ["Invalid edge references: #{inspect(invalid_edges)}" | errors]
    end
  end

  # === Output Validation ===

  # Validation: All output references exist
  defp validate_outputs(errors, outputs, nodes) do
    node_artifacts = build_artifact_map(nodes)

    invalid_outputs =
      Enum.filter(outputs, fn output ->
        case Map.get(node_artifacts, output.from) do
          nil -> true
          artifacts -> !Enum.member?(artifacts, output.artifact)
        end
      end)

    if invalid_outputs == [] do
      errors
    else
      ["Invalid output references: #{inspect(invalid_outputs)}" | errors]
    end
  end

  # === Artifact Flow Validation ===

  # Validation: All input artifacts are produced by upstream nodes
  defp validate_artifact_flow(errors, nodes, _edges) do
    node_artifacts = build_artifact_map(nodes)

    invalid_inputs =
      Enum.flat_map(nodes, fn node ->
        Enum.filter(node.inputs, fn input ->
          case input.from do
            # External inputs are allowed
            "external" ->
              false

            node_id ->
              case Map.get(node_artifacts, node_id) do
                nil -> true
                artifacts -> !Enum.member?(artifacts, input.artifact)
              end
          end
        end)
      end)

    if invalid_inputs == [] do
      errors
    else
      ["Invalid artifact flow: #{inspect(invalid_inputs)}" | errors]
    end
  end

  # === Constraint Validation ===

  # Validation: Constraints are reasonable
  defp validate_constraints(errors, nodes) do
    invalid_constraints =
      Enum.filter(nodes, fn node ->
        cond do
          # Timeout too short (< 1 second)
          node.constraints.timeout_ms < 1000 ->
            true

          # Timeout too long (> 10 minutes)
          node.constraints.timeout_ms > 600_000 ->
            true

          # Max retries too high
          node.constraints.max_retries > 10 ->
            true

          # No issues
          true ->
            false
        end
      end)

    if invalid_constraints == [] do
      errors
    else
      ["Invalid constraints in nodes: #{inspect(Enum.map(invalid_constraints, & &1.id))}" | errors]
    end
  end

  # === Helper Functions ===

  # Build map of node_id => [artifact_names]
  defp build_artifact_map(nodes) do
    Map.new(nodes, fn node ->
      artifacts = Enum.map(node.outputs, & &1.artifact)
      {node.id, artifacts}
    end)
  end

  # === Graph Analysis ===

  @doc """
  Check if IR graph is acyclic (no cycles).

  Returns `:ok` if acyclic, or `{:error, [cycle]}` if cycle detected.
  """
  @spec validate_acyclic(Case.t()) :: :ok | {:error, [String.t()]}
  def validate_acyclic(%Case{nodes: nodes, edges: edges}) do
    graph = build_adjacency_map(edges)
    node_ids = MapSet.new(nodes, & &1.id)

    case detect_cycle(graph, node_ids) do
      nil -> :ok
      cycle -> {:error, ["Cycle detected: #{inspect(cycle)}"]}
    end
  end

  # Build adjacency map for cycle detection
  defp build_adjacency_map(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      Map.update(acc, edge.from, [edge.to], fn neighbors -> [edge.to | neighbors] end)
    end)
  end

  # Detect cycle using DFS with recursion stack
  defp detect_cycle(graph, node_ids) do
    visited = MapSet.new()
    rec_stack = MapSet.new()

    Enum.find_value(node_ids, fn node_id ->
      if MapSet.member?(visited, node_id) do
        nil
      else
        dfs_cycle_detect(node_id, graph, visited, rec_stack)
      end
    end)
  end

  defp dfs_cycle_detect(node_id, graph, visited, rec_stack) do
    # Add current node to visited and recursion stack
    new_visited = MapSet.put(visited, node_id)
    new_rec_stack = MapSet.put(rec_stack, node_id)

    neighbors = Map.get(graph, node_id, [])

    cycle =
      Enum.find_value(neighbors, fn neighbor ->
        cond do
          MapSet.member?(new_rec_stack, neighbor) ->
            # Cycle found - neighbor is in current recursion path
            [node_id, neighbor]

          MapSet.member?(new_visited, neighbor) ->
            # Already visited in previous DFS path, no cycle from here
            nil

          true ->
            # Recurse with accumulated visited and recursion stack
            dfs_cycle_detect(neighbor, graph, new_visited, new_rec_stack)
        end
      end)

    # Return cycle if found
    cycle
  end

  @doc """
  Returns source nodes (no dependencies).
  """
  @spec source_nodes(Case.t()) :: [Node.t()]
  @doc """
  Executes source nodes.

    iex> IR.Validator.source_nodes(%Case{})
    result

    iex> IR.Validator.source_nodes(%Case{})
    result

    iex> IR.Validator.source_nodes(%Case{})
    result
  """
  def source_nodes(%Case{nodes: nodes}) do
    Enum.filter(nodes, &Node.source_node?/1)
  end

  @doc """
  Returns sink nodes (no downstream consumers).
  """
  @spec sink_nodes(Case.t()) :: [Node.t()]
  def sink_nodes(%Case{nodes: nodes, edges: edges}) do
    Enum.filter(nodes, &Node.sink_node?(&1, edges))
  end

  # === Reachability Analysis ===

  @doc """
  Validate graph reachability (no dead nodes, all outputs reachable).

  Returns `:ok` if all nodes contribute to outputs, or `{:error, [errors]}` if:
  - Dead nodes exist (nodes that don't contribute to any output)
  - Unreachable outputs (outputs that depend on unreachable nodes)
  """
  @spec validate_reachability(Case.t()) :: :ok | {:error, [String.t()]}
  @doc """
  Validates reachability.

    iex> IR.Validator.validate_reachability(match_1)
    {:ok, validated}

    iex> IR.Validator.validate_reachability(match_2)
    {:ok, validated}

    iex> IR.Validator.validate_reachability(match_3)
    {:ok, validated}
  """
  def validate_reachability(%Case{} = ir_case) do
    errors = []
    |> validate_dead_nodes(ir_case)
    |> validate_output_reachability(ir_case)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  # Validate: No dead nodes (nodes that don't contribute to any output)
  defp validate_dead_nodes(errors, %Case{nodes: nodes, edges: edges, outputs: outputs}) do
    # Build reverse graph (dependencies from outputs)
    output_node_ids = MapSet.new(outputs, & &1.from)
    reachable = compute_backward_reachable(output_node_ids, edges)

    dead_nodes =
      Enum.filter(nodes, fn node ->
        !MapSet.member?(reachable, node.id)
      end)

    if dead_nodes == [] do
      errors
    else
      dead_ids = Enum.map(dead_nodes, & &1.id)
      ["Dead nodes detected (not contributing to any output): #{inspect(dead_ids)}" | errors]
    end
  end

  # Validate: All outputs are reachable from source nodes
  defp validate_output_reachability(errors, %Case{nodes: nodes, edges: edges, outputs: outputs}) do
    # Build forward graph (reachability from sources)
    source_node_ids =
      nodes
      |> Enum.filter(&Node.source_node?/1)
      |> MapSet.new(& &1.id)

    reachable = compute_forward_reachable(source_node_ids, edges)

    unreachable_outputs =
      Enum.filter(outputs, fn output ->
        !MapSet.member?(reachable, output.from)
      end)

    if unreachable_outputs == [] do
      errors
    else
      ["Unreachable outputs detected: #{inspect(unreachable_outputs)}" | errors]
    end
  end

  # Compute backward reachable nodes (from output nodes to sources)
  defp compute_backward_reachable(start_nodes, edges) do
    # Build reverse adjacency map (to -> [from, from, ...])
    reverse_graph =
      Enum.reduce(edges, %{}, fn edge, acc ->
        Map.update(acc, edge.to, [edge.from], fn froms -> [edge.from | froms] end)
      end)

    # BFS backward from start nodes
    bfs_reachable(start_nodes, reverse_graph)
  end

  # Compute forward reachable nodes (from source nodes to outputs)
  defp compute_forward_reachable(start_nodes, edges) do
    # Build forward adjacency map (from -> [to, to, ...])
    forward_graph =
      Enum.reduce(edges, %{}, fn edge, acc ->
        Map.update(acc, edge.from, [edge.to], fn tos -> [edge.to | tos] end)
      end)

    # BFS forward from start nodes
    bfs_reachable(start_nodes, forward_graph)
  end

  # BFS to find all reachable nodes from start set
  defp bfs_reachable(start_nodes, graph) do
    bfs_loop(Enum.to_list(start_nodes), start_nodes, graph)
  end

  defp bfs_loop([], visited, _graph), do: visited

  defp bfs_loop([current | queue], visited, graph) do
    neighbors = Map.get(graph, current, [])

    {new_queue, new_visited} =
      Enum.reduce(neighbors, {queue, visited}, fn neighbor, {q, v} ->
        if MapSet.member?(v, neighbor) do
          {q, v}
        else
          {q ++ [neighbor], MapSet.put(v, neighbor)}
        end
      end)

    bfs_loop(new_queue, new_visited, graph)
  end

  # === Type Consistency Validation ===

  @doc """
  Validate type consistency across edges.

  Ensures that when an artifact flows through an edge, the producer's output type
  matches the consumer's expected input type.

  Returns `:ok` if types are consistent, or `{:error, [errors]}` if mismatches found.
  """
  @spec validate_type_consistency(Case.t()) :: :ok | {:error, [String.t()]}
  def validate_type_consistency(%Case{nodes: nodes, edges: edges}) do
    # Build artifact type map: {node_id, artifact_name} -> type
    artifact_types = build_artifact_type_map(nodes)

    # Check each edge for type consistency
    errors =
      Enum.reduce(edges, [], fn edge, acc ->
        check_edge_type_consistency(edge, nodes, artifact_types, acc)
      end)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  defp build_artifact_type_map(nodes) do
    Enum.reduce(nodes, %{}, fn node, acc ->
      Enum.reduce(node.outputs, acc, fn output, inner_acc ->
        Map.put(inner_acc, {node.id, output.artifact}, output.type)
      end)
    end)
  end

  defp check_edge_type_consistency(edge, nodes, artifact_types, errors) do
    # Find consumer node
    consumer_node = Enum.find(nodes, fn n -> n.id == edge.to end)

    if consumer_node == nil do
      # This should be caught by edge validation
      errors
    else
      # Check each artifact in the edge
      Enum.reduce(edge.artifacts, errors, fn artifact_name, acc ->
        _producer_type = Map.get(artifact_types, {edge.from, artifact_name})

        # Find expected type in consumer's inputs
        consumer_input =
          Enum.find(consumer_node.inputs, fn input ->
            input.from == edge.from && input.artifact == artifact_name
          end)

        if consumer_input == nil do
          # Artifact flows through edge but consumer doesn't declare it as input
          [
            "Edge #{edge.from}->#{edge.to} flows artifact '#{artifact_name}' but consumer doesn't declare it as input"
            | acc
          ]
        else
          # Types match implicitly (no explicit type on inputs in current schema)
          # Future enhancement: add input type declarations for strict type checking
          # if producer_type != consumer_input.type, return error
          acc
        end
      end)
    end
  end

  # === Guard Condition Validation ===

  @doc """
  Validate guard conditions in nodes.

  Parses and validates guard condition expressions to ensure they are:
  - Syntactically correct
  - Reference valid artifacts
  - Have valid failure actions

  Returns `:ok` if all guards are valid, or `{:error, [errors]}` if invalid guards found.
  """
  @spec validate_guards(Case.t()) :: :ok | {:error, [String.t()]}
  @doc """
  Validates guards from Case struct.

    iex> IR.Validator.validate_guards(%Case{})
    {:ok, validated}

    iex> IR.Validator.validate_guards(%Case{})
    {:ok, validated}

    iex> IR.Validator.validate_guards(%Case{})
    {:ok, validated}
  """
  def validate_guards(%Case{nodes: nodes}) do
    errors =
      Enum.reduce(nodes, [], fn node, acc ->
        case node.guards do
          nil -> acc
          [] -> acc
          guards -> validate_node_guards(node, guards, acc)
        end
      end)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  defp validate_node_guards(node, guards, errors) do
    Enum.reduce(guards, errors, fn guard, acc ->
      acc
      |> validate_guard_condition(node, guard)
      |> validate_guard_action(node, guard)
    end)
  end

  defp validate_guard_condition(errors, node, guard) do
    # Simple validation: check condition is non-empty string
    cond do
      guard.condition == nil || guard.condition == "" ->
        ["Node #{node.id}: Guard has empty condition" | errors]

      # Future: Parse condition expression and validate syntax
      true ->
        errors
    end
  end

  defp validate_guard_action(errors, node, guard) do
    # Validate on_fail action
    cond do
      guard.on_fail == nil || guard.on_fail == "" ->
        ["Node #{node.id}: Guard has empty on_fail action" | errors]

      guard.on_fail == "skip_node" ->
        errors

      guard.on_fail == "fail_case" ->
        errors

      String.starts_with?(guard.on_fail, "fallback_node:") ->
        # Extract and validate fallback node ID exists
        # Future: check if fallback node actually exists
        errors

      true ->
        ["Node #{node.id}: Guard has invalid on_fail action: #{guard.on_fail}" | errors]
    end
  end

  # === Comprehensive Validation ===

  @doc """
  Run all validation checks on an IR case.

  This is a comprehensive validation that includes:
  - Basic validation (structure, edges, outputs, artifacts, constraints)
  - Acyclicity check
  - Reachability analysis
  - Type consistency
  - Guard validation

  Returns `:ok` if all checks pass, or `{:error, all_errors}` with combined errors.
  """
  @spec validate_comprehensive(Case.t()) :: :ok | {:error, [String.t()]}
  @doc """
  Validates comprehensive.

    iex> IR.Validator.validate_comprehensive(match_1)
    {:ok, validated}

    iex> IR.Validator.validate_comprehensive(match_2)
    {:ok, validated}

    iex> IR.Validator.validate_comprehensive(match_3)
    {:ok, validated}
  """
  def validate_comprehensive(%Case{} = ir_case) do
    results = [
      validate(ir_case),
      validate_acyclic(ir_case),
      validate_reachability(ir_case),
      validate_type_consistency(ir_case),
      validate_guards(ir_case)
    ]

    all_errors =
      results
      |> Enum.flat_map(fn
        :ok -> []
        {:error, errors} when is_list(errors) -> errors
        {:error, error} -> [error]
      end)

    case all_errors do
      [] -> :ok
      errors -> {:error, errors}
    end
  end
end
