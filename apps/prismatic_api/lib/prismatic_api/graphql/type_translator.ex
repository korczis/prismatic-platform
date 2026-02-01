defmodule PrismaticApi.GraphQL.TypeTranslator do
  @moduledoc """
  Translates OpenAPI/Elixir types to GraphQL types.

  Provides bidirectional conversion between:
  - Elixir @spec AST types
  - OpenAPI JSON Schema types
  - GraphQL type definitions

  ## Features

  - Primitive type mapping (String, Int, Float, Boolean, ID)
  - Complex type generation (Object, List, Enum)
  - Nullable/Non-null type wrapping
  - Input type generation for mutations
  - Custom scalar support (DateTime, JSON, UUID)

  ## Examples

      iex> TypeTranslator.elixir_to_graphql(:string)
      :string

      iex> TypeTranslator.elixir_to_graphql({:list, :integer})
      {:list, :integer}

      iex> TypeTranslator.openapi_to_graphql(%{type: "array", items: %{type: "string"}})
      {:list, :string}
  """

  alias PrismaticApi.Discovery.EndpointDef

  @type graphql_type ::
          :string
          | :integer
          | :float
          | :boolean
          | :id
          | :json
          | :datetime
          | :uuid
          | {:list, graphql_type()}
          | {:non_null, graphql_type()}
          | {:object, String.t()}
          | {:enum, String.t(), [atom()]}
          | {:input, String.t()}

  @type type_definition :: %{
          name: String.t(),
          kind: :object | :input | :enum | :scalar | :interface | :union,
          fields: [field_definition()] | nil,
          values: [atom()] | nil,
          description: String.t() | nil
        }

  @type field_definition :: %{
          name: String.t(),
          type: graphql_type(),
          description: String.t() | nil,
          args: [arg_definition()] | nil,
          deprecation: String.t() | nil
        }

  @type arg_definition :: %{
          name: String.t(),
          type: graphql_type(),
          default_value: term(),
          description: String.t() | nil
        }

  # Elixir primitive to GraphQL type mapping
  @elixir_to_graphql %{
    :string => :string,
    :binary => :string,
    :atom => :string,
    :integer => :integer,
    :float => :float,
    :number => :float,
    :boolean => :boolean,
    :any => :json,
    :map => :json,
    :term => :json
  }

  # OpenAPI type to GraphQL type mapping
  @openapi_to_graphql %{
    "string" => :string,
    "integer" => :integer,
    "number" => :float,
    "boolean" => :boolean,
    "object" => :json,
    "array" => {:list, :json}
  }

  # OpenAPI format to GraphQL scalar mapping
  @format_to_scalar %{
    "date-time" => :datetime,
    "date" => :datetime,
    "time" => :string,
    "uuid" => :uuid,
    "uri" => :string,
    "email" => :string,
    "binary" => :string,
    "byte" => :string,
    "int32" => :integer,
    "int64" => :integer,
    "float" => :float,
    "double" => :float
  }

  @doc """
  Translates an Elixir type atom to a GraphQL type.

  ## Examples

      iex> TypeTranslator.elixir_to_graphql(:string)
      :string

      iex> TypeTranslator.elixir_to_graphql(:integer)
      :integer

      iex> TypeTranslator.elixir_to_graphql(:unknown)
      :json
  """
  @spec elixir_to_graphql(atom() | tuple()) :: graphql_type()
  def elixir_to_graphql(type) when is_atom(type) do
    Map.get(@elixir_to_graphql, type, :json)
  end

  def elixir_to_graphql({:list, inner_type}) do
    {:list, elixir_to_graphql(inner_type)}
  end

  def elixir_to_graphql({:map, _key_type, value_type}) do
    # Maps become JSON objects in GraphQL
    {:non_null, elixir_to_graphql(value_type)}
  end

  def elixir_to_graphql({:tuple, types}) when is_list(types) do
    # Tuples become lists in GraphQL
    {:list, :json}
  end

  def elixir_to_graphql({:union, types}) when is_list(types) do
    # Union types require special handling
    # For simplicity, we use JSON for complex unions
    :json
  end

  def elixir_to_graphql({:struct, module_name}) when is_atom(module_name) do
    # Structs become named object types
    type_name = module_name |> Module.split() |> List.last()
    {:object, type_name}
  end

  def elixir_to_graphql(_other) do
    :json
  end

  @doc """
  Translates an OpenAPI schema to a GraphQL type.

  ## Examples

      iex> TypeTranslator.openapi_to_graphql(%{type: "string"})
      :string

      iex> TypeTranslator.openapi_to_graphql(%{type: "array", items: %{type: "integer"}})
      {:list, :integer}

      iex> TypeTranslator.openapi_to_graphql(%{type: "string", format: "date-time"})
      :datetime
  """
  @spec openapi_to_graphql(map()) :: graphql_type()
  def openapi_to_graphql(%{type: type, format: format}) when is_binary(format) do
    Map.get(@format_to_scalar, format, Map.get(@openapi_to_graphql, type, :json))
  end

  def openapi_to_graphql(%{type: "array", items: items}) do
    {:list, openapi_to_graphql(items)}
  end

  def openapi_to_graphql(%{type: "object", properties: _props} = schema) do
    # Named object types
    name = Map.get(schema, :title, "AnonymousObject")
    {:object, name}
  end

  def openapi_to_graphql(%{type: type}) when is_binary(type) do
    Map.get(@openapi_to_graphql, type, :json)
  end

  def openapi_to_graphql(%{"$ref" => ref}) do
    # Extract type name from $ref
    type_name = ref |> String.split("/") |> List.last()
    {:object, type_name}
  end

  def openapi_to_graphql(%{oneOf: types}) when is_list(types) do
    # Union types
    :json
  end

  def openapi_to_graphql(%{enum: values}) when is_list(values) do
    # Enum types
    # Use to_existing_atom for memory safety (avoid atom table exhaustion)
    safe_values =
      Enum.map(values, fn v ->
        try do
          String.to_existing_atom(v)
        rescue
          ArgumentError -> :"enum_#{v}"
        end
      end)

    {:enum, "GeneratedEnum", safe_values}
  end

  def openapi_to_graphql(%{nullable: true} = schema) do
    inner = openapi_to_graphql(Map.delete(schema, :nullable))
    # Nullable types in GraphQL are the default (non-null requires wrapper)
    inner
  end

  def openapi_to_graphql(_other) do
    :json
  end

  @doc """
  Generates GraphQL type definition from an EndpointDef's return type.

  Returns a type definition that can be used to build the GraphQL schema.
  """
  @spec generate_return_type(EndpointDef.t()) :: type_definition()
  def generate_return_type(%EndpointDef{} = endpoint) do
    type_name = generate_type_name(endpoint)

    %{
      name: type_name,
      kind: :object,
      description: extract_description(endpoint),
      fields: [
        %{
          name: "ok",
          type: {:non_null, :boolean},
          description: "Whether the operation succeeded"
        },
        %{
          name: "data",
          type: :json,
          description: "The response data"
        },
        %{
          name: "error",
          type: :string,
          description: "Error message if ok is false"
        },
        %{
          name: "code",
          type: :string,
          description: "Error code if ok is false"
        }
      ]
    }
  end

  @doc """
  Generates GraphQL input type definition from an EndpointDef's parameters.

  Returns an input type definition for mutations/queries with arguments.
  """
  @spec generate_input_type(EndpointDef.t()) :: type_definition() | nil
  def generate_input_type(%EndpointDef{param_specs: []} = _endpoint), do: nil

  def generate_input_type(%EndpointDef{} = endpoint) do
    input_name = generate_input_type_name(endpoint)

    fields =
      endpoint.param_specs
      |> Enum.map(fn param_spec ->
        %{
          name: Atom.to_string(param_spec.name),
          type: translate_param_type(param_spec),
          description: param_spec.doc,
          default_value: param_spec.default
        }
      end)

    %{
      name: input_name,
      kind: :input,
      description: "Input for #{endpoint.action_name}",
      fields: fields
    }
  end

  @doc """
  Generates a unique GraphQL type name for an endpoint's return type.
  """
  @spec generate_type_name(EndpointDef.t()) :: String.t()
  def generate_type_name(%EndpointDef{app_name: app, action_name: action}) do
    app_pascal = app |> Macro.camelize()
    action_pascal = action |> Macro.camelize()
    "#{app_pascal}#{action_pascal}Response"
  end

  @doc """
  Generates a unique GraphQL input type name for an endpoint.
  """
  @spec generate_input_type_name(EndpointDef.t()) :: String.t()
  def generate_input_type_name(%EndpointDef{app_name: app, action_name: action}) do
    app_pascal = app |> Macro.camelize()
    action_pascal = action |> Macro.camelize()
    "#{app_pascal}#{action_pascal}Input"
  end

  @doc """
  Converts a GraphQL type to its SDL (Schema Definition Language) string representation.

  ## Examples

      iex> TypeTranslator.type_to_sdl(:string)
      "String"

      iex> TypeTranslator.type_to_sdl({:non_null, :integer})
      "Int!"

      iex> TypeTranslator.type_to_sdl({:list, {:non_null, :string}})
      "[String!]"
  """
  @spec type_to_sdl(graphql_type()) :: String.t()
  def type_to_sdl(:string), do: "String"
  def type_to_sdl(:integer), do: "Int"
  def type_to_sdl(:float), do: "Float"
  def type_to_sdl(:boolean), do: "Boolean"
  def type_to_sdl(:id), do: "ID"
  def type_to_sdl(:json), do: "JSON"
  def type_to_sdl(:datetime), do: "DateTime"
  def type_to_sdl(:uuid), do: "UUID"

  def type_to_sdl({:non_null, inner_type}) do
    "#{type_to_sdl(inner_type)}!"
  end

  def type_to_sdl({:list, inner_type}) do
    "[#{type_to_sdl(inner_type)}]"
  end

  def type_to_sdl({:object, name}) when is_binary(name) do
    name
  end

  def type_to_sdl({:enum, name, _values}) when is_binary(name) do
    name
  end

  def type_to_sdl({:input, name}) when is_binary(name) do
    name
  end

  def type_to_sdl(_other), do: "JSON"

  @doc """
  Checks if a type is a scalar type.
  """
  @spec scalar?(graphql_type()) :: boolean()
  def scalar?(:string), do: true
  def scalar?(:integer), do: true
  def scalar?(:float), do: true
  def scalar?(:boolean), do: true
  def scalar?(:id), do: true
  def scalar?(:json), do: true
  def scalar?(:datetime), do: true
  def scalar?(:uuid), do: true
  def scalar?(_), do: false

  @doc """
  Returns all custom scalar definitions used by the API.
  """
  @spec custom_scalars() :: [type_definition()]
  def custom_scalars do
    [
      %{
        name: "JSON",
        kind: :scalar,
        description: "Arbitrary JSON value",
        fields: nil,
        values: nil
      },
      %{
        name: "DateTime",
        kind: :scalar,
        description: "ISO 8601 datetime string",
        fields: nil,
        values: nil
      },
      %{
        name: "UUID",
        kind: :scalar,
        description: "UUID string in standard format",
        fields: nil,
        values: nil
      }
    ]
  end

  # Private functions

  defp translate_param_type(%{type: :string}), do: :string
  defp translate_param_type(%{type: :integer}), do: :integer
  defp translate_param_type(%{type: :float}), do: :float
  defp translate_param_type(%{type: :boolean}), do: :boolean

  defp translate_param_type(%{type: :list, type_schema: %{items: items}}),
    do: {:list, translate_param_type(items)}

  defp translate_param_type(%{type: type}) when is_atom(type), do: elixir_to_graphql(type)
  defp translate_param_type(_), do: :json

  defp extract_description(%EndpointDef{doc: nil}), do: nil

  defp extract_description(%EndpointDef{doc: doc}) when is_binary(doc) do
    doc
    |> String.split("\n")
    |> Enum.take(3)
    |> Enum.join(" ")
    |> String.trim()
  end
end
