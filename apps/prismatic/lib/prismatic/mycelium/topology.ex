defmodule Prismatic.Mycelium.Topology do
  @moduledoc """
  Pure graph metrics for the mycelium connection graph.

  🇨🇿 **Účel**: Oddělit čistou grafovou matematiku od stavu `Commander`u, aby šla
  ověřit proti ručně spočítanému grafu. Všechny hodnoty jsou **měřené** z adjacency
  mapy — žádné konstanty, žádné náhodné hodnoty.

  A graph is a `%{node => [neighbour]}` adjacency map. Edges are read as directed:
  `avg_path_length/1` averages over ordered reachable pairs, while
  `clustering_coefficient/1` measures how many of a node's neighbours are themselves
  connected.
  """

  @typedoc "Adjacency map: node to its outgoing neighbours"
  @type graph :: %{atom() => [atom()]}

  @typedoc "Measured topology summary"
  @type summary :: %{
          nodes: non_neg_integer(),
          connections: non_neg_integer(),
          clustering: float(),
          avg_path: float()
        }

  @doc """
  Summarises a graph: node count, edge count, clustering coefficient and average
  shortest-path length. Floats are rounded to 4 decimal places.

  ## Examples

      iex> Prismatic.Mycelium.Topology.build(%{a: [:b, :c], b: [:a, :c], c: [:a, :b]})
      %{nodes: 3, connections: 6, clustering: 1.0, avg_path: 1.0}

      iex> Prismatic.Mycelium.Topology.build(%{})
      %{nodes: 0, connections: 0, clustering: 0.0, avg_path: 0.0}

  """
  @spec build(graph()) :: summary()
  def build(graph) when is_map(graph) do
    %{
      nodes: map_size(graph),
      connections: edge_count(graph),
      clustering: Float.round(clustering_coefficient(graph), 4),
      avg_path: Float.round(avg_path_length(graph), 4)
    }
  end

  @doc """
  Total number of edges (sum of adjacency list lengths).

  ## Examples

      iex> Prismatic.Mycelium.Topology.edge_count(%{a: [:b], b: [:a, :c], c: []})
      3

  """
  @spec edge_count(graph()) :: non_neg_integer()
  def edge_count(graph) when is_map(graph) do
    graph |> Map.values() |> Enum.map(&length/1) |> Enum.sum()
  end

  @doc """
  Average local clustering coefficient.

  For each node with at least two neighbours, counts how many of the
  `n * (n - 1) / 2` neighbour pairs are directly connected, then averages over all
  nodes. Nodes with fewer than two neighbours contribute `0.0`.

  ## Examples

      A triangle is fully clustered:

      iex> Prismatic.Mycelium.Topology.clustering_coefficient(%{a: [:b, :c], b: [:a, :c], c: [:a, :b]})
      1.0

      A path has no closed triples:

      iex> Prismatic.Mycelium.Topology.clustering_coefficient(%{a: [:b], b: [:a, :c], c: [:b]})
      0.0

      A star centre sees no links between its leaves:

      iex> Prismatic.Mycelium.Topology.clustering_coefficient(%{hub: [:a, :b, :c], a: [:hub], b: [:hub], c: [:hub]})
      0.0

  """
  @spec clustering_coefficient(graph()) :: float()
  def clustering_coefficient(graph) when is_map(graph) do
    graph
    |> Enum.map(fn {_node, neighbours} -> local_clustering(graph, neighbours) end)
    |> mean()
  end

  @doc """
  Average shortest-path length over all ordered pairs of distinct reachable nodes.

  Unreachable pairs are excluded rather than counted as infinite; a graph with no
  reachable pairs returns `0.0`.

  ## Examples

      Every pair in a triangle is one hop apart:

      iex> Prismatic.Mycelium.Topology.avg_path_length(%{a: [:b, :c], b: [:a, :c], c: [:a, :b]})
      1.0

      In `a - b - c` four pairs are one hop and two are two hops: 8 / 6.

      iex> Prismatic.Mycelium.Topology.avg_path_length(%{a: [:b], b: [:a, :c], c: [:b]})
      1.3333333333333333

      Isolated nodes have no reachable pairs:

      iex> Prismatic.Mycelium.Topology.avg_path_length(%{a: [], b: []})
      0.0

  """
  @spec avg_path_length(graph()) :: float()
  def avg_path_length(graph) when is_map(graph) do
    {total, count} =
      for source <- Map.keys(graph), reduce: {0, 0} do
        {sum_acc, count_acc} ->
          reachable =
            graph
            |> distances_from(source)
            |> Enum.reject(fn {node, _distance} -> node == source end)

          sum = reachable |> Enum.map(fn {_node, distance} -> distance end) |> Enum.sum()
          {sum_acc + sum, count_acc + length(reachable)}
      end

    if count > 0, do: total / count, else: 0.0
  end

  @doc """
  Breadth-first shortest-path distances from `source` to every reachable node,
  including `source` itself at distance `0`.

  ## Examples

      iex> Prismatic.Mycelium.Topology.distances_from(%{a: [:b], b: [:c], c: []}, :a)
      [a: 0, b: 1, c: 2]

      iex> Prismatic.Mycelium.Topology.distances_from(%{a: [], b: [:a]}, :a)
      [a: 0]

  """
  @spec distances_from(graph(), atom()) :: [{atom(), non_neg_integer()}]
  def distances_from(graph, source) when is_map(graph) do
    graph
    |> bfs([{source, 0}], %{source => 0})
    |> Enum.sort_by(fn {node, distance} -> {distance, node} end)
  end

  # ============================================================================
  # Private
  # ============================================================================

  @spec local_clustering(graph(), [atom()]) :: float()
  defp local_clustering(graph, neighbours) do
    degree = length(neighbours)

    if degree < 2 do
      0.0
    else
      links =
        for a <- neighbours, b <- neighbours, a < b, reduce: 0 do
          acc -> if b in Map.get(graph, a, []), do: acc + 1, else: acc
        end

      2 * links / (degree * (degree - 1))
    end
  end

  @spec bfs(graph(), [{atom(), non_neg_integer()}], map()) :: map()
  defp bfs(_graph, [], visited), do: visited

  defp bfs(graph, [{node, distance} | rest], visited) do
    {queue, new_visited} =
      graph
      |> Map.get(node, [])
      |> Enum.reduce({rest, visited}, fn neighbour, {queue, seen} ->
        if Map.has_key?(seen, neighbour) do
          {queue, seen}
        else
          {queue ++ [{neighbour, distance + 1}], Map.put(seen, neighbour, distance + 1)}
        end
      end)

    bfs(graph, queue, new_visited)
  end

  @spec mean([number()]) :: float()
  defp mean([]), do: 0.0
  defp mean(numbers), do: Enum.sum(numbers) / length(numbers)
end
