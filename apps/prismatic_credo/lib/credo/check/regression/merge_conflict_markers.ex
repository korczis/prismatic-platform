defmodule Credo.Check.Regression.MergeConflictMarkers do
  @moduledoc """
  Detects leftover Git merge conflict markers in source code.

  ## Rationale

  Merge conflict markers (<<<<<<<, =======, >>>>>>>) in committed code
  indicate incomplete merge resolution and will cause compilation failures.

  ## Historical Context

  - 2025-11-XX: Fixed README merge conflict markers (commit 4138958db)

  ## Example

      # Bad
      def my_function do
        <<<<<<< HEAD
        old_implementation()
        =======
        new_implementation()
        >>>>>>> feature-branch
      end

      # Good
      def my_function do
        new_implementation()
      end
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :consistency, base_priority: :high

  alias Credo.SourceFile

  @conflict_markers [
    "<<<<<<<",
    "=======",
    ">>>>>>>"
  ]

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    source_file
    |> SourceFile.lines()
    |> Enum.reduce([], fn {line_no, line_text}, issues ->
      if has_conflict_marker?(line_text) do
        [issue_for(issue_meta, line_no, line_text) | issues]
      else
        issues
      end
    end)
  end

  defp has_conflict_marker?(line) when is_binary(line) do
    Enum.any?(@conflict_markers, &String.starts_with?(String.trim(line), &1))
  end

  defp has_conflict_marker?(_), do: false

  defp issue_for(issue_meta, line_no, line_text) do
    marker = Enum.find(@conflict_markers, &String.contains?(to_string(line_text), &1))

    format_issue(
      issue_meta,
      message: "Found merge conflict marker: #{marker}",
      trigger: marker,
      line_no: line_no
    )
  end
end
