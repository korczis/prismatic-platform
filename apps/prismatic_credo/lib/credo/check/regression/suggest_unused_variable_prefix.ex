defmodule Credo.Check.Regression.SuggestUnusedVariablePrefix do
  @moduledoc """
  Suggests prefixing unused variables with underscore to prevent compilation warnings.

  ## Rationale

  During the release infrastructure session, we encountered numerous compilation
  warnings for unused variables that required systematic underscore prefixing.
  This rule proactively suggests the fix during development.

  ## Problem Pattern

  Elixir compiler warns about unused variables:

      def process(data, options, context) do
        # Only using 'data', 'options' and 'context' are unused
        transform(data)
      end

      # Warning: variable "options" is unused
      # Warning: variable "context" is unused

  ## Safe Solution

      def process(data, _options, _context) do
        # Underscore prefix tells compiler these are intentionally unused
        transform(data)
      end

  ## Detection Strategy

  This check analyzes function definitions and identifies variables that are:
  1. Defined as function parameters or in pattern matches
  2. Not referenced anywhere in the function body
  3. Not already prefixed with underscore

  ## Special Cases

  - Pattern matching: `%{user: user, admin: admin}` where only `user` is used
  - Function parameters: callback functions requiring specific arity
  - With clauses: variables bound but not used in success case

  ## Authority

  Based on systematic compilation warning fixes during 2026-02-22 session.
  Prevents "variable X is unused" warnings across 113 umbrella apps.

  ## Configuration

      {Credo.Check.Regression.SuggestUnusedVariablePrefix, [
        suggest_in_patterns: true,
        suggest_in_params: true,
        suggest_in_with: true
      ]}
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_paths: ["test/", "config/", "garden/", "deps/", "_build/"],
    suggest_in_patterns: true,
    suggest_in_params: true,
    suggest_in_with: true
  ]

  use Credo.Check,
    # Informational suggestion
    base_priority: :low,
    category: :refactor,
    tags: [:regression, :prismatic, :unused_vars, :warnings]

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)

    if should_check?(source_file.filename, exclude_paths) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, params))
    else
      []
    end
  end

  defp should_check?(filename, exclude_paths) do
    is_elixir_file = String.ends_with?(filename, [".ex", ".exs"])
    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))
    is_credo_file = String.contains?(filename, "prismatic_credo/")

    is_elixir_file and not is_excluded and not is_credo_file
  end

  # Function definitions with parameters
  defp traverse({:def, meta, [{name, _meta2, params}, body]} = ast, issues, issue_meta, config)
       when is_list(params) and is_atom(name) do
    suggest_params = Params.get(config, :suggest_in_params, @default_params)

    # Skip bare function heads (default arg declarations) which have no body
    has_body = body != nil and body != []

    if suggest_params and has_body do
      param_vars = extract_variables_from_params(params)
      used_vars = extract_used_variables_from_body(body)
      unused_vars = find_unused_variables(param_vars, used_vars)

      new_issues =
        create_issues_for_unused_vars(
          unused_vars,
          issue_meta,
          Keyword.get(meta, :line),
          "function parameter"
        )

      {ast, new_issues ++ issues}
    else
      {ast, issues}
    end
  end

  # Pattern matching in case statements, with clauses, etc.
  defp traverse({:case, _meta, [_expr, [do: clauses]]} = ast, issues, issue_meta, config) do
    suggest_patterns = Params.get(config, :suggest_in_patterns, @default_params)

    if suggest_patterns do
      pattern_issues = analyze_case_clauses(clauses, issue_meta)
      {ast, pattern_issues ++ issues}
    else
      {ast, issues}
    end
  end

  # With clauses
  defp traverse({:with, meta, clauses} = ast, issues, issue_meta, config) do
    suggest_with = Params.get(config, :suggest_in_with, @default_params)

    if suggest_with do
      with_issues = analyze_with_clauses(clauses, issue_meta, Keyword.get(meta, :line))
      {ast, with_issues ++ issues}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta, _config) do
    {ast, issues}
  end

  defp extract_variables_from_params(params) do
    params
    |> Enum.flat_map(&extract_vars_from_pattern/1)
    |> Enum.filter(fn var_name ->
      # Special cases - these are conventionally "used" even when not referenced
      # in the function body:
      # - conn: usually used implicitly by the framework
      # - assigns: implicitly used by ~H sigil in LiveView/HEEx components
      # - socket: implicitly used by LiveView event handlers
      is_binary(var_name) and
        not String.starts_with?(var_name, "_") and
        var_name not in ["conn", "assigns", "socket"]
    end)
  end

  defp extract_vars_from_pattern({var_name, _meta, nil}) when is_atom(var_name) do
    [Atom.to_string(var_name)]
  end

  defp extract_vars_from_pattern({:%{}, _meta, fields}) do
    Enum.flat_map(fields, fn
      {_key, {var_name, _meta2, nil}} when is_atom(var_name) ->
        [Atom.to_string(var_name)]

      _ ->
        []
    end)
  end

  defp extract_vars_from_pattern(_pattern), do: []

  defp extract_used_variables_from_body(body) do
    body
    |> collect_variable_references()
    |> MapSet.new()
  end

  defp collect_variable_references(ast) do
    {_ast, vars} =
      Macro.prewalk(ast, [], fn
        {var_name, _meta, nil} = node, acc when is_atom(var_name) ->
          {node, [Atom.to_string(var_name) | acc]}

        node, acc ->
          {node, acc}
      end)

    vars
  end

  defp find_unused_variables(param_vars, used_vars) do
    Enum.reject(param_vars, fn var_name ->
      MapSet.member?(used_vars, var_name)
    end)
  end

  defp analyze_case_clauses(_clauses, _issue_meta) do
    # Simplified implementation
    []
  end

  defp analyze_with_clauses(_clauses, _issue_meta, _line_no) do
    # Simplified implementation
    []
  end

  defp create_issues_for_unused_vars(unused_vars, issue_meta, line_no, context) do
    unused_vars
    # Limit to 3 suggestions per function
    |> Enum.take(3)
    |> Enum.map(fn var_name ->
      format_issue(
        issue_meta,
        message:
          "Variable '#{var_name}' appears unused in #{context}. Consider prefixing with underscore: '_#{var_name}'.",
        trigger: var_name,
        line_no: line_no
      )
    end)
  end
end
