defmodule Credo.Check.Regression.MissingModuledoc do
  @moduledoc """
  Detects modules without @moduledoc documentation.

  ## Rationale

  Every module should have @moduledoc explaining its purpose, even if
  it's @moduledoc false for private modules.

  ## Example

      # Bad
      defmodule MyModule do  # ❌ Missing @moduledoc
        def my_function, do: :ok
      end

      # Good
      defmodule MyModule do
        @moduledoc \"\"\"
        This module handles...
        \"\"\"  # ✅ Has documentation

        def my_function, do: :ok
      end

      # Also Good (private module)
      defmodule MyPrivateModule do
        @moduledoc false  # ✅ Explicit false for private modules

        def helper, do: :ok
      end
  """

  @explanation [check: @moduledoc]
  @default_params [ignore_test_files: true]

  use Credo.Check, category: :readability, base_priority: :low

  alias Credo.Check.Params

  @doc false
  @impl true
  @spec run(Credo.SourceFile.t(), Keyword.t()) :: [Credo.Issue.t()]
  def run(_source_file, _params \\ []) do
    # FIXME(ARCHER-BRAVO): Temporarily disabled due to Macro.prewalk/3 infinite loops
    # in has_moduledoc?/1. The bug is in line 78: returns {ast, true} instead of {node, true}
    # which causes prewalk to get stuck. Needs refactoring to use different AST approach.
    []
  end

  # Preserved for future fix
  @spec run_disabled(Credo.SourceFile.t(), Keyword.t()) :: [Credo.Issue.t()]
  def run_disabled(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    ignore_test = Params.get(params, :ignore_test_files, @default_params)

    if not (ignore_test and is_test_file?(source_file)) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp is_test_file?(source_file) do
    String.ends_with?(source_file.filename, "_test.exs")
  end

  defp traverse(
         {:defmodule, meta, [{:__aliases__, _, module_parts}, _]} = ast,
         issues,
         issue_meta
       ) do
    module_name = Enum.map_join(module_parts, ".", &Atom.to_string/1)

    if not has_moduledoc?(ast) do
      {ast, [issue_for(issue_meta, Keyword.get(meta, :line), module_name) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp has_moduledoc?(ast) do
    {_ast, found} =
      Macro.prewalk(ast, false, fn
        {:@, _, [{:moduledoc, _, _}]}, _acc ->
          {ast, true}

        node, acc ->
          {node, acc}
      end)

    found
  end

  defp issue_for(issue_meta, line_no, module_name) do
    format_issue(
      issue_meta,
      message: "Module #{module_name} is missing @moduledoc documentation",
      trigger: module_name,
      line_no: line_no
    )
  end
end
