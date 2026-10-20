defmodule Prismatic.MCP.PathGuard do
  @moduledoc """
  Path validation and security module for MCP Foundation file operations.

  Provides three-layer security for file system operations:
  1. Path normalization and traversal prevention
  2. Allow/deny list enforcement based on patterns
  3. Project boundary validation

  ## Security Features

  - Prevents directory traversal attacks (../, ../../, etc.)
  - Enforces project boundary (no access outside umbrella root)
  - Supports configurable allow/deny patterns
  - Path canonicalization and sanitization
  - Safe path resolution for symlinks
  - Glob pattern validation

  ## Configuration

      config :prismatic_mcp, :path_guard,
        project_root: "/path/to/project",
        allowed_read_patterns: [
          "lib/**/*",
          "test/**/*",
          "apps/**/*",
          "docs/**/*",
          "README.md",
          "mix.exs"
        ],
        allowed_write_patterns: [
          "apps/**/*",
          "test/**/*"
        ],
        denied_patterns: [
          "_build/**/*",
          "deps/**/*",
          ".git/**/*",
          "*.beam",
          "priv/static/assets/**/*"
        ]

  ## Examples

      iex> PathGuard.validate_read_path("lib/my_app/module.ex")
      {:ok, "/absolute/path/to/project/lib/my_app/module.ex"}

      iex> PathGuard.validate_read_path("../../../etc/passwd")
      {:error, "Path outside project boundary"}

      iex> PathGuard.validate_write_path("_build/prod/lib/app.beam")
      {:error, "Path denied by security policy"}

  """

  require Logger

  @type path_validation_result :: {:ok, String.t()} | {:error, String.t()}

  # Default security configuration
  @default_config %{
    # Will be computed from umbrella root
    project_root: nil,
    allowed_read_patterns: [
      "lib/**/*",
      "test/**/*",
      "apps/**/*",
      "docs/**/*",
      ".claude/**/*",
      ".aiad/**/*",
      "README.md",
      "CLAUDE.md",
      "*.md",
      "mix.exs",
      "config/**/*"
    ],
    allowed_write_patterns: [
      "apps/**/*",
      "test/**/*",
      ".claude/session-context/**/*",
      "docs/**/*",
      "tmp/**/*"
    ],
    denied_patterns: [
      "_build/**/*",
      "deps/**/*",
      ".git/**/*",
      "*.beam",
      "*.ez",
      "priv/static/assets/**/*",
      "node_modules/**/*",
      ".env",
      "*.secret",
      "*.key",
      "*.pem"
    ]
  }

  @doc """
  Validates a file path for read operations.

  Ensures the path is safe for reading and within allowed patterns.

  ## Examples

      iex> PathGuard.validate_read_path("lib/my_app/module.ex")
      {:ok, "/absolute/path/to/project/lib/my_app/module.ex"}

      iex> PathGuard.validate_read_path("../../../etc/passwd")
      {:error, "Path outside project boundary"}

  """
  @spec validate_read_path(String.t()) :: path_validation_result()
  def validate_read_path(path) when is_binary(path) do
    config = get_config()

    with {:ok, normalized} <- normalize_path(path, config.project_root),
         :ok <- validate_project_boundary(normalized, config.project_root),
         :ok <- validate_security_patterns(normalized, config, :read) do
      {:ok, normalized}
    end
  end

  @doc """
  Validates a file path for write operations.

  Ensures the path is safe for writing and within allowed patterns.

  ## Examples

      iex> PathGuard.validate_write_path("apps/my_app/lib/new_module.ex")
      {:ok, "/absolute/path/to/project/apps/my_app/lib/new_module.ex"}

      iex> PathGuard.validate_write_path("_build/prod/lib/app.beam")
      {:error, "Path denied by security policy"}

  """
  @spec validate_write_path(String.t()) :: path_validation_result()
  def validate_write_path(path) when is_binary(path) do
    config = get_config()

    with {:ok, normalized} <- normalize_path(path, config.project_root),
         :ok <- validate_project_boundary(normalized, config.project_root),
         :ok <- validate_security_patterns(normalized, config, :write) do
      {:ok, normalized}
    end
  end

  @doc """
  Validates multiple file paths for read operations.

  Returns the first error encountered, or all validated paths on success.

  ## Examples

      iex> PathGuard.validate_read_paths(["lib/app.ex", "test/app_test.exs"])
      {:ok, ["/project/lib/app.ex", "/project/test/app_test.exs"]}

  """
  @spec validate_read_paths([String.t()]) :: {:ok, [String.t()]} | {:error, String.t()}
  def validate_read_paths(paths) when is_list(paths) do
    case paths do
      [] ->
        {:ok, []}

      _ ->
        paths
        |> Enum.reduce_while({:ok, []}, fn path, {:ok, acc} ->
          case validate_read_path(path) do
            {:ok, validated} -> {:cont, {:ok, [validated | acc]}}
            {:error, reason} -> {:halt, {:error, reason}}
          end
        end)
        |> case do
          {:ok, validated_paths} -> {:ok, Enum.reverse(validated_paths)}
          error -> error
        end
    end
  end

  @doc """
  Validates a glob pattern for safety.

  Ensures glob patterns don't escape project boundaries or match dangerous files.

  ## Examples

      iex> PathGuard.validate_glob_pattern("**/*.ex")
      {:ok, "**/*.ex"}

      iex> PathGuard.validate_glob_pattern("../../../*")
      {:error, "Glob pattern attempts directory traversal"}

  """
  @spec validate_glob_pattern(String.t()) :: path_validation_result()
  def validate_glob_pattern(pattern) when is_binary(pattern) do
    cond do
      String.contains?(pattern, "..") ->
        {:error, "Glob pattern attempts directory traversal"}

      String.starts_with?(pattern, "/") ->
        {:error, "Absolute paths not allowed in glob patterns"}

      String.contains?(pattern, "~") ->
        {:error, "Home directory expansion not allowed in glob patterns"}

      true ->
        # Additional validation for dangerous patterns
        config = get_config()
        normalized_pattern = Path.join(config.project_root, pattern)

        if pattern_matches_any?(normalized_pattern, config.denied_patterns) do
          {:error, "Glob pattern matches denied security policy"}
        else
          {:ok, pattern}
        end
    end
  end

  @doc """
  Gets the current project root directory.

  Returns the umbrella root: the nearest ancestor of the Mix project (or of the working
  directory) holding both `mix.exs` and `apps/`, unless `:path_guard` config sets
  `:project_root`.

  ## Examples

      iex> PathGuard.project_root()
      "/absolute/path/to/project"

  """
  @spec project_root() :: String.t()
  def project_root do
    get_config().project_root
  end

  @doc """
  Checks if a path is within the project boundary.

  ## Examples

      iex> PathGuard.within_project?("/project/lib/app.ex")
      true

      iex> PathGuard.within_project?("/etc/passwd")
      false

  """
  @spec within_project?(String.t()) :: boolean()
  def within_project?(path) when is_binary(path) do
    config = get_config()

    case normalize_path(path, config.project_root) do
      {:ok, normalized} ->
        case validate_project_boundary(normalized, config.project_root) do
          :ok -> true
          {:error, _} -> false
        end

      {:error, _} ->
        false
    end
  end

  # ===========================================================================
  # Private helper functions
  # ===========================================================================

  defp get_config do
    app_config = Application.get_env(:prismatic_mcp, :path_guard, %{})

    default_with_root = %{
      @default_config
      | project_root: app_config[:project_root] || umbrella_root()
    }

    Map.merge(default_with_root, app_config)
  end

  # Why not Mix.Project.build_path/0: it returns MIX_BUILD_PATH verbatim when that is set,
  # and the worktree env (`scripts/worktree-env.sh`, `wt env --export`) exports
  # `<primary>/tmp/worktrees/<id>/_build`, whose grandparent is no checkout. The umbrella
  # root is the nearest ancestor of the Mix project (or, in a release, of the working
  # directory) that holds both `mix.exs` and `apps/`.
  defp umbrella_root do
    [mix_project_dir(), File.cwd!()]
    |> Enum.reject(&is_nil/1)
    |> Enum.find_value(&find_umbrella_root/1)
    |> Kernel.||(File.cwd!())
  end

  defp mix_project_dir do
    if Code.ensure_loaded?(Mix.Project) and function_exported?(Mix.Project, :project_file, 0) do
      case Mix.Project.project_file() do
        file when is_binary(file) -> Path.dirname(file)
        _no_project -> nil
      end
    end
  end

  defp find_umbrella_root(dir) do
    parent = Path.dirname(dir)

    cond do
      File.regular?(Path.join(dir, "mix.exs")) and File.dir?(Path.join(dir, "apps")) -> dir
      parent == dir -> nil
      true -> find_umbrella_root(parent)
    end
  end

  defp normalize_path(path, project_root) when is_binary(path) do
    # Convert relative paths to absolute, starting from project root
    full_path =
      if Path.type(path) == :absolute do
        path
      else
        Path.join(project_root, path)
      end

    # Expand the path to resolve symlinks and .. references
    case Path.expand(full_path) do
      expanded when is_binary(expanded) -> {:ok, expanded}
      _ -> {:error, "Invalid path"}
    end
  end

  defp validate_project_boundary(normalized_path, project_root) do
    expanded_root = Path.expand(project_root)

    if String.starts_with?(normalized_path, expanded_root) do
      :ok
    else
      {:error, "Path outside project boundary: #{normalized_path}"}
    end
  end

  defp validate_security_patterns(path, config, operation) do
    project_relative = Path.relative_to(path, config.project_root)

    # Check denied patterns first (they take precedence)
    if pattern_matches_any?(project_relative, config.denied_patterns) do
      {:error, "Path denied by security policy: #{project_relative}"}
    else
      # Check allowed patterns based on operation type
      allowed_patterns =
        case operation do
          :read -> config.allowed_read_patterns
          :write -> config.allowed_write_patterns
        end

      if pattern_matches_any?(project_relative, allowed_patterns) do
        :ok
      else
        {:error, "Path not in allowed patterns for #{operation}: #{project_relative}"}
      end
    end
  end

  defp pattern_matches_any?(path, patterns) when is_list(patterns) do
    Enum.any?(patterns, fn pattern ->
      Path.wildcard(pattern, match_dot: true)
      |> Enum.any?(fn matched ->
        # Use Path.wildcard result or direct pattern match
        matched == path or String.match?(path, glob_to_regex(pattern))
      end)
    end)
  end

  defp glob_to_regex(glob_pattern) do
    # Convert glob pattern to regex for matching
    escaped = Regex.escape(glob_pattern)

    pattern_with_wildcards =
      escaped
      |> String.replace("\\*\\*", "DOUBLE_STAR_PLACEHOLDER")
      |> String.replace("\\*", "[^/]*")
      |> String.replace("DOUBLE_STAR_PLACEHOLDER", ".*")
      |> String.replace("\\?", ".")

    case Regex.compile("^#{pattern_with_wildcards}$") do
      {:ok, regex} -> regex
      # Never matches anything
      {:error, _} -> ~r/(?!)/
    end
  end
end
