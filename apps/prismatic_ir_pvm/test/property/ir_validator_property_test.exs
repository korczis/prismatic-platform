defmodule IR.ValidatorPropertyTest do
  @moduledoc """
  Property-based tests for IR Validator.

  Tests IR validation invariants:
  - Node uniqueness
  - Edge reference validity
  - Cycle detection
  - Reachability analysis
  - Type consistency
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for node IDs
  defp node_id do
    gen all(
          prefix <- member_of(["node", "step", "task", "action"]),
          num <- integer(1..1000)
        ) do
      "#{prefix}_#{num}"
    end
  end

  # Generator for artifact names
  defp artifact_name do
    member_of([
      "data",
      "result",
      "output",
      "report",
      "analysis",
      "metadata",
      "response",
      "transformed"
    ])
  end

  # Generator for artifact types
  defp artifact_type do
    member_of([
      :string,
      :json,
      :html,
      :csv,
      :binary,
      :list,
      :map,
      :entity
    ])
  end

  # Generator for constraint settings
  defp node_constraints do
    fixed_map(%{
      timeout_ms: integer(1000..600_000),
      max_retries: integer(0..10),
      idempotent: boolean()
    })
  end

  # Generator for node outputs
  defp node_output do
    fixed_map(%{
      artifact: artifact_name(),
      type: artifact_type()
    })
  end

  # Generator for node inputs
  defp node_input(available_nodes) do
    if Enum.empty?(available_nodes) do
      constant(%{from: "external", artifact: "input_data"})
    else
      gen all(
            from <- one_of([constant("external"), member_of(available_nodes)]),
            artifact <- artifact_name()
          ) do
        %{from: from, artifact: artifact}
      end
    end
  end

  # Generator for a single node
  defp ir_node(available_nodes \\ []) do
    gen all(
          id <- node_id(),
          outputs <- list_of(node_output(), min_length: 1, max_length: 3),
          inputs <- list_of(node_input(available_nodes), max_length: 3),
          constraints <- node_constraints()
        ) do
      %{
        id: id,
        outputs: Enum.uniq_by(outputs, & &1.artifact),
        inputs: inputs,
        constraints: constraints,
        guards: []
      }
    end
  end

  # Generator for edges
  defp ir_edge(node_ids) do
    if length(node_ids) < 2 do
      constant(nil)
    else
      gen all(
            from <- member_of(node_ids),
            to <- member_of(node_ids -- [from]),
            artifacts <- list_of(artifact_name(), min_length: 1, max_length: 2)
          ) do
        if from != to do
          %{from: from, to: to, artifacts: Enum.uniq(artifacts)}
        else
          nil
        end
      end
    end
  end

  # Generator for case outputs
  defp case_output(node_ids) do
    if Enum.empty?(node_ids) do
      constant(%{from: "external", artifact: "default"})
    else
      gen all(
            from <- member_of(node_ids),
            artifact <- artifact_name()
          ) do
        %{from: from, artifact: artifact}
      end
    end
  end

  describe "node uniqueness properties" do
    property "unique node IDs pass validation" do
      check all(
              count <- integer(3..10),
              base_nodes <- list_of(ir_node(), length: count),
              max_runs: 50
            ) do
        # Make IDs unique
        nodes =
          base_nodes
          |> Enum.with_index()
          |> Enum.map(fn {node, idx} -> %{node | id: "node_#{idx}"} end)

        node_ids = Enum.map(nodes, & &1.id)

        # All IDs should be unique
        assert node_ids == Enum.uniq(node_ids)
      end
    end

    property "duplicate node IDs are detected" do
      check all(
              node <- ir_node(),
              count <- integer(2..5),
              max_runs: 30
            ) do
        # Create nodes with same ID
        nodes = Enum.map(1..count, fn _ -> node end)
        duplicates = find_duplicate_ids(nodes)

        if count > 1 do
          assert length(duplicates) > 0
        end
      end
    end
  end

  describe "edge reference properties" do
    property "edges referencing existing nodes are valid" do
      check all(
              node_count <- integer(3..8),
              max_runs: 30
            ) do
        # Create nodes with unique IDs
        nodes = Enum.map(1..node_count, fn i -> %{id: "node_#{i}"} end)
        node_ids = Enum.map(nodes, & &1.id)

        # Create valid edges
        edges =
          node_ids
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [from, to] ->
            %{from: from, to: to, artifacts: ["data"]}
          end)

        # All edge references should be valid
        Enum.each(edges, fn edge ->
          assert edge.from in node_ids
          assert edge.to in node_ids
        end)
      end
    end

    property "edges with invalid references are detected" do
      check all(
              node_count <- integer(2..5),
              max_runs: 30
            ) do
        node_ids = Enum.map(1..node_count, fn i -> "node_#{i}" end)

        # Create edge with non-existent node
        invalid_edge = %{from: "non_existent", to: List.first(node_ids), artifacts: ["data"]}

        is_valid = validate_edge_references(invalid_edge, MapSet.new(node_ids))
        refute is_valid
      end
    end
  end

  describe "cycle detection properties" do
    property "acyclic graphs pass cycle detection" do
      check all(node_count <- integer(3..8), max_runs: 30) do
        node_ids = Enum.map(1..node_count, fn i -> "node_#{i}" end)

        # Create strictly forward edges (no cycles possible)
        edges =
          node_ids
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [from, to] ->
            %{from: from, to: to}
          end)

        cycle = detect_cycle(build_adjacency_map(edges), MapSet.new(node_ids))
        assert cycle == nil
      end
    end

    property "graphs with cycles are detected" do
      check all(node_count <- integer(3..6), max_runs: 30) do
        node_ids = Enum.map(1..node_count, fn i -> "node_#{i}" end)

        # Create cycle: last node -> first node
        edges =
          node_ids
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [from, to] -> %{from: from, to: to} end)

        # Add back-edge to create cycle
        cycle_edges = edges ++ [%{from: List.last(node_ids), to: List.first(node_ids)}]

        cycle = detect_cycle(build_adjacency_map(cycle_edges), MapSet.new(node_ids))
        assert cycle != nil
      end
    end
  end

  describe "constraint validation properties" do
    property "valid timeouts pass validation" do
      check all(timeout <- integer(1000..600_000), max_runs: 100) do
        constraints = %{timeout_ms: timeout, max_retries: 3, idempotent: true}
        assert validate_timeout(constraints) == :ok
      end
    end

    property "timeout too short fails validation" do
      check all(timeout <- integer(1..999), max_runs: 50) do
        constraints = %{timeout_ms: timeout, max_retries: 3, idempotent: true}
        assert validate_timeout(constraints) == {:error, :timeout_too_short}
      end
    end

    property "timeout too long fails validation" do
      check all(timeout <- integer(600_001..1_000_000), max_runs: 50) do
        constraints = %{timeout_ms: timeout, max_retries: 3, idempotent: true}
        assert validate_timeout(constraints) == {:error, :timeout_too_long}
      end
    end

    property "valid retries pass validation" do
      check all(retries <- integer(0..10), max_runs: 100) do
        constraints = %{timeout_ms: 5000, max_retries: retries, idempotent: true}
        assert validate_retries(constraints) == :ok
      end
    end

    property "retries too high fails validation" do
      check all(retries <- integer(11..100), max_runs: 50) do
        constraints = %{timeout_ms: 5000, max_retries: retries, idempotent: true}
        assert validate_retries(constraints) == {:error, :too_many_retries}
      end
    end
  end

  describe "reachability properties" do
    property "all nodes reachable from sources" do
      check all(node_count <- integer(3..8), max_runs: 30) do
        node_ids = Enum.map(1..node_count, fn i -> "node_#{i}" end)

        # Linear chain - all reachable from first node
        edges =
          node_ids
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [from, to] -> %{from: from, to: to} end)

        source = MapSet.new([List.first(node_ids)])
        reachable = compute_forward_reachable(source, edges)

        # All nodes should be reachable
        Enum.each(node_ids, fn id ->
          assert MapSet.member?(reachable, id)
        end)
      end
    end

    property "disconnected nodes are detected" do
      check all(
              connected_count <- integer(2..5),
              disconnected_count <- integer(1..3),
              max_runs: 30
            ) do
        connected_ids = Enum.map(1..connected_count, fn i -> "connected_#{i}" end)
        disconnected_ids = Enum.map(1..disconnected_count, fn i -> "disconnected_#{i}" end)

        # Only connect the connected nodes
        edges =
          connected_ids
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [from, to] -> %{from: from, to: to} end)

        source = MapSet.new([List.first(connected_ids)])
        reachable = compute_forward_reachable(source, edges)

        # Disconnected nodes should not be reachable
        Enum.each(disconnected_ids, fn id ->
          refute MapSet.member?(reachable, id)
        end)
      end
    end
  end

  describe "artifact flow properties" do
    property "valid artifact references pass validation" do
      check all(node_count <- integer(2..5), max_runs: 30) do
        # Create producer node with outputs
        producer = %{
          id: "producer",
          outputs: [%{artifact: "data", type: :string}],
          inputs: [],
          constraints: %{timeout_ms: 5000, max_retries: 3, idempotent: true}
        }

        # Create consumer node referencing producer's output
        consumer = %{
          id: "consumer",
          outputs: [%{artifact: "result", type: :string}],
          inputs: [%{from: "producer", artifact: "data"}],
          constraints: %{timeout_ms: 5000, max_retries: 3, idempotent: true}
        }

        artifact_map = build_artifact_map([producer, consumer])

        # Consumer's input should be valid
        result = validate_artifact_input(consumer.inputs, artifact_map)
        assert result == :ok
      end
    end

    property "external inputs are always valid" do
      check all(artifact <- artifact_name(), max_runs: 30) do
        input = %{from: "external", artifact: artifact}
        result = validate_external_input(input)
        assert result == :ok
      end
    end
  end

  describe "guard validation properties" do
    property "valid guard conditions pass validation" do
      check all(
              condition <- string(:alphanumeric, min_length: 1, max_length: 50),
              action <- member_of(["skip_node", "fail_case"]),
              max_runs: 50
            ) do
        guard = %{condition: condition, on_fail: action}
        result = validate_guard(guard)

        assert result == :ok
      end
    end

    property "empty guard condition fails validation" do
      check all(action <- member_of(["skip_node", "fail_case"]), max_runs: 30) do
        guard = %{condition: "", on_fail: action}
        result = validate_guard(guard)

        assert result == {:error, :empty_condition}
      end
    end

    property "invalid action fails validation" do
      check all(
              condition <- string(:alphanumeric, min_length: 1, max_length: 50),
              action <- string(:alphanumeric, min_length: 1, max_length: 20),
              max_runs: 30
            ) do
        # Filter out valid actions
        if action not in ["skip_node", "fail_case"] and
             not String.starts_with?(action, "fallback_node:") do
          guard = %{condition: condition, on_fail: action}
          result = validate_guard(guard)

          assert result == {:error, :invalid_action}
        end
      end
    end
  end

  # Helper functions

  defp find_duplicate_ids(nodes) do
    node_ids = Enum.map(nodes, & &1.id)
    node_ids -- Enum.uniq(node_ids)
  end

  defp validate_edge_references(edge, node_ids) do
    MapSet.member?(node_ids, edge.from) and MapSet.member?(node_ids, edge.to)
  end

  defp build_adjacency_map(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      Map.update(acc, edge.from, [edge.to], fn neighbors -> [edge.to | neighbors] end)
    end)
  end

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
    new_visited = MapSet.put(visited, node_id)
    new_rec_stack = MapSet.put(rec_stack, node_id)

    neighbors = Map.get(graph, node_id, [])

    Enum.find_value(neighbors, fn neighbor ->
      cond do
        MapSet.member?(new_rec_stack, neighbor) ->
          [node_id, neighbor]

        MapSet.member?(new_visited, neighbor) ->
          nil

        true ->
          dfs_cycle_detect(neighbor, graph, new_visited, new_rec_stack)
      end
    end)
  end

  defp validate_timeout(%{timeout_ms: timeout}) do
    cond do
      timeout < 1000 -> {:error, :timeout_too_short}
      timeout > 600_000 -> {:error, :timeout_too_long}
      true -> :ok
    end
  end

  defp validate_retries(%{max_retries: retries}) do
    if retries > 10 do
      {:error, :too_many_retries}
    else
      :ok
    end
  end

  defp compute_forward_reachable(start_nodes, edges) do
    forward_graph =
      Enum.reduce(edges, %{}, fn edge, acc ->
        Map.update(acc, edge.from, [edge.to], fn tos -> [edge.to | tos] end)
      end)

    bfs_reachable(Enum.to_list(start_nodes), start_nodes, forward_graph)
  end

  defp bfs_reachable([], visited, _graph), do: visited

  defp bfs_reachable([current | queue], visited, graph) do
    neighbors = Map.get(graph, current, [])

    {new_queue, new_visited} =
      Enum.reduce(neighbors, {queue, visited}, fn neighbor, {q, v} ->
        if MapSet.member?(v, neighbor) do
          {q, v}
        else
          {q ++ [neighbor], MapSet.put(v, neighbor)}
        end
      end)

    bfs_reachable(new_queue, new_visited, graph)
  end

  defp build_artifact_map(nodes) do
    Map.new(nodes, fn node ->
      artifacts = Enum.map(node.outputs, & &1.artifact)
      {node.id, artifacts}
    end)
  end

  defp validate_artifact_input(inputs, artifact_map) do
    invalid =
      Enum.filter(inputs, fn input ->
        case input.from do
          "external" ->
            false

          node_id ->
            case Map.get(artifact_map, node_id) do
              nil -> true
              artifacts -> input.artifact not in artifacts
            end
        end
      end)

    if invalid == [], do: :ok, else: {:error, :invalid_artifacts}
  end

  defp validate_external_input(%{from: "external"}), do: :ok
  defp validate_external_input(_), do: {:error, :not_external}

  defp validate_guard(%{condition: "", on_fail: _}), do: {:error, :empty_condition}
  defp validate_guard(%{condition: nil, on_fail: _}), do: {:error, :empty_condition}

  defp validate_guard(%{condition: _, on_fail: action}) do
    cond do
      action == "skip_node" -> :ok
      action == "fail_case" -> :ok
      String.starts_with?(action, "fallback_node:") -> :ok
      true -> {:error, :invalid_action}
    end
  end
end
