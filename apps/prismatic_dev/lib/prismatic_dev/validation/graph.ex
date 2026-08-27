defmodule Prismatic.Dev.Validation.Graph do
  @moduledoc """
  The canonical validation DAG: registry validation, deterministic topological
  ordering, and scope-aware planning.

  Planning is pure: `plan/3` maps (profile, scope, env) to an ordered list of
  `{node, :selected | :skipped, reason}` entries with no side effects, so the
  same inputs always produce the same plan (`--plan` output is deterministic
  and diffable — the parity mechanism of EPIC 5 compares exactly these plans).
  """

  alias Prismatic.Dev.Validation.{Node, Profiles, Scope}

  @typedoc "One planned entry."
  @type plan_entry :: {Node.t(), :selected | :skipped, String.t()}

  @doc """
  Validate registry invariants: unique ids, resolvable `requires` /
  `supersedes` references, and an acyclic dependency relation.

  Returns `:ok` or `{:error, message}`.

  ## Examples

      iex> Prismatic.Dev.Validation.Graph.validate_registry()
      :ok
  """
  @spec validate_registry([Node.t()]) :: :ok | {:error, String.t()}
  def validate_registry(nodes \\ Profiles.nodes()) do
    ids = Enum.map(nodes, & &1.id)

    cond do
      length(Enum.uniq(ids)) != length(ids) ->
        {:error, "duplicate node ids: #{inspect(ids -- Enum.uniq(ids))}"}

      unresolved_refs(nodes, ids) != [] ->
        {:error, "unresolved node references: #{inspect(unresolved_refs(nodes, ids))}"}

      match?({:error, _}, topological_order(nodes)) ->
        {:error, "dependency cycle detected"}

      true ->
        :ok
    end
  end

  @doc """
  Deterministic topological order (Kahn), with registry definition order as
  the tie-breaker among ready nodes.

  ## Examples

      iex> {:ok, ordered} = Prismatic.Dev.Validation.Graph.topological_order()
      iex> ids = Enum.map(ordered, & &1.id)
      iex> Enum.find_index(ids, &(&1 == :format_check)) <
      ...>   Enum.find_index(ids, &(&1 == :compile_affected))
      true
  """
  @spec topological_order([Node.t()]) :: {:ok, [Node.t()]} | {:error, String.t()}
  def topological_order(nodes \\ Profiles.nodes()) do
    by_id = Map.new(nodes, &{&1.id, &1})
    kahn(nodes, by_id, MapSet.new(), [])
  end

  @doc """
  Build the execution plan for a cumulative `profile` given a resolved scope.

  Selection rules, applied in order (first matching skip wins):

    1. profile membership (`Node.in_profile?/2`)
    2. supersession — a selected higher-profile node skips the nodes it
       `supersedes` (e.g. `:doctrines_all` supersedes `:doctrines_changed`)
    3. applicability against the scope (`:always` / `{:changed_paths, re}` /
       `:affected_apps` / `{:env_absent, var}`)
    4. caller policy skips from `opts` (`skip_tests: true` skips test nodes,
       `only: [ids]` restricts to a subset plus its prerequisites,
       `with: [ids]` ADDS named higher-profile nodes to a lower profile —
       the exact-mapping primitive for legacy layers such as
       `wt test strict` = STANDARD + `:credo_strict`)

  `opts[:nodes]` overrides the registry (`Profiles.nodes/0`) — a test seam
  for hermetic fixtures; every real caller omits it.

  Returns entries for every node of the profile — skipped nodes stay visible
  with their reason, so evidence explains what did NOT run and why.
  """
  @spec plan(Node.profile(), Scope.t(), keyword()) :: {:ok, [plan_entry()]} | {:error, String.t()}
  def plan(profile, %Scope{} = scope, opts \\ []) do
    with {:ok, ordered} <- topological_order(Keyword.get(opts, :nodes, Profiles.nodes())) do
      extra = opts |> Keyword.get(:with, []) |> MapSet.new()

      in_profile =
        Enum.filter(ordered, fn node ->
          Node.in_profile?(node, profile) or MapSet.member?(extra, node.id)
        end)

      superseded =
        in_profile
        |> Enum.flat_map(& &1.supersedes)
        |> MapSet.new()

      only = opts |> Keyword.get(:only) |> normalize_only(in_profile)

      entries =
        Enum.map(in_profile, fn node ->
          classify(node, scope, superseded, only, opts)
        end)

      {:ok, entries}
    end
  end

  @doc """
  The selected nodes of a plan, in execution order.
  """
  @spec selected([plan_entry()]) :: [Node.t()]
  def selected(entries) do
    for {node, :selected, _reason} <- entries, do: node
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp unresolved_refs(nodes, ids) do
    id_set = MapSet.new(ids)

    nodes
    |> Enum.flat_map(&(&1.requires ++ &1.supersedes))
    |> Enum.reject(&MapSet.member?(id_set, &1))
    |> Enum.uniq()
  end

  defp kahn(remaining, by_id, done, acc) do
    case Enum.split_with(remaining, fn node ->
           Enum.all?(node.requires, fn dep ->
             MapSet.member?(done, dep) or not Map.has_key?(by_id, dep)
           end)
         end) do
      {[], []} ->
        {:ok, Enum.reverse(acc)}

      {[], _stuck} ->
        {:error, "dependency cycle detected"}

      {ready, rest} ->
        done = Enum.into(Enum.map(ready, & &1.id), done)
        kahn(rest, by_id, done, Enum.reverse(ready) ++ acc)
    end
  end

  defp normalize_only(nil, _in_profile), do: nil

  defp normalize_only(ids, in_profile) do
    requested = MapSet.new(ids)
    by_id = Map.new(in_profile, &{&1.id, &1})

    # Include transitive prerequisites so an --only node stays executable.
    closure =
      Enum.reduce(ids, requested, fn id, acc -> add_requires(id, by_id, acc) end)

    closure
  end

  defp add_requires(id, by_id, acc) do
    case Map.fetch(by_id, id) do
      {:ok, node} ->
        Enum.reduce(node.requires, MapSet.put(acc, id), fn dep, inner ->
          if MapSet.member?(inner, dep), do: inner, else: add_requires(dep, by_id, inner)
        end)

      :error ->
        acc
    end
  end

  defp classify(node, scope, superseded, only, opts) do
    cond do
      MapSet.member?(superseded, node.id) ->
        {node, :skipped, "superseded by a higher-profile node"}

      only != nil and not MapSet.member?(only, node.id) ->
        {node, :skipped, "not in --only selection"}

      Keyword.get(opts, :skip_tests, false) and test_node?(node) ->
        {node, :skipped, "tests skipped by caller policy (--skip-tests)"}

      true ->
        applicability(node, scope)
    end
  end

  defp test_node?(%Node{id: id}), do: id in [:tests_affected, :test_full, :osint_pipeline_tests]

  defp applicability(%Node{applicability: :always} = node, _scope) do
    {node, :selected, "always applicable"}
  end

  defp applicability(%Node{applicability: {:changed_paths, regex}} = node, scope) do
    case Enum.filter(scope.changed_files, &Regex.match?(regex, &1)) do
      [] ->
        if scope.root_invalidated? do
          {node, :selected, "root-level change expands scope conservatively"}
        else
          {node, :skipped, "no changed file matches #{inspect(regex.source)}"}
        end

      [first | _] = matches ->
        {node, :selected, "#{length(matches)} changed file(s) match (e.g. #{first})"}
    end
  end

  defp applicability(%Node{applicability: :affected_apps} = node, scope) do
    case scope.affected_apps do
      [] -> {node, :skipped, "no affected apps in scope"}
      apps -> {node, :selected, "#{length(apps)} affected app(s)"}
    end
  end

  defp applicability(%Node{applicability: {:env_absent, var}} = node, _scope) do
    case System.get_env(var) do
      nil ->
        {node, :selected, "re-entrancy guard #{var} absent"}

      _set ->
        {node, :skipped, "re-entrancy guard: #{var} is set (already inside this validation)"}
    end
  end
end
