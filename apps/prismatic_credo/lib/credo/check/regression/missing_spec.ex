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
      # Use stateful traversal to track @spec attributes
      # First pass: collect all @spec declarations
      specs = collect_specs(source_file)

      # Second pass: check function definitions
      check_functions(source_file, specs, issue_meta, params)
    else
      []
    end
  end

  defp is_test_file?(source_file) do
    String.ends_with?(source_file.filename, "_test.exs")
  end

  # Collect all @spec declarations
  defp collect_specs(source_file) do
    {_, specs} = Credo.Code.prewalk(source_file, MapSet.new(), fn ast, specs ->
      case ast do
        {:@, _meta, [{:spec, _, [{:"::", _, [{name, _, _args}, _return_type]}]}]} ->
          {ast, MapSet.put(specs, name)}

        _ ->
          {ast, specs}
      end
    end)

    specs
  end

  # Check function definitions for missing @spec
  defp check_functions(source_file, specs, issue_meta, params) do
    {_, issues} = Credo.Code.prewalk(source_file, [], fn ast, issues ->
      case ast do
        {:def, meta, [{name, _, args}, _body]} when is_list(args) ->
          ignore_private = Params.get(params, :ignore_private, @default_params)

          if (not ignore_private or is_public_function?(name)) and not has_spec_for_function?(specs, name) do
            issue = issue_for(issue_meta, meta[:line], name, length(args))
            {ast, [issue | issues]}
          else
            {ast, issues}
          end

        _ ->
          {ast, issues}
      end
    end)

    issues
  end

  defp is_public_function?(name) do
    not String.starts_with?(Atom.to_string(name), "_")
  end

  defp has_spec_for_function?(specs, name) do
    MapSet.member?(specs, name)
  end

  defp issue_for(issue_meta, line_no, function_name, arity) do
    format_issue(
      issue_meta,
      message: "Public function #{function_name}/#{arity} is missing @spec typespec annotation",
      trigger: to_string(function_name),
      line_no: line_no
    )
  end
end
