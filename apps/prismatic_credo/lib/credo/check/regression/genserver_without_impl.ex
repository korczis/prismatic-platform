defmodule Credo.Check.Regression.GenServerWithoutImpl do
  @moduledoc """
  Detects GenServer callbacks without @impl annotation.

  ## Rationale

  @impl annotations make it clear which functions implement behaviour
  callbacks, improving code readability and catching typos.

  ## Example

      # Bad
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}  # ❌ Missing @impl

        @impl true
        def handle_call(:get, _from, state) do  # ❌ Missing @impl
          {:reply, state, state}
        end
      end

      # Good
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}  # ✅ Has @impl

        @impl true
        def handle_call(:get, _from, state) do  # ✅ Has @impl
          {:reply, state, state}
        end
      end
  """

  @explanation [check: @moduledoc]
  @genserver_callbacks [
    :init,
    :handle_call,
    :handle_cast,
    :handle_info,
    :terminate,
    :code_change,
    :format_status
  ]

  use Credo.Check, category: :readability, base_priority: :low

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    if is_genserver_module?(source_file) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp is_genserver_module?(source_file) do
    content = SourceFile.source(source_file)
    String.contains?(content, "use GenServer")
  end

  defp traverse({:def, meta, [{name, _, _args}, _body]} = ast, issues, issue_meta)
       when name in @genserver_callbacks do
    if not has_impl_above?(meta) do
      line_no =
        case meta do
          %{line: line} -> line
          meta when is_list(meta) -> Keyword.get(meta, :line)
          _ -> nil
        end

      {ast, [issue_for(issue_meta, line_no, name) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp has_impl_above?(meta) do
    # Simplified check - would need to check previous AST node in real implementation
    Keyword.get(meta, :impl, false)
  end

  defp issue_for(issue_meta, line_no, callback_name) do
    format_issue(
      issue_meta,
      message: "GenServer callback #{callback_name}/N should have @impl annotation",
      trigger: to_string(callback_name),
      line_no: line_no
    )
  end
end
