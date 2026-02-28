defmodule Credo.Check.Regression.EtsWithoutNamedTable do
  @moduledoc """
  Detects :ets.new/2 calls without :named_table option.

  ## Rationale

  ETS tables without :named_table require storing table references,
  making hot code reloading more complex. Named tables are accessible
  by name and survive code reloads.

  ## Historical Context

  - Hot-swap infrastructure relies on named ETS tables for state persistence
  - Pattern from Prismatic.Agents.Memory hot-swap implementation

  ## Example

      # Bad
      def init(_) do
        table = :ets.new(:my_table, [:set, :protected])  # ❌ Not named
        {:ok, %{table: table}}
      end

      # Good
      def init(_) do
        :ets.new(:my_table, [:set, :protected, :named_table])  # ✅ Named table
        {:ok, %{}}
      end
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :warning, base_priority: :normal

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
  end

  defp traverse({{:., meta, [:ets, :new]}, _, [_name, options]} = ast, issues, issue_meta) do
    if not has_named_table_option?(options) do
      line_no =
        case meta do
          %{line: line} -> line
          meta when is_list(meta) -> Keyword.get(meta, :line)
          _ -> nil
        end

      {ast, [issue_for(issue_meta, line_no) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp has_named_table_option?(options) when is_list(options) do
    :named_table in options
  end

  defp has_named_table_option?(_), do: false

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: ":ets.new/2 should include :named_table option for hot-swap compatibility",
      trigger: ":ets.new",
      line_no: line_no
    )
  end
end
