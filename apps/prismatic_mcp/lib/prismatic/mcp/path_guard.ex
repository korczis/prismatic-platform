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

  @root_cache_key {__MODULE__, :umbrella_root}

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

  The umbrella root is resolved from the filesystem once per VM and then read from
  `:persistent_term`, so this call and every path check touch no file after the first
  resolution. `reset_project_root/0` forgets it.

  ## Examples

      iex> PathGuard.project_root()
      "/absolute/path/to/project"

  """
  @spec project_root() :: String.t()
  def project_root do
    get_config().project_root
  end

  @doc """
  Forgets the resolved umbrella root, so the next `project_root/0` resolves it again.

  Only needed when what the resolution starts from changed: the Mix project, or, in a
  release, the working directory. A configured `:project_root` is never cached.
  """
  @spec reset_project_root() :: :ok
  def reset_project_root do
    _ = :persistent_term.erase(@root_cache_key)
    :ok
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

  # Why Map.new/1 and the explicit root: config files write the :path_guard entry as a
  # keyword list (Map.merge/2 raises on one), and `project_root: nil` there means "compute
  # it"; merging that nil over the computed root would join every path onto nil.
  defp get_config do
    app_config = Map.new(Application.get_env(:prismatic_mcp, :path_guard, %{}))
    root = app_config[:project_root] || cached_umbrella_root()

    @default_config
    |> Map.merge(app_config)
    |> Map.put(:project_root, root)
  end

  # Why a cache (#2126): the walk below ran on every project_root/0 call and on every path
  # check. Nothing it starts from changes while the VM runs, so it runs once.
  defp cached_umbrella_root do
    case :persistent_term.get(@root_cache_key, nil) do
      nil ->
        root = umbrella_root()
        :persistent_term.put(@root_cache_key, root)
        root

      root ->
        root
    end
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

    if within_root?(normalized_path, expanded_root) do
      :ok
    else
      {:error, "Path outside project boundary: #{normalized_path}"}
    end
  end

  # Why a separator (#2169): a bare String.starts_with?/2 let a sibling whose name merely
  # begins with the root's name pass, so /root-evil/x was inside a /root boundary. A path
  # is inside only when it is the root itself or continues it with a "/". Both sides come
  # from Path.expand/1, which leaves no trailing separator except on "/" itself.
  defp within_root?(path, root) do
    path == root or String.starts_with?(path, String.trim_trailing(root, "/") <> "/")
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

  # Why a pure pattern match (#2126): this used to run Path.wildcard/2 for every pattern
  # against the VM's working directory (apps/**/*, _build/**/*: whole trees) on every check,
  # and a pattern counted only when that walk found something. The verdict therefore depended
  # on where the VM was started: under `mix test` in an app directory no apps/ exists, so
  # every apps/** path was refused. The glob's regex alone decides, and touches no file.
  defp pattern_matches_any?(path, patterns) when is_list(patterns) do
    Enum.any?(patterns, &String.match?(path, glob_to_regex(&1)))
  end

  # Translates a Path.wildcard/2 glob into an anchored regex, token by token. Why a full
  # translation and not Regex.escape/1 plus placeholders: the regex alone now decides, so it
  # must honour every construct Path.wildcard/2 does. An escaped `{pem,key}` or `[a-z]` would
  # never match, and a deny pattern written that way would stop denying.
  #
  # - `**` as a whole path segment matches zero or more directories: `**/` is `(?:.*/)?`, so
  #   `config/**/*` matches `config/config.exs`, and a final `**` is `.*`. Anywhere else `**`
  #   is a plain `*`.
  # - `*` is `[^/]*` and `?` is `[^/]`: neither crosses a directory.
  # - `{a,b}` is `(?:a|b)`; its alternatives may hold wildcards and nested braces.
  # - `[a-z]` and `[a,b]` are character classes (commas separate characters).
  # - A `{` or `[` with no closing partner, and every other byte, is literal.
  # - Limit: the regex works on bytes, so `?` and a class match one byte, not one character.
  #   A multi-byte name needs `*` (no configured pattern uses `?` or a class today).
  #
  # Why `\A`, `\z` and dotall: `$` also matches before a trailing newline, and `.` stops at
  # one, so `mix.exs\n` would pass an allow pattern for `mix.exs`, and a directory name
  # holding a newline would slip past a `secret/**/*` deny pattern.
  defp glob_to_regex(glob_pattern) do
    source = glob_source(glob_pattern, %{braces: [], segment_start?: true}, [])

    case Regex.compile("\\A" <> source <> "\\z", "s") do
      {:ok, regex} -> regex
      # Unreachable for any input: every token above translates to valid regex syntax.
      {:error, _} -> ~r/(?!)/
    end
  end

  # `braces` holds, for each open brace group, whether it opened at a segment start (so each
  # alternative starts in that state); `,` and `}` are syntax only inside a group.
  defp glob_source("", _state, acc), do: acc |> Enum.reverse() |> IO.iodata_to_binary()

  defp glob_source("**/" <> rest, %{segment_start?: true} = state, acc),
    do: glob_source(rest, state, ["(?:.*/)?" | acc])

  defp glob_source("**" <> rest, %{segment_start?: true} = state, acc) do
    if segment_ends?(rest, state),
      do: glob_source(rest, %{state | segment_start?: false}, [".*" | acc]),
      else: glob_source(rest, %{state | segment_start?: false}, ["[^/]*" | acc])
  end

  defp glob_source("**" <> rest, state, acc), do: emit(rest, state, "[^/]*", acc)
  defp glob_source("*" <> rest, state, acc), do: emit(rest, state, "[^/]*", acc)
  defp glob_source("?" <> rest, state, acc), do: emit(rest, state, "[^/]", acc)
  defp glob_source("/" <> rest, state, acc), do: glob_source(rest, at_segment(state), ["/" | acc])

  defp glob_source("{" <> rest, state, acc) do
    if closes_brace?(rest, 0) do
      braces = [state.segment_start? | state.braces]
      glob_source(rest, %{state | braces: braces}, ["(?:" | acc])
    else
      emit(rest, state, "\\{", acc)
    end
  end

  defp glob_source("," <> rest, %{braces: [opened_at_start? | _]} = state, acc),
    do: glob_source(rest, %{state | segment_start?: opened_at_start?}, ["|" | acc])

  defp glob_source("}" <> rest, %{braces: [_ | outer]} = state, acc),
    do: emit(rest, %{state | braces: outer}, ")", acc)

  defp glob_source("[" <> rest, state, acc) do
    case String.split(rest, "]", parts: 2) do
      [class, after_class] when class != "" ->
        emit(after_class, state, "[" <> class_source(class) <> "]", acc)

      _unclosed_or_empty ->
        emit(rest, state, "\\[", acc)
    end
  end

  # Byte by byte: a multi-byte character's bytes are not regex syntax, so escaping each
  # byte keeps the character intact, and a non-UTF-8 pattern still translates.
  defp glob_source(<<byte, rest::binary>>, state, acc),
    do: emit(rest, state, Regex.escape(<<byte>>), acc)

  defp emit(rest, state, regex, acc),
    do: glob_source(rest, %{state | segment_start?: false}, [regex | acc])

  defp at_segment(state), do: %{state | segment_start?: true}

  # A whole-segment `**` is followed by the end of the pattern, or of a brace alternative.
  defp segment_ends?("", _state), do: true
  defp segment_ends?("," <> _rest, %{braces: [_ | _]}), do: true
  defp segment_ends?("}" <> _rest, %{braces: [_ | _]}), do: true
  defp segment_ends?(_rest, _state), do: false

  # Skips character classes, so a `}` inside `[...]` closes nothing.
  defp closes_brace?("", _open), do: false
  defp closes_brace?("}" <> _rest, 0), do: true
  defp closes_brace?("}" <> rest, open), do: closes_brace?(rest, open - 1)
  defp closes_brace?("{" <> rest, open), do: closes_brace?(rest, open + 1)

  defp closes_brace?("[" <> rest, open) do
    case String.split(rest, "]", parts: 2) do
      [class, after_class] when class != "" -> closes_brace?(after_class, open)
      _unclosed_or_empty -> closes_brace?(rest, open)
    end
  end

  defp closes_brace?(<<_byte, rest::binary>>, open), do: closes_brace?(rest, open)

  # Commas separate the listed characters; `-` keeps its range meaning; anything else is
  # escaped, so `^` or a backslash in a class stays a literal character.
  defp class_source(class) do
    class
    |> String.graphemes()
    |> Enum.reject(&(&1 == ","))
    |> Enum.map_join(fn
      "-" -> "-"
      char -> Regex.escape(char)
    end)
  end
end
