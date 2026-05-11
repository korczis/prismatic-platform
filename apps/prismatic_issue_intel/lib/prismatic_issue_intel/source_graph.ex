defmodule PrismaticIssueIntel.SourceGraph do
  @moduledoc """
  Source-cognition module dependency graph.

  Parses Elixir source files via `Code.string_to_quoted/2`, extracts module
  declarations (`defmodule`) and dependency directives (`alias`, `import`,
  `use`, `require`), and builds a `module → deps` adjacency map.

  Per fork-point #2 (single graph) and the Source Cognition substrate
  separation, this module is purely about reading source structure. It does
  NOT touch worktree state or runtime supervision.

  ## Example

      {:ok, graph} = PrismaticIssueIntel.SourceGraph.from_files([
        "apps/prismatic_api/lib/prismatic_api/security/authorization_guard.ex"
      ])

      PrismaticIssueIntel.SourceGraph.deps_of(graph, "PrismaticApi.Security.AuthorizationGuard")
      #=> {:ok, ["Plug.Conn", "PrismaticApi.Security.AuthHeaderParser", ...]}

  ## Failure modes

    * Unreadable file → `{:error, {:read_failed, path, reason}}`
    * Parse error → `{:error, {:parse_failed, path, reason}}`
    * Module not in graph → `:not_found`

  Per ZERO pillar: no rescue _; only specific exception types are caught.
  Per NMND pillar: no fabricated graph entries — if a module can't be parsed,
  the file is skipped with a documented `:skipped` entry, never silently
  treated as having no deps.
  """

  @typedoc "Module dependency graph: module name → set of dependency module names."
  @type t :: %{
          modules: %{String.t() => MapSet.t(String.t())},
          skipped: [%{path: String.t(), reason: term()}]
        }

  @doc """
  Build a `t()` graph from a list of file paths.

  Returns `{:ok, graph}` always (errors land in `graph.skipped` rather than
  aborting the whole batch — partial graphs are still useful).
  """
  @spec from_files([String.t()]) :: {:ok, t()}
  def from_files(paths) when is_list(paths) do
    initial = %{modules: %{}, skipped: []}

    graph =
      Enum.reduce(paths, initial, fn path, acc ->
        case parse_file(path) do
          {:ok, modules_with_deps} ->
            Enum.reduce(modules_with_deps, acc, fn {module, deps}, inner ->
              merged = MapSet.union(Map.get(inner.modules, module, MapSet.new()), deps)
              %{inner | modules: Map.put(inner.modules, module, merged)}
            end)

          {:skip, reason} ->
            %{acc | skipped: [%{path: path, reason: reason} | acc.skipped]}
        end
      end)

    {:ok, graph}
  end

  @doc """
  Direct dependencies of a module.

  Returns `{:ok, deps}` (sorted) or `:not_found` when the module isn't in
  the graph.
  """
  @spec deps_of(t(), String.t()) :: {:ok, [String.t()]} | :not_found
  def deps_of(%{modules: modules}, module) when is_binary(module) do
    case Map.fetch(modules, module) do
      {:ok, deps_set} -> {:ok, deps_set |> MapSet.to_list() |> Enum.sort()}
      :error -> :not_found
    end
  end

  @doc """
  Transitive dependencies up to `max_depth` levels deep.

  Returns `{:ok, deps}` (sorted) or `:not_found` when the seed module isn't
  in the graph. Uses BFS; cycles are handled (visited set prevents loops).
  """
  @spec transitive_deps(t(), String.t(), pos_integer()) :: {:ok, [String.t()]} | :not_found
  def transitive_deps(%{modules: modules} = graph, module, max_depth)
      when is_binary(module) and is_integer(max_depth) and max_depth > 0 do
    if Map.has_key?(modules, module) do
      visited = MapSet.new([module])
      result = bfs([module], graph, visited, 0, max_depth)
      {:ok, result |> MapSet.delete(module) |> MapSet.to_list() |> Enum.sort()}
    else
      :not_found
    end
  end

  @doc """
  Returns the count of modules in the graph.
  """
  @spec module_count(t()) :: non_neg_integer()
  def module_count(%{modules: modules}), do: map_size(modules)

  @doc """
  Returns the count of files skipped during parsing (parse errors, unreadable, etc.).
  """
  @spec skipped_count(t()) :: non_neg_integer()
  def skipped_count(%{skipped: skipped}), do: length(skipped)

  # ── Internal ──────────────────────────────────────────────────────

  @spec parse_file(String.t()) ::
          {:ok, [{String.t(), MapSet.t(String.t())}]} | {:skip, term()}
  defp parse_file(path) do
    with {:ok, source} <- read_source(path),
         {:ok, ast} <- parse_source(source, path) do
      {:ok, extract_modules(ast)}
    end
  end

  @spec read_source(String.t()) :: {:ok, String.t()} | {:skip, term()}
  defp read_source(path) do
    case File.read(path) do
      {:ok, content} -> {:ok, content}
      {:error, reason} -> {:skip, {:read_failed, reason}}
    end
  end

  @spec parse_source(String.t(), String.t()) :: {:ok, Macro.t()} | {:skip, term()}
  defp parse_source(source, path) do
    case Code.string_to_quoted(source, file: path) do
      {:ok, ast} -> {:ok, ast}
      {:error, {meta, msg, token}} -> {:skip, {:parse_failed, meta, msg, token}}
    end
  end

  @spec extract_modules(Macro.t()) :: [{String.t(), MapSet.t(String.t())}]
  defp extract_modules(ast) do
    {_, modules} = Macro.prewalk(ast, [], &collect_modules/2)
    Enum.reverse(modules)
  end

  defp collect_modules({:defmodule, _meta, [name_ast, [do: body_ast]]} = node, acc) do
    case extract_module_name(name_ast) do
      nil ->
        {node, acc}

      name ->
        deps = extract_deps_from_body(body_ast)
        {node, [{name, deps} | acc]}
    end
  end

  defp collect_modules(node, acc), do: {node, acc}

  @spec extract_module_name(Macro.t()) :: String.t() | nil
  defp extract_module_name({:__aliases__, _, parts}) when is_list(parts) do
    parts |> Enum.map(&Atom.to_string/1) |> Enum.join(".")
  end

  defp extract_module_name(_), do: nil

  @spec extract_deps_from_body(Macro.t()) :: MapSet.t(String.t())
  defp extract_deps_from_body(body) do
    {_, deps} = Macro.prewalk(body, MapSet.new(), &collect_dep/2)
    deps
  end

  # alias / import / use / require directives
  defp collect_dep({directive, _meta, [target | _]} = node, acc)
       when directive in [:alias, :import, :use, :require] do
    case extract_module_name(target) do
      nil -> {node, acc}
      name -> {node, MapSet.put(acc, name)}
    end
  end

  defp collect_dep(node, acc), do: {node, acc}

  @spec bfs([String.t()], t(), MapSet.t(String.t()), non_neg_integer(), pos_integer()) ::
          MapSet.t(String.t())
  defp bfs([], _graph, visited, _depth, _max), do: visited
  defp bfs(_frontier, _graph, visited, depth, max) when depth >= max, do: visited

  defp bfs(frontier, %{modules: modules} = graph, visited, depth, max) do
    next_frontier =
      frontier
      |> Enum.flat_map(fn module ->
        modules
        |> Map.get(module, MapSet.new())
        |> MapSet.to_list()
      end)
      |> Enum.reject(&MapSet.member?(visited, &1))
      |> Enum.uniq()

    new_visited = Enum.reduce(next_frontier, visited, &MapSet.put(&2, &1))
    bfs(next_frontier, graph, new_visited, depth + 1, max)
  end
end
