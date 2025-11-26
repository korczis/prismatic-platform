#!/usr/bin/env elixir

defmodule CredoScan do
  @moduledoc """
  Runs Credo and scans for issues.
  Parses the JSON output to categorize and count issues.
  """

  def run do
    credo_result = System.cmd("mix", ["credo", "--format", "json"], stderr_to_stdout: true)

    case credo_result do
      {output, 0} ->
        parse_credo_output(output, "success")

      {output, exit_code} ->
        # Credo might exit with non-zero even on successful analysis if issues found
        if String.contains?(output, "\"issues\":") do
          parse_credo_output(output, "completed_with_issues")
        else
          %{
            credo_issues: 0,
            issues: [],
            timestamp: DateTime.truncate(DateTime.utc_now(), :second) |> DateTime.to_iso8601(),
            status: "failed",
            exit_code: exit_code,
            error: "Failed to run credo: #{output}"
          }
        end
    end
  end

  defp parse_credo_output(output, status) do
    try do
      # Find the JSON part of the output
      json_start = String.index(output, "{")

      if json_start do
        json_part = String.slice(output, json_start..-1)
        credo_data = Jason.decode!(json_part)

        issues = Map.get(credo_data, "issues", [])
        categorized_issues = categorize_issues(issues)

        result = %{
          credo_issues: length(issues),
          issues: categorized_issues,
          categories: count_by_category(categorized_issues),
          timestamp: DateTime.truncate(DateTime.utc_now(), :second) |> DateTime.to_iso8601(),
          status: status
        }

        IO.puts("Credo scan completed: #{length(issues)} issues found")
        Jason.encode!(result)
      else
        # Fallback if no JSON found
        result = %{
          credo_issues: 0,
          issues: [],
          timestamp: DateTime.truncate(DateTime.utc_now(), :second) |> DateTime.to_iso8601(),
          status: "no_json_output",
          raw_output: output
        }

        Jason.encode!(result)
      end
    rescue
      Jason.DecodeError ->
        # Try line-by-line parsing for partial JSON
        parse_fallback(output, status)
    end
  end

  defp parse_fallback(output, status) do
    # Count issues by looking for credo patterns
    lines = String.split(output, "\n")

    issue_count =
      lines
      |> Enum.count(fn line ->
        String.contains?(line, "[C]") or
        String.contains?(line, "[D]") or
        String.contains?(line, "[R]") or
        String.contains?(line, "[F]") or
        String.contains?(line, "[W]")
      end)

    result = %{
      credo_issues: issue_count,
      issues: [],
      timestamp: DateTime.truncate(DateTime.utc_now(), :second) |> DateTime.to_iso8601(),
      status: "#{status}_fallback_count",
      note: "Used fallback counting method"
    }

    IO.puts("Credo scan completed (fallback): #{issue_count} issues estimated")
    Jason.encode!(result)
  end

  defp categorize_issues(issues) do
    Enum.map(issues, fn issue ->
      %{
        check: Map.get(issue, "check", "unknown"),
        priority: Map.get(issue, "priority", 0),
        category: Map.get(issue, "category", "unknown"),
        filename: Map.get(issue, "filename", "unknown"),
        line_no: Map.get(issue, "line_no", 0),
        message: Map.get(issue, "message", ""),
        severity: categorize_severity(issue)
      }
    end)
  end

  defp categorize_severity(issue) do
    priority = Map.get(issue, "priority", 0)
    category = Map.get(issue, "category", "")

    cond do
      priority >= 10 -> "critical"
      priority >= 5 -> "high"
      priority >= 1 -> "medium"
      category == "consistency" -> "low"
      true -> "info"
    end
  end

  defp count_by_category(issues) do
    issues
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, issues} -> {category, length(issues)} end)
    |> Enum.into(%{})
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
result = CredoScan.run()
IO.puts(result)