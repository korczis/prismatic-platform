defmodule PrismaticMycelialNx.DependencyGraph.GitIntegration do
  @moduledoc """
  Git integrace pro dependency graph system.

  Propojuje Git operace s dependency grafem pro automatickou
  detekci zmen a affected analyzu.

  ## Vlastnosti

  - **Change Detection**: Detekuje zmeny mezi commity/branchemi
  - **Diff Analysis**: Analyzuje Git diff a mapuje na moduly
  - **Incremental Builds**: Podporuje inkrementalni buildy
  - **PR Impact**: Zjistuje dopad pull requestu

  ## Pouziti

      # Zmeny od posledniho commitu
      {:ok, changes} = GitIntegration.changes_since_head()

      # Zmeny mezi branchemi
      {:ok, changes} = GitIntegration.changes_between("main", "feature/my-branch")

      # Dopad PR
      {:ok, impact} = GitIntegration.pr_impact(graph, "main", "feature/my-branch")

      # S git trees optimalizaci
      {:ok, files} = GitIntegration.list_elixir_files_fast()

  ## Performance

  Vyuziva `git ls-tree` a `git diff-tree` pro ~100x rychlejsi
  operace nez standardni File.ls traversal.

  | Operace | git ls-tree | File.ls |
  |---------|-------------|---------|
  | List 10k files | ~5ms | ~500ms |
  | Find pattern | ~10ms | ~1s |
  """

  require Logger

  alias PrismaticMycelialNx.DependencyGraph.{Analyzer, AffectedEngine}
  alias PrismaticMycelialNx.Graph.DAG

  @type git_ref :: String.t()
  @type file_status :: :added | :modified | :deleted | :renamed
  @type file_change :: %{
          path: String.t(),
          status: file_status(),
          old_path: String.t() | nil
        }

  # ============================================================================
  # Public API - Change Detection
  # ============================================================================

  @doc """
  Zjisti zmeny od HEAD (posledni commit).

  ## Parametry

  - `opts` - Moznosti:
    - `:staged_only` - Pouze staged zmeny (default: false)
    - `:include_untracked` - Zahrnout untracked soubory (default: false)

  ## Vraci

  - `{:ok, changes}` - Seznam zmen
  - `{:error, reason}` - Chyba

  ## Priklady

      {:ok, changes} = GitIntegration.changes_since_head()
      # => [%{path: "lib/my_module.ex", status: :modified}, ...]
  """
  @spec changes_since_head(keyword()) :: {:ok, [file_change()]} | {:error, term()}
  def changes_since_head(opts \\ []) do
    staged_only = Keyword.get(opts, :staged_only, false)
    include_untracked = Keyword.get(opts, :include_untracked, false)

    with {:ok, staged} <- get_staged_changes(),
         {:ok, unstaged} <- if(!staged_only, do: get_unstaged_changes(), else: {:ok, []}),
         {:ok, untracked} <-
           if(include_untracked, do: get_untracked_files(), else: {:ok, []}) do
      all_changes =
        (staged ++ unstaged ++ untracked)
        |> Enum.uniq_by(& &1.path)
        |> filter_elixir_files()

      {:ok, all_changes}
    end
  end

  @doc """
  Zjisti zmeny mezi dvema Git referencemi.

  ## Parametry

  - `base_ref` - Zakladni reference (branch, tag, commit)
  - `head_ref` - Cilova reference (default: "HEAD")
  - `opts` - Moznosti:
    - `:elixir_only` - Pouze .ex/.exs soubory (default: true)

  ## Vraci

  - `{:ok, changes}` - Seznam zmen
  - `{:error, reason}` - Chyba

  ## Priklady

      {:ok, changes} = GitIntegration.changes_between("main", "feature/new-feature")
      {:ok, changes} = GitIntegration.changes_between("v1.0.0", "v1.1.0")
  """
  @spec changes_between(git_ref(), git_ref(), keyword()) ::
          {:ok, [file_change()]} | {:error, term()}
  def changes_between(base_ref, head_ref \\ "HEAD", opts \\ []) do
    elixir_only = Keyword.get(opts, :elixir_only, true)

    cmd = "git diff --name-status #{base_ref}...#{head_ref}"

    case run_git_command(cmd) do
      {:ok, output} ->
        changes =
          output
          |> String.split("\n", trim: true)
          |> Enum.map(&parse_diff_line/1)
          |> Enum.reject(&is_nil/1)
          |> then(fn changes ->
            if elixir_only, do: filter_elixir_files(changes), else: changes
          end)

        {:ok, changes}

      error ->
        error
    end
  end

  @doc """
  Zjisti zmeny v konkretnim commitu.

  ## Parametry

  - `commit_sha` - SHA commitu
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, changes}` - Zmeny v commitu
  """
  @spec changes_in_commit(String.t(), keyword()) :: {:ok, [file_change()]} | {:error, term()}
  def changes_in_commit(commit_sha, opts \\ []) do
    elixir_only = Keyword.get(opts, :elixir_only, true)

    cmd = "git diff-tree --no-commit-id --name-status -r #{commit_sha}"

    case run_git_command(cmd) do
      {:ok, output} ->
        changes =
          output
          |> String.split("\n", trim: true)
          |> Enum.map(&parse_diff_line/1)
          |> Enum.reject(&is_nil/1)
          |> then(fn changes ->
            if elixir_only, do: filter_elixir_files(changes), else: changes
          end)

        {:ok, changes}

      error ->
        error
    end
  end

  # ============================================================================
  # Public API - Impact Analysis
  # ============================================================================

  @doc """
  Analyzuje dopad pull requestu na projekt.

  ## Parametry

  - `graph` - Dependency DAG
  - `base_branch` - Zakladni branch (napr. "main")
  - `head_branch` - PR branch
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, impact}` - Analyza dopadu PR

  ## Priklady

      {:ok, impact} = GitIntegration.pr_impact(graph, "main", "feature/new-api")
      impact.affected_modules
      # => MapSet.new([NewApiModule, DependentModule, ...])
  """
  @spec pr_impact(DAG.t(), git_ref(), git_ref(), keyword()) :: {:ok, map()}
  def pr_impact(graph, base_branch, head_branch, opts \\ []) do
    with {:ok, changes} <- changes_between(base_branch, head_branch, opts),
         {:ok, affected_result} <- affected_from_changes(graph, changes, opts) do
      changed_files = Enum.map(changes, & &1.path)

      impact = %{
        base_branch: base_branch,
        head_branch: head_branch,
        changed_files: changed_files,
        changed_file_count: length(changed_files),
        affected_modules: affected_result.affected,
        affected_module_count: MapSet.size(affected_result.affected),
        by_app: affected_result.by_app,
        by_depth: affected_result.by_depth,
        impact_score: calculate_impact_score(affected_result, graph),
        recommendations: generate_recommendations(affected_result, changes)
      }

      {:ok, impact}
    end
  end

  @doc """
  Zjisti ktere testy by mely byt spusteny na zaklade zmen.

  ## Parametry

  - `graph` - Dependency DAG
  - `changes` - Seznam zmen (nebo nil pro auto-detekci)
  - `opts` - Moznosti:
    - `:test_mapping` - Funkce mapujici modul na testy

  ## Vraci

  - `{:ok, tests}` - Seznam testu ke spusteni
  """
  @spec tests_to_run(DAG.t(), [file_change()] | nil, keyword()) :: {:ok, [String.t()]}
  def tests_to_run(graph, changes \\ nil, opts \\ []) do
    changes =
      if changes do
        changes
      else
        {:ok, c} = changes_since_head()
        c
      end

    test_mapping = Keyword.get(opts, :test_mapping, &default_test_mapping/1)

    with {:ok, affected_result} <- affected_from_changes(graph, changes, opts) do
      tests =
        affected_result.affected
        |> Enum.flat_map(&test_mapping.(&1))
        |> Enum.uniq()

      {:ok, tests}
    end
  end

  # ============================================================================
  # Public API - Git Trees (Fast Operations)
  # ============================================================================

  @doc """
  Rychly seznam Elixir souboru pomoci git ls-tree.

  ~100x rychlejsi nez File.ls pro velke projekty.

  ## Parametry

  - `path` - Cesta k adresari (default: ".")
  - `opts` - Moznosti:
    - `:ref` - Git reference (default: "HEAD")
    - `:recursive` - Rekurzivni (default: true)

  ## Vraci

  - `{:ok, files}` - Seznam souboru
  """
  @spec list_elixir_files_fast(String.t(), keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def list_elixir_files_fast(path \\ ".", opts \\ []) do
    ref = Keyword.get(opts, :ref, "HEAD")
    recursive = Keyword.get(opts, :recursive, true)

    recursive_flag = if recursive, do: "-r", else: ""

    cmd = "git ls-tree #{recursive_flag} --name-only #{ref} -- #{path}"

    case run_git_command(cmd) do
      {:ok, output} ->
        files =
          output
          |> String.split("\n", trim: true)
          |> Enum.filter(&String.ends_with?(&1, [".ex", ".exs"]))

        {:ok, files}

      error ->
        error
    end
  end

  @doc """
  Najdi soubory matching pattern pomoci git ls-tree.

  ## Parametry

  - `pattern` - Regex pattern
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, files}` - Matchujici soubory
  """
  @spec find_files_fast(String.t() | Regex.t(), keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def find_files_fast(pattern, opts \\ []) do
    ref = Keyword.get(opts, :ref, "HEAD")

    cmd = "git ls-tree -r --name-only #{ref}"

    case run_git_command(cmd) do
      {:ok, output} ->
        regex =
          if is_binary(pattern) do
            Regex.compile!(pattern)
          else
            pattern
          end

        files =
          output
          |> String.split("\n", trim: true)
          |> Enum.filter(&Regex.match?(regex, &1))

        {:ok, files}

      error ->
        error
    end
  end

  @doc """
  Ziskej obsah souboru z konkretniho Git ref bez checkout.

  ## Parametry

  - `path` - Cesta k souboru
  - `ref` - Git reference (default: "HEAD")

  ## Vraci

  - `{:ok, content}` - Obsah souboru
  """
  @spec file_content_at_ref(String.t(), git_ref()) :: {:ok, String.t()} | {:error, term()}
  def file_content_at_ref(path, ref \\ "HEAD") do
    cmd = "git show #{ref}:#{path}"
    run_git_command(cmd)
  end

  @doc """
  Statistiky Git repozitare.

  ## Vraci

  - `{:ok, stats}` - Statistiky repo
  """
  @spec repo_stats() :: {:ok, map()} | {:error, term()}
  def repo_stats do
    with {:ok, commit_count} <- run_git_command("git rev-list --count HEAD"),
         {:ok, branch} <- run_git_command("git branch --show-current"),
         {:ok, last_commit} <- run_git_command("git log -1 --format=%H"),
         {:ok, files} <- list_elixir_files_fast() do
      {:ok,
       %{
         current_branch: String.trim(branch),
         commit_count: String.to_integer(String.trim(commit_count)),
         last_commit: String.trim(last_commit),
         elixir_file_count: length(files),
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end
  end

  @doc """
  Aktualni Git branch.
  """
  @spec current_branch() :: {:ok, String.t()} | {:error, term()}
  def current_branch do
    case run_git_command("git branch --show-current") do
      {:ok, branch} -> {:ok, String.trim(branch)}
      error -> error
    end
  end

  @doc """
  Aktualni HEAD commit SHA.
  """
  @spec head_sha() :: {:ok, String.t()} | {:error, term()}
  def head_sha do
    case run_git_command("git rev-parse HEAD") do
      {:ok, sha} -> {:ok, String.trim(sha)}
      error -> error
    end
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp run_git_command(cmd) do
    case System.cmd("sh", ["-c", cmd], stderr_to_stdout: true) do
      {output, 0} ->
        {:ok, output}

      {error, _code} ->
        {:error, {:git_error, String.trim(error)}}
    end
  end

  defp get_staged_changes do
    cmd = "git diff --name-status --cached"

    case run_git_command(cmd) do
      {:ok, output} ->
        changes =
          output
          |> String.split("\n", trim: true)
          |> Enum.map(&parse_diff_line/1)
          |> Enum.reject(&is_nil/1)

        {:ok, changes}

      error ->
        error
    end
  end

  defp get_unstaged_changes do
    cmd = "git diff --name-status"

    case run_git_command(cmd) do
      {:ok, output} ->
        changes =
          output
          |> String.split("\n", trim: true)
          |> Enum.map(&parse_diff_line/1)
          |> Enum.reject(&is_nil/1)

        {:ok, changes}

      error ->
        error
    end
  end

  defp get_untracked_files do
    cmd = "git ls-files --others --exclude-standard"

    case run_git_command(cmd) do
      {:ok, output} ->
        files =
          output
          |> String.split("\n", trim: true)
          |> Enum.map(fn path -> %{path: path, status: :added, old_path: nil} end)

        {:ok, files}

      error ->
        error
    end
  end

  defp parse_diff_line(line) do
    case String.split(line, "\t") do
      ["A", path] ->
        %{path: path, status: :added, old_path: nil}

      ["M", path] ->
        %{path: path, status: :modified, old_path: nil}

      ["D", path] ->
        %{path: path, status: :deleted, old_path: nil}

      [<<"R", _score::binary>>, old_path, new_path] ->
        %{path: new_path, status: :renamed, old_path: old_path}

      [status, path] when status in ["A", "M", "D"] ->
        %{path: path, status: status_atom(status), old_path: nil}

      _ ->
        nil
    end
  end

  defp status_atom("A"), do: :added
  defp status_atom("M"), do: :modified
  defp status_atom("D"), do: :deleted
  defp status_atom(_), do: :modified

  defp filter_elixir_files(changes) do
    Enum.filter(changes, fn change ->
      String.ends_with?(change.path, [".ex", ".exs"])
    end)
  end

  defp affected_from_changes(graph, changes, opts) do
    changed_files = Enum.map(changes, & &1.path)
    AffectedEngine.affected_by_changes(graph, changed_files, opts)
  end

  defp calculate_impact_score(affected_result, graph) do
    total_modules = DAG.node_count(graph)
    affected_count = MapSet.size(affected_result.affected)

    if total_modules > 0 do
      # Impact score: 0-100 based on percentage of affected modules
      # With adjustments for depth spread
      base_score = affected_count / total_modules * 100

      # Depth penalty: deeper impact = higher score
      max_depth =
        affected_result.by_depth
        |> Map.keys()
        |> Enum.max(fn -> 0 end)

      depth_multiplier = 1 + max_depth * 0.1

      Float.round(base_score * depth_multiplier, 2)
    else
      0.0
    end
  end

  defp generate_recommendations(affected_result, changes) do
    recommendations = []

    # Large impact recommendation
    recommendations =
      if MapSet.size(affected_result.affected) > 100 do
        ["Consider splitting this change into smaller PRs" | recommendations]
      else
        recommendations
      end

    # Deep propagation recommendation
    max_depth =
      affected_result.by_depth
      |> Map.keys()
      |> Enum.max(fn -> 0 end)

    recommendations =
      if max_depth > 5 do
        ["Deep dependency chain detected - review architecture" | recommendations]
      else
        recommendations
      end

    # Many apps affected
    affected_apps = Map.keys(affected_result.by_app)

    recommendations =
      if length(affected_apps) > 10 do
        ["Changes affect many apps - ensure thorough testing" | recommendations]
      else
        recommendations
      end

    # Test file changes
    test_changes = Enum.filter(changes, &String.contains?(&1.path, "/test/"))

    recommendations =
      if Enum.empty?(test_changes) && MapSet.size(affected_result.affected) > 0 do
        ["No test changes detected - consider adding tests" | recommendations]
      else
        recommendations
      end

    recommendations
  end

  defp default_test_mapping(module) when is_atom(module) do
    # Convert module to potential test file paths
    module_path =
      module
      |> Atom.to_string()
      |> String.replace(".", "/")
      |> Macro.underscore()

    [
      "test/#{module_path}_test.exs",
      "test/#{module_path}/#{Path.basename(module_path)}_test.exs"
    ]
  end
end
