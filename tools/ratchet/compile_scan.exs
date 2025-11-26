#!/usr/bin/env elixir

defmodule CompileScan do
  @moduledoc """
  Compiles the project and scans for warnings.
  Parses the output to count warnings and categorize them.
  """

  def run do
    compile_result = System.cmd("mix", ["compile"], stderr_to_stdout: true)

    case compile_result do
      {output, 0} ->
        warnings = parse_warnings(output)
        count = length(warnings)

        result = %{
          compile_warnings: count,
          warnings: warnings,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second) |> DateTime.to_iso8601(),
          status: "success"
        }

        IO.puts("Compile scan completed: #{count} warnings found")
        Jason.encode!(result)

      {output, exit_code} ->
        errors = parse_errors(output)

        result = %{
          compile_warnings: 0,
          errors: errors,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second) |> DateTime.to_iso8601(),
          status: "failed",
          exit_code: exit_code
        }

        IO.puts("Compile scan failed: #{length(errors)} errors found")
        Jason.encode!(result)
    end
  end

  defp parse_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.map(&parse_warning_line/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_errors(output) do
    output
    |> String.split("\n")
    |> Enum.filter(fn line ->
      String.contains?(line, "error:") or String.contains?(line, "** (")
    end)
    |> Enum.map(&parse_error_line/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_warning_line(line) do
    cond do
      String.contains?(line, "warning: unused") ->
        %{type: "unused", line: line, severity: "low"}

      String.contains?(line, "warning: conflicting behaviours") ->
        %{type: "conflicting_behaviours", line: line, severity: "high"}

      String.contains?(line, "warning: the following clause will never match") ->
        %{type: "unreachable_clause", line: line, severity: "medium"}

      String.contains?(line, "warning: variable") and String.contains?(line, "is unused") ->
        %{type: "unused_variable", line: line, severity: "low"}

      String.contains?(line, "warning:") ->
        %{type: "other", line: line, severity: "medium"}

      true ->
        nil
    end
  end

  defp parse_error_line(line) do
    cond do
      String.contains?(line, "unexpected end") ->
        %{type: "syntax_error", line: line, severity: "critical"}

      String.contains?(line, "undefined function") ->
        %{type: "undefined_function", line: line, severity: "critical"}

      String.contains?(line, "** (CompileError)") ->
        %{type: "compile_error", line: line, severity: "critical"}

      true ->
        %{type: "other_error", line: line, severity: "high"}
    end
  end
end

# Add Jason dependency check
try do
  Code.ensure_loaded!(Jason)
rescue
  UndefinedFunctionError ->
    IO.puts("Error: Jason library not available. Please run 'mix deps.get' first.")
    System.halt(1)
end

# Run the scan
result = CompileScan.run()
IO.puts(result)