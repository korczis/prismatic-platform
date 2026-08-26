defmodule Prismatic.Dev.Validation.Scope do
  @moduledoc """
  The canonical affected-scope resolver.

  Replaces the ≥ 9 independent path→app mappings and 6 changed-file mechanism
  families documented in
  `docs/development/tooling-consolidation/duplication-answers.md`. There is one
  algorithm for hooks, local CI and remote CI:

      changed files
        → owning apps            (path prefix `apps/<name>/`)
        → affected apps          (reverse closure over the umbrella dep graph)
        → root invalidation      (root mix.exs / mix.lock / config/** /
                                  .tool-versions ⇒ ALL apps)

  Design decisions (deliberate, documented — see EPIC 0 parity baseline):

    * Changed-file detection uses `--diff-filter=ACMR` with NUL-safe `-z`
      parsing. This is *stricter* than the legacy `ACM` (renamed files become
      visible) and than the unfiltered variants (deletions stay excluded from
      content scans — a deleted file cannot be scanned).
    * The umbrella dependency graph is derived by parsing each
      `apps/*/mix.exs` with `Code.string_to_quoted/1` and walking the AST for
      `in_umbrella: true` dependencies. This fixes both documented hazards of
      the legacy regex (`{:(\\w+), in_umbrella: true}`): commented-out deps no
      longer create false edges, and `in_umbrella: true, runtime: ...` forms
      are no longer dropped.
    * The resolver is conservative: when scope cannot safely be narrowed it
      expands (`root_invalidated?: true` selects every app) rather than
      silently omitting work.

  Every selection carries a WHY entry so `--explain` can show the exact
  reason an app or gate was chosen.
  """

  alias Prismatic.Dev.Validation.{GitEnv, Trees}

  @enforce_keys [:mode]
  defstruct mode: nil,
            changed_files: [],
            owning_apps: [],
            affected_apps: [],
            all_apps: [],
            root_invalidated?: false,
            reasons: %{},
            why: []

  @typedoc """
  Changed-file detection mode.

    * `:staged` — the index against `HEAD` (`git diff --cached`)
    * `{:base, sha}` — three-dot diff of the working tree against `sha`
    * `{:merge, sha}` — what `HEAD` contributes on top of `sha` in their merge
      result (`git merge-tree --write-tree sha HEAD`, diffed against the
      merge-base tree of the two) — the branch side only, never `sha`'s own
      commits; used for merge-result validation (EPIC 7 §32)
    * `:none` — no changed files (explicit `:changed_files` override, or a
      caller that only needs `resolve/2` for its app graph)
  """
  @type mode :: :staged | {:base, String.t()} | {:merge, String.t()} | :none

  @type t :: %__MODULE__{
          mode: mode(),
          changed_files: [String.t()],
          owning_apps: [String.t()],
          affected_apps: [String.t()],
          all_apps: [String.t()],
          root_invalidated?: boolean(),
          reasons: %{optional(String.t()) => [String.t()]},
          why: [String.t()]
        }

  @root_invalidating ~w(mix.exs mix.lock .tool-versions)
  @root_config_prefix "config/"

  @doc """
  Resolve the validation scope for the repository at `repo_root`.

  Options:

    * `:mode` — `:staged` (default; the index, matching commit-gate semantics),
      `{:base, sha}` (three-dot diff against a base revision), or
      `{:merge, sha}` (branch-only contribution to the merge of `sha` and
      `HEAD` — see `t:mode/0`)
    * `:changed_files` — explicit override for tests / callers that already
      know the change set (skips git invocation)
  """
  @spec resolve(String.t(), keyword()) :: {:ok, t()} | {:error, String.t()}
  def resolve(repo_root, opts \\ []) do
    mode = Keyword.get(opts, :mode, :staged)

    with {:ok, changed} <- changed_files(repo_root, mode, opts),
         {:ok, graph, warnings} <- app_graph_with_warnings(repo_root) do
      scope = build(mode, changed, graph)
      {:ok, %{scope | why: warnings ++ scope.why}}
    end
  end

  @doc """
  Map one changed file to its owning umbrella app, if any.

  ## Examples

      iex> Prismatic.Dev.Validation.Scope.owning_app("apps/prismatic_web/lib/x.ex")
      {:ok, "prismatic_web"}

      iex> Prismatic.Dev.Validation.Scope.owning_app("docs/guide.md")
      :none
  """
  @spec owning_app(String.t()) :: {:ok, String.t()} | :none
  def owning_app(path) do
    case Regex.run(~r{^apps/([^/]+)/}, path) do
      [_, app] -> {:ok, app}
      nil -> :none
    end
  end

  @doc """
  True when a changed path invalidates the whole umbrella (root build inputs).

  ## Examples

      iex> Prismatic.Dev.Validation.Scope.root_invalidating?("mix.lock")
      true

      iex> Prismatic.Dev.Validation.Scope.root_invalidating?("config/test.exs")
      true

      iex> Prismatic.Dev.Validation.Scope.root_invalidating?("docs/a.md")
      false
  """
  @spec root_invalidating?(String.t()) :: boolean()
  def root_invalidating?(path) do
    path in @root_invalidating or String.starts_with?(path, @root_config_prefix)
  end

  @doc """
  Parse the umbrella dependency graph from `apps/*/mix.exs` files.

  Returns `{:ok, %{app_name => [dep_app_names]}}`. Only `in_umbrella: true`
  dependencies form edges. An app whose `mix.exs` cannot be read or parsed
  is treated **conservatively**: it is given an edge to every other app, so
  any change anywhere selects it. Unknown edges must widen the affected set,
  never shrink it — an app with no recorded dependencies would silently be
  skipped when one of its real dependencies changed. `app_graph_with_warnings/1`
  exposes the per-file reason for every such degradation.
  """
  @spec app_graph(String.t()) :: {:ok, %{optional(String.t()) => [String.t()]}}
  def app_graph(repo_root) do
    {:ok, graph, _warnings} = app_graph_with_warnings(repo_root)
    {:ok, graph}
  end

  @doc """
  Same as `app_graph/1`, also returning one warning string per `mix.exs`
  that could not be parsed (and was therefore widened to depend on all apps).
  """
  @spec app_graph_with_warnings(String.t()) ::
          {:ok, %{optional(String.t()) => [String.t()]}, [String.t()]}
  def app_graph_with_warnings(repo_root) do
    parsed =
      repo_root
      |> Path.join("apps/*/mix.exs")
      |> Path.wildcard()
      |> Enum.map(fn mix_exs ->
        app = mix_exs |> Path.dirname() |> Path.basename()
        {app, umbrella_deps(mix_exs)}
      end)

    all_apps = Enum.map(parsed, fn {app, _} -> app end)

    {graph, warnings} =
      Enum.reduce(parsed, {%{}, []}, fn
        {app, {:ok, deps}}, {g, w} ->
          {Map.put(g, app, deps), w}

        {app, {:error, reason}}, {g, w} ->
          widened = all_apps |> List.delete(app) |> Enum.sort()

          warning =
            IO.iodata_to_binary([
              app,
              ": mix.exs unreadable or unparseable (",
              reason,
              "); widened to depend on all ",
              Integer.to_string(length(widened)),
              " other apps"
            ])

          {Map.put(g, app, widened), [warning | w]}
      end)

    {:ok, graph, Enum.reverse(warnings)}
  end

  @doc """
  Reverse-dependency closure: every app that (transitively) depends on any of
  the `seed` apps, including the seeds themselves.

  ## Examples

      iex> graph = %{"a" => [], "b" => ["a"], "c" => ["b"], "d" => []}
      iex> Prismatic.Dev.Validation.Scope.dependents_closure(graph, ["a"])
      ["a", "b", "c"]
  """
  @spec dependents_closure(%{optional(String.t()) => [String.t()]}, [String.t()]) :: [String.t()]
  def dependents_closure(graph, seed) do
    reverse =
      Enum.reduce(graph, %{}, fn {app, deps}, acc ->
        Enum.reduce(deps, acc, fn dep, inner ->
          Map.update(inner, dep, [app], &[app | &1])
        end)
      end)

    walk(seed, reverse, MapSet.new(seed)) |> MapSet.to_list() |> Enum.sort()
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp walk([], _reverse, seen), do: seen

  defp walk([app | rest], reverse, seen) do
    dependents = Map.get(reverse, app, [])
    fresh = Enum.reject(dependents, &MapSet.member?(seen, &1))
    walk(fresh ++ rest, reverse, Enum.into(fresh, seen))
  end

  defp changed_files(repo_root, mode, opts) do
    case Keyword.fetch(opts, :changed_files) do
      {:ok, files} when is_list(files) -> {:ok, files}
      :error -> git_changed_files(repo_root, mode)
    end
  end

  defp git_changed_files(repo_root, :staged) do
    run_git(repo_root, ["diff", "--cached", "--name-only", "--diff-filter=ACMR", "-z"])
  end

  defp git_changed_files(repo_root, {:base, sha}) do
    run_git(repo_root, ["diff", "--name-only", "--diff-filter=ACMR", "-z", "#{sha}...HEAD"])
  end

  defp git_changed_files(repo_root, {:merge, sha}) do
    # Diff FROM sha's own tree, not their merge-base: sha's own commits must
    # produce no diff (they are already the "from" side), so only what HEAD
    # contributes on top of sha survives — the branch side only.
    with {:ok, base_tree} <- Trees.tree_of(repo_root, sha),
         {:ok, merge_tree} <- Trees.merge_tree(repo_root, sha) do
      Trees.changed_between(repo_root, base_tree, merge_tree)
    end
  end

  defp git_changed_files(_repo_root, :none), do: {:ok, []}

  defp run_git(repo_root, args) do
    case System.cmd("git", args, cd: repo_root, env: GitEnv.scrubbed(), stderr_to_stdout: true) do
      {out, 0} ->
        {:ok, out |> String.split(<<0>>, trim: true) |> Enum.sort()}

      {out, code} ->
        {:error, "git #{Enum.join(args, " ")} failed (#{code}): #{String.slice(out, 0, 500)}"}
    end
  end

  defp build(mode, changed, graph) do
    all_apps = graph |> Map.keys() |> Enum.sort()
    root_hits = Enum.filter(changed, &root_invalidating?/1)

    {owning, ownership_why} =
      Enum.reduce(changed, {MapSet.new(), []}, fn file, {apps, why} ->
        case owning_app(file) do
          {:ok, app} -> {MapSet.put(apps, app), [{app, "changed file #{file}"} | why]}
          :none -> {apps, why}
        end
      end)

    owning = owning |> MapSet.to_list() |> Enum.sort()

    if root_hits != [] do
      %__MODULE__{
        mode: mode,
        changed_files: changed,
        owning_apps: owning,
        affected_apps: all_apps,
        all_apps: all_apps,
        root_invalidated?: true,
        reasons: Map.new(all_apps, &{&1, ["root-level change: #{Enum.join(root_hits, ", ")}"]}),
        why: ["all #{length(all_apps)} apps selected: root-level change (#{hd(root_hits)})"]
      }
    else
      affected = dependents_closure(graph, owning)

      reasons =
        ownership_why
        |> Enum.group_by(fn {app, _} -> app end, fn {_, why} -> why end)
        |> Map.new()
        |> then(fn direct ->
          Enum.reduce(affected -- owning, direct, fn app, acc ->
            Map.put(acc, app, ["reverse dependency on a changed app"])
          end)
        end)

      %__MODULE__{
        mode: mode,
        changed_files: changed,
        owning_apps: owning,
        affected_apps: affected,
        all_apps: all_apps,
        root_invalidated?: false,
        reasons: reasons,
        why:
          Enum.map(owning, &"#{&1}: direct ownership of changed files") ++
            Enum.map(affected -- owning, &"#{&1}: compile-time dependent of a changed app")
      }
    end
  end

  defp umbrella_deps(mix_exs_path) do
    case File.read(mix_exs_path) do
      {:ok, source} -> source |> Code.string_to_quoted() |> extract_umbrella_deps()
      {:error, reason} -> {:error, "read: #{inspect(reason)}"}
    end
  end

  defp extract_umbrella_deps({:ok, ast}) do
    {_, deps} =
      Macro.prewalk(ast, [], fn
        {dep, opts} = node, acc when is_atom(dep) and is_list(opts) ->
          if Keyword.keyword?(opts) and Keyword.get(opts, :in_umbrella) == true do
            {node, [Atom.to_string(dep) | acc]}
          else
            {node, acc}
          end

        node, acc ->
          {node, acc}
      end)

    {:ok, Enum.uniq(deps)}
  end

  defp extract_umbrella_deps({:error, {meta, message, token}}) do
    line = if is_list(meta), do: Keyword.get(meta, :line, "?"), else: "?"
    {:error, "parse line #{line}: #{inspect(message)} #{inspect(token)}"}
  end

  defp extract_umbrella_deps({:error, reason}), do: {:error, "parse: #{inspect(reason)}"}
end
