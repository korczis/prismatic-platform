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
    try do
      specs = Credo.Code.prewalk(source_file, &collect_spec_from_ast/2, MapSet.new())
      specs
    rescue
      e ->
        # Log error but don't crash - return empty set
        require Logger
        Logger.warning("Failed to collect specs from #{source_file.filename}: #{inspect(e)}")
        MapSet.new()
    end
  end

  # Pattern match @spec declarations and extract function names
  defp collect_spec_from_ast(ast, specs) do
    case ast do
      # Standard @spec: @spec foo(arg) :: return_type
      {:@, _, [{:spec, _, [{:"::", _, [{name, _, _args}, _return_type]}]}]} when is_atom(name) ->
        {ast, MapSet.put(specs, name)}

      # @spec with when: @spec foo(x) :: ret when x: type
      {:@, _, [{:spec, _, [{:when, _, [{:"::", _, [{name, _, _args}, _return_type]}, _guards]}]}]}
      when is_atom(name) ->
        {ast, MapSet.put(specs, name)}

      # @callback declarations (also define contracts)
      {:@, _, [{:callback, _, [{:"::", _, [{name, _, _args}, _return_type]}]}]} when is_atom(name) ->
        {ast, MapSet.put(specs, name)}

      {:@, _,
       [{:callback, _, [{:when, _, [{:"::", _, [{name, _, _args}, _return_type]}, _guards]}]}]}
      when is_atom(name) ->
        {ast, MapSet.put(specs, name)}

      # Generic @spec with complex AST - try to extract name safely
      {:@, _, [{:spec, _, spec_content}]} ->
        names = safe_extract_names(spec_content)
        {ast, Enum.reduce(names, specs, &MapSet.put(&2, &1))}

      # Generic @callback with complex AST
      {:@, _, [{:callback, _, callback_content}]} ->
        names = safe_extract_names(callback_content)
        {ast, Enum.reduce(names, specs, &MapSet.put(&2, &1))}

      # Catch-all - don't fail on unexpected structures
      _ ->
        {ast, specs}
    end
  end

  # Safely extract function names from complex spec/callback AST
  defp safe_extract_names(content) when is_list(content) do
    Enum.flat_map(content, &safe_extract_names/1)
  end

  defp safe_extract_names({:"::", _, [{name, _, _}, _]}) when is_atom(name), do: [name]

  defp safe_extract_names({:when, _, [{:"::", _, [{name, _, _}, _]}, _]}) when is_atom(name),
    do: [name]

  defp safe_extract_names({name, _, _}) when is_atom(name), do: [name]
  defp safe_extract_names(_), do: []

  # Check function definitions for missing @spec
  defp check_functions(source_file, specs, issue_meta, params) do
    ignore_private = Params.get(params, :ignore_private, @default_params)

    issues =
      Credo.Code.prewalk(
        source_file,
        fn ast, issues ->
          case ast do
            {:def, meta, [{name, _, args}, _body]} when is_list(args) ->
              if (not ignore_private or is_public_function?(name)) and
                   not has_spec_for_function?(specs, name) do
                issue = issue_for(issue_meta, Keyword.get(meta, :line), name, length(args))
                {ast, [issue | issues]}
              else
                {ast, issues}
              end

            _ ->
              {ast, issues}
          end
        end,
        []
      )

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
