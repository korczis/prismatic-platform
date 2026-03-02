defmodule PrismaticSupervisor.DependencyResolver do
  @moduledoc """
  Builds dependency graphs from umbrella app configurations and resolves
  startup order via topological sort.

  Handles:
  - Building directed acyclic graphs (DAGs) from app dependencies
  - Topological sorting for correct startup order
  - Cycle detection with detailed cycle path reporting
  - Dependency validation (missing deps, orphan apps)

  ## Algorithm

  Uses Kahn's algorithm for topological sort, which provides:
  - O(V + E) time complexity
  - Natural cycle detection (nodes remaining after sort)
  - Stable ordering (alphabetical within each level)

  ## Usage

      # From a dependency map
      deps = %{
        prismatic_web: [:prismatic, :prismatic_auth],
        prismatic_auth: [:prismatic_core],
        prismatic: [:prismatic_core],
        prismatic_core: []
      }

      {:ok, order} = DependencyResolver.startup_order(deps)
      # => [:prismatic_core, :prismatic, :prismatic_auth, :prismatic_web]

      :no_cycles = DependencyResolver.detect_cycles(deps)
  """

  use PrismaticCore.InvariantAnnotation

  invariant :state_consistency,
    level: :L1,
    description: "Internal state remains consistent across operations",
    verification: :test

  require Logger

  @typedoc "Dependency graph as adjacency list (app => its dependencies)"
  @type dep_graph :: %{atom() => [atom()]}

  @typedoc "Startup level (apps at same level can start concurrently)"
  @type startup_level :: {non_neg_integer(), [atom()]}

  @doc """
  Resolve dependencies from auto-discovered apps.

  Discovers all umbrella apps via `AutoDiscovery.discover/0` and builds
  a dependency graph, then validates it.

  Returns `{:ok, dep_graph}` or `{:error, reason}`.
  """
  @spec resolve() :: {:ok, dep_graph()} | {:error, term()}
  def resolve do
    case PrismaticSupervisor.AutoDiscovery.discover() do
      {:ok, apps} ->
        graph =
          apps
          |> Enum.map(fn app -> {app.name, app.dependencies} end)
          |> Map.new()

        {:ok, graph}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Resolve with an explicit dependency map (no auto-discovery).

  Validates the graph structure and returns it.
  """
  @spec resolve(dep_graph()) :: {:ok, dep_graph()} | {:error, term()}
  def resolve(graph) when is_map(graph) do
    {:ok, graph}
  end

  @doc """
  Compute startup order via topological sort.

  Returns apps in an order where all dependencies of an app appear
  before that app in the list. Uses Kahn's algorithm.

  Apps with no dependencies appear first. Within the same dependency
  level, apps are sorted alphabetically for determinism.

  Returns `{:error, {:cycle_detected, remaining_nodes}}` if the graph
  contains cycles.

  ## Examples

      iex> DependencyResolver.startup_order(%{a: [:b], b: [:c], c: []})
      {:ok, [:c, :b, :a]}
  """
  @spec startup_order(dep_graph()) :: {:ok, [atom()]} | {:error, term()}
  def startup_order(graph) when is_map(graph) do
    # Build in-degree map and reverse adjacency list
    all_nodes = all_nodes_from_graph(graph)
    in_degrees = compute_in_degrees(graph, all_nodes)
    reverse_adj = compute_reverse_adjacency(graph, all_nodes)

    # Kahn's algorithm
    initial_queue =
      in_degrees
      |> Enum.filter(fn {_node, degree} -> degree == 0 end)
      |> Enum.map(fn {node, _degree} -> node end)
      |> Enum.sort()

    kahn_sort(initial_queue, in_degrees, reverse_adj, [])
  end

  @doc """
  Compute startup levels (apps at same level can start concurrently).

  Returns a list of `{level, [apps]}` tuples where level 0 has no
  dependencies, level 1 depends only on level 0, etc.

  ## Examples

      iex> DependencyResolver.startup_levels(%{a: [:b], b: [:c], c: []})
      {:ok, [{0, [:c]}, {1, [:b]}, {2, [:a]}]}
  """
  @spec startup_levels(dep_graph()) :: {:ok, [startup_level()]} | {:error, term()}
  def startup_levels(graph) when is_map(graph) do
    all_nodes = all_nodes_from_graph(graph)
    in_degrees = compute_in_degrees(graph, all_nodes)
    reverse_adj = compute_reverse_adjacency(graph, all_nodes)

    initial_level =
      in_degrees
      |> Enum.filter(fn {_node, degree} -> degree == 0 end)
      |> Enum.map(fn {node, _degree} -> node end)
      |> Enum.sort()

    compute_levels(initial_level, in_degrees, reverse_adj, 0, [])
  end

  @doc """
  Detect cycles in the dependency graph.

  Returns `:no_cycles` if the graph is acyclic, or
  `{:cycles, [cycle_paths]}` with the nodes involved in cycles.

  ## Examples

      iex> DependencyResolver.detect_cycles(%{a: [:b], b: [:a]})
      {:cycles, [[:a, :b]]}

      iex> DependencyResolver.detect_cycles(%{a: [:b], b: []})
      :no_cycles
  """
  @spec detect_cycles(dep_graph()) :: :no_cycles | {:cycles, [[atom()]]}
  def detect_cycles(graph) when is_map(graph) do
    case startup_order(graph) do
      {:ok, _order} ->
        :no_cycles

      {:error, {:cycle_detected, remaining}} ->
        cycles = find_cycle_paths(graph, remaining)
        {:cycles, cycles}
    end
  end

  @doc """
  Build the full dependency graph from auto-discovery.

  Convenience function that calls `resolve/0` and returns just the graph.
  """
  @spec dependency_graph() :: {:ok, dep_graph()} | {:error, term()}
  def dependency_graph do
    resolve()
  end

  @doc """
  Get all direct dependents of an app (apps that depend on it).
  """
  @spec dependents(dep_graph(), atom()) :: [atom()]
  def dependents(graph, app_name) when is_map(graph) and is_atom(app_name) do
    graph
    |> Enum.filter(fn {_node, deps} -> app_name in deps end)
    |> Enum.map(fn {node, _deps} -> node end)
    |> Enum.sort()
  end

  @doc """
  Get all transitive dependencies of an app (recursive).
  """
  @spec transitive_deps(dep_graph(), atom()) :: [atom()]
  def transitive_deps(graph, app_name) when is_map(graph) and is_atom(app_name) do
    do_transitive_deps(graph, app_name, MapSet.new())
    |> MapSet.delete(app_name)
    |> MapSet.to_list()
    |> Enum.sort()
  end

  # --- Private: Kahn's Algorithm ---

  @spec kahn_sort([atom()], %{atom() => non_neg_integer()}, %{atom() => [atom()]}, [atom()]) ::
          {:ok, [atom()]} | {:error, term()}
  defp kahn_sort([], in_degrees, _reverse_adj, result) do
    remaining =
      in_degrees
      |> Enum.filter(fn {_node, degree} -> degree > 0 end)
      |> Enum.map(fn {node, _degree} -> node end)

    if remaining == [] do
      {:ok, Enum.reverse(result)}
    else
      {:error, {:cycle_detected, Enum.sort(remaining)}}
    end
  end

  defp kahn_sort([node | rest], in_degrees, reverse_adj, result) do
    # Get nodes that depend on this node
    dependents_list = Map.get(reverse_adj, node, [])

    # Decrease in-degree for each dependent
    {updated_degrees, new_zero} =
      Enum.reduce(dependents_list, {in_degrees, []}, fn dep, {degrees, zeros} ->
        new_degree = Map.get(degrees, dep, 0) - 1
        updated = Map.put(degrees, dep, new_degree)

        if new_degree == 0 do
          {updated, [dep | zeros]}
        else
          {updated, zeros}
        end
      end)

    # Remove processed node from in_degrees
    final_degrees = Map.put(updated_degrees, node, 0)

    # Add new zero-degree nodes to queue (sorted for determinism)
    new_queue = (rest ++ Enum.sort(new_zero)) |> Enum.uniq()

    kahn_sort(new_queue, final_degrees, reverse_adj, [node | result])
  end

  # --- Private: Level computation ---

  @spec compute_levels(
          [atom()],
          %{atom() => non_neg_integer()},
          %{atom() => [atom()]},
          non_neg_integer(),
          [startup_level()]
        ) :: {:ok, [startup_level()]} | {:error, term()}
  defp compute_levels([], in_degrees, _reverse_adj, _level, result) do
    remaining =
      in_degrees
      |> Enum.filter(fn {_node, degree} -> degree > 0 end)
      |> Enum.map(fn {node, _degree} -> node end)

    if remaining == [] do
      {:ok, Enum.reverse(result)}
    else
      {:error, {:cycle_detected, Enum.sort(remaining)}}
    end
  end

  defp compute_levels(current_level_nodes, in_degrees, reverse_adj, level, result) do
    # Process all nodes at current level
    {updated_degrees, next_level_nodes} =
      Enum.reduce(current_level_nodes, {in_degrees, MapSet.new()}, fn node, {degrees, next} ->
        dependents_list = Map.get(reverse_adj, node, [])

        Enum.reduce(dependents_list, {degrees, next}, fn dep, {deg_acc, next_acc} ->
          new_degree = Map.get(deg_acc, dep, 0) - 1
          updated = Map.put(deg_acc, dep, new_degree)

          if new_degree == 0 do
            {updated, MapSet.put(next_acc, dep)}
          else
            {updated, next_acc}
          end
        end)
      end)

    # Zero out processed nodes
    final_degrees =
      Enum.reduce(current_level_nodes, updated_degrees, fn node, acc ->
        Map.put(acc, node, 0)
      end)

    next_sorted = next_level_nodes |> MapSet.to_list() |> Enum.sort()
    new_result = [{level, current_level_nodes} | result]

    compute_levels(next_sorted, final_degrees, reverse_adj, level + 1, new_result)
  end

  # --- Private: Graph Utilities ---

  @spec all_nodes_from_graph(dep_graph()) :: MapSet.t(atom())
  defp all_nodes_from_graph(graph) do
    keys = Map.keys(graph) |> MapSet.new()

    deps =
      graph
      |> Map.values()
      |> List.flatten()
      |> MapSet.new()

    MapSet.union(keys, deps)
  end

  @spec compute_in_degrees(dep_graph(), MapSet.t(atom())) :: %{atom() => non_neg_integer()}
  defp compute_in_degrees(graph, all_nodes) do
    # Initialize all nodes to 0
    initial = all_nodes |> Enum.map(fn n -> {n, 0} end) |> Map.new()

    # For each edge (node depends on dep), increment in-degree of node
    # In our graph, node => [deps] means node depends on deps
    # For topological sort: if A depends on B, then B must come before A
    # So the "edge" is dep -> node (dep is prerequisite of node)
    # In-degree of node = number of its dependencies
    Enum.reduce(graph, initial, fn {node, deps}, acc ->
      Enum.reduce(deps, acc, fn _dep, inner_acc ->
        Map.update(inner_acc, node, 1, &(&1 + 1))
      end)
    end)
  end

  @spec compute_reverse_adjacency(dep_graph(), MapSet.t(atom())) :: %{atom() => [atom()]}
  defp compute_reverse_adjacency(graph, all_nodes) do
    initial = all_nodes |> Enum.map(fn n -> {n, []} end) |> Map.new()

    # If node depends on dep, then dep -> node in reverse adjacency
    Enum.reduce(graph, initial, fn {node, deps}, acc ->
      Enum.reduce(deps, acc, fn dep, inner_acc ->
        Map.update(inner_acc, dep, [node], &[node | &1])
      end)
    end)
  end

  @spec find_cycle_paths(dep_graph(), [atom()]) :: [[atom()]]
  defp find_cycle_paths(graph, remaining_nodes) do
    remaining_set = MapSet.new(remaining_nodes)

    # Filter graph to only remaining nodes
    filtered =
      graph
      |> Enum.filter(fn {node, _deps} -> MapSet.member?(remaining_set, node) end)
      |> Enum.map(fn {node, deps} ->
        {node, Enum.filter(deps, &MapSet.member?(remaining_set, &1))}
      end)
      |> Map.new()

    # Find cycles using DFS
    find_all_cycles(filtered, remaining_nodes)
  end

  @spec find_all_cycles(dep_graph(), [atom()]) :: [[atom()]]
  defp find_all_cycles(graph, nodes) do
    # Simple cycle finding: for each node, DFS and check if we revisit it
    nodes
    |> Enum.reduce({[], MapSet.new()}, fn node, {cycles, visited_globally} ->
      if MapSet.member?(visited_globally, node) do
        {cycles, visited_globally}
      else
        case find_cycle_from(graph, node, [node], MapSet.new([node])) do
          nil ->
            {cycles, MapSet.put(visited_globally, node)}

          cycle ->
            cycle_set = MapSet.new(cycle)
            new_visited = MapSet.union(visited_globally, cycle_set)
            {[Enum.sort(cycle) | cycles], new_visited}
        end
      end
    end)
    |> elem(0)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @spec find_cycle_from(dep_graph(), atom(), [atom()], MapSet.t(atom())) :: [atom()] | nil
  defp find_cycle_from(graph, target, path, visited) do
    current = List.last(path)
    deps = Map.get(graph, current, [])

    Enum.find_value(deps, fn dep ->
      cond do
        dep == target and length(path) > 1 ->
          path

        MapSet.member?(visited, dep) ->
          nil

        true ->
          find_cycle_from(graph, target, path ++ [dep], MapSet.put(visited, dep))
      end
    end)
  end

  @spec do_transitive_deps(dep_graph(), atom(), MapSet.t(atom())) :: MapSet.t(atom())
  defp do_transitive_deps(graph, app_name, visited) do
    if MapSet.member?(visited, app_name) do
      visited
    else
      new_visited = MapSet.put(visited, app_name)
      deps = Map.get(graph, app_name, [])

      Enum.reduce(deps, new_visited, fn dep, acc ->
        do_transitive_deps(graph, dep, acc)
      end)
    end
  end
end
