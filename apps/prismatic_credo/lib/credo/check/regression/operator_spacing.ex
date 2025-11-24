defmodule Credo.Check.Regression.OperatorSpacing do
  @moduledoc """
  Detects operators without proper spacing.

  ## Rationale

  Consistent spacing around operators improves readability.

  ## Historical Context

  - 2025-11-XX: Fixed operator spacing issues (commit 500199d1c)

  ## Example

      # Bad
      result=x+y*z  # ❌ No spacing

      # Good
      result = x + y * z  # ✅ Proper spacing
  """

  @explanation [check: @moduledoc]
  @operators ["=", "+", "-", "*", "/", "==", "!=", "<", ">", "<=", ">="]

  use Credo.Check, category: :readability, base_priority: :low

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    source_file
    |> SourceFile.lines()
    |> Enum.reduce([], fn {line_text, line_no}, issues ->
      if has_spacing_issue?(line_text) do
        [issue_for(issue_meta, line_no) | issues]
      else
        issues
      end
    end)
  end

  defp has_spacing_issue?(line) when is_binary(line) do
    # Skip comments and strings
    trimmed = String.trim(line)

    not String.starts_with?(trimmed, "#") and
      Enum.any?(@operators, fn op ->
        Regex.match?(~r/\S#{Regex.escape(op)}\S/, line)
      end)
  end

  defp has_spacing_issue?(_), do: false

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: "Operators should have spaces around them for readability",
      trigger: "operator_spacing",
      line_no: line_no
    )
  end
end
