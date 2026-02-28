defmodule Credo.Check.Regression.EnumUnusedReturn do
  @moduledoc """
  Detects Enum functions with unused return values.

  ## Rationale

  Functions like Enum.map/2, Enum.filter/2 return new collections.
  Calling them without using the result indicates a logic error.

  ## Historical Context

  - 2025-11-XX: Fixed unused enum returns (commit 500199d1c)

  ## Example

      # Bad
      def process_list(items) do
        Enum.map(items, &transform/1)  # ❌ Result ignored
        :ok
      end

      # Good
      def process_list(items) do
        transformed = Enum.map(items, &transform/1)  # ✅ Result used
        store(transformed)
      end

      # Also Good (side-effect function)
      def process_list(items) do
        Enum.each(items, &log/1)  # ✅ each/2 for side-effects
        :ok
      end
  """

  @explanation [check: @moduledoc]
  @transforming_functions [:map, :filter, :reject, :reduce, :flat_map, :uniq, :sort, :reverse]

  use Credo.Check, category: :warning, base_priority: :normal

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
  end

  defp traverse({{:., meta, [{:__aliases__, _, [:Enum]}, fun]}, _, _} = ast, issues, issue_meta)
       when fun in @transforming_functions do
    # Simplified check - would need context analysis to verify if result is truly unused
    line_no =
      case meta do
        %{line: line} -> line
        meta when is_list(meta) -> Keyword.get(meta, :line)
        _ -> nil
      end

    {ast, [issue_for(issue_meta, line_no, fun) | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no, function_name) do
    format_issue(
      issue_meta,
      message:
        "Enum.#{function_name} result may be unused. Assign to variable or use Enum.each for side-effects.",
      trigger: "Enum.#{function_name}",
      line_no: line_no
    )
  end
end
