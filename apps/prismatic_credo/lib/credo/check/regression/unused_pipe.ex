defmodule Credo.Check.Regression.UnusedPipe do
  @moduledoc """
  Detects single-operation pipe chains that don't improve readability.

  ## Rationale

  Pipe operator |> is for chaining multiple operations. Using it for
  a single operation adds visual noise without benefit.

  ## Example

      # Bad
      result = data |> process_data()  # ❌ Unnecessary pipe

      # Good
      result = process_data(data)  # ✅ Direct call

      # Good (multiple operations)
      result = data  # ✅ Pipe chain for multiple operations
        |> validate()
        |> transform()
        |> store()
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :readability, base_priority: :low

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
  end

  defp traverse({:|>, meta, [_left, _right]} = ast, issues, issue_meta) do
    # Check if this is a single pipe (not part of a chain)
    line_no = Keyword.get(meta, :line)

    if is_single_pipe?(ast) do
      {ast, [issue_for(issue_meta, line_no) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp is_single_pipe?({:|>, _, [left, _right]}) do
    not match?({:|>, _, _}, left)
  end

  defp is_single_pipe?(_), do: false

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: "Single-operation pipe doesn't improve readability. Use direct function call.",
      trigger: "|>",
      line_no: line_no
    )
  end
end
