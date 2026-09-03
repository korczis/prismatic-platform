defmodule Prismatic.Milestones.Graph do
  @moduledoc """
  The issue dependency DAG of a milestone specification.

  Built from each issue's `requires` list on top of OTP's `:digraph`, so cycle
  detection returns the offending path (`:digraph.get_cycle/2`) and the
  topological order comes from `:digraph_utils.topsort/1` — no new graph
  algorithms are implemented here. The mutable digraph is discarded once the
  plain-data struct is computed, so a `Graph` is an immutable value.

  Semantics:

    * `requires` — hard edge; the dependency must be done before the issue
      is ready
    * `supersedes` — the superseded issue is no longer executable; hard edges
      pointing at it are redirected to the superseding issue
    * readiness is computed by `ready/3` from the set of done keys and the
      set of keys blocked for other reasons (unresolved decisions, a human
      `blocked` label in GitLab)
  """

  alias Prismatic.Milestones.IssueSpec

  @typedoc "Why an issue is not ready."
  @type block_reason ::
          {:requires_open, String.t()}
          | {:blocked, term()}
          | {:superseded_by, String.t()}
          | {:missing_dependency, String.t()}
          | {:in_cycle, [String.t()]}

  @type t :: %__MODULE__{
          keys: [String.t()],
          requires: %{String.t() => [String.t()]},
          dependents: %{String.t() => [String.t()]},
          superseded: %{String.t() => String.t()},
          missing: [{String.t(), String.t()}],
          self_dependencies: [String.t()],
          duplicates: [String.t()],
          cycles: [[String.t()]],
          order: [String.t()] | nil,
          levels: [[String.t()]]
        }

  defstruct keys: [],
            requires: %{},
            dependents: %{},
            superseded: %{},
            missing: [],
            self_dependencies: [],
            duplicates: [],
            cycles: [],
            order: nil,
            levels: []

  @doc """
  Builds the graph from issue specs (or any maps with `key`, `requires` and
  `supersedes`).

  ## Examples

      iex> issues = [%{key: "a", requires: [], supersedes: []}, %{key: "b", requires: ["a"], supersedes: []}]
      iex> graph = Prismatic.Milestones.Graph.build(issues)
      iex> {graph.order, graph.levels, graph.cycles}
      {["a", "b"], [["a"], ["b"]], []}

      iex> cyclic = [%{key: "a", requires: ["b"], supersedes: []}, %{key: "b", requires: ["a"], supersedes: []}]
      iex> Prismatic.Milestones.Graph.build(cyclic).cycles
      [["a", "b"]]

  """
  @spec build([IssueSpec.t() | map()]) :: t()
  def build(issues) when is_list(issues) do
    keys = Enum.map(issues, &Map.get(&1, :key))
    known = MapSet.new(Enum.reject(keys, &is_nil/1))

    duplicates =
      keys
      |> Enum.reject(&is_nil/1)
      |> Enum.frequencies()
      |> Enum.filter(&(elem(&1, 1) > 1))
      |> Enum.map(&elem(&1, 0))

    superseded = issues |> superseded_map(known) |> resolve_chains()

    {requires, missing, self_deps} = collect_edges(issues, known, superseded)

    graph = %__MODULE__{
      keys: Enum.reject(keys, &is_nil/1),
      requires: requires,
      dependents: invert(requires),
      superseded: superseded,
      missing: Enum.reverse(missing),
      self_dependencies: Enum.reverse(self_deps),
      duplicates: Enum.sort(duplicates)
    }

    with_digraph(graph, fn dg ->
      cycles = find_cycles(dg, graph.keys)
      acyclic? = :digraph_utils.is_acyclic(dg)
      order = if acyclic?, do: spec_ordered_topsort(graph), else: nil
      %{graph | cycles: cycles, order: order, levels: levels(graph, order)}
    end)
  end

  @doc """
  Computes ready and blocked issues.

  `done` is the set of keys already completed; `blocked` maps keys to a
  reason that blocks them regardless of dependencies (e.g. an unresolved
  decision). Superseded issues and issues inside a cycle are never ready.

  ## Examples

      iex> issues = [%{key: "a", requires: [], supersedes: []}, %{key: "b", requires: ["a"], supersedes: []}]
      iex> graph = Prismatic.Milestones.Graph.build(issues)
      iex> Prismatic.Milestones.Graph.ready(graph, MapSet.new(), %{})
      %{ready: ["a"], blocked: %{"b" => [{:requires_open, "a"}]}, done: []}
      iex> Prismatic.Milestones.Graph.ready(graph, MapSet.new(["a"]), %{})
      %{ready: ["b"], blocked: %{}, done: ["a"]}

  """
  @spec ready(t(), MapSet.t(String.t()), %{String.t() => term()}) :: %{
          ready: [String.t()],
          blocked: %{String.t() => [block_reason()]},
          done: [String.t()]
        }
  def ready(%__MODULE__{} = graph, done, blocked \\ %{}) do
    cycle_members = graph.cycles |> List.flatten() |> MapSet.new()
    missing_by_key = Enum.group_by(graph.missing, &elem(&1, 0), &elem(&1, 1))

    Enum.reduce(graph.keys, %{ready: [], blocked: %{}, done: []}, fn key, acc ->
      if MapSet.member?(done, key) do
        %{acc | done: acc.done ++ [key]}
      else
        bucket_by_readiness(
          acc,
          key,
          block_reasons(graph, key, done, blocked, cycle_members, missing_by_key)
        )
      end
    end)
  end

  defp bucket_by_readiness(acc, key, []), do: %{acc | ready: acc.ready ++ [key]}

  defp bucket_by_readiness(acc, key, reasons),
    do: %{acc | blocked: Map.put(acc.blocked, key, reasons)}

  defp block_reasons(graph, key, done, blocked, cycle_members, missing_by_key) do
    superseded_reason(graph, key) ++
      cycle_reason(graph, key, cycle_members) ++
      missing_reason(missing_by_key, key) ++
      blocked_reason(blocked, key) ++
      open_requirements(graph, key, done)
  end

  @doc """
  Hard edges as `{from_key, to_key}` pairs (issue → requirement), in spec
  order. Used for `relates_to` links in GitLab.

      iex> Prismatic.Milestones.Graph.build([%{key: "a"}, %{key: "b", requires: ["a"]}]) |> Prismatic.Milestones.Graph.edges()
      [{"b", "a"}]
  """
  @spec edges(t()) :: [{String.t(), String.t()}]
  def edges(%__MODULE__{} = graph) do
    Enum.flat_map(graph.keys, fn key -> Enum.map(Map.get(graph.requires, key, []), &{key, &1}) end)
  end

  @doc """
  True when the graph has no cycles, missing or self dependencies and no
  duplicate keys.

      iex> Prismatic.Milestones.Graph.build([%{key: "a"}, %{key: "b", requires: ["a"]}]) |> Prismatic.Milestones.Graph.valid?()
      true
      iex> Prismatic.Milestones.Graph.build([%{key: "a", requires: ["a"]}]) |> Prismatic.Milestones.Graph.valid?()
      false
  """
  @spec valid?(t()) :: boolean()
  def valid?(%__MODULE__{} = graph) do
    graph.cycles == [] and graph.missing == [] and graph.self_dependencies == [] and
      graph.duplicates == []
  end

  @doc """
  The longest dependency chain (critical path) as a list of keys, or `[]`
  when the graph is cyclic.

  ## Examples

      iex> issues = [%{key: "a", requires: [], supersedes: []}, %{key: "b", requires: ["a"], supersedes: []}, %{key: "c", requires: ["a"], supersedes: []}, %{key: "d", requires: ["b", "c"], supersedes: []}]
      iex> Prismatic.Milestones.Graph.critical_path(Prismatic.Milestones.Graph.build(issues))
      ["a", "b", "d"]

  """
  @spec critical_path(t()) :: [String.t()]
  def critical_path(%__MODULE__{order: nil}), do: []

  def critical_path(%__MODULE__{order: order, requires: requires}) do
    {_lengths, best} =
      Enum.reduce(order, {%{}, []}, fn key, {lengths, best} ->
        deps = Map.get(requires, key, [])

        {length, path} =
          deps
          |> Enum.map(fn dep -> Map.get(lengths, dep, {0, []}) end)
          |> Enum.max_by(&elem(&1, 0), fn -> {0, []} end)

        entry = {length + 1, path ++ [key]}
        lengths = Map.put(lengths, key, entry)
        best = if elem(entry, 0) > length(best), do: elem(entry, 1), else: best
        {lengths, best}
      end)

    best
  end

  # -- private ------------------------------------------------------------------

  defp superseded_map(issues, known) do
    Enum.reduce(issues, %{}, fn issue, acc ->
      superseder = Map.get(issue, :key)

      issue
      |> Map.get(:supersedes, [])
      |> Enum.filter(&MapSet.member?(known, &1))
      |> Enum.reduce(acc, fn old, inner -> Map.put(inner, old, superseder) end)
    end)
  end

  # `old -> mid -> new` collapses to `old -> new` so a dependent of `old` is
  # redirected to the executable successor, not to another superseded issue.
  # A supersede cycle stops at the first repeated key.
  defp resolve_chains(superseded) do
    Map.new(superseded, fn {old, _} -> {old, follow(superseded, old, MapSet.new([old]))} end)
  end

  defp follow(superseded, key, seen) do
    case Map.get(superseded, key) do
      nil ->
        key

      next ->
        if MapSet.member?(seen, next),
          do: next,
          else: follow(superseded, next, MapSet.put(seen, next))
    end
  end

  defp collect_edges(issues, known, superseded) do
    Enum.reduce(issues, {%{}, [], []}, fn issue, {requires, missing, self_deps} ->
      key = Map.get(issue, :key)

      if is_nil(key) do
        {requires, missing, self_deps}
      else
        deps = issue |> Map.get(:requires, []) |> Enum.uniq()

        {resolved, missing, self_deps} =
          resolve_deps(key, deps, known, superseded, missing, self_deps)

        {Map.put(requires, key, resolved), missing, self_deps}
      end
    end)
  end

  defp resolve_deps(key, deps, known, superseded, missing, self_deps) do
    Enum.reduce(deps, {[], missing, self_deps}, fn dep, {resolved, missing, self_deps} ->
      target = Map.get(superseded, dep, dep)

      cond do
        target == key -> {resolved, missing, [key | self_deps]}
        not MapSet.member?(known, target) -> {resolved, [{key, dep} | missing], self_deps}
        target in resolved -> {resolved, missing, self_deps}
        true -> {resolved ++ [target], missing, self_deps}
      end
    end)
  end

  defp invert(requires) do
    Enum.reduce(requires, %{}, fn {key, deps}, acc ->
      Enum.reduce(deps, acc, fn dep, inner -> Map.update(inner, dep, [key], &(&1 ++ [key])) end)
    end)
  end

  defp with_digraph(graph, fun) do
    dg = :digraph.new([:private])

    try do
      Enum.each(graph.keys, &:digraph.add_vertex(dg, &1))

      Enum.each(graph.requires, fn {key, deps} ->
        Enum.each(deps, fn dep -> :digraph.add_edge(dg, dep, key) end)
      end)

      fun.(dg)
    after
      :digraph.delete(dg)
    end
  end

  defp find_cycles(dg, keys) do
    keys
    |> Enum.reduce([], fn key, acc ->
      case :digraph.get_cycle(dg, key) do
        false -> acc
        cycle -> [normalize_cycle(cycle) | acc]
      end
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  # get_cycle/2 returns a path that starts and ends at the same vertex; the
  # closing vertex is dropped and the cycle rotated so the smallest key leads,
  # which makes equal cycles compare equal regardless of the entry vertex.
  defp normalize_cycle([first | _rest] = cycle) do
    members =
      case List.last(cycle) do
        ^first when length(cycle) > 1 -> Enum.drop(cycle, -1)
        _other -> cycle
      end

    min = Enum.min(members)
    index = Enum.find_index(members, &(&1 == min))
    {tail, head} = Enum.split(members, index)
    head ++ tail
  end

  # Topological order that respects the specification's order among issues
  # whose requirements are already placed, so previews read the way the
  # author wrote them. Only called once :digraph_utils confirmed acyclicity,
  # so every key is eventually placed.
  defp spec_ordered_topsort(graph) do
    do_topsort(graph.keys, graph.requires, MapSet.new(), [])
  end

  defp do_topsort([], _requires, _placed, acc), do: Enum.reverse(acc)

  defp do_topsort(remaining, requires, placed, acc) do
    placeable? = fn key -> Enum.all?(Map.get(requires, key, []), &MapSet.member?(placed, &1)) end

    case Enum.find(remaining, placeable?) do
      nil ->
        Enum.reverse(acc) ++ remaining

      next ->
        do_topsort(List.delete(remaining, next), requires, MapSet.put(placed, next), [next | acc])
    end
  end

  defp levels(_graph, nil), do: []

  defp levels(graph, order) do
    position = graph.keys |> Enum.with_index() |> Map.new()

    {level_of, _} =
      Enum.reduce(order, {%{}, 0}, fn key, {level_of, _} ->
        deps = Map.get(graph.requires, key, [])
        level = deps |> Enum.map(&Map.get(level_of, &1, -1)) |> Enum.max(fn -> -1 end)
        {Map.put(level_of, key, level + 1), level + 1}
      end)

    level_of
    |> Enum.group_by(&elem(&1, 1), &elem(&1, 0))
    |> Enum.sort_by(&elem(&1, 0))
    |> Enum.map(fn {_level, keys} -> Enum.sort_by(keys, &Map.get(position, &1)) end)
  end

  defp superseded_reason(graph, key) do
    case Map.get(graph.superseded, key) do
      nil -> []
      superseder -> [{:superseded_by, superseder}]
    end
  end

  defp cycle_reason(graph, key, cycle_members) do
    if MapSet.member?(cycle_members, key) do
      cycle = Enum.find(graph.cycles, &(key in &1))
      [{:in_cycle, cycle}]
    else
      []
    end
  end

  defp missing_reason(missing_by_key, key) do
    missing_by_key |> Map.get(key, []) |> Enum.map(&{:missing_dependency, &1})
  end

  defp blocked_reason(blocked, key) do
    case Map.get(blocked, key) do
      nil -> []
      reason -> [{:blocked, reason}]
    end
  end

  defp open_requirements(graph, key, done) do
    graph.requires
    |> Map.get(key, [])
    |> Enum.reject(&MapSet.member?(done, &1))
    |> Enum.map(&{:requires_open, &1})
  end
end
