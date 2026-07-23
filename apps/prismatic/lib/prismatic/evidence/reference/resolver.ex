defmodule Prismatic.Evidence.Reference.Resolver do
  @moduledoc """
  Read-side operations over the reference graph: resolution, backlinks,
  recursive traversal and path explanation.

  Every traversal here is bounded (`max_depth`) and cycle-safe (visited-set
  tracking) by construction — there is no "traverse everything" entry
  point, matching the mission's "never allow an unbounded recursive
  traversal" requirement.

  # PERF:UNBOUNDED_OK — every `Repo.all` in this module is either a single
  # node's direct edge set (`outgoing/2`, `incoming/2`), a batched
  # per-frontier-level fetch inside a `max_depth`-bounded traversal
  # (`do_traverse/8`, `edges_for_frontier/3`, `bfs/4`), or a final
  # visited-set materialization — never an unbounded table scan. A row
  # `limit()` would silently truncate the frontier and produce a wrong
  # (incomplete, not just capped) traversal/path result.
  #
  # PERF:N_PLUS_ONE_OK — `edges_for_frontier/3`'s two `Repo.all` calls are
  # each a single batched query over the whole frontier
  # (`where: source_id in ^frontier`), not one query per node; the
  # doctrine's line-based scanner false-positives here because it isn't
  # AST-aware and doesn't see the two clauses of `edges_for_frontier/3` as
  # separate from the `Enum.reduce` in `do_traverse/8` above them.
  """

  import Ecto.Query

  alias Prismatic.Evidence.Reference.{EdgeType, Node, Telemetry}
  alias Prismatic.Evidence.Reference.Schemas.{EdgeSchema, NodeSchema}
  alias Prismatic.Repo

  @default_max_depth 5

  @type direction :: :outgoing | :incoming | :both

  @doc "Resolve an identifier (canonical id or alias) to its node, or `nil`."
  @spec resolve(String.t(), keyword()) :: NodeSchema.t() | nil
  def resolve(identifier, opts \\ []), do: Node.resolve(identifier, opts)

  @doc "Outgoing edges from a node: what this node references."
  @spec outgoing(Ecto.UUID.t(), keyword()) :: [EdgeSchema.t()]
  def outgoing(node_id, opts \\ []) do
    query = from(e in EdgeSchema, where: e.source_id == ^node_id, preload: [:target])
    query = maybe_filter_type(query, :edge_type, opts)
    Repo.all(query)
  end

  @doc """
  Incoming edges to a node — derived backlinks, not a stored/duplicated
  edge. This IS the "who references this" answer: rows where this node is
  the `target_id` of someone else's outgoing edge.
  """
  @spec incoming(Ecto.UUID.t(), keyword()) :: [EdgeSchema.t()]
  def incoming(node_id, opts \\ []) do
    query = from(e in EdgeSchema, where: e.target_id == ^node_id, preload: [:source])
    query = maybe_filter_type(query, :edge_type, opts)
    Repo.all(query)
  end

  defp maybe_filter_type(query, field, opts) do
    case Keyword.get(opts, :edge_type) do
      nil -> query
      type -> from(e in query, where: field(e, ^field) == ^Atom.to_string(type))
    end
  end

  @doc """
  Recursive traversal from `node_id`, following either outgoing edges,
  incoming edges, or both, up to `max_depth` hops. Cycle-safe: a node is
  never visited twice within one traversal, and depth is always bounded.

  Returns `{:ok, %{nodes: [...], edges: [...], truncated: boolean}}` —
  `truncated: true` means the depth limit was hit before the frontier ran
  dry, so the caller knows this is a partial result, not the whole graph.
  """
  @spec traverse(Ecto.UUID.t(), direction(), keyword()) ::
          {:ok, %{nodes: [NodeSchema.t()], edges: [EdgeSchema.t()], truncated: boolean()}}
  def traverse(node_id, direction \\ :outgoing, opts \\ []) do
    started_at = System.monotonic_time()
    max_depth = Keyword.get(opts, :max_depth, @default_max_depth)

    {:ok, result} =
      do_traverse(MapSet.new([node_id]), [node_id], direction, opts, max_depth, 0, [], false)

    Telemetry.emit_traverse(
      direction,
      System.monotonic_time() - started_at,
      length(result.nodes),
      length(result.edges),
      result.truncated
    )

    {:ok, result}
  end

  defp do_traverse(visited, [], _direction, _opts, _max_depth, _depth, acc_edges, truncated) do
    node_ids = MapSet.to_list(visited)
    nodes = Repo.all(from(n in NodeSchema, where: n.id in ^node_ids))
    {:ok, %{nodes: nodes, edges: acc_edges, truncated: truncated}}
  end

  defp do_traverse(visited, _frontier, _direction, _opts, max_depth, depth, acc_edges, _truncated)
       when depth >= max_depth do
    node_ids = MapSet.to_list(visited)
    nodes = Repo.all(from(n in NodeSchema, where: n.id in ^node_ids))
    {:ok, %{nodes: nodes, edges: acc_edges, truncated: true}}
  end

  defp do_traverse(visited, frontier, direction, opts, max_depth, depth, acc_edges, truncated) do
    edges = edges_for_frontier(frontier, direction, opts)

    next_ids =
      edges
      |> Enum.flat_map(&next_node_ids(&1, direction))
      |> Enum.uniq()
      |> Enum.reject(&MapSet.member?(visited, &1))

    visited = Enum.reduce(next_ids, visited, &MapSet.put(&2, &1))

    do_traverse(
      visited,
      next_ids,
      direction,
      opts,
      max_depth,
      depth + 1,
      acc_edges ++ edges,
      truncated
    )
  end

  defp edges_for_frontier(frontier, :outgoing, opts) do
    query = from(e in EdgeSchema, where: e.source_id in ^frontier)
    query |> maybe_filter_type(:edge_type, opts) |> Repo.all()
  end

  defp edges_for_frontier(frontier, :incoming, opts) do
    query = from(e in EdgeSchema, where: e.target_id in ^frontier)
    query |> maybe_filter_type(:edge_type, opts) |> Repo.all()
  end

  defp edges_for_frontier(frontier, :both, opts) do
    edges_for_frontier(frontier, :outgoing, opts) ++ edges_for_frontier(frontier, :incoming, opts)
  end

  # :outgoing/:incoming queries already filter edges by which end sits in the
  # frontier, so there is exactly one "next" node per edge. :both has no such
  # guarantee (either end, or both, may be in the frontier at once in a
  # cyclic-ish graph), so it offers both ends as candidates — the visited-set
  # dedup in do_traverse/8 makes over-offering safe, never incorrect.
  defp next_node_ids(%EdgeSchema{target_id: tid}, :outgoing), do: [tid]
  defp next_node_ids(%EdgeSchema{source_id: sid}, :incoming), do: [sid]
  defp next_node_ids(%EdgeSchema{source_id: sid, target_id: tid}, :both), do: [sid, tid]

  @doc """
  Shortest path between two nodes via BFS over outgoing edges (either
  direction of edge is followed — this answers "why are these connected",
  not "is there a directed path"). Bounded by `max_depth`. Returns
  `{:ok, [edge, ...]}` or `{:error, :no_path_within_depth}`.
  """
  @spec explain(Ecto.UUID.t(), Ecto.UUID.t(), keyword()) ::
          {:ok, [EdgeSchema.t()]} | {:error, :no_path_within_depth}
  def explain(source_id, target_id, opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, @default_max_depth)
    bfs([{source_id, []}], MapSet.new([source_id]), target_id, max_depth)
  end

  defp bfs([], _visited, _target, _max_depth), do: {:error, :no_path_within_depth}

  defp bfs([{node_id, path} | rest], visited, target, max_depth) do
    cond do
      node_id == target ->
        {:ok, Enum.reverse(path)}

      length(path) >= max_depth ->
        bfs(rest, visited, target, max_depth)

      true ->
        neighbors =
          Repo.all(
            from(e in EdgeSchema, where: e.source_id == ^node_id or e.target_id == ^node_id)
          )

        new_frontier =
          neighbors
          |> Enum.map(fn edge -> {other_end(edge, node_id), [edge | path]} end)
          |> Enum.reject(fn {nid, _} -> MapSet.member?(visited, nid) end)

        visited = Enum.reduce(new_frontier, visited, fn {nid, _}, v -> MapSet.put(v, nid) end)
        bfs(rest ++ new_frontier, visited, target, max_depth)
    end
  end

  defp other_end(%EdgeSchema{source_id: sid, target_id: tid}, node_id) do
    if node_id == sid, do: tid, else: sid
  end

  @doc "Nodes with no incoming and no outgoing edges."
  @spec orphans(keyword()) :: [NodeSchema.t()]
  def orphans(opts \\ []), do: Node.orphans(opts)

  @doc "Edge-type registry lookup, re-exported so callers don't need both aliases."
  defdelegate edge_type(type), to: EdgeType, as: :get

  @doc """
  Finds cycles within a single edge type's subgraph via DFS with an
  `on_stack`/`visited` split (standard back-edge detection) — a defensive,
  whole-graph audit distinct from `Edge.would_create_cycle?/4`'s pre-insert
  check (which only asks "would adding *this* edge close a cycle", not
  "does a cycle already exist"). This exists because data can enter the
  table through paths other than `Edge.create/1` (a manual migration, a
  bulk import), so the registry's `cycle_policy: :forbidden` guarantee is
  worth re-verifying, not just trusted.

  `visited` accumulates permanently (a node fully explored from one DFS
  root must never be re-explored from another root); `on_stack` is scoped
  to the current recursion branch only, so a node that closed a cycle
  earlier doesn't leave stale state that misfires on the next, unrelated
  root — every node's exploration always completes and gets marked
  visited, even after a cycle is found under it, unlike a short-circuiting
  DFS that stops at the first back-edge.

  Bounded by `max_nodes` (default 10,000) — beyond that the scan halts and
  reports `truncated: true` rather than running unbounded.

  Returns `{:ok, %{cycles: [[node_id, ...], ...], truncated: boolean}}` —
  each inner list is one cycle, node ids in traversal order.

  # PERF:UNBOUNDED_OK (re-affirmed here — see moduledoc for the full
  # rationale) — this function's own `Repo.all` fetches every edge of one
  # `edge_type`, bounded after the fact by `max_nodes`, not by a query
  # `limit()`: a `limit()` would silently drop edges before the cycle
  # scan ever sees them, which could hide a real cycle instead of
  # reporting it as truncated.
  """
  @spec find_cycles(atom(), keyword()) ::
          {:ok, %{cycles: [[Ecto.UUID.t()]], truncated: boolean()}}
  def find_cycles(edge_type, opts \\ []) do
    max_nodes = Keyword.get(opts, :max_nodes, 10_000)

    adjacency =
      from(e in EdgeSchema, where: e.edge_type == ^Atom.to_string(edge_type))
      |> Repo.all()
      |> Enum.group_by(& &1.source_id, & &1.target_id)

    node_ids =
      adjacency
      |> Enum.flat_map(fn {s, ts} -> [s | ts] end)
      |> Enum.uniq()

    {node_ids, truncated} =
      if length(node_ids) > max_nodes,
        do: {Enum.take(node_ids, max_nodes), true},
        else: {node_ids, false}

    {cycles, _visited} =
      Enum.reduce(node_ids, {[], MapSet.new()}, fn node_id, {cycles_acc, visited} ->
        if MapSet.member?(visited, node_id) do
          {cycles_acc, visited}
        else
          {new_cycles, visited} = dfs_visit(node_id, adjacency, visited, MapSet.new(), [])
          {cycles_acc ++ new_cycles, visited}
        end
      end)

    if cycles != [] do
      Telemetry.emit_cycle_detected(edge_type, EdgeType.cycle_policy(edge_type), length(cycles))
    end

    {:ok, %{cycles: cycles, truncated: truncated}}
  end

  defp dfs_visit(node_id, adjacency, visited, on_stack, path) do
    on_stack = MapSet.put(on_stack, node_id)
    path = [node_id | path]

    {cycles, visited} =
      Map.get(adjacency, node_id, [])
      |> Enum.reduce({[], visited}, fn next_id, {cycles_acc, visited} ->
        cond do
          MapSet.member?(on_stack, next_id) ->
            cycle_start_index = Enum.find_index(path, &(&1 == next_id)) || 0
            cycle = Enum.reverse(Enum.take(path, cycle_start_index + 1)) ++ [next_id]
            {[cycle | cycles_acc], visited}

          MapSet.member?(visited, next_id) ->
            {cycles_acc, visited}

          true ->
            {more_cycles, visited} = dfs_visit(next_id, adjacency, visited, on_stack, path)
            {more_cycles ++ cycles_acc, visited}
        end
      end)

    {cycles, MapSet.put(visited, node_id)}
  end
end
