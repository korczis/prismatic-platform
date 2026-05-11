defmodule PrismaticIssueIntel.LinkResolver do
  @moduledoc """
  Auto-discovers ADRs, docs, tests, and commits related to an issue's
  affected modules.

  Combines two Source Cognition tools:

    * `PrismaticCore.GitTrees` — fast file discovery via `git ls-tree`
      (~5ms / 10k files); used for ADR/doc/test discovery
    * `PrismaticIssueIntel.LinkResolver.GitBlame` — file-level commit
      provenance; used for last-touched + introduced-in commits

  Per audit Stream D.2: ADR namespace is FRAGMENTED (`docs/adrs/` kebab
  primary + `docs/adr/` PascalCase legacy). This module scans BOTH paths
  per fork-point #2 (single graph; ADR namespace deduplication is a
  separate hygiene mission per audit §11).

  ## Public API

    * `resolve/2` — full resolution: issue → list of `linked_artifact_t()`
    * `find_adrs/1` — modules → ADR matches
    * `find_tests/1` — modules → test files
    * `find_docs/1` — modules → documentation matches

  ## Failure modes

    * `git` not available → falls back to `Path.wildcard` (per `GitTrees` design)
    * No matches → empty list (NOT an error — caller decides what to do)

  No fabricated relevance scores per NMND. Scores are deterministic
  heuristics over filename + path matches.
  """

  alias PrismaticCore.GitTrees
  alias PrismaticIssueIntel.LinkResolver.GitBlame

  @typedoc "Linked artifact entry — same shape as Issue.linked_artifact_t()."
  @type linked_artifact :: %{
          type: :adr | :doc | :commit | :test | :incident | :telemetry_event | :issue,
          id: String.t(),
          relevance: float(),
          relation: atom()
        }

  @adr_paths ["docs/adrs/", "docs/adr/", ".aiad/adrs/"]
  @test_extensions [".exs", ".ex"]

  @doc """
  Resolve linked artifacts for an issue based on its affected modules.

  Returns a flat list of `linked_artifact_t()` entries (ADRs, docs, tests,
  recent commits). Order: ADRs → docs → tests → commits.

  Options:

    * `:max_per_type` (default 5) — cap per artifact type
    * `:repo_root` (default `File.cwd!()`) — repository root for git
      operations
  """
  @spec resolve([%{module: String.t(), file: String.t()}], keyword()) :: [linked_artifact()]
  def resolve(affected_modules, opts \\ []) when is_list(affected_modules) do
    max_per_type = Keyword.get(opts, :max_per_type, 5)
    repo_root = Keyword.get(opts, :repo_root, File.cwd!())

    module_names = Enum.map(affected_modules, & &1.module)
    file_paths = Enum.map(affected_modules, & &1.file) |> Enum.map(&strip_line_suffix/1)

    adrs = find_adrs(module_names, repo_root: repo_root) |> Enum.take(max_per_type)
    docs = find_docs(module_names, repo_root: repo_root) |> Enum.take(max_per_type)
    tests = find_tests(file_paths, repo_root: repo_root) |> Enum.take(max_per_type)
    commits = find_recent_commits(file_paths, repo_root: repo_root) |> Enum.take(max_per_type)

    adrs ++ docs ++ tests ++ commits
  end

  @doc """
  Find ADRs whose filename or content might match given module names.

  Heuristic: token-overlap between module-name parts (e.g.,
  `PrismaticApi.Security.AuthorizationGuard` → tokens `[api, security,
  authorization, guard]`) and ADR filename. Higher overlap = higher
  relevance.
  """
  @spec find_adrs([String.t()], keyword()) :: [linked_artifact()]
  def find_adrs(module_names, opts \\ []) when is_list(module_names) do
    repo_root = Keyword.get(opts, :repo_root, File.cwd!())
    tokens = module_names_to_tokens(module_names)

    @adr_paths
    |> Enum.flat_map(fn dir ->
      case GitTrees.list_files(Path.join(repo_root, dir), extension: ".md") do
        {:ok, files} -> files
        _ -> []
      end
    end)
    |> Enum.uniq()
    |> Enum.map(&score_adr_match(&1, tokens))
    |> Enum.reject(fn entry -> entry.relevance < 0.1 end)
    |> Enum.sort_by(& &1.relevance, :desc)
  end

  @doc """
  Find documentation files whose path matches given module names.

  Searches `docs/` recursively for markdown matching module-name tokens.
  """
  @spec find_docs([String.t()], keyword()) :: [linked_artifact()]
  def find_docs(module_names, opts \\ []) when is_list(module_names) do
    repo_root = Keyword.get(opts, :repo_root, File.cwd!())
    tokens = module_names_to_tokens(module_names)

    case GitTrees.list_files(Path.join(repo_root, "docs/"), extension: ".md") do
      {:ok, files} ->
        files
        |> Enum.map(&score_doc_match(&1, tokens))
        |> Enum.reject(fn entry -> entry.relevance < 0.1 end)
        |> Enum.sort_by(& &1.relevance, :desc)

      _ ->
        []
    end
  end

  @doc """
  Find test files corresponding to given source file paths.

  For a source file `apps/foo/lib/foo/bar.ex`, looks for
  `apps/foo/test/foo/bar_test.exs`.
  """
  @spec find_tests([String.t()], keyword()) :: [linked_artifact()]
  def find_tests(file_paths, opts \\ []) when is_list(file_paths) do
    repo_root = Keyword.get(opts, :repo_root, File.cwd!())

    file_paths
    |> Enum.map(&derive_test_path/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.flat_map(fn test_path ->
      abs = Path.join(repo_root, test_path)

      if File.exists?(abs) do
        [
          %{
            type: :test,
            id: test_path,
            relevance: 0.95,
            relation: :fixes
          }
        ]
      else
        []
      end
    end)
  end

  @doc """
  Find recent commits touching the given source files.

  Returns the most recent commit per file as a `linked_artifact` of type
  `:commit` with relation `:references`.
  """
  @spec find_recent_commits([String.t()], keyword()) :: [linked_artifact()]
  def find_recent_commits(file_paths, opts \\ []) when is_list(file_paths) do
    n = Keyword.get(opts, :commits_per_file, 1)

    file_paths
    |> Enum.flat_map(fn path ->
      case GitBlame.last_touched(path, n) do
        {:ok, commits} ->
          Enum.map(commits, fn meta ->
            %{
              type: :commit,
              id: meta.sha,
              relevance: 0.7,
              relation: :references
            }
          end)

        {:error, _} ->
          []
      end
    end)
    |> Enum.uniq_by(& &1.id)
  end

  # ── Internal ──────────────────────────────────────────────────────

  @spec module_names_to_tokens([String.t()]) :: [String.t()]
  defp module_names_to_tokens(module_names) do
    module_names
    |> Enum.flat_map(&module_name_tokens/1)
    |> Enum.map(&String.downcase/1)
    |> Enum.uniq()
  end

  @spec module_name_tokens(String.t()) :: [String.t()]
  defp module_name_tokens(module_name) do
    module_name
    |> String.split(".")
    |> Enum.flat_map(fn part ->
      part
      |> String.replace(~r/([a-z])([A-Z])/, "\\1 \\2")
      |> String.split(~r/\s+|_/, trim: true)
    end)
    |> Enum.reject(fn t -> byte_size(t) < 3 end)
  end

  @spec score_adr_match(String.t(), [String.t()]) :: linked_artifact()
  defp score_adr_match(file_path, tokens) do
    name = file_path |> Path.basename(".md") |> String.downcase()
    name_tokens = String.split(name, ~r/[-_]/, trim: true)
    matched = Enum.count(tokens, fn t -> Enum.any?(name_tokens, &String.contains?(&1, t)) end)
    relevance = if tokens == [], do: 0.0, else: matched / length(tokens)

    %{
      type: :adr,
      id: name,
      relevance: Float.round(relevance, 2),
      relation: :references
    }
  end

  @spec score_doc_match(String.t(), [String.t()]) :: linked_artifact()
  defp score_doc_match(file_path, tokens) do
    path_lower = String.downcase(file_path)
    matched = Enum.count(tokens, fn t -> String.contains?(path_lower, t) end)
    relevance = if tokens == [], do: 0.0, else: matched / length(tokens)

    %{
      type: :doc,
      id: file_path,
      relevance: Float.round(relevance, 2),
      relation: :references
    }
  end

  @spec derive_test_path(String.t()) :: String.t() | nil
  defp derive_test_path(file_path) do
    cond do
      String.ends_with?(file_path, ".ex") and String.contains?(file_path, "/lib/") ->
        file_path
        |> String.replace(~r{/lib/}, "/test/")
        |> String.replace(~r/\.ex$/, "_test.exs")

      true ->
        nil
    end
  end

  @spec strip_line_suffix(String.t()) :: String.t()
  defp strip_line_suffix(path) do
    case String.split(path, ":") do
      [p | _] -> p
      _ -> path
    end
  end

  @doc false
  @spec test_extensions() :: [String.t()]
  def test_extensions, do: @test_extensions
end
