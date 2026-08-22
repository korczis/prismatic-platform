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
    case extract_json(output) do
      {:ok, json_part} ->
        decode_credo_json(json_part, output, status)

      :nomatch ->
        # No JSON object anywhere in the stream.
        result = %{
          credo_issues: 0,
          issues: [],
          timestamp: DateTime.truncate(DateTime.utc_now(), :second) |> DateTime.to_iso8601(),
          status: "no_json_output",
          raw_output: output
        }

        Jason.encode!(result)
    end
  end

  @doc """
  Slices the JSON payload out of a Credo run's polluted output stream.

  Credo's JSON is preceded by Mix/compiler chatter because the command runs with
  `stderr_to_stdout: true`. This locates the first `{` and takes the rest of the
  binary, returning `{:ok, json}` or `:nomatch`.

  Replaces `String.index/2`, which was REMOVED from Elixir in 1.3 and therefore
  raised UndefinedFunctionError on every call.

  `:binary.match/2` reports a BYTE offset, so the slice must be byte-based
  (`binary_part/3`). Pairing it with `String.slice/2` — which counts GRAPHEMES —
  silently truncates the payload whenever the leading chatter holds a multi-byte
  character (Credo/Mix banners routinely emit both emoji and Czech diacritics),
  producing corrupt JSON rather than an error.

  Public so the regression guard can exercise it without shelling out to Credo.
  """
  @spec extract_json(binary()) :: {:ok, binary()} | :nomatch
  def extract_json(output) do
    case :binary.match(output, "{") do
      {start, _length} -> {:ok, binary_part(output, start, byte_size(output) - start)}
      :nomatch -> :nomatch
    end
  end

  # `Jason.decode/1` (non-bang) is used deliberately: a malformed payload is a
  # legitimate, expected outcome and is routed to the line-counting fallback,
  # while any other exception raised in here is a defect in THIS module and must
  # crash loudly instead of being laundered into a "no issues found" result.
  defp decode_credo_json(json_part, output, status) do
    case Jason.decode(json_part) do
      {:ok, credo_data} ->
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

      {:error, _reason} ->
        # `Jason.decode/1` doesn't always fail with a `%Jason.DecodeError{}`
        # struct (this depends on the Jason version and the exact
        # malformed-input case), so match generically on any error tuple.
        # Genuinely malformed / partial JSON — count issues line by line instead.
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

# Setting CREDO_SCAN_SKIP_AUTORUN=1 loads the module without shelling out to
# Credo, so `extract_json/1` can be exercised by
# apps/prismatic/test/mix/tasks/removed_elixir_api_guard_test.exs.
if System.get_env("CREDO_SCAN_SKIP_AUTORUN") != "1" do
  # Jason dependency check.
  #
  # `Code.ensure_loaded!/1` raises ArgumentError ("could not load module ... due
  # to reason :nofile"), never UndefinedFunctionError — the previous rescue
  # clause could not fire, so a missing Jason produced a raw stacktrace instead
  # of this message. Jason is only on the code path under `mix run`, so this
  # script must be invoked as `mix run tools/ratchet/credo_scan.exs`, not bare
  # `elixir`.
  try do
    Code.ensure_loaded!(Jason)
  rescue
    ArgumentError ->
      IO.puts("Error: Jason library not available. Run via 'mix run tools/ratchet/credo_scan.exs'.")
      System.halt(1)
  end

  # Run the scan
  result = CredoScan.run()
  IO.puts(result)
end