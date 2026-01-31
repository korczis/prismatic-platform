defmodule PrismaticApi.Types.MapperTest do
  use ExUnit.Case, async: true

  alias PrismaticApi.Types.Mapper
  alias OpenApiSpex.Schema

  describe "to_schema/1" do
    test "converts integer type" do
      type_ast = {:type, 0, :integer, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :integer} = schema
    end

    test "converts non_neg_integer type with minimum" do
      type_ast = {:type, 0, :non_neg_integer, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :integer, minimum: 0} = schema
    end

    test "converts pos_integer type with minimum 1" do
      type_ast = {:type, 0, :pos_integer, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :integer, minimum: 1} = schema
    end

    test "converts float type" do
      type_ast = {:type, 0, :float, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :number, format: "float"} = schema
    end

    test "converts boolean type" do
      type_ast = {:type, 0, :boolean, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :boolean} = schema
    end

    test "converts atom type to string" do
      type_ast = {:type, 0, :atom, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :string, format: "atom"} = schema
    end

    test "converts binary type to string" do
      type_ast = {:type, 0, :binary, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :string} = schema
    end

    test "converts term type to generic object" do
      type_ast = {:type, 0, :term, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :object, additionalProperties: true} = schema
    end

    test "converts any type to generic object" do
      type_ast = {:type, 0, :any, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :object, additionalProperties: true} = schema
    end

    test "converts nil type" do
      type_ast = {:type, 0, :nil, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :null} = schema
    end

    test "converts literal atom" do
      type_ast = {:atom, 0, :success}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :string, enum: ["success"]} = schema
    end
  end

  describe "list types" do
    test "converts empty list type to array" do
      type_ast = {:type, 0, :list, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :array} = schema
    end

    test "converts list(integer) to array of integers" do
      type_ast = {:type, 0, :list, [{:type, 0, :integer, []}]}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :array, items: %Schema{type: :integer}} = schema
    end

    test "converts nonempty_list with minItems 1" do
      type_ast = {:type, 0, :nonempty_list, [{:type, 0, :integer, []}]}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :array, items: %Schema{type: :integer}, minItems: 1} = schema
    end
  end

  describe "map types" do
    test "converts empty map to object" do
      type_ast = {:type, 0, :map, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :object, additionalProperties: true} = schema
    end

    test "converts map with :any to object with additionalProperties" do
      type_ast = {:type, 0, :map, :any}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :object, additionalProperties: true} = schema
    end

    test "converts keyword to object with additionalProperties" do
      type_ast = {:type, 0, :keyword, []}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :object, additionalProperties: true} = schema
    end
  end

  describe "tuple types" do
    test "converts tuple :any to array" do
      type_ast = {:type, 0, :tuple, :any}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :array, description: "Tuple (any)"} = schema
    end

    test "converts tuple with elements to fixed-size array" do
      type_ast = {:type, 0, :tuple, [{:type, 0, :integer, []}, {:type, 0, :binary, []}]}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :array, minItems: 2, maxItems: 2} = schema
    end
  end

  describe "remote types" do
    test "converts String.t() to string" do
      type_ast = {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :string} = schema
    end

    test "converts DateTime.t() to string with date-time format" do
      type_ast = {:remote_type, 0, [{:atom, 0, DateTime}, {:atom, 0, :t}, []]}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :string, format: "date-time"} = schema
    end

    test "converts Date.t() to string with date format" do
      type_ast = {:remote_type, 0, [{:atom, 0, Date}, {:atom, 0, :t}, []]}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :string, format: "date"} = schema
    end

    test "converts URI.t() to string with uri format" do
      type_ast = {:remote_type, 0, [{:atom, 0, URI}, {:atom, 0, :t}, []]}
      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :string, format: "uri"} = schema
    end
  end

  describe "union types" do
    test "converts union of literal atoms to enum" do
      type_ast =
        {:type, 0, :union, [{:atom, 0, :ok}, {:atom, 0, :error}, {:atom, 0, :pending}]}

      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :string, enum: enum_values} = schema
      assert Enum.sort(enum_values) == Enum.sort(["ok", "error", "pending"])
    end

    test "converts nullable pattern (t | nil) to nullable schema" do
      type_ast =
        {:type, 0, :union, [{:type, 0, :binary, []}, {:type, 0, :nil, []}]}

      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{type: :string, nullable: true} = schema
    end

    test "unwraps {:ok, t} | {:error, _} pattern" do
      ok_tuple = {:type, 0, :tuple, [{:atom, 0, :ok}, {:type, 0, :binary, []}]}
      error_tuple = {:type, 0, :tuple, [{:atom, 0, :error}, {:type, 0, :atom, []}]}
      type_ast = {:type, 0, :union, [ok_tuple, error_tuple]}

      {:ok, schema} = Mapper.to_schema(type_ast)
      # Should unwrap to the success type (string)
      assert %Schema{type: :string} = schema
    end

    test "converts general union to oneOf" do
      type_ast =
        {:type, 0, :union, [{:type, 0, :integer, []}, {:type, 0, :binary, []}]}

      {:ok, schema} = Mapper.to_schema(type_ast)
      assert %Schema{oneOf: one_of_schemas} = schema
      assert length(one_of_schemas) == 2
    end
  end

  describe "contains_pid?/1" do
    test "returns true for pid type" do
      type_ast = {:type, 0, :pid, []}
      assert Mapper.contains_pid?(type_ast)
    end

    test "returns true for erlang:pid() remote type" do
      type_ast = {:remote_type, 0, [{:atom, 0, :erlang}, {:atom, 0, :pid}, []]}
      assert Mapper.contains_pid?(type_ast)
    end

    test "returns true for list containing pid" do
      type_ast = {:type, 0, :list, [{:type, 0, :pid, []}]}
      assert Mapper.contains_pid?(type_ast)
    end

    test "returns false for non-pid types" do
      type_ast = {:type, 0, :integer, []}
      refute Mapper.contains_pid?(type_ast)
    end

    test "returns false for nil" do
      refute Mapper.contains_pid?(nil)
    end
  end

  describe "unwrap_ok_error/1" do
    test "extracts success type from {:ok, t} | {:error, _}" do
      ok_tuple = {:type, 0, :tuple, [{:atom, 0, :ok}, {:type, 0, :binary, []}]}
      error_tuple = {:type, 0, :tuple, [{:atom, 0, :error}, {:type, 0, :atom, []}]}
      type_ast = {:type, 0, :union, [ok_tuple, error_tuple]}

      result = Mapper.unwrap_ok_error(type_ast)
      assert {:type, 0, :binary, []} = result
    end

    test "returns original type if not ok/error pattern" do
      type_ast = {:type, 0, :binary, []}
      result = Mapper.unwrap_ok_error(type_ast)
      assert type_ast == result
    end
  end

  describe "to_schema!/1" do
    test "returns schema on success" do
      type_ast = {:type, 0, :integer, []}
      schema = Mapper.to_schema!(type_ast)
      assert %Schema{type: :integer} = schema
    end

    test "returns fallback object on error" do
      # Invalid type_ast should still return something
      schema = Mapper.to_schema!(:invalid)
      assert %Schema{type: :object, additionalProperties: true} = schema
    end
  end
end
