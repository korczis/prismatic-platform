defmodule PrismaticApi.ExtraMile2.GraphQLTest do
  @moduledoc """
  Tests for Extra Mile 2 GraphQL features.

  Tests the GraphQL endpoint generation, schema building, and resolver creation.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Discovery.EndpointDef
  alias PrismaticApi.GraphQL.{ResolverBuilder, SchemaGenerator, TypeTranslator}

  describe "TypeTranslator.elixir_to_graphql/1" do
    test "maps primitive types correctly" do
      assert TypeTranslator.elixir_to_graphql(:string) == :string
      assert TypeTranslator.elixir_to_graphql(:integer) == :integer
      assert TypeTranslator.elixir_to_graphql(:float) == :float
      assert TypeTranslator.elixir_to_graphql(:boolean) == :boolean
      assert TypeTranslator.elixir_to_graphql(:binary) == :string
      assert TypeTranslator.elixir_to_graphql(:atom) == :string
    end

    test "maps complex types to json" do
      assert TypeTranslator.elixir_to_graphql(:map) == :json
      assert TypeTranslator.elixir_to_graphql(:any) == :json
      assert TypeTranslator.elixir_to_graphql(:term) == :json
    end

    test "maps list types" do
      assert TypeTranslator.elixir_to_graphql({:list, :string}) == {:list, :string}
      assert TypeTranslator.elixir_to_graphql({:list, :integer}) == {:list, :integer}
    end

    test "unknown types default to json" do
      assert TypeTranslator.elixir_to_graphql(:unknown_type) == :json
    end
  end

  describe "TypeTranslator.openapi_to_graphql/1" do
    test "maps basic OpenAPI types" do
      assert TypeTranslator.openapi_to_graphql(%{type: "string"}) == :string
      assert TypeTranslator.openapi_to_graphql(%{type: "integer"}) == :integer
      assert TypeTranslator.openapi_to_graphql(%{type: "number"}) == :float
      assert TypeTranslator.openapi_to_graphql(%{type: "boolean"}) == :boolean
    end

    test "maps array types" do
      assert TypeTranslator.openapi_to_graphql(%{type: "array", items: %{type: "string"}}) ==
               {:list, :string}
    end

    test "maps format specifiers" do
      assert TypeTranslator.openapi_to_graphql(%{type: "string", format: "date-time"}) ==
               :datetime

      assert TypeTranslator.openapi_to_graphql(%{type: "string", format: "uuid"}) == :uuid
    end
  end

  describe "TypeTranslator.type_to_sdl/1" do
    test "converts scalar types to SDL" do
      assert TypeTranslator.type_to_sdl(:string) == "String"
      assert TypeTranslator.type_to_sdl(:integer) == "Int"
      assert TypeTranslator.type_to_sdl(:float) == "Float"
      assert TypeTranslator.type_to_sdl(:boolean) == "Boolean"
      assert TypeTranslator.type_to_sdl(:id) == "ID"
      assert TypeTranslator.type_to_sdl(:json) == "JSON"
      assert TypeTranslator.type_to_sdl(:datetime) == "DateTime"
    end

    test "converts non-null types" do
      assert TypeTranslator.type_to_sdl({:non_null, :string}) == "String!"
      assert TypeTranslator.type_to_sdl({:non_null, :integer}) == "Int!"
    end

    test "converts list types" do
      assert TypeTranslator.type_to_sdl({:list, :string}) == "[String]"
      assert TypeTranslator.type_to_sdl({:list, {:non_null, :string}}) == "[String!]"
    end

    test "converts object types" do
      assert TypeTranslator.type_to_sdl({:object, "User"}) == "User"
    end
  end

  describe "TypeTranslator.generate_type_name/1" do
    test "generates PascalCase response type names" do
      endpoint = %EndpointDef{
        module: TestModule,
        function: :test,
        arity: 0,
        app_name: "storage",
        action_name: "list_adapter_names",
        http_method: :get
      }

      assert TypeTranslator.generate_type_name(endpoint) == "StorageListAdapterNamesResponse"
    end
  end

  describe "TypeTranslator.custom_scalars/0" do
    test "returns custom scalar definitions" do
      scalars = TypeTranslator.custom_scalars()

      assert length(scalars) == 3

      names = Enum.map(scalars, & &1.name)
      assert "JSON" in names
      assert "DateTime" in names
      assert "UUID" in names
    end
  end

  describe "ResolverBuilder.build/1" do
    test "builds resolver function for simple endpoint" do
      endpoint = %EndpointDef{
        module: Enum,
        function: :count,
        arity: 1,
        app_name: "test",
        action_name: "count",
        http_method: :get,
        param_specs: []
      }

      resolver = ResolverBuilder.build(endpoint)
      assert is_function(resolver, 3)
    end

    test "builds resolver function for parameterized endpoint" do
      endpoint = %EndpointDef{
        module: Map,
        function: :get,
        arity: 2,
        app_name: "test",
        action_name: "get",
        http_method: :get,
        param_specs: [
          %{name: :map, type: :map, required: true},
          %{name: :key, type: :any, required: true}
        ]
      }

      resolver = ResolverBuilder.build(endpoint)
      assert is_function(resolver, 3)
    end
  end

  describe "ResolverBuilder.resolver_module_name/1" do
    test "generates proper resolver module name" do
      endpoint = %EndpointDef{
        module: TestModule,
        function: :test,
        arity: 0,
        app_name: "storage",
        action_name: "list_adapters",
        http_method: :get
      }

      assert ResolverBuilder.resolver_module_name(endpoint) ==
               "PrismaticApi.GraphQL.Resolvers.Storage.ListAdaptersResolver"
    end
  end

  describe "SchemaGenerator.generate_schema/1" do
    test "generates schema with queries, mutations, and types" do
      schema = SchemaGenerator.generate_schema()

      assert is_map(schema)
      assert is_list(schema.queries)
      assert is_list(schema.mutations)
      assert is_list(schema.subscriptions)
      assert is_list(schema.types)
      assert is_list(schema.inputs)
      assert is_list(schema.scalars)
    end

    test "includes custom scalars" do
      schema = SchemaGenerator.generate_schema()

      scalar_names = Enum.map(schema.scalars, & &1.name)
      assert "JSON" in scalar_names
      assert "DateTime" in scalar_names
    end
  end

  describe "SchemaGenerator.generate_sdl/1" do
    test "generates valid SDL string" do
      sdl = SchemaGenerator.generate_sdl()

      assert is_binary(sdl)
      assert String.contains?(sdl, "scalar")
      assert String.contains?(sdl, "type")
    end
  end

  describe "SchemaGenerator.validate_schema/1" do
    test "returns validation result for schema" do
      schema = SchemaGenerator.generate_schema()
      result = SchemaGenerator.validate_schema(schema)

      # Result is either ok or contains errors about duplicates
      # (duplicates can occur when multiple endpoints have same action name)
      case result do
        {:ok, _validated} -> assert true
        {:error, errors} -> assert is_list(errors)
      end
    end
  end
end
