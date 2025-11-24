defmodule Credo.Check.Regression.MissingSpec do
  @moduledoc """
  Detects public functions without @spec typespec annotations.

  ## Rationale

  @spec annotations provide compile-time type checking and documentation.
  Public API functions should always have typespecs.

  ## Historical Context

  - Zero-warning policy includes missing typespecs
  - Quality score calculation factors in typespec coverage

  ## Example

      # Bad
      def my_public_function(arg) do  # ❌ Missing @spec
        process(arg)
      end

      # Good
      @spec my_public_function(String.t()) :: {:ok, term()} | {:error, term()}
      def my_public_function(arg) do  # ✅ Has @spec
        process(arg)
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    ignore_private: true,
    ignore_test_files: true
  ]

  use Credo.Check, category: :readability, base_priority: :normal

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    ignore_test = Params.get(params, :ignore_test_files, @default_params)

    if not (ignore_test and is_test_file?(source_file)) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, params))
    else
      []
    end
  end

  defp is_test_file?(source_file) do
    String.ends_with?(source_file.filename, "_test.exs")
  end

  defp traverse({:def, meta, [{name, _, args}, _body]} = ast, issues, issue_meta, params)
       when is_list(args) do
    ignore_private = Params.get(params, :ignore_private, @default_params)

    if not ignore_private or is_public_function?(name) do
      # Check if @spec exists before this def
      if not has_spec_above?(meta) do
        {ast, [issue_for(issue_meta, meta[:line], name) | issues]}
      else
        {ast, issues}
      end
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta, _params) do
    {ast, issues}
  end

  defp is_public_function?(name) do
    not String.starts_with?(Atom.to_string(name), "_")
  end

  defp has_spec_above?(meta) do
    # Simplified check - in real implementation would check AST structure
    Keyword.get(meta, :spec, false)
  end

  defp issue_for(issue_meta, line_no, function_name) do
    format_issue(
      issue_meta,
      message: "Public function #{function_name}/N is missing @spec typespec annotation",
      trigger: to_string(function_name),
      line_no: line_no
    )
  end
end
