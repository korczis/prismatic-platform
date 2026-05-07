defmodule PrismaticApi.GraphQL.SchemaGenerator do
  @moduledoc """
  Auto-generates GraphQL schema from discovered REST API endpoints.

  Transforms the Discovery Registry into a complete GraphQL schema including:
  - Query type for read operations (GET endpoints)
  - Mutation type for write operations (POST/PUT/DELETE endpoints)
  - Subscription type for real-time updates
  - Custom types for request/response objects
  - Input types for mutation arguments

  ## Architecture

  ```
  Discovery.Registry.all_endpoints()
    |> SchemaGenerator.generate_schema/0
    => %{
         queries: [...],
         mutations: [...],
         subscriptions: [...],
         types: [...],
         inputs: [...]
       }
  ```

  ## HTTP Method to GraphQL Mapping

  | HTTP Method | GraphQL Type |
  |-------------|--------------|
  | GET         | Query        |
  | POST        | Mutation     |
  | PUT         | Mutation     |
  | DELETE      | Mutation     |
  | PATCH       | Mutation     |

  ## Usage

      # Generate schema definition
      schema = SchemaGenerator.generate_schema()

      # Generate SDL (Schema Definition Language)
      sdl = SchemaGenerator.generate_sdl()

      # Use with Absinthe
      use Absinthe.Schema
      import_types SchemaGenerator.absinthe_types()
  """

  alias PrismaticApi.Discovery.{EndpointDef, Registry}
  alias PrismaticApi.GraphQL.{ResolverBuilder, TypeTranslator}

  require Logger

  @type schema :: %{
          queries: [field_definition()],
          mutations: [field_definition()],
          subscriptions: [field_definition()],
          types: [type_definition()],
          inputs: [type_definition()],
          scalars: [type_definition()]
        }

  @type field_definition :: %{
          name: String.t(),
          type: TypeTranslator.graphql_type(),
          args: [arg_definition()],
          description: String.t() | nil,
          resolver: function() | nil,
          deprecation: String.t() | nil
        }

  @type arg_definition :: %{
          name: String.t(),
          type: TypeTranslator.graphql_type(),
          default: term(),
          description: String.t() | nil
        }

  @type type_definition :: TypeTranslator.type_definition()

  @doc """
  Generates a complete GraphQL schema from all discovered endpoints.

  Returns a schema map containing queries, mutations, subscriptions, types, and inputs.

  ## Options

  - `:include_subscriptions` - Generate subscription types (default: true)
  - `:include_deprecated` - Include deprecated endpoints (default: false)
  - `:group_by_app` - Group queries/mutations by app namespace (default: true)
  """
  @spec generate_schema(keyword()) :: schema()
  def generate_schema(opts \\ []) do
    endpoints = Registry.all_endpoints()
    include_subscriptions = Keyword.get(opts, :include_subscriptions, true)
    group_by_app = Keyword.get(opts, :group_by_app, true)

    {queries, mutations} = partition_endpoints(endpoints)

    schema = %{
      queries: build_fields(queries, group_by_app),
      mutations: build_fields(mutations, group_by_app),
      subscriptions: if(include_subscriptions, do: build_subscriptions(endpoints), else: []),
      types: build_types(endpoints),
      inputs: build_inputs(endpoints),
      scalars: TypeTranslator.custom_scalars()
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_api, :graphql, :schema_generated],
      %{
        query_count: length(schema.queries),
        mutation_count: length(schema.mutations),
        subscription_count: length(schema.subscriptions),
        type_count: length(schema.types)
      },
      %{}
    )

    schema
  end

  @doc """
  Generates GraphQL SDL (Schema Definition Language) from discovered endpoints.

  Returns a complete SDL string that can be saved to a `.graphql` file
  or used with external GraphQL tools.

  ## Example Output

      scalar JSON
      scalar DateTime

      type Query {
        storage_list_adapter_names: StorageListAdapterNamesResponse
        perimeter_get_rating(domain: String!): PerimeterGetRatingResponse
      }

      type Mutation {
        labs_create_session(input: LabsCreateSessionInput!): LabsCreateSessionResponse
      }
  """
  @spec generate_sdl(keyword()) :: String.t()
  def generate_sdl(opts \\ []) do
    schema = generate_schema(opts)

    [
      generate_scalar_sdl(schema.scalars),
      generate_type_sdl(schema.types),
      generate_input_sdl(schema.inputs),
      generate_query_sdl(schema.queries),
      generate_mutation_sdl(schema.mutations),
      generate_subscription_sdl(schema.subscriptions)
    ]
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n\n")
  end

  @doc """
  Generates Absinthe-compatible type definitions.

  Returns a module code string that can be evaluated or written to a file.
  """
  @spec generate_absinthe_module() :: String.t()
  def generate_absinthe_module do
    schema = generate_schema()

    scalars_code = generate_absinthe_scalars()
    types_code = generate_absinthe_types(schema.types)
    inputs_code = generate_absinthe_inputs(schema.inputs)
    queries_code = generate_absinthe_queries(schema.queries)
    mutations_code = generate_absinthe_mutations(schema.mutations)

    """
    defmodule PrismaticApi.GraphQL.Schema do
      @moduledoc \"\"\"
      Auto-generated Absinthe schema from discovered API endpoints.

      Generated at: #{DateTime.utc_now() |> DateTime.to_iso8601()}
      Queries: #{length(schema.queries)}
      Mutations: #{length(schema.mutations)}
      Types: #{length(schema.types)}
      \"\"\"

      use Absinthe.Schema

      import_types Absinthe.Type.Custom

      #{scalars_code}

      #{types_code}

      #{inputs_code}

      query do
        #{queries_code}
      end

      mutation do
        #{mutations_code}
      end
    end
    """
  end

  @doc """
  Returns a map of all GraphQL field definitions with their resolvers.

  Useful for programmatic schema construction.
  """
  @spec get_fields_with_resolvers() :: %{queries: map(), mutations: map()}
  def get_fields_with_resolvers do
    endpoints = Registry.all_endpoints()
    {queries, mutations} = partition_endpoints(endpoints)

    %{
      queries: Map.new(queries, fn ep -> {field_name(ep), build_field_with_resolver(ep)} end),
      mutations: Map.new(mutations, fn ep -> {field_name(ep), build_field_with_resolver(ep)} end)
    }
  end

  @doc """
  Validates a generated schema for consistency.

  Returns {:ok, schema} if valid, {:error, errors} otherwise.
  """
  @spec validate_schema(schema()) :: {:ok, schema()} | {:error, [String.t()]}
  def validate_schema(schema) do
    errors =
      []
      |> validate_no_duplicate_names(schema.queries, "query")
      |> validate_no_duplicate_names(schema.mutations, "mutation")
      |> validate_no_duplicate_names(schema.types, "type")
      |> validate_type_references(schema)

    if Enum.empty?(errors) do
      {:ok, schema}
    else
      {:error, errors}
    end
  end

  # Private functions

  defp partition_endpoints(endpoints) do
    Enum.split_with(endpoints, fn ep ->
      ep.http_method == :get
    end)
  end

  defp build_fields(endpoints, true = _group_by_app) do
    endpoints
    |> Enum.group_by(& &1.app_name)
    |> Enum.flat_map(fn {_app, app_endpoints} ->
      Enum.map(app_endpoints, &build_field/1)
    end)
  end

  defp build_fields(endpoints, false = _group_by_app) do
    Enum.map(endpoints, &build_field/1)
  end

  defp build_field(%EndpointDef{} = endpoint) do
    %{
      name: field_name(endpoint),
      type: TypeTranslator.generate_type_name(endpoint),
      args: build_args(endpoint),
      description: endpoint.doc,
      resolver: nil,
      deprecation: nil
    }
  end

  defp build_field_with_resolver(%EndpointDef{} = endpoint) do
    field = build_field(endpoint)
    resolver = ResolverBuilder.build(endpoint)
    Map.put(field, :resolver, resolver)
  end

  defp field_name(%EndpointDef{app_name: app, action_name: action}) do
    "#{app}_#{action}"
  end

  defp build_args(%EndpointDef{arity: 0}), do: []

  defp build_args(%EndpointDef{param_specs: param_specs}) when param_specs != [] do
    Enum.map(param_specs, fn spec ->
      %{
        name: Atom.to_string(spec.name),
        type: build_arg_type(spec),
        default: spec.default,
        description: spec.doc
      }
    end)
  end

  defp build_args(%EndpointDef{arity: arity}) do
    # Fallback for endpoints without param specs
    Enum.map(1..arity, fn i ->
      %{
        name: "arg#{i}",
        type: :json,
        default: nil,
        description: "Argument #{i}"
      }
    end)
  end

  defp build_arg_type(%{required: true} = spec) do
    {:non_null, translate_spec_type(spec)}
  end

  defp build_arg_type(spec) do
    translate_spec_type(spec)
  end

  defp translate_spec_type(%{type: type}) when is_atom(type) do
    TypeTranslator.elixir_to_graphql(type)
  end

  defp translate_spec_type(%{type_schema: schema}) when is_map(schema) do
    TypeTranslator.openapi_to_graphql(schema)
  end

  defp translate_spec_type(_), do: :json

  defp build_types(endpoints) do
    endpoints
    |> Enum.map(&TypeTranslator.generate_return_type/1)
    |> Enum.uniq_by(& &1.name)
  end

  defp build_inputs(endpoints) do
    endpoints
    |> Enum.map(&TypeTranslator.generate_input_type/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq_by(& &1.name)
  end

  defp build_subscriptions(endpoints) do
    # Create subscriptions for endpoints that make sense to subscribe to
    endpoints
    |> Enum.filter(fn ep ->
      # Subscribe to list/get endpoints for real-time updates
      String.starts_with?(ep.action_name, "list_") or
        String.starts_with?(ep.action_name, "get_")
    end)
    |> Enum.map(fn ep ->
      %{
        name: "#{ep.app_name}_#{ep.action_name}_updated",
        type: TypeTranslator.generate_type_name(ep),
        args: [],
        description: "Subscription for #{ep.action_name} updates",
        config: ResolverBuilder.build_subscription(ep, "prismatic_api")
      }
    end)
  end

  # SDL Generation

  defp generate_scalar_sdl(scalars) do
    scalars
    |> Enum.map(fn scalar ->
      desc = if scalar.description, do: ~s("""\n#{scalar.description}\n"""\n), else: ""
      "#{desc}scalar #{scalar.name}"
    end)
    |> Enum.join("\n\n")
  end

  defp generate_type_sdl(types) do
    types
    |> Enum.map(fn type ->
      desc = if type.description, do: ~s("""\n#{type.description}\n"""\n), else: ""

      fields =
        (type.fields || [])
        |> Enum.map(fn field ->
          field_desc =
            if field.description, do: ~s(  """\n  #{field.description}\n  """\n), else: ""

          "#{field_desc}  #{field.name}: #{TypeTranslator.type_to_sdl(field.type)}"
        end)
        |> Enum.join("\n")

      "#{desc}type #{type.name} {\n#{fields}\n}"
    end)
    |> Enum.join("\n\n")
  end

  defp generate_input_sdl(inputs) do
    inputs
    |> Enum.map(fn input ->
      desc = if input.description, do: ~s("""\n#{input.description}\n"""\n), else: ""

      fields =
        (input.fields || [])
        |> Enum.map(fn field ->
          default = if field.default_value, do: " = #{inspect(field.default_value)}", else: ""
          "  #{field.name}: #{TypeTranslator.type_to_sdl(field.type)}#{default}"
        end)
        |> Enum.join("\n")

      "#{desc}input #{input.name} {\n#{fields}\n}"
    end)
    |> Enum.join("\n\n")
  end

  defp generate_query_sdl([]), do: ""

  defp generate_query_sdl(queries) do
    fields =
      queries
      |> Enum.map(fn query ->
        args = format_args_sdl(query.args)

        desc =
          if query.description,
            do: ~s(  """\n  #{String.slice(query.description || "", 0..100)}\n  """\n),
            else: ""

        "#{desc}  #{query.name}#{args}: #{query.type}"
      end)
      |> Enum.join("\n")

    "type Query {\n#{fields}\n}"
  end

  defp generate_mutation_sdl([]), do: ""

  defp generate_mutation_sdl(mutations) do
    fields =
      mutations
      |> Enum.map(fn mutation ->
        args = format_args_sdl(mutation.args)

        desc =
          if mutation.description,
            do: ~s(  """\n  #{String.slice(mutation.description || "", 0..100)}\n  """\n),
            else: ""

        "#{desc}  #{mutation.name}#{args}: #{mutation.type}"
      end)
      |> Enum.join("\n")

    "type Mutation {\n#{fields}\n}"
  end

  defp generate_subscription_sdl([]), do: ""

  defp generate_subscription_sdl(subscriptions) do
    fields =
      subscriptions
      |> Enum.map(fn sub ->
        desc = if sub.description, do: ~s(  """\n  #{sub.description}\n  """\n), else: ""
        "#{desc}  #{sub.name}: #{sub.type}"
      end)
      |> Enum.join("\n")

    "type Subscription {\n#{fields}\n}"
  end

  defp format_args_sdl([]), do: ""

  defp format_args_sdl(args) do
    formatted =
      args
      |> Enum.map(fn arg ->
        type_str = TypeTranslator.type_to_sdl(arg.type)
        default = if arg.default, do: " = #{format_default_value(arg.default)}", else: ""
        "#{arg.name}: #{type_str}#{default}"
      end)
      |> Enum.join(", ")

    "(#{formatted})"
  end

  defp format_default_value(value) when is_binary(value), do: ~s("#{value}")
  defp format_default_value(value) when is_number(value), do: "#{value}"
  defp format_default_value(value) when is_boolean(value), do: "#{value}"
  defp format_default_value(value) when is_atom(value), do: "#{value}"
  defp format_default_value(value), do: inspect(value)

  # Absinthe Generation

  defp generate_absinthe_scalars do
    """
    scalar :json, name: "JSON" do
      description "Arbitrary JSON value"
      serialize &Function.identity/1
      parse &{:ok, &1.value}
    end

    scalar :datetime, name: "DateTime" do
      description "ISO 8601 datetime"
      serialize &DateTime.to_iso8601/1
      parse fn
        %Absinthe.Blueprint.Input.String{value: value} ->
          case DateTime.from_iso8601(value) do
            {:ok, dt, _} -> {:ok, dt}
            _ -> :error
          end
        _ -> :error
      end
    end

    scalar :uuid, name: "UUID" do
      description "UUID string"
      serialize &to_string/1
      parse fn
        %Absinthe.Blueprint.Input.String{value: value} ->
          case UUID.info(value) do
            {:ok, _} -> {:ok, value}
            _ -> :error
          end
        _ -> :error
      end
    end
    """
  end

  defp generate_absinthe_types(types) do
    types
    |> Enum.map(fn type ->
      fields_code =
        (type.fields || [])
        |> Enum.map(fn field ->
          type_code = absinthe_type_code(field.type)

          desc =
            if field.description,
              do: ~s(description "#{String.replace(field.description, "\"", "\\\"")}"\\n      ),
              else: ""

          "    field :#{String.replace(field.name, "-", "_")}, #{type_code} do\\n      #{desc}end"
        end)
        |> Enum.join("\n")

      desc =
        if type.description,
          do: ~s(@desc "#{String.replace(type.description, "\"", "\\\"")}"\n  ),
          else: ""

      """
      #{desc}object :#{String.downcase(type.name)} do
      #{fields_code}
        end
      """
    end)
    |> Enum.join("\n")
  end

  defp generate_absinthe_inputs(inputs) do
    inputs
    |> Enum.map(fn input ->
      fields_code =
        (input.fields || [])
        |> Enum.map(fn field ->
          type_code = absinthe_type_code(field.type)
          "    field :#{field.name}, #{type_code}"
        end)
        |> Enum.join("\n")

      """
      input_object :#{String.downcase(input.name)} do
      #{fields_code}
        end
      """
    end)
    |> Enum.join("\n")
  end

  defp generate_absinthe_queries(queries) do
    queries
    |> Enum.map(fn query ->
      args_code =
        query.args
        |> Enum.map(fn arg ->
          type_code = absinthe_type_code(arg.type)
          "      arg :#{arg.name}, #{type_code}"
        end)
        |> Enum.join("\n")

      """
      field :#{query.name}, :#{String.downcase(query.type)} do
      #{args_code}
            resolve &PrismaticApi.GraphQL.Resolvers.resolve/3
          end
      """
    end)
    |> Enum.join("\n")
  end

  defp generate_absinthe_mutations(mutations) do
    mutations
    |> Enum.map(fn mutation ->
      args_code =
        mutation.args
        |> Enum.map(fn arg ->
          type_code = absinthe_type_code(arg.type)
          "      arg :#{arg.name}, #{type_code}"
        end)
        |> Enum.join("\n")

      """
      field :#{mutation.name}, :#{String.downcase(mutation.type)} do
      #{args_code}
            resolve &PrismaticApi.GraphQL.Resolvers.resolve/3
          end
      """
    end)
    |> Enum.join("\n")
  end

  defp absinthe_type_code(:string), do: ":string"
  defp absinthe_type_code(:integer), do: ":integer"
  defp absinthe_type_code(:float), do: ":float"
  defp absinthe_type_code(:boolean), do: ":boolean"
  defp absinthe_type_code(:id), do: ":id"
  defp absinthe_type_code(:json), do: ":json"
  defp absinthe_type_code(:datetime), do: ":datetime"
  defp absinthe_type_code(:uuid), do: ":uuid"
  defp absinthe_type_code({:non_null, inner}), do: "non_null(#{absinthe_type_code(inner)})"
  defp absinthe_type_code({:list, inner}), do: "list_of(#{absinthe_type_code(inner)})"
  defp absinthe_type_code({:object, name}), do: ":#{String.downcase(name)}"
  defp absinthe_type_code({:input, name}), do: ":#{String.downcase(name)}"
  defp absinthe_type_code(_), do: ":json"

  # Validation

  defp validate_no_duplicate_names(errors, fields, kind) do
    names = Enum.map(fields, & &1.name)
    duplicates = names -- Enum.uniq(names)

    if Enum.empty?(duplicates) do
      errors
    else
      ["Duplicate #{kind} names: #{inspect(duplicates)}" | errors]
    end
  end

  defp validate_type_references(errors, schema) do
    # Collect all defined type names from the schema
    defined_types =
      MapSet.new(
        # Built-in scalar types are always available
        Enum.map(Map.get(schema, :types, []), & &1.name) ++
          Enum.map(Map.get(schema, :inputs, []), & &1.name) ++
          ["String", "Integer", "Float", "Boolean", "ID", "Json", "DateTime", "UUID"]
      )

    # Collect all referenced type names from queries, mutations, and fields
    referenced_types =
      collect_referenced_types(Map.get(schema, :queries, [])) ++
        collect_referenced_types(Map.get(schema, :mutations, [])) ++
        collect_field_types(Map.get(schema, :types, []))

    # Find undefined references
    undefined =
      referenced_types
      |> Enum.uniq()
      |> Enum.reject(&MapSet.member?(defined_types, &1))

    if Enum.empty?(undefined) do
      errors
    else
      ["Undefined type references: #{inspect(undefined)}" | errors]
    end
  end

  defp collect_referenced_types(operations) do
    Enum.flat_map(operations, fn op ->
      type_names = [extract_type_name(op.type)]

      arg_types =
        Map.get(op, :args, [])
        |> Enum.map(fn arg -> extract_type_name(arg.type) end)

      type_names ++ arg_types
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp collect_field_types(types) do
    Enum.flat_map(types, fn type ->
      Map.get(type, :fields, [])
      |> Enum.map(fn field -> extract_type_name(field.type) end)
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_type_name({:non_null, inner}), do: extract_type_name(inner)
  defp extract_type_name({:list, inner}), do: extract_type_name(inner)
  defp extract_type_name({:object, name}), do: name
  defp extract_type_name({:input, name}), do: name

  defp extract_type_name(scalar)
       when scalar in [:string, :integer, :float, :boolean, :id, :json, :datetime, :uuid], do: nil

  defp extract_type_name(name) when is_binary(name), do: name
  defp extract_type_name(_), do: nil
end
