defmodule PrismaticTooling.Quality.Check do
  @moduledoc """
  Low-level quality check implementations.

  This module contains the actual implementation of individual quality checks.
  All functions are pure and stateless, making them easy to test and compose.
  """

  @doc """
  Scans files for pattern violations.

  Uses git ls-tree for O(1) indexed lookups instead of O(n) filesystem traversal.
  Falls back to Path.wildcard if git is unavailable.

  ## Parameters

  - `pattern` - Regex pattern to search for
  - `glob_pattern` - File glob pattern (e.g., "apps/*/lib/**/*.ex")
  - `exclude_dirs` - Directories to exclude from scan
  - `metadata` - Additional metadata for the result

  ## Returns

  - `{:ok, check_result}` - Scan results with violations
  """
  @spec scan_pattern(Regex.t(), String.t(), [String.t()], map()) ::
          {:ok, PrismaticTooling.Quality.check_result()}
  def scan_pattern(pattern, glob_pattern, exclude_dirs, metadata) do
    # Use git ls-tree for O(1) performance (PLAT-GitTrees optimization)
    files = get_files_for_pattern(glob_pattern)

    violations =
      files
      |> Enum.reject(fn file ->
        Enum.any?(exclude_dirs, &String.contains?(file, &1))
      end)
      |> Enum.flat_map(fn file ->
        scan_file_for_pattern(file, pattern)
      end)

    status = if Enum.empty?(violations), do: :ok, else: :error

    result = %{
      status: status,
      violations: violations,
      violation_count: length(violations),
      metadata: metadata
    }

    {:ok, result}
  end

  # Get files using git ls-tree for O(1) performance
  # Note: GitTrees.list_files always succeeds (has internal fallback to Path.wildcard)
  defp get_files_for_pattern(glob_pattern) do
    # Extract the base path and extension from glob pattern
    # e.g., "apps/*/lib/**/*.ex" -> path: "apps/", extension: ".ex"
    {base_path, extension} = parse_glob_pattern(glob_pattern)

    {:ok, files} = PrismaticCore.GitTrees.list_files(base_path, extension: extension)

    # Filter files to match the original glob pattern structure
    filter_by_glob_structure(files, glob_pattern)
  end

  # Parse glob pattern to extract base path and extension
  defp parse_glob_pattern(glob_pattern) do
    extension =
      cond do
        String.ends_with?(glob_pattern, "*.ex") -> ".ex"
        String.ends_with?(glob_pattern, "*.exs") -> ".exs"
        String.ends_with?(glob_pattern, "*.{ex,exs}") -> nil
        String.ends_with?(glob_pattern, ".ex") -> ".ex"
        String.ends_with?(glob_pattern, ".exs") -> ".exs"
        true -> nil
      end

    # Extract base path (everything before the first wildcard)
    base_path =
      glob_pattern
      |> String.split(~r/[\*\{\[]/, parts: 2)
      |> List.first()
      |> String.trim_trailing("/")
      |> then(fn p -> if p == "", do: ".", else: p end)

    {base_path, extension}
  end

  # Filter files to match the glob pattern structure (e.g., apps/*/lib/**)
  defp filter_by_glob_structure(files, glob_pattern) do
    # Check if pattern requires "lib" directory
    requires_lib = String.contains?(glob_pattern, "/lib/")

    files
    |> Enum.filter(fn file ->
      if requires_lib do
        String.contains?(file, "/lib/")
      else
        true
      end
    end)
  end

  @doc """
  Runs compilation check for specified environment.
  """
  @spec run_compilation(:dev | :test | :prod) :: {:ok, PrismaticTooling.Quality.check_result()}
  def run_compilation(env) do
    {output, exit_code} =
      System.cmd("mix", ["compile", "--warnings-as-errors", "--force"],
        env: [{"MIX_ENV", to_string(env)}],
        stderr_to_stdout: true
      )

    status = if exit_code == 0, do: :ok, else: :error

    warnings =
      if exit_code != 0 do
        parse_compilation_warnings(output)
      else
        []
      end

    result = %{
      status: status,
      violations: [],
      violation_count: length(warnings),
      warnings: warnings,
      environment: env,
      output: String.slice(output, 0, 1000),
      metadata: %{
        exit_code: exit_code,
        environment: env
      }
    }

    {:ok, result}
  end

  @doc """
  Runs Credo static analysis.
  """
  @spec run_credo() :: {:ok, PrismaticTooling.Quality.check_result()}
  def run_credo do
    {output, exit_code} =
      System.cmd("mix", ["credo", "--strict", "--format", "json"], stderr_to_stdout: true)

    status = if exit_code == 0, do: :ok, else: :error

    issues =
      if exit_code != 0 do
        parse_credo_json(output)
      else
        []
      end

    result = %{
      status: status,
      violations: [],
      violation_count: length(issues),
      issues: issues,
      output: String.slice(output, 0, 1000),
      metadata: %{
        exit_code: exit_code,
        format: "json"
      }
    }

    {:ok, result}
  end

  @doc """
  Runs format check.
  """
  @spec run_format_check() :: {:ok, PrismaticTooling.Quality.check_result()}
  def run_format_check do
    {output, exit_code} =
      System.cmd("mix", ["format", "--check-formatted"], stderr_to_stdout: true)

    status = if exit_code == 0, do: :ok, else: :error

    unformatted_files =
      if exit_code != 0 do
        parse_unformatted_files(output)
      else
        []
      end

    result = %{
      status: status,
      violations: [],
      violation_count: 0,
      unformatted_files: unformatted_files,
      unformatted_count: length(unformatted_files),
      output: String.slice(output, 0, 500),
      metadata: %{
        exit_code: exit_code
      }
    }

    {:ok, result}
  end

  @doc """
  Runs test suite.
  """
  @spec run_tests() :: {:ok, PrismaticTooling.Quality.check_result()}
  def run_tests do
    {output, exit_code} = System.cmd("mix", ["test", "--color"], stderr_to_stdout: true)

    status = if exit_code == 0, do: :ok, else: :error

    test_stats = parse_test_output(output)

    result = %{
      status: status,
      violations: [],
      violation_count: 0,
      output: String.slice(output, 0, 1000),
      metadata: %{
        exit_code: exit_code,
        test_stats: test_stats
      }
    }
    |> Map.merge(test_stats)

    {:ok, result}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp scan_file_for_pattern(file, pattern) do
    case File.read(file) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.filter(fn {line, _line_num} ->
          Regex.match?(pattern, line)
        end)
        |> Enum.map(fn {line, line_num} ->
          %{file: file, line: line_num, content: String.trim(line)}
        end)

      {:error, _} ->
        []
    end
  end

  defp parse_compilation_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.map(&String.trim/1)
  end

  defp parse_credo_json(output) do
    try do
      case Jason.decode(output) do
        {:ok, %{"issues" => issues}} -> issues
        _ -> []
      end
    rescue
      _ -> []
    end
  end

  defp parse_unformatted_files(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.ends_with?(&1, ".ex"))
    |> Enum.map(&String.trim/1)
  end

  defp parse_test_output(output) do
    tests_run = extract_stat(output, ~r/(\d+) tests?/)
    tests_failed = extract_stat(output, ~r/(\d+) failures?/)

    %{
      tests_run: tests_run || 0,
      tests_failed: tests_failed || 0,
      tests_passed: (tests_run || 0) - (tests_failed || 0)
    }
  end

  defp extract_stat(output, regex) do
    case Regex.run(regex, output) do
      [_full, number] -> String.to_integer(number)
      _ -> nil
    end
  end
end
