defmodule PrismaticApi.Types.Mapper do
  @moduledoc """
  Maps Elixir @spec type AST to OpenAPI JSON Schema.

  This module is the core of the auto-introspecting API - it converts
  Elixir typespec AST nodes (from Code.Typespec.fetch_specs/1) into
  OpenAPI 3.0 JSON Schema definitions.

  ## Type AST Patterns

  Elixir typespec AST uses the following general structure:
  - `{:type, line, type_name, args}` for built-in types
  - `{:remote_type, line, [module, type, args]}` for remote types like String.t()
  - `{:user_type, line, name, args}` for user-defined types
  - `{:ann_type, line, [name, type]}` for annotated types (named params)
  - `{:op, line, op, args}` for type operations like union (|)

  ## Type Mapping Table

  | Elixir Type | OpenAPI Type | Notes |
  |-------------|-------------|-------|
  | `integer()` | `{type: :integer}` | |
  | `float()` | `{type: :number}` | |
  | `String.t()` / `binary()` | `{type: :string}` | |
  | `boolean()` | `{type: :boolean}` | |
  | `atom()` | `{type: :string}` | With format: "atom" |
  | `map()` | `{type: :object}` | additionalProperties |
  | `list(t)` | `{type: :array, items: t}` | |
  | `keyword()` | `{type: :object}` | |
  | `{:ok, t} | {:error, _}` | unwrap to `t` | errors -> error responses |
  | `DateTime.t()` | `{type: :string, format: "date-time"}` | |
  | `pid()` | SKIP function | |
  | `term()` | `{type: :object}` | fallback |
  | Union `a | b` | `{oneOf: [a, b]}` | |

  ## OpenAPI Schema Output

  All functions return maps compatible with OpenAPI 3.0 Schema Object:

      %{
        type: :string | :integer | :number | :boolean | :object | :array,
        format: "date-time" | "float" | ... (optional),
        items: schema (for arrays),
        properties: %{} (for objects),
        oneOf: [schemas] (for unions),
        additionalProperties: true | false (for maps)
      }
  """

  alias OpenApiSpex.Schema
  alias PrismaticApi.Types.TypeCache

  # ============================================================================
  # Public API - Simple Map-based Resolution
  # ============================================================================

  @doc """
  Resolves an Elixir typespec AST to an OpenAPI schema map.

  Uses the TypeCache to avoid re-resolving the same types repeatedly.
  Returns a plain map (not OpenApiSpex.Schema struct) for flexibility.

  ## Examples

      iex> PrismaticApi.Types.Mapper.resolve_type({:type, 0, :integer, []})
      %{type: :integer}

      iex> PrismaticApi.Types.Mapper.resolve_type({:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]})
      %{type: :string}
  """
  @spec resolve_type(term()) :: map()
  def resolve_type(ast) do
    cache_key = {:type_map, ast}

    case TypeCache.get(cache_key) do
      {:ok, schema} ->
        schema

      :miss ->
        schema = do_resolve_type(ast)
        TypeCache.put(cache_key, schema)
        schema
    end
  end

  @doc """
  Extracts parameter specifications from a function spec AST.

  Returns a list of param specs with name, type schema, and metadata.

  ## Examples

      # For @spec my_fun(String.t(), integer()) :: map()
      params = parse_params(spec_ast)
      # => [%{name: :arg1, type_schema: %{type: :string}}, ...]
  """
  @spec parse_params(term()) :: [map()]
  def parse_params(nil), do: []

  def parse_params({:type, _, :fun, [{:type, _, :product, params}, _return]}) do
    params
    |> Enum.with_index()
    |> Enum.map(fn {param_ast, idx} ->
      {name, type_ast} = extract_param_name_and_type(param_ast, idx)

      %{
        name: name,
        type_schema: resolve_type(type_ast),
        required: not optional_type?(type_ast),
        default: nil
      }
    end)
  end

  def parse_params({:type, _, :fun, [{:type, _, :product, []}, _return]}), do: []
  def parse_params({:type, _, :fun, [_single_param, _return]}), do: []
  def parse_params({:type, _, :bounded_fun, [fun_spec, _constraints]}), do: parse_params(fun_spec)
  def parse_params(_), do: []

  @doc """
  Extracts the return type schema from a function spec AST.

  Unwraps {:ok, T} | {:error, _} patterns to just T for the success response.
  """
  @spec parse_return_type(term()) :: map()
  def parse_return_type(nil), do: %{type: :object}

  def parse_return_type({:type, _, :fun, [_params, return_type]}) do
    resolve_return_type(return_type)
  end

  def parse_return_type({:type, _, :bounded_fun, [fun_spec, _constraints]}) do
    parse_return_type(fun_spec)
  end

  def parse_return_type(_), do: %{type: :object}

  @doc """
  Checks if the spec represents an opts/keyword parameter (typically last param).
  """
  @spec has_opts_param?(term()) :: boolean()
  def has_opts_param?(nil), do: false

  def has_opts_param?({:type, _, :fun, [{:type, _, :product, params}, _return]})
      when is_list(params) and params != [] do
    case List.last(params) do
      {:type, _, :list, [{:type, _, :tuple, [{:type, _, :atom, []}, _]}]} -> true
      {:remote_type, _, [{:atom, _, Keyword}, {:atom, _, :t}, _]} -> true
      {:type, _, :keyword, _} -> true
      {:ann_type, _, [_name, type]} -> has_opts_param_type?(type)
      _ -> false
    end
  end

  def has_opts_param?(_), do: false

  # ============================================================================
  # Type Resolution - Core Pattern Matching (Map-based)
  # ============================================================================

  # Basic types
  defp do_resolve_type({:type, _, :integer, []}), do: %{type: :integer}
  defp do_resolve_type({:type, _, :non_neg_integer, []}), do: %{type: :integer, minimum: 0}
  defp do_resolve_type({:type, _, :pos_integer, []}), do: %{type: :integer, minimum: 1}
  defp do_resolve_type({:type, _, :neg_integer, []}), do: %{type: :integer, maximum: -1}
  defp do_resolve_type({:type, _, :float, []}), do: %{type: :number, format: "float"}
  defp do_resolve_type({:type, _, :number, []}), do: %{type: :number}
  defp do_resolve_type({:type, _, :boolean, []}), do: %{type: :boolean}
  defp do_resolve_type({:type, _, :atom, []}), do: %{type: :string, format: "atom"}
  defp do_resolve_type({:type, _, :binary, []}), do: %{type: :string}
  defp do_resolve_type({:type, _, :bitstring, []}), do: %{type: :string, format: "binary"}
  defp do_resolve_type({:type, _, :iodata, []}), do: %{type: :string}
  defp do_resolve_type({:type, _, :iolist, []}), do: %{type: :string}
  defp do_resolve_type({:type, _, :charlist, []}), do: %{type: :string}
  defp do_resolve_type({:type, _, :string, []}), do: %{type: :string}
  defp do_resolve_type({:type, _, :any, []}), do: %{type: :object, additionalProperties: true}
  defp do_resolve_type({:type, _, :term, []}), do: %{type: :object, additionalProperties: true}
  defp do_resolve_type({:type, _, :no_return, []}), do: %{type: :object}
  defp do_resolve_type({:type, _, :none, []}), do: %{type: :object}
  defp do_resolve_type({:type, _, nil, []}), do: %{type: :null}

  # Pid - should be skipped but if we get here, mark it
  defp do_resolve_type({:type, _, :pid, []}),
    do: %{type: :string, format: "pid", x_skip_api: true}

  defp do_resolve_type({:type, _, :port, []}),
    do: %{type: :string, format: "port", x_skip_api: true}

  defp do_resolve_type({:type, _, :reference, []}),
    do: %{type: :string, format: "reference", x_skip_api: true}

  # Map types
  defp do_resolve_type({:type, _, :map, :any}), do: %{type: :object, additionalProperties: true}
  defp do_resolve_type({:type, _, :map, []}), do: %{type: :object, additionalProperties: true}

  defp do_resolve_type({:type, _, :map, fields}) when is_list(fields) do
    properties = resolve_map_fields(fields)
    required_fields = extract_required_fields(fields)

    schema = %{type: :object, properties: properties}

    if required_fields != [] do
      Map.put(schema, :required, required_fields)
    else
      schema
    end
  end

  # List types
  defp do_resolve_type({:type, _, :list, []}), do: %{type: :array, items: %{type: :object}}

  defp do_resolve_type({:type, _, :list, [item_type]}),
    do: %{type: :array, items: resolve_type(item_type)}

  defp do_resolve_type({:type, _, :nonempty_list, [item_type]}),
    do: %{type: :array, items: resolve_type(item_type), minItems: 1}

  defp do_resolve_type({:type, _, :maybe_improper_list, _}), do: %{type: :array}

  # Keyword list (list of tuples with atom keys)
  defp do_resolve_type(
         {:type, _, :list, [{:type, _, :tuple, [{:type, _, :atom, []}, value_type]}]}
       ) do
    %{type: :object, additionalProperties: resolve_type(value_type)}
  end

  # Keyword types
  defp do_resolve_type({:type, _, :keyword, []}), do: %{type: :object, additionalProperties: true}

  defp do_resolve_type({:type, _, :keyword, [value_type]}),
    do: %{type: :object, additionalProperties: resolve_type(value_type)}

  # Tuple types
  defp do_resolve_type({:type, _, :tuple, :any}), do: %{type: :array}
  defp do_resolve_type({:type, _, :tuple, []}), do: %{type: :array, items: []}

  defp do_resolve_type({:type, _, :tuple, items}) when is_list(items) do
    %{
      type: :array,
      items: Enum.map(items, &resolve_type/1),
      minItems: length(items),
      maxItems: length(items)
    }
  end

  # Union types (a | b)
  defp do_resolve_type({:type, _, :union, types}) when is_list(types) do
    resolve_union(types)
  end

  # Range type with specific bounds
  defp do_resolve_type({:type, _, :range, [{:integer, _, min}, {:integer, _, max}]}) do
    %{type: :integer, minimum: min, maximum: max}
  end

  # Range type (generic)
  defp do_resolve_type({:type, _, :range, _}) do
    %{type: :object, properties: %{first: %{type: :integer}, last: %{type: :integer}}}
  end

  # Remote types (Module.type())
  defp do_resolve_type({:remote_type, _, [{:atom, _, module}, {:atom, _, type_name}, args]}) do
    resolve_remote_type(module, type_name, args)
  end

  # User-defined types
  defp do_resolve_type({:user_type, _, _name, _args}) do
    %{type: :object, additionalProperties: true}
  end

  # Annotated types (named parameters)
  defp do_resolve_type({:ann_type, _, [_name, type]}) do
    resolve_type(type)
  end

  # Paren types
  defp do_resolve_type({:paren_type, _, [type]}) do
    resolve_type(type)
  end

  # Literal atoms (for atom enums)
  defp do_resolve_type({:atom, _, nil}), do: %{type: :null}

  defp do_resolve_type({:atom, _, value}) when is_atom(value) do
    %{type: :string, enum: [Atom.to_string(value)]}
  end

  # Literal integers (for specific integer values)
  defp do_resolve_type({:integer, _, value}) when is_integer(value) do
    %{type: :integer, enum: [value]}
  end

  # Function types (cannot be serialized)
  defp do_resolve_type({:type, _, :fun, _}), do: %{type: :object, x_skip_api: true}

  # Bounded fun (specs with when clauses)
  defp do_resolve_type({:type, _, :bounded_fun, [fun, _constraints]}) do
    resolve_type(fun)
  end

  # Product type (parameter list) - treat as array
  defp do_resolve_type({:type, _, :product, types}) when is_list(types) do
    %{type: :array, items: Enum.map(types, &resolve_type/1)}
  end

  # Variable type (type parameter like T)
  defp do_resolve_type({:var, _, _name}) do
    %{type: :object, additionalProperties: true}
  end

  # Fallback for unrecognized patterns
  defp do_resolve_type(_other) do
    %{type: :object, additionalProperties: true}
  end

  # ============================================================================
  # Remote Type Resolution
  # ============================================================================

  defp resolve_remote_type(String, :t, []), do: %{type: :string}
  defp resolve_remote_type(String, :t, _), do: %{type: :string}
  defp resolve_remote_type(String, :grapheme, _), do: %{type: :string}
  defp resolve_remote_type(String, :codepoint, _), do: %{type: :string}

  defp resolve_remote_type(DateTime, :t, []), do: %{type: :string, format: "date-time"}
  defp resolve_remote_type(Date, :t, []), do: %{type: :string, format: "date"}
  defp resolve_remote_type(Time, :t, []), do: %{type: :string, format: "time"}
  defp resolve_remote_type(NaiveDateTime, :t, []), do: %{type: :string, format: "date-time"}
  defp resolve_remote_type(URI, :t, []), do: %{type: :string, format: "uri"}

  defp resolve_remote_type(Keyword, :t, []), do: %{type: :object, additionalProperties: true}

  defp resolve_remote_type(Keyword, :t, [value_type]),
    do: %{type: :object, additionalProperties: resolve_type(value_type)}

  defp resolve_remote_type(MapSet, :t, []), do: %{type: :array, uniqueItems: true}

  defp resolve_remote_type(MapSet, :t, [item_type]),
    do: %{type: :array, items: resolve_type(item_type), uniqueItems: true}

  defp resolve_remote_type(Range, :t, []),
    do: %{type: :object, properties: %{first: %{type: :integer}, last: %{type: :integer}}}

  defp resolve_remote_type(Regex, :t, []), do: %{type: :string, format: "regex"}

  defp resolve_remote_type(Access, :key, []), do: %{type: :string}
  defp resolve_remote_type(Access, :t, []), do: %{type: :object}

  defp resolve_remote_type(Enumerable, :t, []), do: %{type: :array}
  defp resolve_remote_type(Collectable, :t, []), do: %{type: :array}
  defp resolve_remote_type(Stream, :t, []), do: %{type: :array}

  defp resolve_remote_type(Ecto.UUID, :t, []), do: %{type: :string, format: "uuid"}

  defp resolve_remote_type(GenServer, :server, []),
    do: %{type: :string, format: "pid", x_skip_api: true}

  defp resolve_remote_type(GenServer, :from, []), do: %{type: :object, x_skip_api: true}
  defp resolve_remote_type(GenServer, :on_start, []), do: %{type: :object}

  defp resolve_remote_type(Supervisor, :child_spec, []), do: %{type: :object}

  defp resolve_remote_type(Task, :t, []), do: %{type: :object, x_skip_api: true}

  # Erlang pid type
  defp resolve_remote_type(:erlang, :pid, []),
    do: %{type: :string, format: "pid", x_skip_api: true}

  # Struct types - resolve to object with struct name reference
  defp resolve_remote_type(module, :t, []) when is_atom(module) do
    module_name = module |> Module.split() |> Enum.join(".")
    %{type: :object, x_struct: module_name, additionalProperties: true}
  end

  # Generic fallback for remote types
  defp resolve_remote_type(_module, _type, _args) do
    %{type: :object, additionalProperties: true}
  end

  # ============================================================================
  # Union Type Resolution
  # ============================================================================

  defp resolve_union(types) do
    case classify_union(types) do
      {:ok_error, ok_type, _error_type} ->
        # For {:ok, T} | {:error, _}, expose just T (errors become HTTP errors)
        resolve_type(ok_type)

      {:nullable, inner_type} ->
        # For T | nil, add nullable: true
        schema = resolve_type(inner_type)
        Map.put(schema, :nullable, true)

      {:ok_bare, inner_type} ->
        # For {:ok, T} | :ok | :error etc.
        resolve_type(inner_type)

      {:enum, values} ->
        # All literal atoms - return as enum
        %{type: :string, enum: values}

      {:simple_union, resolved_types} when is_list(resolved_types) ->
        # Regular union - use oneOf
        %{oneOf: resolved_types}

      {:simple_union, single} ->
        single
    end
  end

  defp classify_union(types) do
    # Look for {:ok, T} | {:error, _} pattern
    ok_tuple = Enum.find(types, &ok_tuple?/1)
    error_tuple = Enum.find(types, &error_tuple?/1)

    cond do
      ok_tuple != nil and error_tuple != nil ->
        ok_type = extract_ok_type(ok_tuple)
        error_type = extract_error_type(error_tuple)
        {:ok_error, ok_type, error_type}

      ok_tuple != nil ->
        ok_type = extract_ok_type(ok_tuple)
        {:ok_bare, ok_type}

      is_nullable_union?(types) ->
        non_nil = Enum.reject(types, &nil_type?/1)
        {:nullable, hd(non_nil)}

      Enum.all?(types, &is_literal_atom?/1) ->
        values = Enum.map(types, fn {:atom, _, v} -> Atom.to_string(v) end)
        {:enum, values}

      true ->
        resolved = types |> Enum.map(&resolve_type/1) |> Enum.uniq()

        # Simplify if all resolve to same schema
        if length(resolved) == 1 do
          {:simple_union, hd(resolved)}
        else
          {:simple_union, resolved}
        end
    end
  end

  defp ok_tuple?({:type, _, :tuple, [{:atom, _, :ok} | _]}), do: true
  defp ok_tuple?(_), do: false

  defp error_tuple?({:type, _, :tuple, [{:atom, _, :error} | _]}), do: true
  defp error_tuple?(_), do: false

  defp nil_type?({:atom, _, nil}), do: true
  defp nil_type?({:type, _, nil, []}), do: true
  defp nil_type?(_), do: false

  defp is_nullable_union?(types) do
    has_nil = Enum.any?(types, &nil_type?/1)
    non_nil_count = Enum.count(types, &(not nil_type?(&1)))
    has_nil and non_nil_count == 1
  end

  defp is_literal_atom?({:atom, _, _}), do: true
  defp is_literal_atom?(_), do: false

  defp extract_ok_type({:type, _, :tuple, [{:atom, _, :ok}, inner_type]}), do: inner_type
  defp extract_ok_type({:type, _, :tuple, [{:atom, _, :ok}]}), do: {:atom, 0, :ok}
  defp extract_ok_type(_), do: {:type, 0, :any, []}

  defp extract_error_type({:type, _, :tuple, [{:atom, _, :error}, inner_type]}), do: inner_type
  defp extract_error_type({:type, _, :tuple, [{:atom, _, :error}]}), do: {:atom, 0, :error}
  defp extract_error_type(_), do: {:type, 0, :any, []}

  # ============================================================================
  # Map Field Resolution
  # ============================================================================

  defp resolve_map_fields(fields) do
    fields
    |> Enum.filter(&map_field?/1)
    |> Enum.reduce(%{}, fn field, acc ->
      case extract_map_field(field) do
        {key, value_type} when is_atom(key) ->
          Map.put(acc, Atom.to_string(key), resolve_type(value_type))

        _ ->
          acc
      end
    end)
  end

  defp map_field?({:type, _, :map_field_exact, _}), do: true
  defp map_field?({:type, _, :map_field_assoc, _}), do: true
  defp map_field?(_), do: false

  defp extract_map_field({:type, _, :map_field_exact, [{:atom, _, key}, value_type]}),
    do: {key, value_type}

  defp extract_map_field({:type, _, :map_field_assoc, [{:atom, _, key}, value_type]}),
    do: {key, value_type}

  defp extract_map_field(_), do: nil

  defp extract_required_fields(fields) do
    fields
    |> Enum.filter(fn
      {:type, _, :map_field_exact, [{:atom, _, _key}, _value]} -> true
      _ -> false
    end)
    |> Enum.map(fn {:type, _, :map_field_exact, [{:atom, _, key}, _]} -> Atom.to_string(key) end)
  end

  # ============================================================================
  # Return Type Resolution
  # ============================================================================

  defp resolve_return_type({:type, _, :union, types}) do
    case classify_union(types) do
      {:ok_error, ok_type, _error_type} ->
        resolve_type(ok_type)

      {:ok_bare, inner_type} ->
        resolve_type(inner_type)

      {:nullable, inner_type} ->
        schema = resolve_type(inner_type)
        Map.put(schema, :nullable, true)

      {:enum, values} ->
        %{type: :string, enum: values}

      {:simple_union, resolved} when is_list(resolved) ->
        %{oneOf: resolved}

      {:simple_union, single} ->
        single
    end
  end

  defp resolve_return_type(type), do: resolve_type(type)

  # ============================================================================
  # Helpers
  # ============================================================================

  defp extract_param_name_and_type({:ann_type, _, [{:var, _, name}, type]}, _idx) do
    {name, type}
  end

  defp extract_param_name_and_type(type, idx) do
    {:"arg#{idx}", type}
  end

  defp optional_type?({:type, _, :union, types}) do
    Enum.any?(types, &nil_type?/1)
  end

  defp optional_type?({:atom, _, nil}), do: true
  defp optional_type?(_), do: false

  defp has_opts_param_type?({:type, _, :list, [{:type, _, :tuple, [{:type, _, :atom, []}, _]}]}),
    do: true

  defp has_opts_param_type?({:remote_type, _, [{:atom, _, Keyword}, {:atom, _, :t}, _]}), do: true
  defp has_opts_param_type?({:type, _, :keyword, _}), do: true
  defp has_opts_param_type?(_), do: false

  # ============================================================================
  # Legacy OpenApiSpex.Schema API (for backwards compatibility)
  # ============================================================================

  @doc """
  Converts an Elixir typespec AST to an OpenAPI Schema.

  Returns `{:ok, %OpenApiSpex.Schema{}}` or `{:error, reason}`.
  """
  @spec to_schema(term()) :: {:ok, Schema.t()} | {:error, term()}
  def to_schema(type_ast) do
    cache_key = {:schema, type_ast}

    case TypeCache.get(cache_key) do
      {:ok, cached} ->
        {:ok, cached}

      :miss ->
        schema = convert_type(type_ast)
        TypeCache.put(cache_key, schema)
        {:ok, schema}
    end
  rescue
    e in [RuntimeError, ArgumentError] -> {:error, Exception.message(e)}
  end

  @doc """
  Converts an Elixir typespec AST to an OpenAPI Schema, with fallback to generic object.
  """
  @spec to_schema!(term()) :: Schema.t()
  def to_schema!(type_ast) do
    case to_schema(type_ast) do
      {:ok, schema} -> schema
      {:error, _} -> %Schema{type: :object, additionalProperties: true}
    end
  end

  @doc """
  Checks if a type AST contains a pid type (functions with pid params should be skipped).
  """
  @spec contains_pid?(term()) :: boolean()
  def contains_pid?(nil), do: false

  def contains_pid?({:type, _, :pid, _}), do: true

  def contains_pid?({:remote_type, _, [{:atom, _, :erlang}, {:atom, _, :pid}, _]}), do: true

  def contains_pid?({:type, _, :union, types}) do
    Enum.any?(types, &contains_pid?/1)
  end

  def contains_pid?({:type, _, :list, [type]}), do: contains_pid?(type)

  def contains_pid?({:type, _, :tuple, types}), do: Enum.any?(types, &contains_pid?/1)

  def contains_pid?({:type, _, :map, fields}) do
    Enum.any?(fields, fn
      {:type, _, :map_field_assoc, [_key, value]} -> contains_pid?(value)
      {:type, _, :map_field_exact, [_key, value]} -> contains_pid?(value)
      _ -> false
    end)
  end

  def contains_pid?({:type, _, _name, args}) when is_list(args) do
    Enum.any?(args, &contains_pid?/1)
  end

  def contains_pid?(_), do: false

  @doc """
  Extracts the success type from `{:ok, t} | {:error, _}` patterns.
  """
  @spec unwrap_ok_error(term()) :: term()
  def unwrap_ok_error({:type, _, :union, types}) do
    case find_ok_tuple(types) do
      {:ok, success_type} -> success_type
      :not_found -> {:type, 0, :union, types}
    end
  end

  def unwrap_ok_error(type), do: type

  # Private conversion functions

  defp convert_type(nil) do
    %Schema{type: :object, additionalProperties: true}
  end

  # Basic types
  defp convert_type({:type, _, :integer, _}) do
    %Schema{type: :integer}
  end

  defp convert_type({:type, _, :pos_integer, _}) do
    %Schema{type: :integer, minimum: 1}
  end

  defp convert_type({:type, _, :neg_integer, _}) do
    %Schema{type: :integer, maximum: -1}
  end

  defp convert_type({:type, _, :non_neg_integer, _}) do
    %Schema{type: :integer, minimum: 0}
  end

  defp convert_type({:type, _, :float, _}) do
    %Schema{type: :number, format: "float"}
  end

  defp convert_type({:type, _, :number, _}) do
    %Schema{type: :number}
  end

  defp convert_type({:type, _, :boolean, _}) do
    %Schema{type: :boolean}
  end

  defp convert_type({:type, _, :atom, _}) do
    %Schema{type: :string, format: "atom"}
  end

  defp convert_type({:type, _, :binary, _}) do
    %Schema{type: :string}
  end

  defp convert_type({:type, _, :bitstring, _}) do
    %Schema{type: :string, format: "binary"}
  end

  defp convert_type({:type, _, :any, _}) do
    %Schema{type: :object, additionalProperties: true}
  end

  defp convert_type({:type, _, :term, _}) do
    %Schema{type: :object, additionalProperties: true}
  end

  defp convert_type({:type, _, :pid, _}) do
    %Schema{type: :string, format: "pid", description: "Process identifier"}
  end

  defp convert_type({:type, _, :reference, _}) do
    %Schema{type: :string, format: "reference"}
  end

  defp convert_type({:type, _, :port, _}) do
    %Schema{type: :string, format: "port"}
  end

  defp convert_type({:type, _, nil, _}) do
    %Schema{type: :null}
  end

  defp convert_type({:atom, _, nil}) do
    %Schema{type: :null}
  end

  # Literal atoms
  defp convert_type({:atom, _, value}) when is_atom(value) do
    %Schema{type: :string, enum: [Atom.to_string(value)]}
  end

  # List types
  defp convert_type({:type, _, :list, []}) do
    %Schema{type: :array}
  end

  defp convert_type({:type, _, :list, [item_type]}) do
    %Schema{type: :array, items: convert_type(item_type)}
  end

  defp convert_type({:type, _, :nonempty_list, [item_type]}) do
    %Schema{type: :array, items: convert_type(item_type), minItems: 1}
  end

  defp convert_type({:type, _, :maybe_improper_list, _}) do
    %Schema{type: :array}
  end

  # Keyword lists
  defp convert_type({:type, _, :keyword, []}) do
    %Schema{type: :object, additionalProperties: true}
  end

  defp convert_type({:type, _, :keyword, [value_type]}) do
    %Schema{type: :object, additionalProperties: convert_type(value_type)}
  end

  # Map types
  defp convert_type({:type, _, :map, :any}) do
    %Schema{type: :object, additionalProperties: true}
  end

  defp convert_type({:type, _, :map, []}) do
    %Schema{type: :object, additionalProperties: true}
  end

  defp convert_type({:type, _, :map, fields}) when is_list(fields) do
    {properties, required} = extract_map_properties(fields)

    %Schema{
      type: :object,
      properties: properties,
      required: required
    }
  end

  # Tuple types
  defp convert_type({:type, _, :tuple, :any}) do
    %Schema{type: :array, description: "Tuple (any)"}
  end

  defp convert_type({:type, _, :tuple, items}) when is_list(items) do
    %Schema{
      type: :array,
      items: %Schema{oneOf: Enum.map(items, &convert_type/1)},
      minItems: length(items),
      maxItems: length(items),
      description: "Tuple with #{length(items)} elements"
    }
  end

  # Union types
  defp convert_type({:type, _, :union, types}) do
    # Check if this is an ok/error pattern
    case categorize_union(types) do
      {:ok_error, success_type, _error_type} ->
        convert_type(success_type)

      {:nullable, inner_type} ->
        schema = convert_type(inner_type)
        %{schema | nullable: true}

      {:enum, values} ->
        %Schema{type: :string, enum: values}

      {:general, converted_types} ->
        %Schema{oneOf: converted_types}
    end
  end

  # Range type
  defp convert_type({:type, _, :range, _}) do
    %Schema{
      type: :object,
      properties: %{
        first: %Schema{type: :integer},
        last: %Schema{type: :integer}
      },
      description: "Range"
    }
  end

  # String.t() and other remote types
  defp convert_type({:remote_type, _, [{:atom, _, String}, {:atom, _, :t}, []]}) do
    %Schema{type: :string}
  end

  defp convert_type({:remote_type, _, [{:atom, _, DateTime}, {:atom, _, :t}, []]}) do
    %Schema{type: :string, format: "date-time"}
  end

  defp convert_type({:remote_type, _, [{:atom, _, NaiveDateTime}, {:atom, _, :t}, []]}) do
    %Schema{type: :string, format: "date-time"}
  end

  defp convert_type({:remote_type, _, [{:atom, _, Date}, {:atom, _, :t}, []]}) do
    %Schema{type: :string, format: "date"}
  end

  defp convert_type({:remote_type, _, [{:atom, _, Time}, {:atom, _, :t}, []]}) do
    %Schema{type: :string, format: "time"}
  end

  defp convert_type({:remote_type, _, [{:atom, _, URI}, {:atom, _, :t}, []]}) do
    %Schema{type: :string, format: "uri"}
  end

  defp convert_type({:remote_type, _, [{:atom, _, MapSet}, {:atom, _, :t}, [_item_type]]}) do
    %Schema{type: :array, uniqueItems: true}
  end

  defp convert_type({:remote_type, _, [{:atom, _, Regex}, {:atom, _, :t}, []]}) do
    %Schema{type: :string, format: "regex"}
  end

  defp convert_type({:remote_type, _, [{:atom, _, Ecto.UUID}, {:atom, _, :t}, []]}) do
    %Schema{type: :string, format: "uuid"}
  end

  # Erlang pid type
  defp convert_type({:remote_type, _, [{:atom, _, :erlang}, {:atom, _, :pid}, []]}) do
    %Schema{type: :string, format: "pid", description: "Process identifier"}
  end

  # Generic remote type - try to resolve or fallback to object
  defp convert_type({:remote_type, _, [{:atom, _, module}, {:atom, _, type_name}, args]}) do
    %Schema{
      type: :object,
      description: "#{inspect(module)}.#{type_name}/#{length(args)}",
      additionalProperties: true
    }
  end

  # User-defined types (local)
  defp convert_type({:user_type, _, name, args}) do
    %Schema{
      type: :object,
      description: "#{name}/#{length(args)}",
      additionalProperties: true
    }
  end

  # Type variables (generics)
  defp convert_type({:var, _, _name}) do
    %Schema{type: :object, additionalProperties: true}
  end

  # Ann types (annotated)
  defp convert_type({:ann_type, _, [_var, type]}) do
    convert_type(type)
  end

  # Paren types
  defp convert_type({:paren_type, _, [type]}) do
    convert_type(type)
  end

  # Function types (ignore, not representable in OpenAPI)
  defp convert_type({:type, _, :fun, _}) do
    %Schema{type: :string, format: "function", description: "Function reference"}
  end

  # Catch-all for unknown types
  defp convert_type(_unknown) do
    %Schema{type: :object, additionalProperties: true}
  end

  # Helper functions

  defp extract_map_properties(fields) do
    Enum.reduce(fields, {%{}, []}, fn field, {props, req} ->
      case field do
        {:type, _, :map_field_exact, [{:atom, _, key}, value_type]} when is_atom(key) ->
          key_str = Atom.to_string(key)
          {Map.put(props, key_str, convert_type(value_type)), [key_str | req]}

        {:type, _, :map_field_assoc, [{:atom, _, key}, value_type]} when is_atom(key) ->
          key_str = Atom.to_string(key)
          {Map.put(props, key_str, convert_type(value_type)), req}

        {:type, _, :map_field_exact, [_key_type, _value_type]} ->
          # Non-atom keys - additionalProperties
          {props, req}

        {:type, _, :map_field_assoc, [_key_type, _value_type]} ->
          # Non-atom keys - additionalProperties
          {props, req}

        _ ->
          {props, req}
      end
    end)
  end

  defp categorize_union(types) do
    # Check for {:ok, t} | {:error, _} pattern
    ok_type = find_ok_tuple(types)
    error_type = find_error_tuple(types)

    cond do
      ok_type != :not_found and error_type != :not_found ->
        {:ok, success} = ok_type
        {:ok_error, success, error_type}

      # Check for nullable pattern (t | nil)
      length(types) == 2 and Enum.any?(types, &is_nil_type?/1) ->
        inner = Enum.find(types, &(not is_nil_type?(&1)))
        {:nullable, inner}

      # Check if all are literal atoms (enum)
      Enum.all?(types, &is_literal_atom?/1) ->
        values = Enum.map(types, fn {:atom, _, v} -> Atom.to_string(v) end)
        {:enum, values}

      true ->
        {:general, Enum.map(types, &convert_type/1)}
    end
  end

  defp find_ok_tuple(types) do
    Enum.find_value(types, :not_found, fn
      {:type, _, :tuple, [{:atom, _, :ok}, success_type]} -> {:ok, success_type}
      _ -> nil
    end)
  end

  defp find_error_tuple(types) do
    Enum.find_value(types, :not_found, fn
      {:type, _, :tuple, [{:atom, _, :error}, error_type]} -> {:ok, error_type}
      {:type, _, :tuple, [{:atom, _, :error} | _]} -> {:ok, :any}
      _ -> nil
    end)
  end

  defp is_nil_type?({:type, _, nil, _}), do: true
  defp is_nil_type?({:atom, _, nil}), do: true
  defp is_nil_type?(_), do: false
end
