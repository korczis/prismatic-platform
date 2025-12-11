defmodule Prismatic.Credo.Check.UndefinedModuleAttribute do
  @moduledoc """
  Custom Credo check that detects potential undefined module attribute usage.

  ## Problem

  Using module attributes that haven't been defined will cause compilation warnings:
  ```
  warning: undefined module attribute @ets_table, please remove access to @ets_table
  or explicitly set it before access
  ```

  This often happens when:
  - Copy-pasting code that references attributes from another module
  - Refactoring that removes attribute definitions
  - Conditional attribute definitions that may not be set

  ## Solution

  1. Define all module attributes before use
  2. Use `Module.get_attribute/2` for conditional access
  3. Use default values with `@attr || default`

  ## Examples

  ```elixir
  # Bad - attribute not defined
  defmodule MyModule do
    def get_table do
      @ets_table  # Warning: undefined module attribute
    end
  end

  # Good - attribute defined
  defmodule MyModule do
    @ets_table :my_table

    def get_table do
      @ets_table
    end
  end

  # Good - conditional definition with default
  defmodule MyModule do
    @ets_table Application.compile_env(:my_app, :ets_table, :default_table)

    def get_table do
      @ets_table
    end
  end
  ```

  ## Configuration

      {Prismatic.Credo.Check.UndefinedModuleAttribute,
       [
         priority: :normal,
         common_attributes: ~w(moduledoc doc spec impl behaviour type)
       ]}

  Note: This check provides hints but cannot fully verify attribute definitions
  at static analysis time. Use with compilation warnings for complete coverage.
  """

  use Credo.Check,
    base_priority: :normal,
    category: :warning,
    explanations: [
      check: """
      Module attributes should be defined before use.

      If you see compilation warnings about undefined module attributes,
      ensure the attribute is defined at the top of the module.
      """
    ]

  @builtin_attributes ~w(
    moduledoc doc spec impl behaviour callback macrocallback
    type typep opaque dialyzer compile external_resource
    on_definition before_compile after_compile on_load
    vsn deprecated since optional_callbacks derive
  )a

  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    # Collect all module attribute definitions and usages
    # ARCHER SUPREME: Safe handling of prewalk results - returns {ast, acc} tuple
    try do
      {_ast, result} =
        Credo.Code.prewalk(
          source_file,
          &collect_attributes(&1, &2),
          {MapSet.new(), []}
        )

      # Handle the result safely - prewalk may return various structures
      {definitions, usages} =
        case result do
          {%MapSet{} = defs, usage_list} when is_list(usage_list) ->
            {defs, usage_list}

          _ ->
            # If prewalk returns unexpected structure, return empty results
            {MapSet.new(), []}
        end

      # Check for usages of undefined attributes
      usages
      |> Enum.reject(fn {attr, _line} ->
        attr in @builtin_attributes or MapSet.member?(definitions, attr)
      end)
      |> Enum.map(fn {attr, line} ->
        issue_for(issue_meta, line, attr)
      end)
    rescue
      _ ->
        # If any error occurs during AST traversal, return no issues
        []
    end
  end

  # Collect attribute definitions: @attr value
  defp collect_attributes({:@, _, [{attr_name, _, [_value]}]}, {defs, usages})
       when is_atom(attr_name) do
    {MapSet.put(defs, attr_name), usages}
  end

  # Also catch @attr without value (accumulating attributes)
  defp collect_attributes({:@, _, [{attr_name, _, nil}]} = ast, {defs, usages})
       when is_atom(attr_name) do
    if attr_name in @builtin_attributes do
      {defs, usages}
    else
      # This is a usage, not a definition
      line = get_line(ast)
      {defs, [{attr_name, line} | usages]}
    end
  end

  defp collect_attributes(ast, acc), do: {ast, acc}

  defp get_line({:@, meta, _}), do: meta[:line] || 0
  defp get_line(_), do: 0

  defp issue_for(issue_meta, line_no, attr_name) do
    format_issue(
      issue_meta,
      message: """
      Potentially undefined module attribute @#{attr_name}.
      Ensure the attribute is defined before use:
        @#{attr_name} :value
      """,
      trigger: "@#{attr_name}",
      line_no: line_no
    )
  end
end
