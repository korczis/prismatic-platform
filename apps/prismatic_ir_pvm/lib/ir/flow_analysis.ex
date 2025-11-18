defmodule IR.FlowAnalysis do
  @moduledoc """
  Data flow analysis for IR cases.

  Provides comprehensive flow analysis capabilities for IR graphs:

  - **Flow Graph Construction**: Build dependency graphs from nodes and edges
  - **Topological Ordering**: Compute valid execution orders
  - **Dead Node Detection**: Find nodes that don't contribute to outputs
  - **Dependency Tracing**: Track all dependencies for a given node
  - **Reachability Analysis**: Determine which nodes can reach which outputs

  ## Design Philosophy

  Flow analysis operates on the IR graph structure to answer questions about
  execution order, data dependencies, and graph properties. It's essential for:

  - Execution planning (what order to run nodes)
  - Optimization (eliminate dead code)
  - Validation (detect unreachable nodes)
  - Debugging (understand data flow paths)

  ## Flow Graph

  A flow graph is a directed graph where:
  - Nodes represent operations
  - Edges represent data/control dependencies
  - Graph is acyclic (DAG property)

  ## Example

      # Build flow graph
      {:ok, flow_graph} = IR.FlowAnalysis.build_flow_graph(ir_case)
      # => %{
      #   "n1_source" => %{inputs: [], outputs: ["n2_transform"], artifacts: ["data"]},
      #   "n2_transform" => %{inputs: ["n1_source"], outputs: ["n3_sink"], artifacts: ["result"]}
      # }

      # Get topological order
      {:ok, order} = IR.FlowAnalysis.topological_order(ir_case)
      # => ["n1_source", "n2_transform", "n3_sink"]

      # Find dead nodes
      dead_nodes = IR.FlowAnalysis.find_dead_nodes(ir_case)
      # => ["n99_unused"]

  ## Usage

      # Analyze case structure
      case IR.FlowAnalysis.analyze(ir_case) do
        {:ok, analysis} ->
          # analysis contains: flow_graph, topo_order, dead_nodes, source_nodes, sink_nodes
        {:error, reason} ->
          # Invalid graph structure
      end
  """

  alias IR.{Case, Node, Edge}

  # === Type Specifications ===

  @typedoc """
  Flow graph representation.

  Maps each node ID to its input dependencies, output consumers, and artifacts.
  """
  @type flow_graph :: %{
          String.t() => %{
            inputs: [String.t()],
            outputs: [String.t()],
            artifacts: [String.t()]
          }
        }

  @typedoc """
  Complete flow analysis result.
  """
  @type analysis :: %{
          flow_graph: flow_graph(),
          topological_order: [String.t()],
          dead_nodes: [String.t()],
          source_nodes: [String.t()],
          sink_nodes: [String.t()],
          node_depths: %{String.t() => non_neg_integer()}
        }

  # === Public API ===

  @doc """
  Build flow graph from IR case.

  Constructs a flow graph mapping each node to its dependencies and consumers.

  ## Examples

      iex> {:ok, graph} = build_flow_graph(ir_case)
      iex> graph["n1_source"]
      %{inputs: [], outputs: ["n2_transform"], artifacts: ["data"]}

  ## Returns

  - `{:ok, flow_graph}` - Successfully built flow graph
  - `{:error, reason}` - Invalid graph structure
  """
  @spec build_flow_graph(Case.t()) :: {:ok, flow_graph()} | {:error, String.t()}
  def build_flow_graph(%Case{nodes: nodes, edges: edges}) do
    # Initialize flow graph with all nodes
    initial_graph =
      Map.new(nodes, fn node ->
        {node.id,
         %{
           inputs: [],
           outputs: [],
           artifacts: Enum.map(node.outputs, & &1.artifact)
         }}
      end)

    # Add edges to flow graph
    flow_graph =
      Enum.reduce(edges, initial_graph, fn edge, graph ->
        # Add output edge to source node
        graph =
          Map.update!(graph, edge.from, fn node_flow ->
            %{node_flow | outputs: [edge.to | node_flow.outputs]}
          end)

        # Add input edge to destination node
        Map.update!(graph, edge.to, fn node_flow ->
          %{node_flow | inputs: [edge.from | node_flow.inputs]}
        end)
      end)

    # Deduplicate inputs/outputs
    flow_graph =
      Map.new(flow_graph, fn {node_id, node_flow} ->
        {node_id,
         %{
           node_flow
           | inputs: Enum.uniq(node_flow.inputs),
             outputs: Enum.uniq(node_flow.outputs)
         }}
      end)

    {:ok, flow_graph}
  end

  @doc """
  Compute topological ordering of nodes.

  Returns a valid execution order where all dependencies are satisfied
  (each node appears after all its dependencies).

  ## Examples

      iex> {:ok, order} = topological_order(ir_case)
      iex> order
      ["n1_source", "n2_transform", "n3_sink"]

  ## Algorithm

  Uses Kahn's algorithm for topological sorting:
  1. Find all source nodes (no incoming edges)
  2. Remove source node and its outgoing edges
  3. Repeat until all nodes processed or cycle detected

  ## Returns

  - `{:ok, [node_id]}` - Valid topological order
  - `{:error, reason}` - Graph has cycles (not a DAG)
  """
  @spec topological_order(Case.t()) :: {:ok, [String.t()]} | {:error, String.t()}
  def topological_order(%Case{} = ir_case) do
    {:ok, flow_graph} = build_flow_graph(ir_case)

    # Kahn's algorithm
    case kahn_topological_sort(flow_graph) do
      {:ok, order} -> {:ok, order}
      {:error, _} -> {:error, "Graph contains cycles (not a DAG)"}
    end
  end

  @doc """
  Find dead nodes in IR case.

  A dead node is one that doesn't contribute to any case outputs.
  This happens when:
  - Node has no outgoing edges (sink node) AND is not in case.outputs
  - Node's transitive closure doesn't reach any case outputs

  ## Examples

      iex> dead_nodes = find_dead_nodes(ir_case)
      iex> dead_nodes
      ["n99_unused_transform"]

  ## Returns

  List of node IDs that are dead (don't contribute to outputs).
  """
  @spec find_dead_nodes(Case.t()) :: [String.t()]
  def find_dead_nodes(%Case{outputs: case_outputs} = ir_case) do
    {:ok, flow_graph} = build_flow_graph(ir_case)

    # Build set of nodes that contribute to case outputs
    contributing_nodes = find_contributing_nodes(case_outputs, flow_graph)

    # All nodes that are NOT contributing are dead
    all_node_ids = MapSet.new(Map.keys(flow_graph))
    dead_node_set = MapSet.difference(all_node_ids, contributing_nodes)

    MapSet.to_list(dead_node_set)
  end

  @doc """
  Trace all dependencies for a given node.

  Returns the transitive closure of all nodes that the target node depends on.

  ## Examples

      iex> deps = trace_dependencies(ir_case, "n3_final")
      iex> deps
      ["n1_source", "n2_transform"]

  ## Returns

  List of node IDs that the target node transitively depends on.
  """
  @spec trace_dependencies(Case.t(), String.t()) :: [String.t()]
  def trace_dependencies(%Case{} = ir_case, target_node_id) do
    {:ok, flow_graph} = build_flow_graph(ir_case)

    # DFS to find all upstream dependencies
    traverse_dependencies(target_node_id, flow_graph, MapSet.new(), [])
    |> Enum.reverse()
  end

  @doc """
  Perform complete flow analysis.

  Combines all flow analysis functions into a single comprehensive analysis.

  ## Examples

      iex> {:ok, analysis} = analyze(ir_case)
      iex> analysis.topological_order
      ["n1_source", "n2_transform", "n3_sink"]
      iex> analysis.dead_nodes
      []

  ## Returns

  - `{:ok, analysis}` - Complete flow analysis
  - `{:error, reason}` - Invalid graph structure
  """
  @spec analyze(Case.t()) :: {:ok, analysis()} | {:error, String.t()}
  def analyze(%Case{} = ir_case) do
    with {:ok, flow_graph} <- build_flow_graph(ir_case),
         {:ok, topo_order} <- topological_order(ir_case) do
      dead_nodes = find_dead_nodes(ir_case)
      source_nodes = find_source_nodes(flow_graph)
      sink_nodes = find_sink_nodes(flow_graph)
      node_depths = compute_node_depths(flow_graph, source_nodes)

      analysis = %{
        flow_graph: flow_graph,
        topological_order: topo_order,
        dead_nodes: dead_nodes,
        source_nodes: source_nodes,
        sink_nodes: sink_nodes,
        node_depths: node_depths
      }

      {:ok, analysis}
    end
  end

  # === Private Helpers ===

  # Kahn's algorithm for topological sorting
  @spec kahn_topological_sort(flow_graph()) :: {:ok, [String.t()]} | {:error, :cycle_detected}
  defp kahn_topological_sort(flow_graph) do
    # Count incoming edges for each node
    in_degree =
      Map.new(flow_graph, fn {node_id, node_flow} ->
        {node_id, length(node_flow.inputs)}
      end)

    # Find all source nodes (in_degree = 0)
    initial_queue =
      in_degree
      |> Enum.filter(fn {_node_id, degree} -> degree == 0 end)
      |> Enum.map(fn {node_id, _} -> node_id end)

    # Process queue
    kahn_process_queue(initial_queue, in_degree, flow_graph, [])
  end

  defp kahn_process_queue([], in_degree, _flow_graph, result) do
    # Check if all nodes processed
    if Enum.all?(in_degree, fn {_node_id, degree} -> degree == 0 end) do
      {:ok, Enum.reverse(result)}
    else
      {:error, :cycle_detected}
    end
  end

  defp kahn_process_queue([node_id | rest], in_degree, flow_graph, result) do
    # Get this node's outputs (neighbors)
    node_flow = Map.get(flow_graph, node_id)
    neighbors = node_flow.outputs

    # Decrement in_degree for all neighbors
    new_in_degree =
      Enum.reduce(neighbors, in_degree, fn neighbor_id, acc ->
        Map.update!(acc, neighbor_id, &(&1 - 1))
      end)

    # Find new source nodes (in_degree became 0)
    new_sources =
      Enum.filter(neighbors, fn neighbor_id ->
        Map.get(new_in_degree, neighbor_id) == 0
      end)

    # Add to queue and continue
    new_queue = rest ++ new_sources
    kahn_process_queue(new_queue, new_in_degree, flow_graph, [node_id | result])
  end

  # Find all nodes that contribute to case outputs (reverse DFS)
  @spec find_contributing_nodes([map()], flow_graph()) :: MapSet.t(String.t())
  defp find_contributing_nodes(case_outputs, flow_graph) do
    # Extract node IDs from case outputs
    output_node_ids =
      Enum.map(case_outputs, fn output -> output.from end)
      |> Enum.uniq()

    # For each output node, traverse backwards to find all contributing nodes
    Enum.reduce(output_node_ids, MapSet.new(), fn node_id, acc ->
      contributing = traverse_backwards(node_id, flow_graph, MapSet.new())
      MapSet.union(acc, contributing)
    end)
  end

  # Traverse backwards from node to find all contributing nodes
  @spec traverse_backwards(String.t(), flow_graph(), MapSet.t(String.t())) ::
          MapSet.t(String.t())
  defp traverse_backwards(node_id, flow_graph, visited) do
    if MapSet.member?(visited, node_id) do
      visited
    else
      # Add current node to visited
      visited = MapSet.put(visited, node_id)

      # Get inputs for this node
      node_flow = Map.get(flow_graph, node_id, %{inputs: []})

      # Recursively traverse all inputs
      Enum.reduce(node_flow.inputs, visited, fn input_id, acc ->
        traverse_backwards(input_id, flow_graph, acc)
      end)
    end
  end

  # Traverse dependencies forward
  @spec traverse_dependencies(String.t(), flow_graph(), MapSet.t(String.t()), [String.t()]) ::
          [String.t()]
  defp traverse_dependencies(node_id, flow_graph, visited, acc) do
    if MapSet.member?(visited, node_id) do
      acc
    else
      visited = MapSet.put(visited, node_id)

      # Get inputs for this node
      node_flow = Map.get(flow_graph, node_id, %{inputs: []})

      # Recursively traverse all inputs
      {_visited, acc} =
        Enum.reduce(node_flow.inputs, {visited, acc}, fn input_id, {v, a} ->
          new_acc = traverse_dependencies(input_id, flow_graph, v, a)
          {MapSet.put(v, input_id), [input_id | new_acc]}
        end)

      acc
    end
  end

  # Find source nodes (no incoming edges)
  @spec find_source_nodes(flow_graph()) :: [String.t()]
  defp find_source_nodes(flow_graph) do
    flow_graph
    |> Enum.filter(fn {_node_id, node_flow} -> node_flow.inputs == [] end)
    |> Enum.map(fn {node_id, _} -> node_id end)
  end

  # Find sink nodes (no outgoing edges)
  @spec find_sink_nodes(flow_graph()) :: [String.t()]
  defp find_sink_nodes(flow_graph) do
    flow_graph
    |> Enum.filter(fn {_node_id, node_flow} -> node_flow.outputs == [] end)
    |> Enum.map(fn {node_id, _} -> node_id end)
  end

  # Compute depth of each node (distance from source nodes)
  @spec compute_node_depths(flow_graph(), [String.t()]) :: %{String.t() => non_neg_integer()}
  defp compute_node_depths(flow_graph, source_nodes) do
    # Initialize source nodes with depth 0
    initial_depths = Map.new(source_nodes, fn node_id -> {node_id, 0} end)

    # BFS to compute depths
    compute_depths_bfs(source_nodes, flow_graph, initial_depths)
  end

  defp compute_depths_bfs([], _flow_graph, depths), do: depths

  defp compute_depths_bfs([node_id | rest], flow_graph, depths) do
    current_depth = Map.get(depths, node_id)
    node_flow = Map.get(flow_graph, node_id)

    # Update depths for all outputs
    {new_depths, new_queue} =
      Enum.reduce(node_flow.outputs, {depths, rest}, fn output_id, {d, q} ->
        new_depth = current_depth + 1
        existing_depth = Map.get(d, output_id, :infinity)

        if new_depth < existing_depth do
          # Update depth and add to queue
          {Map.put(d, output_id, new_depth), q ++ [output_id]}
        else
          {d, q}
        end
      end)

    compute_depths_bfs(new_queue, flow_graph, new_depths)
  end
end
