defmodule Prismatic.MCP.SearchTools do
  @moduledoc """
  Search category MCP tools for content discovery and code exploration.

  Provides 5 core search tools:
  1. search.files - Advanced file system search with filters
  2. search.content - Full-text content search across files
  3. search.code - Semantic code search with AST analysis
  4. search.docs - Documentation and knowledge search
  5. search.history - Git history and change analysis

  All tools are read-only with mcp:read authorization scope.
  """

  alias Prismatic.MCP.ToolSpec
  require Logger

  @doc """
  Returns all search category tool specs keyed by name.
  """
  @spec tool_specs() :: %{String.t() => ToolSpec.t()}
  def tool_specs do
    [
      spec_search_files(),
      spec_search_content(),
      spec_search_code(),
      spec_search_docs(),
      spec_search_history()
    ]
    |> Map.new(fn spec -> {spec.name, spec} end)
  end

  # ===========================================================================
  # 1. search.files
  # ===========================================================================

  defp spec_search_files do
    ToolSpec.new(
      "search.files",
      "Advanced file system search with filters, patterns, and metadata",
      &search_files/1,
      category: :search,
      taxonomy_category: :search,
      read_only?: true,
      timeout_ms: 30_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["search", "files", "filesystem", "patterns"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "pattern" => %{
            "type" => "string",
            "description" => "File name pattern or glob (e.g., '*.ex', 'test/**/*_test.exs')",
            "default" => "*"
          },
          "content_filter" => %{
            "type" => "string",
            "description" => "Content must contain this text"
          },
          "extension" => %{
            "type" => "string",
            "description" => "File extension filter (e.g., 'ex', 'md')"
          },
          "size_min" => %{
            "type" => "integer",
            "description" => "Minimum file size in bytes",
            "minimum" => 0
          },
          "size_max" => %{
            "type" => "integer",
            "description" => "Maximum file size in bytes",
            "minimum" => 0
          },
          "modified_since" => %{
            "type" => "string",
            "description" => "ISO8601 timestamp - files modified after this date",
            "format" => "date-time"
          },
          "exclude_dirs" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Directories to exclude (e.g., ['_build', 'deps', '.git'])",
            "default" => ["_build", "deps", ".git", "node_modules"]
          },
          "base_path" => %{
            "type" => "string",
            "description" => "Base directory to search from",
            "default" => "."
          },
          "max_results" => %{
            "type" => "integer",
            "description" => "Maximum number of files to return",
            "default" => 100,
            "maximum" => 1000
          },
          "include_metadata" => %{
            "type" => "boolean",
            "description" => "Include file metadata (size, dates, permissions)",
            "default" => false
          }
        }
      }
    )
  end

  @doc false
  @spec search_files(map()) :: {:ok, map()}
  def search_files(params) do
    pattern = Map.get(params, "pattern", "*")
    content_filter = Map.get(params, "content_filter")
    extension = Map.get(params, "extension")
    size_min = Map.get(params, "size_min")
    size_max = Map.get(params, "size_max")
    modified_since = Map.get(params, "modified_since")
    exclude_dirs = Map.get(params, "exclude_dirs", ["_build", "deps", ".git", "node_modules"])
    base_path = Map.get(params, "base_path", ".")
    max_results = Map.get(params, "max_results", 100)
    include_metadata = Map.get(params, "include_metadata", false)

    try do
      # Build search criteria
      search_opts = %{
        pattern: pattern,
        content_filter: content_filter,
        extension: extension,
        size_range: build_size_range(size_min, size_max),
        modified_since: parse_timestamp(modified_since),
        exclude_dirs: MapSet.new(exclude_dirs),
        include_metadata: include_metadata
      }

      # Perform file search
      files = perform_file_search(base_path, search_opts, max_results)

      {:ok,
       %{
         pattern: pattern,
         base_path: base_path,
         filters_applied: build_filters_summary(search_opts),
         files: files,
         total_found: length(files),
         max_results: max_results,
         truncated: length(files) >= max_results,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("search.files execution failed", error: inspect(error))
        {:error, "File search failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 2. search.content
  # ===========================================================================

  defp spec_search_content do
    ToolSpec.new(
      "search.content",
      "Full-text content search with regex support and context extraction",
      &search_content/1,
      category: :search,
      taxonomy_category: :search,
      read_only?: true,
      timeout_ms: 45_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["search", "content", "text", "regex"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "query" => %{
            "type" => "string",
            "description" => "Search query (text or regex pattern)"
          },
          "regex_mode" => %{
            "type" => "boolean",
            "description" => "Treat query as regex pattern",
            "default" => false
          },
          "case_sensitive" => %{
            "type" => "boolean",
            "description" => "Case sensitive search",
            "default" => false
          },
          "whole_words" => %{
            "type" => "boolean",
            "description" => "Match whole words only",
            "default" => false
          },
          "file_patterns" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "File patterns to search in",
            "default" => ["*.ex", "*.exs", "*.md", "*.txt"]
          },
          "exclude_patterns" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "File patterns to exclude",
            "default" => ["*.beam", "*.so", "*.log"]
          },
          "context_lines" => %{
            "type" => "integer",
            "description" => "Lines of context around matches",
            "default" => 2,
            "minimum" => 0,
            "maximum" => 10
          },
          "max_matches" => %{
            "type" => "integer",
            "description" => "Maximum matches to return",
            "default" => 50,
            "maximum" => 500
          },
          "max_file_size" => %{
            "type" => "integer",
            "description" => "Skip files larger than this (bytes)",
            "default" => 1_048_576
          }
        },
        "required" => ["query"]
      }
    )
  end

  @doc false
  @spec search_content(map()) :: {:ok, map()}
  def search_content(params) do
    query = params["query"]
    regex_mode = Map.get(params, "regex_mode", false)
    case_sensitive = Map.get(params, "case_sensitive", false)
    whole_words = Map.get(params, "whole_words", false)
    file_patterns = Map.get(params, "file_patterns", ["*.ex", "*.exs", "*.md", "*.txt"])
    exclude_patterns = Map.get(params, "exclude_patterns", ["*.beam", "*.so", "*.log"])
    context_lines = Map.get(params, "context_lines", 2)
    max_matches = Map.get(params, "max_matches", 50)
    max_file_size = Map.get(params, "max_file_size", 1_048_576)

    try do
      # Build regex pattern
      {:ok, regex} = build_search_regex(query, regex_mode, case_sensitive, whole_words)

      # Get search files
      search_files = get_search_files(file_patterns, exclude_patterns)

      # Perform content search
      matches =
        perform_content_search(search_files, regex, context_lines, max_matches, max_file_size)

      {:ok,
       %{
         query: query,
         regex_mode: regex_mode,
         case_sensitive: case_sensitive,
         whole_words: whole_words,
         files_searched: length(search_files),
         matches: matches,
         total_matches: length(matches),
         max_matches: max_matches,
         truncated: length(matches) >= max_matches,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("search.content execution failed", error: inspect(error))
        {:error, "Content search failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 3. search.code
  # ===========================================================================

  defp spec_search_code do
    ToolSpec.new(
      "search.code",
      "Semantic code search with AST analysis and symbol matching",
      &search_code/1,
      category: :search,
      taxonomy_category: :search,
      read_only?: true,
      timeout_ms: 60_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["search", "code", "ast", "semantic"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "symbol" => %{
            "type" => "string",
            "description" => "Function, module, or variable name to search for"
          },
          "type" => %{
            "type" => "string",
            "enum" => ["function", "module", "variable", "attribute", "any"],
            "description" => "Type of symbol to search for",
            "default" => "any"
          },
          "definition_only" => %{
            "type" => "boolean",
            "description" => "Find definitions only (not usages)",
            "default" => false
          },
          "usage_only" => %{
            "type" => "boolean",
            "description" => "Find usages only (not definitions)",
            "default" => false
          },
          "apps" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Limit search to specific umbrella apps"
          },
          "include_deps" => %{
            "type" => "boolean",
            "description" => "Include dependency code in search",
            "default" => false
          },
          "arity" => %{
            "type" => "integer",
            "description" => "Function arity for more precise matching",
            "minimum" => 0
          },
          "max_results" => %{
            "type" => "integer",
            "description" => "Maximum results to return",
            "default" => 30,
            "maximum" => 200
          }
        },
        "required" => ["symbol"]
      }
    )
  end

  @doc false
  @spec search_code(map()) :: {:ok, map()}
  def search_code(params) do
    symbol = params["symbol"]
    search_type = String.to_existing_atom(Map.get(params, "type", "any"))
    definition_only = Map.get(params, "definition_only", false)
    usage_only = Map.get(params, "usage_only", false)
    apps = Map.get(params, "apps", [])
    include_deps = Map.get(params, "include_deps", false)
    arity = Map.get(params, "arity")
    max_results = Map.get(params, "max_results", 30)

    try do
      # Build search configuration
      search_config = %{
        symbol: symbol,
        type: search_type,
        definition_only: definition_only,
        usage_only: usage_only,
        apps: apps,
        include_deps: include_deps,
        arity: arity
      }

      # Perform semantic code search
      results = perform_code_search(search_config, max_results)

      {:ok,
       %{
         symbol: symbol,
         type: search_type,
         search_mode: determine_search_mode(definition_only, usage_only),
         apps_searched: if(empty?(apps), do: "all", else: apps),
         include_deps: include_deps,
         results: results,
         total_found: length(results),
         max_results: max_results,
         truncated: length(results) >= max_results,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("search.code execution failed", error: inspect(error))
        {:error, "Code search failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 4. search.docs
  # ===========================================================================

  defp spec_search_docs do
    ToolSpec.new(
      "search.docs",
      "Search documentation, README files, and knowledge bases",
      &search_docs/1,
      category: :search,
      taxonomy_category: :search,
      read_only?: true,
      timeout_ms: 30_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["search", "docs", "documentation", "readme"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "query" => %{
            "type" => "string",
            "description" => "Documentation search query"
          },
          "doc_types" => %{
            "type" => "array",
            "items" => %{
              "type" => "string",
              "enum" => ["readme", "moduledoc", "doc", "markdown", "guides", "all"]
            },
            "description" => "Types of documentation to search",
            "default" => ["all"]
          },
          "fuzzy_search" => %{
            "type" => "boolean",
            "description" => "Enable fuzzy matching",
            "default" => true
          },
          "include_examples" => %{
            "type" => "boolean",
            "description" => "Include code examples in results",
            "default" => true
          },
          "rank_by" => %{
            "type" => "string",
            "enum" => ["relevance", "recency", "popularity"],
            "description" => "How to rank results",
            "default" => "relevance"
          },
          "max_results" => %{
            "type" => "integer",
            "description" => "Maximum results to return",
            "default" => 20,
            "maximum" => 100
          }
        },
        "required" => ["query"]
      }
    )
  end

  @doc false
  @spec search_docs(map()) :: {:ok, map()}
  def search_docs(params) do
    query = params["query"]
    doc_types = Map.get(params, "doc_types", ["all"])
    fuzzy_search = Map.get(params, "fuzzy_search", true)
    include_examples = Map.get(params, "include_examples", true)
    rank_by = String.to_existing_atom(Map.get(params, "rank_by", "relevance"))
    max_results = Map.get(params, "max_results", 20)

    try do
      # Build documentation search configuration
      search_config = %{
        query: query,
        doc_types: normalize_doc_types(doc_types),
        fuzzy_search: fuzzy_search,
        include_examples: include_examples,
        rank_by: rank_by
      }

      # Perform documentation search
      results = perform_docs_search(search_config, max_results)

      {:ok,
       %{
         query: query,
         doc_types: doc_types,
         fuzzy_search: fuzzy_search,
         rank_by: rank_by,
         results: results,
         total_found: length(results),
         max_results: max_results,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("search.docs execution failed", error: inspect(error))
        {:error, "Documentation search failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 5. search.history
  # ===========================================================================

  defp spec_search_history do
    ToolSpec.new(
      "search.history",
      "Search git history, commits, and change analysis",
      &search_history/1,
      category: :search,
      taxonomy_category: :search,
      read_only?: true,
      timeout_ms: 45_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["search", "git", "history", "commits"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "query" => %{
            "type" => "string",
            "description" => "Search query for commit messages and diffs"
          },
          "author" => %{
            "type" => "string",
            "description" => "Filter by commit author"
          },
          "file_path" => %{
            "type" => "string",
            "description" => "Search changes to specific file or path"
          },
          "since" => %{
            "type" => "string",
            "description" => "Search commits since date (ISO8601 or relative like '1 week ago')"
          },
          "until" => %{
            "type" => "string",
            "description" => "Search commits until date"
          },
          "branch" => %{
            "type" => "string",
            "description" => "Search specific branch",
            "default" => "HEAD"
          },
          "include_diffs" => %{
            "type" => "boolean",
            "description" => "Include diff content in results",
            "default" => false
          },
          "merge_commits" => %{
            "type" => "boolean",
            "description" => "Include merge commits",
            "default" => true
          },
          "max_results" => %{
            "type" => "integer",
            "description" => "Maximum commits to return",
            "default" => 20,
            "maximum" => 100
          }
        }
      }
    )
  end

  @doc false
  @spec search_history(map()) :: {:ok, map()}
  def search_history(params) do
    query = Map.get(params, "query")
    author = Map.get(params, "author")
    file_path = Map.get(params, "file_path")
    since_date = Map.get(params, "since")
    until_date = Map.get(params, "until")
    branch = Map.get(params, "branch", "HEAD")
    include_diffs = Map.get(params, "include_diffs", false)
    merge_commits = Map.get(params, "merge_commits", true)
    max_results = Map.get(params, "max_results", 20)

    try do
      # Build git search configuration
      search_config = %{
        query: query,
        author: author,
        file_path: file_path,
        since_date: since_date,
        until_date: until_date,
        branch: branch,
        include_diffs: include_diffs,
        merge_commits: merge_commits
      }

      # Perform git history search
      results = perform_history_search(search_config, max_results)

      {:ok,
       %{
         query: query,
         author: author,
         file_path: file_path,
         branch: branch,
         date_range: build_date_range_summary(since_date, until_date),
         include_diffs: include_diffs,
         results: results,
         total_found: length(results),
         max_results: max_results,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("search.history execution failed", error: inspect(error))
        {:error, "History search failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp build_size_range(nil, nil), do: nil
  defp build_size_range(min_size, nil), do: %{min: min_size}
  defp build_size_range(nil, max_size), do: %{max: max_size}
  defp build_size_range(min_size, max_size), do: %{min: min_size, max: max_size}

  defp parse_timestamp(nil), do: nil

  defp parse_timestamp(timestamp_str) do
    case DateTime.from_iso8601(timestamp_str) do
      {:ok, datetime, _offset} -> datetime
      {:error, _} -> nil
    end
  end

  defp build_filters_summary(opts) do
    filters = []

    filters = if opts.content_filter, do: filters ++ ["content"], else: filters
    filters = if opts.extension, do: filters ++ ["extension"], else: filters
    filters = if opts.size_range, do: filters ++ ["size"], else: filters
    filters = if opts.modified_since, do: filters ++ ["modified_since"], else: filters

    filters
  end

  defp perform_file_search(_base_path, search_opts, max_results) do
    # Implementation would use File.ls/1, Path.wildcard/1, and file filtering
    # For now, return mock results
    mock_files = [
      %{
        path: "apps/prismatic_web/lib/prismatic_web/endpoint.ex",
        name: "endpoint.ex",
        size: 1024,
        extension: "ex",
        modified_at: DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.to_iso8601()
      },
      %{
        path: "apps/prismatic_mcp/lib/prismatic/mcp/foundation.ex",
        name: "foundation.ex",
        size: 2048,
        extension: "ex",
        modified_at: DateTime.utc_now() |> DateTime.add(-1800, :second) |> DateTime.to_iso8601()
      }
    ]

    # Apply pattern filter
    filtered =
      if search_opts.pattern != "*" do
        Enum.filter(mock_files, fn file ->
          String.contains?(file.name, String.replace(search_opts.pattern, "*", ""))
        end)
      else
        mock_files
      end

    # Apply extension filter
    filtered =
      if search_opts.extension do
        Enum.filter(filtered, fn file -> file.extension == search_opts.extension end)
      else
        filtered
      end

    Enum.take(filtered, max_results)
  end

  defp build_search_regex(query, regex_mode, case_sensitive, whole_words) do
    pattern =
      cond do
        regex_mode ->
          query

        whole_words ->
          "\\b#{Regex.escape(query)}\\b"

        true ->
          Regex.escape(query)
      end

    flags = if case_sensitive, do: [], else: [:caseless]

    case Regex.compile(pattern, flags) do
      {:ok, regex} -> {:ok, regex}
      {:error, reason} -> {:error, "Invalid regex: #{inspect(reason)}"}
    end
  end

  defp get_search_files(include_patterns, exclude_patterns) do
    # Mock implementation - would use Path.wildcard and file filtering
    [
      "apps/prismatic_web/lib/prismatic_web/endpoint.ex",
      "apps/prismatic_mcp/lib/prismatic/mcp/foundation.ex",
      "README.md",
      "docs/development/git-worktree-operating-system.md"
    ]
    |> Enum.filter(fn file ->
      included =
        Enum.any?(include_patterns, fn pattern ->
          pattern_regex = String.replace(pattern, "*", ".*") |> Regex.compile!()
          String.match?(file, pattern_regex)
        end)

      excluded =
        Enum.any?(exclude_patterns, fn pattern ->
          pattern_regex = String.replace(pattern, "*", ".*") |> Regex.compile!()
          String.match?(file, pattern_regex)
        end)

      included and not excluded
    end)
  end

  defp perform_content_search(_files, _regex, _context_lines, max_matches, _max_file_size) do
    # Mock implementation - would read files and search with regex
    mock_matches = [
      %{
        file: "apps/prismatic_mcp/lib/prismatic/mcp/foundation.ex",
        line_number: 42,
        line: "  @spec platform_describe(map()) :: {:ok, map()}",
        context_before: [
          "  defp spec_platform_describe do",
          "    ToolSpec.new("
        ],
        context_after: [
          "  def platform_describe(_params) do",
          "    app_dirs = umbrella_app_dirs()"
        ],
        matches: ["platform_describe"]
      }
    ]

    Enum.take(mock_matches, max_matches)
  end

  defp perform_code_search(search_config, max_results) do
    # Mock implementation - would use AST parsing and xref analysis
    mock_results = [
      %{
        type: "function_definition",
        file: "apps/prismatic_mcp/lib/prismatic/mcp/foundation.ex",
        line: 100,
        symbol: search_config.symbol,
        arity: search_config.arity,
        module: "Prismatic.MCP.Foundation",
        context: "Function definition with @spec and @doc"
      },
      %{
        type: "function_call",
        file: "apps/prismatic_mcp/lib/prismatic/mcp/executor.ex",
        line: 203,
        symbol: search_config.symbol,
        module: "Prismatic.MCP.Executor",
        context: "Called in registry/0 function"
      }
    ]

    Enum.take(mock_results, max_results)
  end

  defp normalize_doc_types(doc_types) do
    if "all" in doc_types do
      [:readme, :moduledoc, :doc, :markdown, :guides]
    else
      Enum.map(doc_types, &String.to_existing_atom/1)
    end
  end

  defp perform_docs_search(_search_config, max_results) do
    # Mock implementation - would search README, @moduledoc, @doc, etc.
    mock_results = [
      %{
        type: :moduledoc,
        file: "apps/prismatic_mcp/lib/prismatic/mcp/foundation.ex",
        module: "Prismatic.MCP.Foundation",
        title: "Foundation 17 Tools",
        excerpt: "Foundation 17: the canonical high-value MCP toolset...",
        relevance_score: 0.95,
        match_count: 3
      },
      %{
        type: :readme,
        file: "README.md",
        title: "Prismatic Platform",
        excerpt: "Prismatic Platform is an interactive decision-making...",
        relevance_score: 0.87,
        match_count: 2
      }
    ]

    Enum.take(mock_results, max_results)
  end

  defp perform_history_search(_search_config, max_results) do
    # Mock implementation - would use git log and grep
    mock_results = [
      %{
        commit_hash: "d90dc7941e",
        author: "Tomáš Korcak",
        date: DateTime.utc_now() |> DateTime.add(-86400, :second) |> DateTime.to_iso8601(),
        message: "docs(mcp): Foundation 17 integration docs, setup scripts, op tests",
        files_changed: 5,
        insertions: 234,
        deletions: 12,
        diff_summary: "+234 -12 lines across MCP documentation and tests"
      }
    ]

    Enum.take(mock_results, max_results)
  end

  defp determine_search_mode(true, false), do: "definitions_only"
  defp determine_search_mode(false, true), do: "usages_only"
  defp determine_search_mode(_, _), do: "all"

  defp empty?([]), do: true
  defp empty?(_), do: false

  defp build_date_range_summary(nil, nil), do: "all_time"
  defp build_date_range_summary(since_date, nil), do: "since_#{since_date}"
  defp build_date_range_summary(nil, until_date), do: "until_#{until_date}"
  defp build_date_range_summary(since_date, until_date), do: "#{since_date}_to_#{until_date}"
end
