defmodule PrismaticApi.GraphQL.TypeTranslatorTest do
  @moduledoc """
  Tests for GraphQL TypeTranslator.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Discovery.EndpointDef
  alias PrismaticApi.GraphQL.TypeTranslator

  describe "elixir_to_graphql/1" do
    test "translates :string to :string" do
      assert :string = TypeTranslator.elixir_to_graphql(:string)
    end

    test "translates :binary to :string" do
      assert :string = TypeTranslator.elixir_to_graphql(:binary)
    end

    test "translates :integer to :integer" do
      assert :integer = TypeTranslator.elixir_to_graphql(:integer)
    end

    test "translates :boolean to :boolean" do
      assert :boolean = TypeTranslator.elixir_to_graphql(:boolean)
    end

    test "translates :map to :json" do
      assert :json = TypeTranslator.elixir_to_graphql(:map)
    end

    test "translates list types" do
      assert {:list, :string} = TypeTranslator.elixir_to_graphql({:list, :string})
    end
  end

  describe "openapi_to_graphql/1" do
    test "translates string type" do
      assert :string = TypeTranslator.openapi_to_graphql(%{type: "string"})
    end

    test "translates integer type" do
      assert :integer = TypeTranslator.openapi_to_graphql(%{type: "integer"})
    end

    test "translates boolean type" do
      assert :boolean = TypeTranslator.openapi_to_graphql(%{type: "boolean"})
    end

    test "translates array type with items" do
      assert {:list, :string} =
               TypeTranslator.openapi_to_graphql(%{type: "array", items: %{type: "string"}})
    end
  end

  describe "type_to_sdl/1" do
    test "converts :string to String" do
      assert "String" = TypeTranslator.type_to_sdl(:string)
    end

    test "converts :integer to Int" do
      assert "Int" = TypeTranslator.type_to_sdl(:integer)
    end

    test "converts list wrapper" do
      assert "[String]" = TypeTranslator.type_to_sdl({:list, :string})
    end
  end

  describe "scalar?/1" do
    test "returns true for scalar types" do
      assert TypeTranslator.scalar?(:string)
      assert TypeTranslator.scalar?(:integer)
      assert TypeTranslator.scalar?(:boolean)
    end

    test "returns false for non-scalar types" do
      refute TypeTranslator.scalar?({:list, :string})
      refute TypeTranslator.scalar?({:object, "User"})
    end
  end

  describe "custom_scalars/0" do
    test "returns list of custom scalar definitions" do
      scalars = TypeTranslator.custom_scalars()
      assert is_list(scalars)
    end
  end
end
