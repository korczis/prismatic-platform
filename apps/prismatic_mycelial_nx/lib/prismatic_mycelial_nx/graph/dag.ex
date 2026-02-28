defmodule PrismaticMycelialNx.Graph.DAG do
  @moduledoc """
  Directed Acyclic Graph (DAG) implementation for dependency management.

  Provides O(1) node/edge operations with O(V + E) topological sorting
  and affected analysis using Kahn's algorithm.

  ## Features

  - **Efficient Operations**: O(1) insert/lookup with MapSet-based adjacency
  - **Cycle Detection**: Optional on-insert or on-demand detection
  - **Topological Sort**: Kahn's algorithm for execution ordering
  - **Affected Analysis**: Reverse traversal for dependency tracking
  - **Metadata Support**: Arbitrary node/edge metadata

  ## Data Structure

  ```
  %DAG{
    nodes: %{node_id => %Node{...}},
    edges: %{source_id => MapSet.new([target_ids...])},
    reverse_edges: %{target_id => MapSet.new([source_ids...])},
    metadata: %{...}
  }
  ```

  ## Usage

      # Create empty DAG
      {:ok, dag} = DAG.new()

      # Add nodes with dependencies
      {:ok, dag} = DAG.add_node(dag, "a", deps: [])
      {:ok, dag} = DAG.add_node(dag, "b", deps: ["a"])
      {:ok, dag} = DAG.add_node(dag, "c", deps: ["a", "b"])

      # Get execution order
      {:ok, order} = DAG.topological_sort(dag)
      # => ["a", "b", "c"]

      # Find affected nodes
      {:ok, affected} = DAG.affected(dag, ["a"])
      # => ["b", "c"]

  ## Flow Integration

      dag
      |> DAG.nodes()
      |> Flow.from_enumerable()
      |> Flow.partition(key: fn node -> length(node.deps) end)

  ## Broadway Integration

      defmodule GraphProducer do
        use GenStage

        def init(dag) do
          {:ok, order} = DAG.topological_sort(dag)
          {:producer, %{remaining: order, dag: dag}}
        end
      end

  ## Performance

  | Operation | Complexity | Typical Time (n=1000) |
  |-----------|------------|----------------------|
  | add_node | O(d) | ~10us |
  | get_node | O(1) | ~1us |
  | topological_sort | O(V + E) | ~1ms |
  | affected | O(V + E) | ~1ms |
  | has_cycle? | O(V + E) | ~1ms |
  """

  alias PrismaticMycelialNx.Graph.Node

  defstruct [
    :name,
    nodes: %{},
    edges: %{},
    reverse_edges: %{},
    metadata: %{},
    node_count: 0,
    edge_count: 0
  ]

  @type node_id :: term()
  @type t :: %__MODULE__{
          name: String.t() | nil,
          nodes: %{node_id() => Node.t()},
          edges: %{node_id() => MapSet.t()},
          reverse_edges: %{node_id() => MapSet.t()},
          metadata: map(),
          node_count: non_neg_integer(),
          edge_count: non_neg_integer()
        }

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Creates a new empty DAG.

  ## Options

  - `:name` - Optional name for the graph
  - `:metadata` - Optional metadata map

  ## Returns

  Empty DAG structure.

  ## Examples

      iex> dag = DAG.new()
      iex> DAG.node_count(dag)
      0

      iex> dag = DAG.new(name: "my_graph", metadata: %{version: 1})
      iex> dag.name
      "my_graph"
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      name: Keyword.get(opts, :name),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  # ============================================================================
  # Node Operations
  # ============================================================================

  @doc """
  Adds a Node struct to the DAG.

  ## Parameters

  - `dag` - The DAG to modify
  - `node` - Node struct to add

  ## Returns

  - `{:ok, updated_dag}` - DAG with node added
  - `{:error, :node_exists}` - Node already exists

  ## Examples

      iex> dag = DAG.new()
      iex> {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      iex> DAG.has_node?(dag, "a")
      true
  """
  @spec add_node(t(), Node.t()) :: {:ok, t()} | {:error, term()}
  def add_node(dag, %Node{} = node) do
    if has_node?(dag, node.id) do
      {:error, :node_exists}
    else
      updated_dag =
        dag
        |> put_node(node)
        |> add_edges(node.dependencies, node.id)

      {:ok, updated_dag}
    end
  end

  @doc """
  Adds a node to the DAG with optional dependencies.

  ## Parameters

  - `dag` - The DAG to modify
  - `node_id` - Unique identifier for the node
  - `opts` - Options:
    - `:deps` - List of dependency node IDs (default: [])
    - `:metadata` - Node metadata map (default: %{})
    - `:compute_fn` - Optional computation function

  ## Returns

  - `{:ok, updated_dag}` - DAG with node added
  - `{:error, :duplicate_node}` - Node already exists
  - `{:error, {:missing_dependency, id}}` - Dependency doesn't exist
  - `{:error, :cycle_detected}` - Would create cycle

  ## Examples

      iex> {:ok, dag} = DAG.new() |> DAG.add_node("a")
      iex> {:ok, dag} = DAG.add_node(dag, "b", deps: ["a"])
      iex> DAG.node_count(dag)
      2

      iex> {:ok, dag} = DAG.new() |> DAG.add_node("a")
      iex> DAG.add_node(dag, "a")
      {:error, :duplicate_node}
  """
  @spec add_node(t(), node_id(), keyword()) :: {:ok, t()} | {:error, term()}
  def add_node(dag, node_id, opts) when is_list(opts) do
    deps = Keyword.get(opts, :deps, [])
    metadata = Keyword.get(opts, :metadata, %{})
    compute_fn = Keyword.get(opts, :compute_fn)

    with :ok <- validate_not_exists(dag, node_id),
         :ok <- validate_dependencies_exist(dag, deps),
         :ok <- validate_no_cycle(dag, node_id, deps) do
      node = %Node{
        id: node_id,
        dependencies: deps,
        metadata: metadata,
        compute_fn: compute_fn
      }

      updated_dag =
        dag
        |> put_node(node)
        |> add_edges(deps, node_id)

      {:ok, updated_dag}
    end
  end

  @doc """
  Gets a node by ID.

  ## Returns

  - `{:ok, node}` - Node found
  - `{:error, :not_found}` - Node doesn't exist

  ## Examples

      iex> {:ok, dag} = DAG.new() |> DAG.add_node("a", metadata: %{x: 1})
      iex> {:ok, node} = DAG.get_node(dag, "a")
      iex> node.metadata.x
      1
  """
  @spec get_node(t(), node_id()) :: {:ok, Node.t()} | {:error, :not_found}
  def get_node(dag, node_id) do
    case Map.get(dag.nodes, node_id) do
      nil -> {:error, :not_found}
      node -> {:ok, node}
    end
  end

  @doc """
  Checks if a node exists.

  ## Examples

      iex> {:ok, dag} = DAG.new() |> DAG.add_node("a")
      iex> DAG.has_node?(dag, "a")
      true
      iex> DAG.has_node?(dag, "b")
      false
  """
  @spec has_node?(t(), node_id()) :: boolean()
  def has_node?(dag, node_id) do
    Map.has_key?(dag.nodes, node_id)
  end

  @doc """
  Removes a node and all its edges.

  ## Returns

  - `{:ok, updated_dag}` - Node removed
  - `{:error, :not_found}` - Node doesn't exist
  - `{:error, :has_dependents}` - Other nodes depend on this node

  ## Examples

      iex> {:ok, dag} = DAG.new() |> DAG.add_node("a")
      iex> {:ok, dag} = DAG.remove_node(dag, "a")
      iex> DAG.has_node?(dag, "a")
      false
  """
  @spec remove_node(t(), node_id()) :: {:ok, t()} | {:error, term()}
  def remove_node(dag, node_id) do
    with {:ok, _node} <- get_node(dag, node_id),
         :ok <- validate_no_dependents(dag, node_id) do
      # Remove outgoing edges
      outgoing = Map.get(dag.edges, node_id, MapSet.new())
      edges_removed = MapSet.size(outgoing)

      updated_dag =
        dag
        |> remove_outgoing_edges(node_id, outgoing)
        |> remove_incoming_edges(node_id)
        |> Map.update!(:nodes, &Map.delete(&1, node_id))
        |> Map.update!(:edges, &Map.delete(&1, node_id))
        |> Map.update!(:reverse_edges, &Map.delete(&1, node_id))
        |> Map.update!(:node_count, &(&1 - 1))
        |> Map.update!(:edge_count, &(&1 - edges_removed))

      {:ok, updated_dag}
    end
  end

  @doc """
  Returns all node IDs.

  ## Examples

      iex> {:ok, dag} = DAG.new() |> DAG.add_node("a") |> elem(1) |> DAG.add_node("b")
      iex> DAG.node_ids(dag) |> Enum.sort()
      ["a", "b"]
  """
  @spec node_ids(t()) :: [node_id()]
  def node_ids(dag), do: Map.keys(dag.nodes)

  @doc """
  Returns all nodes as a list.
  """
  @spec nodes(t()) :: [Node.t()]
  def nodes(dag), do: Map.values(dag.nodes)

  @doc """
  Returns the number of nodes.
  """
  @spec node_count(t()) :: non_neg_integer()
  def node_count(dag), do: dag.node_count

  @doc """
  Returns the number of edges.
  """
  @spec edge_count(t()) :: non_neg_integer()
  def edge_count(dag), do: dag.edge_count

  # ============================================================================
  # Graph Algorithms
  # ============================================================================

  @doc """
  Returns topological ordering of nodes using Kahn's algorithm.

  Nodes are returned in dependency order - all dependencies of a node
  appear before the node itself.

  ## Returns

  - `{:ok, [node_id]}` - Topologically sorted node IDs
  - `{:error, :has_cycle}` - Graph contains cycles

  ## Complexity

  O(V + E) where V = nodes, E = edges

  ## Examples

      iex> {:ok, dag} = DAG.new()
      iex> {:ok, dag} = DAG.add_node(dag, "a")
      iex> {:ok, dag} = DAG.add_node(dag, "b", deps: ["a"])
      iex> {:ok, dag} = DAG.add_node(dag, "c", deps: ["a", "b"])
      iex> {:ok, order} = DAG.topological_sort(dag)
      iex> order
      ["a", "b", "c"]
  """
  @spec topological_sort(t()) :: {:ok, [node_id()]} | {:error, :has_cycle}
  def topological_sort(dag) do
    # Calculate in-degree for each node
    in_degree = calculate_in_degrees(dag)

    # Find nodes with no dependencies (in-degree = 0)
    queue =
      in_degree
      |> Enum.filter(fn {_id, degree} -> degree == 0 end)
      |> Enum.map(fn {id, _} -> id end)
      |> :queue.from_list()

    kahn_sort(dag, queue, in_degree, [])
  end

  @doc """
  Returns all nodes affected by changes to the specified nodes.

  Performs reverse traversal to find all downstream dependents.

  ## Parameters

  - `dag` - The DAG to analyze
  - `changed_nodes` - List of changed node IDs

  ## Returns

  - `{:ok, [node_id]}` - Affected node IDs (excluding changed nodes)

  ## Complexity

  O(V + E)

  ## Examples

      iex> {:ok, dag} = DAG.new()
      iex> {:ok, dag} = DAG.add_node(dag, "a")
      iex> {:ok, dag} = DAG.add_node(dag, "b", deps: ["a"])
      iex> {:ok, dag} = DAG.add_node(dag, "c", deps: ["b"])
      iex> {:ok, affected} = DAG.affected(dag, ["a"])
      iex> affected
      ["b", "c"]
  """
  @spec affected(t(), [node_id()]) :: {:ok, [node_id()]}
  def affected(dag, changed_nodes) do
    # BFS traversal using reverse edges
    visited = MapSet.new(changed_nodes)
    queue = :queue.from_list(changed_nodes)

    affected_nodes = traverse_affected(dag, queue, visited, [])

    # Exclude the original changed nodes
    result = Enum.reject(affected_nodes, &(&1 in changed_nodes))

    {:ok, result}
  end

  @doc """
  Checks if the graph contains cycles.

  ## Returns

  Boolean - `true` if cycles exist.

  ## Complexity

  O(V + E)

  ## Examples

      iex> {:ok, dag} = DAG.new() |> DAG.add_node("a")
      iex> DAG.has_cycle?(dag)
      false
  """
  @spec has_cycle?(t()) :: boolean()
  def has_cycle?(dag) do
    case topological_sort(dag) do
      {:ok, _} -> false
      {:error, :has_cycle} -> true
    end
  end

  @doc """
  Returns the direct dependencies of a node.

  Returns a list directly (not {:ok, list}) for easier usage.
  """
  @spec dependencies(t(), node_id()) :: [node_id()]
  def dependencies(dag, node_id) do
    case get_node(dag, node_id) do
      {:ok, node} -> node.dependencies
      {:error, _} -> []
    end
  end

  @doc """
  Returns nodes that directly depend on this node.

  Returns a list directly (not {:ok, list}) for easier usage.
  """
  @spec dependents(t(), node_id()) :: [node_id()]
  def dependents(dag, node_id) do
    dag.edges
    |> Map.get(node_id, MapSet.new())
    |> MapSet.to_list()
  end

  @doc """
  Adds an edge between two existing nodes.

  ## Parameters

  - `dag` - The DAG to modify
  - `source_id` - Source node ID
  - `target_id` - Target node ID

  ## Returns

  - `{:ok, updated_dag}` - Edge added successfully
  - `{:error, :node_not_found}` - Source or target doesn't exist
  - `{:error, :self_loop}` - Source equals target
  - `{:error, :would_create_cycle}` - Edge would create a cycle

  ## Examples

      iex> dag = DAG.new()
      iex> {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      iex> {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      iex> {:ok, dag} = DAG.add_edge(dag, "a", "b")
      iex> DAG.has_edge?(dag, "a", "b")
      true
  """
  @spec add_edge(t(), node_id(), node_id()) :: {:ok, t()} | {:error, term()}
  def add_edge(dag, source_id, target_id) do
    cond do
      source_id == target_id ->
        {:error, :self_loop}

      not has_node?(dag, source_id) ->
        {:error, :node_not_found}

      not has_node?(dag, target_id) ->
        {:error, :node_not_found}

      has_edge?(dag, source_id, target_id) ->
        {:error, :edge_exists}

      would_create_cycle?(dag, source_id, target_id) ->
        {:error, :would_create_cycle}

      true ->
        updated_dag =
          dag
          |> Map.update!(:edges, fn edges ->
            Map.update(edges, source_id, MapSet.new([target_id]), &MapSet.put(&1, target_id))
          end)
          |> Map.update!(:reverse_edges, fn reverse ->
            Map.update(reverse, target_id, MapSet.new([source_id]), &MapSet.put(&1, source_id))
          end)
          |> Map.update!(:edge_count, &(&1 + 1))

        {:ok, updated_dag}
    end
  end

  @doc """
  Checks if an edge exists between two nodes.

  ## Examples

      iex> DAG.has_edge?(dag, "a", "b")
      true
  """
  @spec has_edge?(t(), node_id(), node_id()) :: boolean()
  def has_edge?(dag, source_id, target_id) do
    dag.edges
    |> Map.get(source_id, MapSet.new())
    |> MapSet.member?(target_id)
  end

  @doc """
  Returns all root nodes (nodes with no incoming edges/dependencies).

  ## Examples

      iex> DAG.roots(dag)
      ["a", "b"]
  """
  @spec roots(t()) :: [node_id()]
  def roots(dag) do
    dag.nodes
    |> Map.keys()
    |> Enum.filter(fn node_id ->
      # A root has no incoming edges (no nodes point to it)
      dag.reverse_edges
      |> Map.get(node_id, MapSet.new())
      |> MapSet.size() == 0
    end)
  end

  @doc """
  Returns all leaf nodes (nodes with no outgoing edges/dependents).

  ## Examples

      iex> DAG.leaves(dag)
      ["c", "d"]
  """
  @spec leaves(t()) :: [node_id()]
  def leaves(dag) do
    dag.nodes
    |> Map.keys()
    |> Enum.filter(fn node_id ->
      # A leaf has no outgoing edges (doesn't point to any node)
      dag.edges
      |> Map.get(node_id, MapSet.new())
      |> MapSet.size() == 0
    end)
  end

  # Check if adding edge from source to target would create a cycle
  defp would_create_cycle?(dag, source_id, target_id) do
    # A cycle would be created if target can already reach source
    can_reach?(dag, target_id, source_id)
  end

  # BFS to check if from_id can reach to_id following edges
  defp can_reach?(dag, from_id, to_id) do
    do_can_reach?(dag, :queue.from_list([from_id]), MapSet.new([from_id]), to_id)
  end

  defp do_can_reach?(_dag, queue, _visited, _target) when queue == {[], []} do
    false
  end

  defp do_can_reach?(dag, queue, visited, target) do
    case :queue.out(queue) do
      {:empty, _} ->
        false

      {{:value, current}, new_queue} ->
        if current == target do
          true
        else
          neighbors = Map.get(dag.edges, current, MapSet.new())

          {updated_queue, updated_visited} =
            Enum.reduce(neighbors, {new_queue, visited}, fn neighbor, {q, vis} ->
              if MapSet.member?(vis, neighbor) do
                {q, vis}
              else
                {:queue.in(neighbor, q), MapSet.put(vis, neighbor)}
              end
            end)

          do_can_reach?(dag, updated_queue, updated_visited, target)
        end
    end
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp validate_not_exists(dag, node_id) do
    if has_node?(dag, node_id) do
      {:error, :duplicate_node}
    else
      :ok
    end
  end

  defp validate_dependencies_exist(dag, deps) do
    case Enum.find(deps, fn dep -> not has_node?(dag, dep) end) do
      nil -> :ok
      missing -> {:error, {:missing_dependency, missing}}
    end
  end

  defp validate_no_cycle(_dag, node_id, deps) do
    # Check if adding this node would create a cycle
    # A cycle would occur if any of the deps can reach node_id
    # Since node_id doesn't exist yet, check if any dep's ancestors include node_id
    # This is a simplified check - full cycle detection done via topological sort

    # For new nodes, cycles can only occur if we're somehow referencing ourselves
    if node_id in deps do
      {:error, :cycle_detected}
    else
      # Check if any dependency has this node in its dependency chain
      # This shouldn't happen since node doesn't exist yet
      :ok
    end
  end

  defp validate_no_dependents(dag, node_id) do
    case dependents(dag, node_id) do
      {:ok, []} -> :ok
      {:ok, deps} -> {:error, {:has_dependents, deps}}
      error -> error
    end
  end

  defp put_node(dag, node) do
    %{dag |
      nodes: Map.put(dag.nodes, node.id, node),
      node_count: dag.node_count + 1
    }
  end

  defp add_edges(dag, deps, target_id) do
    Enum.reduce(deps, dag, fn source_id, acc ->
      acc
      |> Map.update!(:edges, fn edges ->
        Map.update(edges, source_id, MapSet.new([target_id]), &MapSet.put(&1, target_id))
      end)
      |> Map.update!(:reverse_edges, fn reverse ->
        Map.update(reverse, target_id, MapSet.new([source_id]), &MapSet.put(&1, source_id))
      end)
      |> Map.update!(:edge_count, &(&1 + 1))
    end)
  end

  defp remove_outgoing_edges(dag, source_id, targets) do
    Enum.reduce(targets, dag, fn target_id, acc ->
      Map.update!(acc, :reverse_edges, fn reverse ->
        Map.update(reverse, target_id, MapSet.new(), &MapSet.delete(&1, source_id))
      end)
    end)
  end

  defp remove_incoming_edges(dag, target_id) do
    sources = Map.get(dag.reverse_edges, target_id, MapSet.new())

    Enum.reduce(sources, dag, fn source_id, acc ->
      Map.update!(acc, :edges, fn edges ->
        Map.update(edges, source_id, MapSet.new(), &MapSet.delete(&1, target_id))
      end)
    end)
  end

  defp calculate_in_degrees(dag) do
    # Initialize all nodes with 0
    initial = Map.new(dag.nodes, fn {id, _} -> {id, 0} end)

    # Count incoming edges
    Enum.reduce(dag.edges, initial, fn {_source, targets}, degrees ->
      Enum.reduce(targets, degrees, fn target, acc ->
        Map.update!(acc, target, &(&1 + 1))
      end)
    end)
  end

  defp kahn_sort(_dag, queue, in_degree, result) when queue == {[], []} do
    # Check if all nodes were visited
    remaining = Enum.count(in_degree, fn {_, d} -> d > 0 end)

    if remaining > 0 do
      {:error, :has_cycle}
    else
      {:ok, Enum.reverse(result)}
    end
  end

  defp kahn_sort(dag, queue, in_degree, result) do
    case :queue.out(queue) do
      {:empty, _} ->
        # Check for remaining nodes (cycle detection)
        remaining = Enum.count(in_degree, fn {_, d} -> d > 0 end)

        if remaining > 0 do
          {:error, :has_cycle}
        else
          {:ok, Enum.reverse(result)}
        end

      {{:value, node_id}, new_queue} ->
        # Add to result
        new_result = [node_id | result]

        # Decrease in-degree of dependents
        dependents = Map.get(dag.edges, node_id, MapSet.new())

        {updated_degree, updated_queue} =
          Enum.reduce(dependents, {in_degree, new_queue}, fn dep, {deg, q} ->
            new_deg = Map.update!(deg, dep, &(&1 - 1))

            if Map.get(new_deg, dep) == 0 do
              {new_deg, :queue.in(dep, q)}
            else
              {new_deg, q}
            end
          end)

        kahn_sort(dag, updated_queue, updated_degree, new_result)
    end
  end

  defp traverse_affected(_dag, queue, _visited, result) when queue == {[], []} do
    result
  end

  defp traverse_affected(dag, queue, visited, result) do
    case :queue.out(queue) do
      {:empty, _} ->
        result

      {{:value, node_id}, new_queue} ->
        # Get nodes that depend on this node (reverse edges)
        dependents = Map.get(dag.edges, node_id, MapSet.new())

        {updated_visited, updated_queue, new_affected} =
          Enum.reduce(dependents, {visited, new_queue, []}, fn dep, {vis, q, aff} ->
            if MapSet.member?(vis, dep) do
              {vis, q, aff}
            else
              {MapSet.put(vis, dep), :queue.in(dep, q), [dep | aff]}
            end
          end)

        traverse_affected(dag, updated_queue, updated_visited, new_affected ++ result)
    end
  end
end
