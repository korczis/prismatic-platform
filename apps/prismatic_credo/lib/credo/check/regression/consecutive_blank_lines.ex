defmodule Credo.Check.Regression.ConsecutiveBlankLines do
  @moduledoc """
  Detects more than one consecutive blank line.

  ## Rationale

  Multiple consecutive blank lines add unnecessary visual noise.
  One blank line is sufficient for separation.

  ## Historical Context

  - 2025-11-XX: Fixed consecutive blank lines (commit cc96df9c2)

  ## Example

      # Bad
      def function_one do
        :ok
      end


      def function_two do  # ❌ Two blank lines above
        :ok
      end

      # Good
      def function_one do
        :ok
      end

      def function_two do  # ✅ One blank line above
        :ok
      end
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :readability, base_priority: :low

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    source_file
    |> SourceFile.lines()
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.reduce([], fn [{line1, _line_no1}, {line2, line_no2}], issues ->
      if is_blank?(line1) and is_blank?(line2) do
        [issue_for(issue_meta, line_no2) | issues]
      else
        issues
      end
    end)
  end

  defp is_blank?(line) when is_binary(line) do
    String.trim(line) == ""
  end

  defp is_blank?(_), do: false

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: "More than one consecutive blank line found. Use single blank line.",
      trigger: "blank_lines",
      line_no: line_no
    )
  end
end
