# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Helpers do
  @moduledoc """
  Shared helpers for doctrine enforcement pillars.

  Provides file collection, exemption checking, violation formatting,
  and git integration used by all pillar modules.
  """

  @type violation :: %{
          file: String.t(),
          line: non_neg_integer() | nil,
          check: String.t(),
          message: String.t(),
          pillar: atom()
        }

  @type check_result :: :ok | {:violations, [violation()]}

  @excluded_path_segments ~w(
    _build deps/ node_modules .elixir_ls .git/ .cache
    /tmp/ cover/ .pack enforcement/ doctrine/ /migrations/
    check/doctrines/
  )

  @doc """
  Returns list of git-staged files (for pre-commit mode).
  """
  @spec staged_files() :: [String.t()]
  def staged_files do
    case System.cmd("git", ["diff", "--cached", "--name-only", "--diff-filter=ACM"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output |> String.split("\n", trim: true)

      _ ->
        []
    end
  end

  @doc """
  Returns all lib/*.ex files across all umbrella apps.
  """
  @spec all_lib_files() :: [String.t()]
  def all_lib_files do
    Path.wildcard("apps/*/lib/**/*.ex")
  end

  @doc """
  Returns all app directories (those containing mix.exs).
  """
  @spec app_dirs() :: [String.t()]
  def app_dirs do
    Path.wildcard("apps/*/mix.exs")
    |> Enum.map(&Path.dirname/1)
    |> Enum.sort()
  end

  @doc """
  Filters files to only lib/*.ex files (not tests, configs, migrations).
  """
  @spec lib_files_only([String.t()]) :: [String.t()]
  def lib_files_only(files) do
    Enum.filter(files, fn f ->
      String.ends_with?(f, ".ex") and
        String.contains?(f, "/lib/") and
        not excluded?(f)
    end)
  end

  @doc """
  Filters files to only Elixir files (.ex and .exs).
  """
  @spec elixir_files_only([String.t()]) :: [String.t()]
  def elixir_files_only(files) do
    Enum.filter(files, fn f ->
      (String.ends_with?(f, ".ex") or String.ends_with?(f, ".exs")) and
        not excluded?(f)
    end)
  end

  @doc """
  Checks if a file is exempt from a specific pillar via marker comment.
  """
  @spec exempt?(String.t(), String.t(), atom()) :: boolean()
  def exempt?(content, _file, pillar) do
    marker = "# #{String.upcase(to_string(pillar))}:EXEMPT"
    String.contains?(content, marker)
  end

  @doc """
  Checks if a file has a specific exemption marker.
  """
  @spec has_marker?(String.t(), String.t()) :: boolean()
  def has_marker?(content, marker) do
    String.contains?(content, marker)
  end

  @doc """
  Checks if a violation at `line_num` is opted-out by a line-scoped marker.

  Granular per-violation counterpart to `has_marker?/2`. Marker is honored if
  present on the violation line itself or within 3 lines on either side, so a
  developer can annotate a defensive boundary inline, via a comment above, or
  on the body line that follows a multi-line `rescue ->` form — without
  exempting the entire file.

  Indexing is 1-based to match `scan_lines/2` output.

  ## Examples

      iex> alias Mix.Tasks.Check.Doctrines.Helpers
      iex> lines = ["a", "# ZERO:BARE_RESCUE_OK", "rescue _ -> :ok"]
      iex> Helpers.line_scoped_skip?(lines, 3, "# ZERO:BARE_RESCUE_OK")
      true
      iex> Helpers.line_scoped_skip?(lines, 1, "# ZERO:BARE_RESCUE_OK")
      true
      iex> Helpers.line_scoped_skip?(["foo"], 1, "# ZERO:BARE_RESCUE_OK")
      false
  """
  @spec line_scoped_skip?([String.t()], non_neg_integer(), String.t()) :: boolean()
  def line_scoped_skip?(lines, line_num, marker) when is_integer(line_num) and line_num >= 1 do
    first = max(1, line_num - 3)
    last = line_num + 3

    Enum.any?(first..last, fn n ->
      case Enum.at(lines, n - 1) do
        nil -> false
        line -> String.contains?(line, marker)
      end
    end)
  end

  def line_scoped_skip?(_lines, _line_num, _marker), do: false

  @doc """
  Checks if file path is in an excluded directory.
  """
  @spec excluded?(String.t()) :: boolean()
  def excluded?(path) do
    Enum.any?(@excluded_path_segments, &String.contains?(path, &1))
  end

  @doc """
  Creates a violation struct.
  """
  @spec violation(String.t(), String.t(), String.t(), atom(), non_neg_integer() | nil) ::
          violation()
  def violation(file, check, message, pillar, line \\ nil) do
    %{file: file, check: check, message: message, pillar: pillar, line: line}
  end

  @doc """
  Wraps a list of violations into a check result.
  """
  @spec to_result([violation()]) :: check_result()
  def to_result([]), do: :ok
  def to_result(violations), do: {:violations, violations}

  @doc """
  Reads file content, returns empty string if file doesn't exist.
  """
  @spec read_file(String.t()) :: String.t()
  def read_file(path) do
    case File.read(path) do
      {:ok, content} -> content
      _ -> ""
    end
  end

  @doc """
  Gets only the newly-added lines from git diff for a file.
  """
  @spec new_lines(String.t()) :: String.t()
  def new_lines(file) do
    case System.cmd("git", ["diff", "--cached", "-U0", file], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n")
        |> Enum.filter(&String.starts_with?(&1, "+"))
        |> Enum.reject(&String.starts_with?(&1, "+++"))
        |> Enum.join("\n")

      _ ->
        ""
    end
  end

  @doc """
  Returns the content to scan for a file based on mode.

  In `--changed` mode, returns only the newly-added lines from the staged diff
  (reconstructed as a single string). This prevents false positives from
  pre-existing violations in unchanged code.

  In full-scan mode, returns the entire file content.

  Exemption markers are always checked against the full file content.
  """
  @spec scannable_content(String.t(), keyword()) :: String.t()
  def scannable_content(file, opts) do
    if opts[:changed] do
      diff_content = new_lines(file)

      if diff_content == "" do
        # Untracked file (no cached diff) — scan entire file
        read_file(file)
      else
        # Strip leading "+" from diff lines to get clean content
        diff_content
        |> String.split("\n")
        |> Enum.map(fn
          "+" <> rest -> rest
          line -> line
        end)
        |> Enum.join("\n")
      end
    else
      read_file(file)
    end
  end

  @doc """
  Checks if changes are comment-only (no code changes).
  Returns false if the file is not tracked by git (always check untracked files).
  """
  @spec comment_only_changes?(String.t()) :: boolean()
  def comment_only_changes?(file) do
    # If file is not tracked by git, it's new — always check it
    case System.cmd("git", ["ls-files", "--error-unmatch", file], stderr_to_stdout: true) do
      {_, 0} -> :ok
      _ -> false
    end
    |> case do
      false ->
        false

      :ok ->
        case System.cmd("git", ["diff", "--cached", "-U0", file], stderr_to_stdout: true) do
          {"", 0} ->
            # No staged changes — in full-scan mode, always check
            false

          {output, 0} ->
            code_lines =
              output
              |> String.split("\n")
              |> Enum.filter(fn line ->
                (String.starts_with?(line, "+") or String.starts_with?(line, "-")) and
                  not String.starts_with?(line, "+++") and
                  not String.starts_with?(line, "---")
              end)
              |> Enum.reject(fn line ->
                trimmed = String.trim_leading(line, "+-")
                String.starts_with?(String.trim(trimmed), "#") or String.trim(trimmed) == ""
              end)

            code_lines == []

          _ ->
            false
        end
    end
  end

  @doc """
  Scans content for a regex pattern, returns list of {line_number, line_content}.
  """
  @spec scan_lines(String.t(), Regex.t()) :: [{non_neg_integer(), String.t()}]
  def scan_lines(content, pattern) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, _idx} -> Regex.match?(pattern, line) end)
    |> Enum.map(fn {line, idx} -> {idx, line} end)
  end

  @doc """
  Discovers all public modules in an app directory via AST parsing.
  """
  @spec discover_modules(String.t()) :: [String.t()]
  def discover_modules(app_dir) do
    Path.wildcard(Path.join([app_dir, "lib", "**", "*.ex"]))
    |> Enum.flat_map(fn path ->
      case File.read(path) do
        {:ok, content} -> extract_module_names(content)
        _ -> []
      end
    end)
    |> Enum.sort()
    |> Enum.uniq()
  end

  defp extract_module_names(content) do
    case Code.string_to_quoted(content,
           warn_on_unnecessary_quotes: false,
           columns: false,
           token_metadata: false
         ) do
      {:ok, ast} -> walk_ast_for_modules(ast)
      _ -> []
    end
  end

  defp walk_ast_for_modules({:defmodule, _, [{:__aliases__, _, parts} | rest]}) do
    mod_name = Enum.map_join(parts, ".", &to_string/1)

    nested =
      case rest do
        [[do: block]] -> walk_ast_for_modules(block)
        _ -> []
      end

    [mod_name | nested]
  end

  defp walk_ast_for_modules({:__block__, _, children}) when is_list(children) do
    Enum.flat_map(children, &walk_ast_for_modules/1)
  end

  defp walk_ast_for_modules(_), do: []
end
