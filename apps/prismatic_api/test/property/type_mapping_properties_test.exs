defmodule PrismaticApi.Property.TypeMappingPropertiesTest do
  @moduledoc """
  Property-based tests for the type mapping system.

  Uses StreamData to verify invariants:
  - All valid typespec ASTs produce valid OpenAPI schemas
  - Type mapping is deterministic (same input -> same output)
  - Caching preserves correctness
  - Complex types resolve correctly
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticApi.Types.Mapper
  alias PrismaticApi.Types.TypeCache

  # ============================================================================
  # Generators for Typespec AST
  # ============================================================================

  @doc """
  Generator for basic Elixir type ASTs.
  """
  def basic_type_ast do
    one_of([
      constant({:type, 0, :integer, []}),
      constant({:type, 0, :float, []}),
      constant({:type, 0, :boolean, []}),
      constant({:type, 0, :atom, []}),
      constant({:type, 0, :binary, []}),
      constant({:type, 0, :any, []}),
      constant({:type, 0, :term, []}),
      constant({:type, 0, :pos_integer, []}),
      constant({:type, 0, :non_neg_integer, []}),
      constant({:type, 0, :neg_integer, []}),
      constant({:type, 0, :number, []}),
      constant({:type, 0, nil, []})
    ])
  end

  @doc """
  Generator for remote type ASTs (e.g., String.t()).
  """
  def remote_type_ast do
    one_of([
      constant({:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}),
      constant({:remote_type, 0, [{:atom, 0, DateTime}, {:atom, 0, :t}, []]}),
      constant({:remote_type, 0, [{:atom, 0, Date}, {:atom, 0, :t}, []]}),
      constant({:remote_type, 0, [{:atom, 0, Time}, {:atom, 0, :t}, []]}),
      constant({:remote_type, 0, [{:atom, 0, URI}, {:atom, 0, :t}, []]}),
      constant({:remote_type, 0, [{:atom, 0, Keyword}, {:atom, 0, :t}, []]}),
      constant({:remote_type, 0, [{:atom, 0, MapSet}, {:atom, 0, :t}, []]}),
      constant({:remote_type, 0, [{:atom, 0, Regex}, {:atom, 0, :t}, []]})
    ])
  end

  @doc """
  Generator for list type ASTs.
  """
  def list_type_ast do
    gen all(inner <- basic_type_ast()) do
      {:type, 0, :list, [inner]}
    end
  end

  @doc """
  Generator for map type ASTs.
  """
  def map_type_ast do
    one_of([
      constant({:type, 0, :map, []}),
      constant({:type, 0, :map, :any}),
      gen(
        all key <- atom(:alphanumeric),
            value <- basic_type_ast() do
          {:type, 0, :map, [{:type, 0, :map_field_exact, [{:atom, 0, key}, value]}]}
        end
      )
    ])
  end

  @doc """
  Generator for tuple type ASTs.
  """
  def tuple_type_ast do
    gen all(
          size <- integer(0..4),
          types <- list_of(basic_type_ast(), length: size)
        ) do
      {:type, 0, :tuple, types}
    end
  end

  @doc """
  Generator for union type ASTs.
  """
  def union_type_ast do
    gen all(types <- list_of(basic_type_ast(), min_length: 2, max_length: 4)) do
      {:type, 0, :union, types}
    end
  end

  @doc """
  Generator for literal atom ASTs.
  """
  def literal_atom_ast do
    gen all(atom_value <- atom(:alphanumeric)) do
      {:atom, 0, atom_value}
    end
  end

  @doc """
  Generator for any valid typespec AST.
  """
  def any_type_ast do
    frequency([
      {5, basic_type_ast()},
      {3, remote_type_ast()},
      {2, list_type_ast()},
      {2, map_type_ast()},
      {1, tuple_type_ast()},
      {1, union_type_ast()},
      {1, literal_atom_ast()}
    ])
  end

  @doc """
  Generator for ok/error union types.
  """
  def ok_error_union_ast do
    gen all(
          ok_type <- basic_type_ast(),
          error_type <- basic_type_ast()
        ) do
      {:type, 0, :union,
       [
         {:type, 0, :tuple, [{:atom, 0, :ok}, ok_type]},
         {:type, 0, :tuple, [{:atom, 0, :error}, error_type]}
       ]}
    end
  end

  @doc """
  Generator for nullable type ASTs (T | nil).
  Excludes nil type as inner type to avoid nil | nil edge case.
  """
  def nullable_type_ast do
    # Filter out nil types from inner type to avoid nil | nil edge case
    non_nil_basic_types = [
      constant({:type, 0, :integer, []}),
      constant({:type, 0, :float, []}),
      constant({:type, 0, :boolean, []}),
      constant({:type, 0, :atom, []}),
      constant({:type, 0, :binary, []}),
      constant({:type, 0, :any, []}),
      constant({:type, 0, :term, []}),
      constant({:type, 0, :pos_integer, []}),
      constant({:type, 0, :non_neg_integer, []}),
      constant({:type, 0, :neg_integer, []}),
      constant({:type, 0, :number, []})
    ]

    gen all(inner <- one_of(non_nil_basic_types)) do
      {:type, 0, :union, [inner, {:atom, 0, nil}]}
    end
  end

  # ============================================================================
  # Properties
  # ============================================================================

  describe "type resolution properties" do
    property "all basic types resolve to valid OpenAPI schemas" do
      check all(ast <- basic_type_ast(), max_runs: 100) do
        schema = Mapper.resolve_type(ast)
        assert is_map(schema)
        assert Map.has_key?(schema, :type)
        assert schema.type in [:integer, :number, :boolean, :string, :object, :array, :null]
      end
    end

    property "all remote types resolve to valid OpenAPI schemas" do
      check all(ast <- remote_type_ast(), max_runs: 50) do
        schema = Mapper.resolve_type(ast)
        assert is_map(schema)
        assert Map.has_key?(schema, :type)
      end
    end

    property "list types resolve to arrays" do
      check all(ast <- list_type_ast(), max_runs: 50) do
        schema = Mapper.resolve_type(ast)
        assert schema.type == :array
        assert Map.has_key?(schema, :items)
      end
    end

    property "map types resolve to objects" do
      check all(ast <- map_type_ast(), max_runs: 50) do
        schema = Mapper.resolve_type(ast)
        assert schema.type == :object
      end
    end

    property "tuple types resolve to arrays with fixed length" do
      check all(ast <- tuple_type_ast(), max_runs: 50) do
        schema = Mapper.resolve_type(ast)
        assert schema.type == :array

        {:type, _, :tuple, items} = ast

        if items != [] do
          assert Map.has_key?(schema, :minItems)
          assert Map.has_key?(schema, :maxItems)
          assert schema.minItems == length(items)
          assert schema.maxItems == length(items)
        end
      end
    end

    property "union types resolve to oneOf or simplified schemas" do
      check all(ast <- union_type_ast(), max_runs: 50) do
        schema = Mapper.resolve_type(ast)
        assert is_map(schema)
        # Union can resolve to oneOf, enum, or simplified type
        assert Map.has_key?(schema, :oneOf) or
                 Map.has_key?(schema, :enum) or
                 Map.has_key?(schema, :type)
      end
    end

    property "ok/error unions unwrap to the success type" do
      check all(ast <- ok_error_union_ast(), max_runs: 50) do
        schema = Mapper.resolve_type(ast)
        assert is_map(schema)
        # Should not have the tuple structure, just the inner type
        refute Map.has_key?(schema, :oneOf)
      end
    end

    property "nullable types have nullable: true" do
      check all(ast <- nullable_type_ast(), max_runs: 50) do
        schema = Mapper.resolve_type(ast)
        assert schema.nullable == true
      end
    end

    property "literal atoms resolve to string enums" do
      check all(ast <- literal_atom_ast(), max_runs: 50) do
        schema = Mapper.resolve_type(ast)
        assert schema.type == :string
        assert Map.has_key?(schema, :enum)
        assert is_list(schema.enum)
      end
    end
  end

  describe "type resolution determinism" do
    property "same input always produces same output" do
      check all(ast <- any_type_ast(), max_runs: 100) do
        result1 = Mapper.resolve_type(ast)
        result2 = Mapper.resolve_type(ast)
        assert result1 == result2
      end
    end

    property "caching does not affect correctness" do
      check all(ast <- any_type_ast(), max_runs: 50) do
        # Clear cache
        TypeCache.clear()

        # First call (cache miss)
        result1 = Mapper.resolve_type(ast)

        # Second call (cache hit)
        result2 = Mapper.resolve_type(ast)

        assert result1 == result2
      end
    end
  end

  describe "contains_pid? function" do
    property "basic types do not contain pid" do
      check all(ast <- basic_type_ast(), max_runs: 50) do
        refute Mapper.contains_pid?(ast)
      end
    end

    test "pid type returns true" do
      assert Mapper.contains_pid?({:type, 0, :pid, []})
    end

    test "nested pid in list returns true" do
      ast = {:type, 0, :list, [{:type, 0, :pid, []}]}
      assert Mapper.contains_pid?(ast)
    end

    test "nested pid in tuple returns true" do
      ast = {:type, 0, :tuple, [{:type, 0, :integer, []}, {:type, 0, :pid, []}]}
      assert Mapper.contains_pid?(ast)
    end

    test "nested pid in union returns true" do
      ast = {:type, 0, :union, [{:type, 0, :atom, []}, {:type, 0, :pid, []}]}
      assert Mapper.contains_pid?(ast)
    end
  end

  describe "unwrap_ok_error function" do
    property "unwraps ok/error unions correctly" do
      check all(ok_type <- basic_type_ast(), max_runs: 50) do
        ast =
          {:type, 0, :union,
           [
             {:type, 0, :tuple, [{:atom, 0, :ok}, ok_type]},
             {:type, 0, :tuple, [{:atom, 0, :error}, {:type, 0, :atom, []}]}
           ]}

        unwrapped = Mapper.unwrap_ok_error(ast)
        assert unwrapped == ok_type
      end
    end

    property "non-ok/error unions pass through unchanged" do
      check all(ast <- basic_type_ast(), max_runs: 50) do
        unwrapped = Mapper.unwrap_ok_error(ast)
        assert unwrapped == ast
      end
    end
  end

  describe "to_schema functions" do
    property "to_schema returns {:ok, schema} for valid types" do
      check all(ast <- any_type_ast(), max_runs: 50) do
        result = Mapper.to_schema(ast)
        assert {:ok, %OpenApiSpex.Schema{}} = result
      end
    end

    property "to_schema! returns schema directly" do
      check all(ast <- any_type_ast(), max_runs: 50) do
        schema = Mapper.to_schema!(ast)
        assert %OpenApiSpex.Schema{} = schema
      end
    end
  end

  describe "parse_params function" do
    test "parses function spec with parameters" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product,
            [
              {:type, 0, :binary, []},
              {:type, 0, :integer, []}
            ]},
           {:type, 0, :atom, []}
         ]}

      params = Mapper.parse_params(spec_ast)
      assert length(params) == 2
      assert Enum.at(params, 0).type_schema.type == :string
      assert Enum.at(params, 1).type_schema.type == :integer
    end

    test "parses empty product" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product, []},
           {:type, 0, :atom, []}
         ]}

      params = Mapper.parse_params(spec_ast)
      assert params == []
    end

    test "handles nil" do
      assert Mapper.parse_params(nil) == []
    end

    test "handles bounded_fun with constraints" do
      spec_ast =
        {:type, 0, :bounded_fun,
         [
           {:type, 0, :fun,
            [
              {:type, 0, :product, [{:type, 0, :binary, []}]},
              {:type, 0, :atom, []}
            ]},
           []
         ]}

      params = Mapper.parse_params(spec_ast)
      assert length(params) == 1
    end
  end

  describe "parse_return_type function" do
    test "extracts return type from function spec" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product, [{:type, 0, :binary, []}]},
           {:type, 0, :integer, []}
         ]}

      return_schema = Mapper.parse_return_type(spec_ast)
      assert return_schema.type == :integer
    end

    test "unwraps ok/error return types" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product, []},
           {:type, 0, :union,
            [
              {:type, 0, :tuple, [{:atom, 0, :ok}, {:type, 0, :map, []}]},
              {:type, 0, :tuple, [{:atom, 0, :error}, {:type, 0, :atom, []}]}
            ]}
         ]}

      return_schema = Mapper.parse_return_type(spec_ast)
      assert return_schema.type == :object
    end

    test "handles nil" do
      assert Mapper.parse_return_type(nil) == %{type: :object}
    end
  end

  describe "has_opts_param? function" do
    test "detects keyword list as last param" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product,
            [
              {:type, 0, :binary, []},
              {:type, 0, :keyword, []}
            ]},
           {:type, 0, :atom, []}
         ]}

      assert Mapper.has_opts_param?(spec_ast)
    end

    test "detects Keyword.t() as last param" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product,
            [
              {:type, 0, :binary, []},
              {:remote_type, 0, [{:atom, 0, Keyword}, {:atom, 0, :t}, []]}
            ]},
           {:type, 0, :atom, []}
         ]}

      assert Mapper.has_opts_param?(spec_ast)
    end

    test "returns false for non-opts last param" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product,
            [
              {:type, 0, :binary, []},
              {:type, 0, :integer, []}
            ]},
           {:type, 0, :atom, []}
         ]}

      refute Mapper.has_opts_param?(spec_ast)
    end

    test "handles nil" do
      refute Mapper.has_opts_param?(nil)
    end
  end
end
