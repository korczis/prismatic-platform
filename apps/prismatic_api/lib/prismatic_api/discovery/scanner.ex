defmodule PrismaticApi.Discovery.Scanner do
  @moduledoc """
  Scans all Prismatic facade modules at boot time using Elixir introspection.

  Uses `Code.fetch_docs/1`, `Code.Typespec.fetch_specs/1`, and
  `Module.__info__(:functions)` to discover public APIs and build
  endpoint definitions automatically.

  This is the core innovation of prismatic_api - zero-config API generation.

  ## Spec AST Format

  The Elixir typespec AST format is:
  - `{:type, line_info, :fun, [product, return]}` - function type
  - `{:type, line_info, :product, [param_types]}` - parameter list
  - `{:type, line_info, :atom, []}` - atom type
  - `{:type, line_info, :binary, []}` - string/binary type
  - `{:type, line_info, :integer, []}` - integer type
  - `{:type, line_info, :map, :any}` - map type
  - `{:type, line_info, :list, [elem_type]}` - list type
  - `{:type, line_info, :union, [types]}` - union type (a | b)
  - `{:user_type, line_info, :type_name, []}` - user-defined type
  - `{:atom, 0, :literal_atom}` - literal atom
  - `{:type, 0, :tuple, [types]}` - tuple type
  """

  alias PrismaticApi.Discovery.{EndpointDef, FunctionFilter, ModuleFilter}
  alias PrismaticApi.Types.Mapper

  # Types that indicate complex parameters requiring POST requests
  @complex_types [:map, :list, :tuple, :keyword]

  @doc """
  Scans all available Prismatic facade modules and returns endpoint definitions.
  """
  @spec scan_all() :: [EndpointDef.t()]
  def scan_all do
    discover_facade_modules()
    |> Enum.flat_map(&scan_module/1)
  end

  @doc """
  Discovers all loaded Prismatic facade modules (top-level only).
  """
  @spec discover_facade_modules() :: [module()]
  def discover_facade_modules do
    :code.all_loaded()
    |> Enum.map(fn {mod, _} -> mod end)
    |> Enum.filter(&facade_module?/1)
    |> Enum.filter(&ModuleFilter.allowed?/1)
    |> Enum.sort()
  end

  @doc """
  Scans a single module and returns endpoint definitions for its public functions.
  """
  @spec scan_module(module()) :: [EndpointDef.t()]
  def scan_module(module) do
    functions = module.__info__(:functions)
    specs = fetch_specs_safe(module)
    docs = fetch_docs_safe(module)

    for {fun, arity} <- functions,
        FunctionFilter.should_expose?(fun, arity, specs, docs),
        spec_ast = find_spec(specs, fun, arity) do
      build_endpoint_def(module, fun, arity, spec_ast, docs)
    end
  end

  @doc """
  Parses the @spec AST to extract parameter specifications.

  Returns a list of param_spec maps with name, type, type_schema, required, doc, and default.
  """
  @spec parse_param_specs(term(), String.t() | nil) :: [EndpointDef.param_spec()]
  def parse_param_specs(nil, _doc), do: []

  def parse_param_specs(spec_ast, doc) do
    param_types = extract_param_types(spec_ast)
    param_names = extract_param_names_from_doc(doc, length(param_types))

    param_types
    |> Enum.with_index()
    |> Enum.map(fn {type_ast, index} ->
      name = Enum.at(param_names, index, :"arg#{index}")

      %{
        name: name,
        type: extract_type_name(type_ast),
        type_schema: build_type_schema(type_ast),
        required: not optional_param?(type_ast, name),
        doc: extract_param_doc(doc, name),
        default: extract_default(type_ast, name)
      }
    end)
  end

  @doc """
  Detects if the function has an opts parameter (typically the last parameter
  that is a keyword list or has a default value).
  """
  @spec has_opts_param?(term()) :: boolean()
  def has_opts_param?(nil), do: false

  def has_opts_param?(spec_ast) do
    param_types = extract_param_types(spec_ast)

    case List.last(param_types) do
      nil ->
        false

      last_param ->
        type_name = extract_type_name(last_param)
        type_name in [:keyword, :opts, :options, :list] or is_opts_type?(last_param)
    end
  end

  @doc """
  Determines the appropriate HTTP method based on parameter characteristics.

  - GET: 0-2 simple parameters (atoms, strings, integers)
  - POST: 3+ parameters OR any complex parameter (maps, lists, keywords)
  """
  @spec determine_http_method([EndpointDef.param_spec()], boolean()) :: :get | :post
  def determine_http_method(param_specs, _has_opts) do
    # Filter out opts parameter for counting
    real_params = Enum.reject(param_specs, fn p -> p.name in [:opts, :options] end)

    cond do
      # If any parameter is complex, use POST
      Enum.any?(real_params, &complex_param?/1) ->
        :post

      # 3+ real parameters use POST
      length(real_params) >= 3 ->
        :post

      # 0-2 simple parameters with or without opts use GET
      true ->
        :get
    end
  end

  @doc """
  Extracts the return type specification from the spec AST.
  """
  @spec extract_return_spec(term()) :: term()
  def extract_return_spec(nil), do: nil

  def extract_return_spec({:type, _line, :fun, [_params, return_type]}) do
    return_type
  end

  def extract_return_spec(_), do: nil

  # Private functions

  defp facade_module?(module) do
    name = Atom.to_string(module)

    String.starts_with?(name, "Elixir.Prismatic") and
      not String.starts_with?(name, "Elixir.PrismaticApi") and
      top_level_module?(name)
  end

  defp top_level_module?(name) do
    name
    |> String.trim_leading("Elixir.")
    |> String.split(".")
    |> length() == 1
  end

  defp fetch_specs_safe(module) do
    case Code.Typespec.fetch_specs(module) do
      {:ok, specs} -> specs
      :error -> []
    end
  end

  defp fetch_docs_safe(module) do
    case Code.fetch_docs(module) do
      {:docs_v1, _anno, _lang, _format, _moduledoc, _meta, docs} -> docs
      {:error, _} -> []
    end
  end

  defp find_spec(specs, fun, arity) do
    case Enum.find(specs, fn {{f, a}, _} -> f == fun and a == arity end) do
      {_, [spec | _]} -> spec
      _ -> nil
    end
  end

  defp build_endpoint_def(module, fun, arity, spec_ast, docs) do
    app_name = module_to_app_name(module)
    action_name = Atom.to_string(fun)
    doc = extract_doc(docs, fun, arity)
    param_specs = parse_param_specs(spec_ast, doc)
    has_opts = has_opts_param?(spec_ast)
    http_method = determine_http_method(param_specs, has_opts)

    %EndpointDef{
      module: module,
      function: fun,
      arity: arity,
      app_name: app_name,
      action_name: action_name,
      http_method: http_method,
      doc: doc,
      spec_ast: spec_ast,
      param_specs: param_specs,
      return_spec: extract_return_spec(spec_ast),
      has_opts_param: has_opts
    }
  end

  defp module_to_app_name(module) do
    module
    |> Atom.to_string()
    |> String.trim_leading("Elixir.Prismatic")
    |> Macro.underscore()
    |> String.trim_leading("_")
    |> case do
      "" -> "core"
      name -> name
    end
  end

  defp extract_doc(docs, fun, arity) do
    case Enum.find(docs, fn
           {{:function, f, a}, _anno, _sig, _doc, _meta} -> f == fun and a == arity
           _ -> false
         end) do
      {_, _, _, %{"en" => doc}, _} -> doc
      _ -> nil
    end
  end

  # Extract parameter types from the spec AST
  defp extract_param_types({:type, _line, :fun, [{:type, _, :product, params}, _return]}) do
    params
  end

  defp extract_param_types({:type, _line, :fun, [single_param, _return]})
       when not is_tuple(single_param) or elem(single_param, 0) != :type or
              (is_tuple(single_param) and elem(single_param, 2) != :product) do
    [single_param]
  end

  defp extract_param_types(_), do: []

  # Extract type name from type AST
  defp extract_type_name({:type, _line, type_name, _args}) when is_atom(type_name) do
    type_name
  end

  defp extract_type_name({:user_type, _line, type_name, _args}) when is_atom(type_name) do
    type_name
  end

  defp extract_type_name({:atom, _, atom_value}) when is_atom(atom_value) do
    atom_value
  end

  defp extract_type_name({:remote_type, _line, [{:atom, _, module}, {:atom, _, type}, _args]}) do
    :"#{module}.#{type}"
  end

  defp extract_type_name(_), do: :unknown

  # Build type schema from type AST - delegates to Types.Mapper for consistency
  # and to leverage the ETS cache for repeated type resolution
  defp build_type_schema(type_ast) do
    Mapper.resolve_type(type_ast)
  end

  # Extract parameter names from function signature in docs
  defp extract_param_names_from_doc(nil, count) do
    Enum.map(0..(count - 1), fn i -> :"arg#{i}" end)
  end

  defp extract_param_names_from_doc(doc, count) when is_binary(doc) do
    # Look for parameter descriptions in the doc
    # Format: "* `param_name` - description" or "- `param_name` - description"
    param_pattern = ~r/[*-]\s*`(\w+)`\s*-/

    found_names =
      Regex.scan(param_pattern, doc)
      # Parameter names from module docs are trusted, bounded content
      # Use to_existing_atom for memory safety (avoid atom table exhaustion)
      |> Enum.map(fn [_, name] ->
        try do
          String.to_existing_atom(name)
        rescue
          ArgumentError -> :"param_#{name}"
        end
      end)
      |> Enum.take(count)

    # Pad with generic names if not enough found
    if length(found_names) < count do
      found_names ++ Enum.map(length(found_names)..(count - 1), fn i -> :"arg#{i}" end)
    else
      found_names
    end
  end

  # Extract documentation for a specific parameter
  defp extract_param_doc(nil, _name), do: nil

  defp extract_param_doc(doc, name) when is_binary(doc) do
    name_str = Atom.to_string(name)
    # Look for "* `param_name` - description" or similar patterns
    pattern = ~r/[*-]\s*`#{Regex.escape(name_str)}`\s*-\s*([^\n]+)/

    case Regex.run(pattern, doc) do
      [_, description] -> String.trim(description)
      _ -> nil
    end
  end

  # Determine if a parameter is optional (has default value or is opts)
  defp optional_param?(_type_ast, name) when name in [:opts, :options], do: true
  defp optional_param?(_type_ast, _name), do: false

  # Extract default value (not available from spec AST, would need defaults from docs metadata)
  defp extract_default(_type_ast, name) when name in [:opts, :options], do: []
  defp extract_default(_type_ast, _name), do: nil

  # Check if parameter is complex (requiring POST)
  defp complex_param?(%{type: type}) when type in @complex_types, do: true
  defp complex_param?(%{type_schema: %{type: :object}}), do: true
  defp complex_param?(%{type_schema: %{type: :array}}), do: true
  defp complex_param?(_), do: false

  # Check if the type AST represents an opts/keyword type
  defp is_opts_type?({:user_type, _line, name, []}) when name in [:opts, :options, :keyword] do
    true
  end

  defp is_opts_type?({:type, _line, :keyword, _}), do: true
  defp is_opts_type?({:type, _line, :list, [{:type, _, :tuple, _}]}), do: true
  defp is_opts_type?(_), do: false
end
