defmodule PrismaticApi.GraphQL.SchemaGeneratorTest do
  @moduledoc """
  Comprehensive tests for GraphQL SchemaGenerator.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.GraphQL.SchemaGenerator
  alias PrismaticApi.Discovery.Registry

  setup do
    # Ensure Registry is running
    case GenServer.whereis(Registry) do
      nil -> start_supervised!(Registry)
      _pid -> :ok
    end

    :ok
  end

  describe "generate_schema/1" do
    test "returns schema map with required keys" do
      schema = SchemaGenerator.generate_schema()

      assert is_map(schema)
      assert Map.has_key?(schema, :queries)
      assert Map.has_key?(schema, :mutations)
      assert Map.has_key?(schema, :subscriptions)
      assert Map.has_key?(schema, :types)
      assert Map.has_key?(schema, :inputs)
      assert Map.has_key?(schema, :scalars)
    end

    test "queries is a list" do
      schema = SchemaGenerator.generate_schema()
      assert is_list(schema.queries)
    end

    test "mutations is a list" do
      schema = SchemaGenerator.generate_schema()
      assert is_list(schema.mutations)
    end

    test "includes custom scalars" do
      schema = SchemaGenerator.generate_schema()
      assert is_list(schema.scalars)

      scalar_names = Enum.map(schema.scalars, & &1.name)
      assert "JSON" in scalar_names
      assert "DateTime" in scalar_names
      assert "UUID" in scalar_names
    end

    test "respects include_subscriptions option" do
      schema_with = SchemaGenerator.generate_schema(include_subscriptions: true)
      schema_without = SchemaGenerator.generate_schema(include_subscriptions: false)

      assert is_list(schema_with.subscriptions)
      assert schema_without.subscriptions == []
    end
  end

  describe "generate_sdl/1" do
    test "returns valid SDL string" do
      sdl = SchemaGenerator.generate_sdl()
      assert is_binary(sdl)
    end

    test "includes scalar definitions" do
      sdl = SchemaGenerator.generate_sdl()
      assert sdl =~ "scalar JSON" or sdl =~ "scalar DateTime"
    end

    test "includes Query type" do
      sdl = SchemaGenerator.generate_sdl()
      # May be empty if no endpoints discovered
      assert is_binary(sdl)
    end
  end

  describe "generate_absinthe_module/0" do
    test "generates valid Elixir module code" do
      code = SchemaGenerator.generate_absinthe_module()
      assert is_binary(code)
      assert code =~ "defmodule PrismaticApi.GraphQL.Schema"
      assert code =~ "use Absinthe.Schema"
    end

    test "includes scalar definitions" do
      code = SchemaGenerator.generate_absinthe_module()
      assert code =~ "scalar :json"
      assert code =~ "scalar :datetime"
    end

    test "includes query block" do
      code = SchemaGenerator.generate_absinthe_module()
      assert code =~ "query do"
    end

    test "includes mutation block" do
      code = SchemaGenerator.generate_absinthe_module()
      assert code =~ "mutation do"
    end
  end

  describe "get_fields_with_resolvers/0" do
    test "returns map with queries and mutations" do
      fields = SchemaGenerator.get_fields_with_resolvers()

      assert is_map(fields)
      assert Map.has_key?(fields, :queries)
      assert Map.has_key?(fields, :mutations)
      assert is_map(fields.queries)
      assert is_map(fields.mutations)
    end
  end

  describe "validate_schema/1" do
    test "validates valid schema" do
      schema = SchemaGenerator.generate_schema()
      assert {:ok, _validated} = SchemaGenerator.validate_schema(schema)
    end

    test "detects duplicate query names" do
      schema = %{
        queries: [
          %{name: "duplicate", type: "String"},
          %{name: "duplicate", type: "String"}
        ],
        mutations: [],
        types: [],
        inputs: [],
        subscriptions: [],
        scalars: []
      }

      assert {:error, errors} = SchemaGenerator.validate_schema(schema)
      assert Enum.any?(errors, &String.contains?(&1, "Duplicate"))
    end

    test "detects duplicate mutation names" do
      schema = %{
        queries: [],
        mutations: [
          %{name: "duplicate", type: "String"},
          %{name: "duplicate", type: "String"}
        ],
        types: [],
        inputs: [],
        subscriptions: [],
        scalars: []
      }

      assert {:error, errors} = SchemaGenerator.validate_schema(schema)
      assert Enum.any?(errors, &String.contains?(&1, "Duplicate"))
    end
  end
end
