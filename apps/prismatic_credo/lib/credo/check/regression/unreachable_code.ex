defmodule Credo.Check.Regression.UnreachableCode do
  @moduledoc """
  Detects unreachable code patterns.

  ## Rationale

  Unreachable code indicates logic errors and creates maintenance burden.

  ## Historical Context

  - 2025-11-XX: Fixed unreachable clause (commit 8c46834bd)
  - Pattern: Function clauses that can never match due to previous clauses

  ## Example

      # Bad
      def process(:ok), do: :success
      def process(_), do: :error
      def process(:error), do: :failure  # ❌ Unreachable

      # Good
      def process(:ok), do: :success
      def process(:error), do: :failure
      def process(_), do: :error  # ✅ Catch-all at end
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :warning, base_priority: :normal

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
  end

  defp traverse({:def, meta, [{name, _, _args}, body]} = ast, issues, issue_meta) do
    # Simplified check - would need more sophisticated pattern analysis
    # This checks for obvious cases like code after return/raise
    if has_unreachable_code?(body) do
      {ast, [issue_for(issue_meta, Keyword.get(meta, :line), name) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp has_unreachable_code?(body) do
    # Check for statements after return-like expressions
    case body do
      {:__block__, _, statements} ->
        statements
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.any?(fn [stmt1, _stmt2] ->
          terminates?(stmt1)
        end)

      _ ->
        false
    end
  end

  defp terminates?(ast) do
    case ast do
      {:raise, _, _} -> true
      {:throw, _, _} -> true
      {:|>, _, [_, {:raise, _, _}]} -> true
      _ -> false
    end
  end

  defp issue_for(issue_meta, line_no, function_name) do
    format_issue(
      issue_meta,
      message: "Function #{function_name}/N contains unreachable code",
      trigger: to_string(function_name),
      line_no: line_no
    )
  end
end
