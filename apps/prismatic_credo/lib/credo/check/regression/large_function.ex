defmodule Credo.Check.Regression.LargeFunction do
  @moduledoc """
  Detects functions exceeding maximum line count threshold.

  ## Rationale

  Large functions are harder to understand, test, and maintain.
  They often indicate poor separation of concerns.

  ## Example

      # Bad
      def process_data(data) do  # ❌ 100+ lines
        # ... many lines of logic ...
      end

      # Good
      def process_data(data) do  # ✅ < 25 lines
        data
        |> validate()
        |> transform()
        |> store()
      end

      defp validate(data), do: ...
      defp transform(data), do: ...
      defp store(data), do: ...
  """

  @explanation [check: @moduledoc]
  @default_params [
    max_lines: 50,
    ignore_test_files: true
  ]

  use Credo.Check, category: :design, base_priority: :low

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    max_lines = Params.get(params, :max_lines, @default_params)
    ignore_test = Params.get(params, :ignore_test_files, @default_params)

    if not (ignore_test and is_test_file?(source_file)) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, max_lines))
    else
      []
    end
  end

  defp is_test_file?(source_file) do
    String.ends_with?(source_file.filename, "_test.exs")
  end

  defp traverse({:def, meta, [{name, _, args}, body]} = ast, issues, issue_meta, max_lines)
       when is_list(args) do
    line_count = count_lines(body)

    if line_count > max_lines do
      {ast, [issue_for(issue_meta, meta[:line], name, line_count, max_lines) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse({:defp, meta, [{name, _, args}, body]} = ast, issues, issue_meta, max_lines)
       when is_list(args) do
    line_count = count_lines(body)

    if line_count > max_lines do
      {ast, [issue_for(issue_meta, meta[:line], name, line_count, max_lines) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta, _max_lines) do
    {ast, issues}
  end

  defp count_lines(ast) do
    ast
    |> Macro.to_string()
    |> String.split("\n")
    |> length()
  end

  defp issue_for(issue_meta, line_no, function_name, line_count, max_lines) do
    format_issue(
      issue_meta,
      message:
        "Function #{function_name}/N is #{line_count} lines (max: #{max_lines}). Consider refactoring.",
      trigger: to_string(function_name),
      line_no: line_no
    )
  end
end
