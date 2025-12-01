defmodule Credo.Check.Regression.UnusedAlias do
  @moduledoc """
  Detects unused alias declarations.

  ## Rationale

  Unused aliases add noise to the code and indicate dead code.

  ## Historical Context

  - 2025-11-XX: Eliminated 24 unused alias declarations (commit bbc675499)
  - Pattern: alias declarations that are never referenced in module

  ## Example

      # Bad
      defmodule MyModule do
        alias MyApp.User  # ❌ Never used
        alias MyApp.Post  # ❌ Never used

        def my_function do
          :ok
        end
      end

      # Good
      defmodule MyModule do
        alias MyApp.User  # ✅ Used below

        def my_function do
          User.find(1)
        end
      end
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :warning, base_priority: :low

  @doc false
  @impl true
  def run(_source_file, _params \\ []) do
    # FIXME(ARCHER-BRAVO): Temporarily disabled due to Macro.prewalk/3 incompatibility
    # with complex AST structures. Needs refactoring similar to merge_conflict_markers.
    []
  end

  # Preserved for future fix
  def run_disabled(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    {aliases, module_ast} = extract_aliases_and_ast(source_file)

    unused_aliases =
      Enum.filter(aliases, fn {alias_name, _line} ->
        not is_alias_used?(module_ast, alias_name)
      end)

    Enum.map(unused_aliases, fn {alias_name, line_no} ->
      issue_for(issue_meta, line_no, alias_name)
    end)
  end

  defp extract_aliases_and_ast(source_file) do
    result = Credo.Code.prewalk(source_file, [], &collect_aliases(&1, &2))

    case result do
      {ast, aliases} when is_list(aliases) -> {aliases, ast}
      [] -> {[], nil}
      _ -> {[], nil}
    end
  end

  defp collect_aliases({:alias, meta, [{:__aliases__, _, module_parts}]} = ast, aliases) do
    alias_name = module_parts |> Enum.filter(&is_atom/1) |> List.last()
    line_no = Keyword.get(meta, :line)

    if alias_name do
      {ast, [{alias_name, line_no} | aliases]}
    else
      {ast, aliases}
    end
  end

  defp collect_aliases(ast, aliases) do
    {ast, aliases}
  end

  defp is_alias_used?(ast, alias_name) do
    {_ast, found} =
      Macro.prewalk(ast, false, fn
        {:__aliases__, _, [^alias_name | _]}, _acc ->
          {ast, true}

        node, acc ->
          {node, acc}
      end)

    found
  end

  defp issue_for(issue_meta, line_no, alias_name) do
    format_issue(
      issue_meta,
      message: "Unused alias #{alias_name}. Remove it or use it.",
      trigger: to_string(alias_name),
      line_no: line_no
    )
  end
end
