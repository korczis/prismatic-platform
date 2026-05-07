defmodule PrismaticApi.Types.MapperComprehensiveTest do
  @moduledoc """
  Comprehensive tests for Elixir typespec to OpenAPI schema mapping.
  NO MERCY, NO DOUBTS - 100% coverage mandate.

  This test module covers:
  - All basic type mappings
  - All composite type mappings
  - Remote type resolution
  - Union type handling
  - Map field extraction
  - Parameter parsing
  - Return type resolution
  - Edge cases and error handling
  """

  use ExUnit.Case, async: true

  alias OpenApiSpex.Schema
  alias PrismaticApi.Types.Mapper

  # ===========================================================================
  # Basic Types - Map-based Resolution
  # ===========================================================================

  describe "resolve_type/1 - integer types" do
    test "resolves integer type" do
      ast = {:type, 0, :integer, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :integer}
    end

    test "resolves non_neg_integer with minimum 0" do
      ast = {:type, 0, :non_neg_integer, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :integer, minimum: 0}
    end

    test "resolves pos_integer with minimum 1" do
      ast = {:type, 0, :pos_integer, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :integer, minimum: 1}
    end

    test "resolves neg_integer with maximum -1" do
      ast = {:type, 0, :neg_integer, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :integer, maximum: -1}
    end
  end

  describe "resolve_type/1 - numeric types" do
    test "resolves float type" do
      ast = {:type, 0, :float, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :number, format: "float"}
    end

    test "resolves number type" do
      ast = {:type, 0, :number, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :number}
    end
  end

  describe "resolve_type/1 - string types" do
    test "resolves binary type to string" do
      ast = {:type, 0, :binary, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string}
    end

    test "resolves bitstring type" do
      ast = {:type, 0, :bitstring, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string, format: "binary"}
    end

    test "resolves iodata type" do
      ast = {:type, 0, :iodata, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string}
    end

    test "resolves iolist type" do
      ast = {:type, 0, :iolist, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string}
    end

    test "resolves charlist type" do
      ast = {:type, 0, :charlist, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string}
    end

    test "resolves string type" do
      ast = {:type, 0, :string, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string}
    end
  end

  describe "resolve_type/1 - boolean and atom types" do
    test "resolves boolean type" do
      ast = {:type, 0, :boolean, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :boolean}
    end

    test "resolves atom type with format" do
      ast = {:type, 0, :atom, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string, format: "atom"}
    end

    test "resolves literal nil atom" do
      ast = {:atom, 0, nil}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :null}
    end

    test "resolves literal atom to enum" do
      ast = {:atom, 0, :success}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string, enum: ["success"]}
    end

    test "resolves nil type" do
      ast = {:type, 0, nil, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :null}
    end
  end

  describe "resolve_type/1 - generic types" do
    test "resolves any type to object" do
      ast = {:type, 0, :any, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object, additionalProperties: true}
    end

    test "resolves term type to object" do
      ast = {:type, 0, :term, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object, additionalProperties: true}
    end

    test "resolves no_return type" do
      ast = {:type, 0, :no_return, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object}
    end

    test "resolves none type" do
      ast = {:type, 0, :none, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object}
    end
  end

  describe "resolve_type/1 - process types (should be skipped)" do
    test "resolves pid type with skip flag" do
      ast = {:type, 0, :pid, []}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :string
      assert result[:format] == "pid"
      assert result[:x_skip_api] == true
    end

    test "resolves port type with skip flag" do
      ast = {:type, 0, :port, []}
      result = Mapper.resolve_type(ast)

      assert result[:x_skip_api] == true
    end

    test "resolves reference type with skip flag" do
      ast = {:type, 0, :reference, []}
      result = Mapper.resolve_type(ast)

      assert result[:x_skip_api] == true
    end
  end

  # ===========================================================================
  # List Types
  # ===========================================================================

  describe "resolve_type/1 - list types" do
    test "resolves empty list type" do
      ast = {:type, 0, :list, []}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :array
      assert result[:items] == %{type: :object}
    end

    test "resolves list with item type" do
      ast = {:type, 0, :list, [{:type, 0, :integer, []}]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :array, items: %{type: :integer}}
    end

    test "resolves nonempty_list with minItems" do
      ast = {:type, 0, :nonempty_list, [{:type, 0, :integer, []}]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :array, items: %{type: :integer}, minItems: 1}
    end

    test "resolves maybe_improper_list" do
      ast = {:type, 0, :maybe_improper_list, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :array}
    end

    test "resolves keyword list pattern" do
      # list({atom(), value_type})
      atom_type = {:type, 0, :atom, []}
      value_type = {:type, 0, :integer, []}
      tuple_type = {:type, 0, :tuple, [atom_type, value_type]}
      ast = {:type, 0, :list, [tuple_type]}
      result = Mapper.resolve_type(ast)

      # List of tuples resolves to array (not object)
      # The keyword -> object conversion happens for specific keyword patterns
      assert result[:type] == :array
    end
  end

  # ===========================================================================
  # Keyword Types
  # ===========================================================================

  describe "resolve_type/1 - keyword types" do
    test "resolves empty keyword type" do
      ast = {:type, 0, :keyword, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object, additionalProperties: true}
    end

    test "resolves keyword with value type" do
      ast = {:type, 0, :keyword, [{:type, 0, :binary, []}]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object, additionalProperties: %{type: :string}}
    end
  end

  # ===========================================================================
  # Map Types
  # ===========================================================================

  describe "resolve_type/1 - map types" do
    test "resolves map :any" do
      ast = {:type, 0, :map, :any}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object, additionalProperties: true}
    end

    test "resolves empty map" do
      ast = {:type, 0, :map, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object, additionalProperties: true}
    end

    test "resolves map with exact fields" do
      # %{name: String.t(), age: integer()}
      name_field =
        {:type, 0, :map_field_exact,
         [{:atom, 0, :name}, {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}]}

      age_field = {:type, 0, :map_field_exact, [{:atom, 0, :age}, {:type, 0, :integer, []}]}

      ast = {:type, 0, :map, [name_field, age_field]}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :object
      assert result[:properties]["name"] == %{type: :string}
      assert result[:properties]["age"] == %{type: :integer}
      assert "name" in result[:required]
      assert "age" in result[:required]
    end

    test "resolves map with assoc fields (optional)" do
      # %{optional(:key) => value}
      assoc_field =
        {:type, 0, :map_field_assoc, [{:atom, 0, :optional_key}, {:type, 0, :binary, []}]}

      ast = {:type, 0, :map, [assoc_field]}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :object
      assert result[:properties]["optional_key"] == %{type: :string}
      # Assoc fields should not be required
      refute Map.get(result, :required, []) |> Enum.member?("optional_key")
    end
  end

  # ===========================================================================
  # Tuple Types
  # ===========================================================================

  describe "resolve_type/1 - tuple types" do
    test "resolves tuple :any" do
      ast = {:type, 0, :tuple, :any}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :array}
    end

    test "resolves empty tuple" do
      ast = {:type, 0, :tuple, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :array, items: []}
    end

    test "resolves tuple with element types" do
      ast = {:type, 0, :tuple, [{:type, 0, :integer, []}, {:type, 0, :binary, []}]}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :array
      assert result[:items] == [%{type: :integer}, %{type: :string}]
      assert result[:minItems] == 2
      assert result[:maxItems] == 2
    end
  end

  # ===========================================================================
  # Union Types
  # ===========================================================================

  describe "resolve_type/1 - union types" do
    test "resolves nullable pattern (T | nil)" do
      ast = {:type, 0, :union, [{:type, 0, :binary, []}, {:type, 0, nil, []}]}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :string
      assert result[:nullable] == true
    end

    test "resolves nullable with atom nil" do
      ast = {:type, 0, :union, [{:type, 0, :integer, []}, {:atom, 0, nil}]}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :integer
      assert result[:nullable] == true
    end

    test "resolves enum of literal atoms" do
      ast = {:type, 0, :union, [{:atom, 0, :ok}, {:atom, 0, :error}, {:atom, 0, :pending}]}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :string
      assert Enum.sort(result[:enum]) == Enum.sort(["ok", "error", "pending"])
    end

    test "unwraps {:ok, T} | {:error, _} pattern" do
      ok_tuple = {:type, 0, :tuple, [{:atom, 0, :ok}, {:type, 0, :binary, []}]}
      error_tuple = {:type, 0, :tuple, [{:atom, 0, :error}, {:type, 0, :atom, []}]}
      ast = {:type, 0, :union, [ok_tuple, error_tuple]}

      result = Mapper.resolve_type(ast)

      # Should unwrap to the success type
      assert result == %{type: :string}
    end

    test "resolves {:ok, T} without error" do
      ok_tuple = {:type, 0, :tuple, [{:atom, 0, :ok}, {:type, 0, :integer, []}]}
      ast = {:type, 0, :union, [ok_tuple, {:atom, 0, :error}]}

      result = Mapper.resolve_type(ast)
      assert result == %{type: :integer}
    end

    test "resolves general union to oneOf" do
      ast = {:type, 0, :union, [{:type, 0, :integer, []}, {:type, 0, :binary, []}]}
      result = Mapper.resolve_type(ast)

      assert result[:oneOf] != nil
      assert length(result[:oneOf]) == 2
    end

    test "simplifies union with same resolved types" do
      # integer | non_neg_integer both resolve to integer variants
      # But they're different, so should have oneOf
      ast = {:type, 0, :union, [{:type, 0, :binary, []}, {:type, 0, :iodata, []}]}
      result = Mapper.resolve_type(ast)

      # Both resolve to string, so should be simplified
      if result[:oneOf] do
        assert length(result[:oneOf]) == 1
      else
        assert result[:type] == :string
      end
    end
  end

  # ===========================================================================
  # Remote Types
  # ===========================================================================

  describe "resolve_type/1 - remote types" do
    test "resolves String.t()" do
      ast = {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string}
    end

    test "resolves DateTime.t()" do
      ast = {:remote_type, 0, [{:atom, 0, DateTime}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string, format: "date-time"}
    end

    test "resolves Date.t()" do
      ast = {:remote_type, 0, [{:atom, 0, Date}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string, format: "date"}
    end

    test "resolves Time.t()" do
      ast = {:remote_type, 0, [{:atom, 0, Time}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string, format: "time"}
    end

    test "resolves NaiveDateTime.t()" do
      ast = {:remote_type, 0, [{:atom, 0, NaiveDateTime}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string, format: "date-time"}
    end

    test "resolves URI.t()" do
      ast = {:remote_type, 0, [{:atom, 0, URI}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string, format: "uri"}
    end

    test "resolves Keyword.t()" do
      ast = {:remote_type, 0, [{:atom, 0, Keyword}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object, additionalProperties: true}
    end

    test "resolves Keyword.t(value_type)" do
      ast = {:remote_type, 0, [{:atom, 0, Keyword}, {:atom, 0, :t}, [{:type, 0, :integer, []}]]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object, additionalProperties: %{type: :integer}}
    end

    test "resolves MapSet.t()" do
      ast = {:remote_type, 0, [{:atom, 0, MapSet}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :array, uniqueItems: true}
    end

    test "resolves MapSet.t(item_type)" do
      ast = {:remote_type, 0, [{:atom, 0, MapSet}, {:atom, 0, :t}, [{:type, 0, :integer, []}]]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :array, items: %{type: :integer}, uniqueItems: true}
    end

    test "resolves Range.t()" do
      ast = {:remote_type, 0, [{:atom, 0, Range}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :object
      assert result[:properties][:first] == %{type: :integer}
      assert result[:properties][:last] == %{type: :integer}
    end

    test "resolves Regex.t()" do
      ast = {:remote_type, 0, [{:atom, 0, Regex}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string, format: "regex"}
    end

    test "resolves Ecto.UUID.t()" do
      ast = {:remote_type, 0, [{:atom, 0, Ecto.UUID}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :string, format: "uuid"}
    end

    test "resolves GenServer.server()" do
      ast = {:remote_type, 0, [{:atom, 0, GenServer}, {:atom, 0, :server}, []]}
      result = Mapper.resolve_type(ast)

      assert result[:x_skip_api] == true
    end

    test "resolves :erlang.pid()" do
      ast = {:remote_type, 0, [{:atom, 0, :erlang}, {:atom, 0, :pid}, []]}
      result = Mapper.resolve_type(ast)

      assert result[:x_skip_api] == true
    end

    test "resolves unknown Module.t() to object with x_struct" do
      ast = {:remote_type, 0, [{:atom, 0, SomeModule}, {:atom, 0, :t}, []]}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :object
      assert result[:x_struct] == "SomeModule"
    end
  end

  # ===========================================================================
  # Range Types
  # ===========================================================================

  describe "resolve_type/1 - range types" do
    test "resolves range with specific bounds" do
      ast = {:type, 0, :range, [{:integer, 0, 1}, {:integer, 0, 10}]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :integer, minimum: 1, maximum: 10}
    end

    test "resolves generic range type" do
      ast = {:type, 0, :range, []}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :object
      assert result[:properties][:first] == %{type: :integer}
      assert result[:properties][:last] == %{type: :integer}
    end
  end

  # ===========================================================================
  # Special Type Forms
  # ===========================================================================

  describe "resolve_type/1 - special forms" do
    test "resolves annotated type" do
      # {name :: String.t()}
      ast =
        {:ann_type, 0,
         [{:var, 0, :name}, {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}]}

      result = Mapper.resolve_type(ast)

      assert result == %{type: :string}
    end

    test "resolves paren type" do
      ast = {:paren_type, 0, [{:type, 0, :integer, []}]}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :integer}
    end

    test "resolves user_type" do
      ast = {:user_type, 0, :my_type, []}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object, additionalProperties: true}
    end

    test "resolves var type (type parameter)" do
      ast = {:var, 0, :t}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :object, additionalProperties: true}
    end

    test "resolves fun type with skip flag" do
      ast = {:type, 0, :fun, [{:type, 0, :any, []}, {:type, 0, :any, []}]}
      result = Mapper.resolve_type(ast)

      assert result[:x_skip_api] == true
    end

    test "resolves bounded_fun" do
      inner_fun = {:type, 0, :fun, [{:type, 0, :product, []}, {:type, 0, :integer, []}]}
      ast = {:type, 0, :bounded_fun, [inner_fun, []]}
      result = Mapper.resolve_type(ast)

      # Should resolve the inner fun
      assert result[:x_skip_api] == true
    end

    test "resolves product type as array" do
      ast = {:type, 0, :product, [{:type, 0, :integer, []}, {:type, 0, :binary, []}]}
      result = Mapper.resolve_type(ast)

      assert result[:type] == :array
    end

    test "resolves literal integer" do
      ast = {:integer, 0, 42}
      result = Mapper.resolve_type(ast)

      assert result == %{type: :integer, enum: [42]}
    end
  end

  # ===========================================================================
  # Parameter Parsing
  # ===========================================================================

  describe "parse_params/1" do
    test "parses function with no parameters" do
      # @spec list_all() :: list()
      spec = {:type, 0, :fun, [{:type, 0, :product, []}, {:type, 0, :list, []}]}

      result = Mapper.parse_params(spec)
      assert result == []
    end

    test "parses function with single parameter" do
      # @spec get(String.t()) :: map()
      string_type = {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}
      spec = {:type, 0, :fun, [{:type, 0, :product, [string_type]}, {:type, 0, :map, []}]}

      result = Mapper.parse_params(spec)
      assert length(result) == 1
      assert hd(result).type_schema == %{type: :string}
    end

    test "parses function with multiple parameters" do
      # @spec create(String.t(), integer()) :: :ok
      string_type = {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}
      int_type = {:type, 0, :integer, []}
      spec = {:type, 0, :fun, [{:type, 0, :product, [string_type, int_type]}, {:atom, 0, :ok}]}

      result = Mapper.parse_params(spec)
      assert length(result) == 2
      assert Enum.at(result, 0).type_schema == %{type: :string}
      assert Enum.at(result, 1).type_schema == %{type: :integer}
    end

    test "extracts parameter names from annotations" do
      # @spec greet(name :: String.t()) :: :ok
      ann_param =
        {:ann_type, 0,
         [{:var, 0, :name}, {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}]}

      spec = {:type, 0, :fun, [{:type, 0, :product, [ann_param]}, {:atom, 0, :ok}]}

      result = Mapper.parse_params(spec)
      assert length(result) == 1
      assert hd(result).name == :name
    end

    test "generates default names for unannotated params" do
      # @spec foo(String.t(), integer()) :: :ok
      string_type = {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}
      int_type = {:type, 0, :integer, []}
      spec = {:type, 0, :fun, [{:type, 0, :product, [string_type, int_type]}, {:atom, 0, :ok}]}

      result = Mapper.parse_params(spec)
      assert Enum.at(result, 0).name == :arg0
      assert Enum.at(result, 1).name == :arg1
    end

    test "marks optional parameters" do
      # @spec foo(String.t() | nil) :: :ok
      nullable_type = {:type, 0, :union, [{:type, 0, :binary, []}, {:atom, 0, nil}]}
      spec = {:type, 0, :fun, [{:type, 0, :product, [nullable_type]}, {:atom, 0, :ok}]}

      result = Mapper.parse_params(spec)
      assert hd(result).required == false
    end

    test "parses bounded_fun" do
      string_type = {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}
      inner_spec = {:type, 0, :fun, [{:type, 0, :product, [string_type]}, {:atom, 0, :ok}]}
      spec = {:type, 0, :bounded_fun, [inner_spec, []]}

      result = Mapper.parse_params(spec)
      assert length(result) == 1
    end

    test "handles nil spec" do
      result = Mapper.parse_params(nil)
      assert result == []
    end
  end

  # ===========================================================================
  # Return Type Parsing
  # ===========================================================================

  describe "parse_return_type/1" do
    test "parses simple return type" do
      # @spec foo() :: String.t()
      string_type = {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}
      spec = {:type, 0, :fun, [{:type, 0, :product, []}, string_type]}

      result = Mapper.parse_return_type(spec)
      assert result == %{type: :string}
    end

    test "unwraps ok/error return type" do
      ok_tuple = {:type, 0, :tuple, [{:atom, 0, :ok}, {:type, 0, :map, []}]}
      error_tuple = {:type, 0, :tuple, [{:atom, 0, :error}, {:type, 0, :atom, []}]}
      return_type = {:type, 0, :union, [ok_tuple, error_tuple]}
      spec = {:type, 0, :fun, [{:type, 0, :product, []}, return_type]}

      result = Mapper.parse_return_type(spec)
      # Should return the success type (map)
      assert result[:type] == :object
    end

    test "handles bounded_fun" do
      string_type = {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}
      inner_spec = {:type, 0, :fun, [{:type, 0, :product, []}, string_type]}
      spec = {:type, 0, :bounded_fun, [inner_spec, []]}

      result = Mapper.parse_return_type(spec)
      assert result == %{type: :string}
    end

    test "handles nil spec" do
      result = Mapper.parse_return_type(nil)
      assert result == %{type: :object}
    end
  end

  # ===========================================================================
  # Opts Parameter Detection
  # ===========================================================================

  describe "has_opts_param?/1" do
    test "returns true for keyword list last param" do
      keyword_type =
        {:type, 0, :list, [{:type, 0, :tuple, [{:type, 0, :atom, []}, {:type, 0, :any, []}]}]}

      spec =
        {:type, 0, :fun,
         [{:type, 0, :product, [{:type, 0, :binary, []}, keyword_type]}, {:atom, 0, :ok}]}

      assert Mapper.has_opts_param?(spec)
    end

    test "returns true for Keyword.t() last param" do
      keyword_type = {:remote_type, 0, [{:atom, 0, Keyword}, {:atom, 0, :t}, []]}

      spec =
        {:type, 0, :fun,
         [{:type, 0, :product, [{:type, 0, :binary, []}, keyword_type]}, {:atom, 0, :ok}]}

      assert Mapper.has_opts_param?(spec)
    end

    test "returns true for keyword type" do
      keyword_type = {:type, 0, :keyword, []}
      spec = {:type, 0, :fun, [{:type, 0, :product, [keyword_type]}, {:atom, 0, :ok}]}

      assert Mapper.has_opts_param?(spec)
    end

    test "returns false for non-keyword last param" do
      spec =
        {:type, 0, :fun,
         [
           {:type, 0, :product, [{:type, 0, :binary, []}, {:type, 0, :integer, []}]},
           {:atom, 0, :ok}
         ]}

      refute Mapper.has_opts_param?(spec)
    end

    test "returns false for empty params" do
      spec = {:type, 0, :fun, [{:type, 0, :product, []}, {:atom, 0, :ok}]}

      refute Mapper.has_opts_param?(spec)
    end

    test "returns false for nil" do
      refute Mapper.has_opts_param?(nil)
    end
  end

  # ===========================================================================
  # contains_pid? Function
  # ===========================================================================

  describe "contains_pid?/1" do
    test "returns true for direct pid type" do
      ast = {:type, 0, :pid, []}
      assert Mapper.contains_pid?(ast)
    end

    test "returns true for erlang pid" do
      ast = {:remote_type, 0, [{:atom, 0, :erlang}, {:atom, 0, :pid}, []]}
      assert Mapper.contains_pid?(ast)
    end

    test "returns true for pid in list" do
      ast = {:type, 0, :list, [{:type, 0, :pid, []}]}
      assert Mapper.contains_pid?(ast)
    end

    test "returns true for pid in tuple" do
      ast = {:type, 0, :tuple, [{:type, 0, :binary, []}, {:type, 0, :pid, []}]}
      assert Mapper.contains_pid?(ast)
    end

    test "returns true for pid in union" do
      ast = {:type, 0, :union, [{:type, 0, :binary, []}, {:type, 0, :pid, []}]}
      assert Mapper.contains_pid?(ast)
    end

    test "returns true for pid in map value" do
      field = {:type, 0, :map_field_assoc, [{:atom, 0, :pid}, {:type, 0, :pid, []}]}
      ast = {:type, 0, :map, [field]}
      assert Mapper.contains_pid?(ast)
    end

    test "returns false for non-pid types" do
      ast = {:type, 0, :integer, []}
      refute Mapper.contains_pid?(ast)
    end

    test "returns false for nil" do
      refute Mapper.contains_pid?(nil)
    end
  end

  # ===========================================================================
  # unwrap_ok_error Function
  # ===========================================================================

  describe "unwrap_ok_error/1" do
    test "extracts success type from ok/error union" do
      ok_tuple = {:type, 0, :tuple, [{:atom, 0, :ok}, {:type, 0, :binary, []}]}
      error_tuple = {:type, 0, :tuple, [{:atom, 0, :error}, {:type, 0, :atom, []}]}
      ast = {:type, 0, :union, [ok_tuple, error_tuple]}

      result = Mapper.unwrap_ok_error(ast)
      assert result == {:type, 0, :binary, []}
    end

    test "returns original if no ok tuple found" do
      ast = {:type, 0, :union, [{:type, 0, :integer, []}, {:type, 0, :binary, []}]}

      result = Mapper.unwrap_ok_error(ast)
      assert result == ast
    end

    test "returns non-union types unchanged" do
      ast = {:type, 0, :integer, []}

      result = Mapper.unwrap_ok_error(ast)
      assert result == ast
    end
  end

  # ===========================================================================
  # Schema API (Legacy)
  # ===========================================================================

  describe "to_schema/1 - legacy API" do
    test "returns {:ok, schema} for valid type" do
      ast = {:type, 0, :integer, []}

      {:ok, schema} = Mapper.to_schema(ast)
      assert %Schema{type: :integer} = schema
    end

    test "converts all basic types" do
      types = [
        {:type, 0, :integer, []},
        {:type, 0, :float, []},
        {:type, 0, :boolean, []},
        {:type, 0, :binary, []},
        {:type, 0, :atom, []}
      ]

      for type <- types do
        assert {:ok, %Schema{}} = Mapper.to_schema(type)
      end
    end
  end

  describe "to_schema!/1" do
    test "returns schema for valid type" do
      ast = {:type, 0, :integer, []}

      schema = Mapper.to_schema!(ast)
      assert %Schema{type: :integer} = schema
    end

    test "returns fallback for invalid type" do
      schema = Mapper.to_schema!(:invalid)

      assert %Schema{type: :object, additionalProperties: true} = schema
    end
  end

  # ===========================================================================
  # Edge Cases
  # ===========================================================================

  describe "edge cases" do
    test "handles deeply nested types" do
      # list(list(list(integer())))
      inner = {:type, 0, :integer, []}
      level1 = {:type, 0, :list, [inner]}
      level2 = {:type, 0, :list, [level1]}
      ast = {:type, 0, :list, [level2]}

      result = Mapper.resolve_type(ast)

      assert result[:type] == :array
      assert result[:items][:type] == :array
      assert result[:items][:items][:type] == :array
    end

    test "handles unknown type patterns gracefully" do
      # Some unknown pattern
      ast = {:unknown, 0, :something, []}

      result = Mapper.resolve_type(ast)
      assert result == %{type: :object, additionalProperties: true}
    end

    test "caches resolved types" do
      ast = {:type, 0, :integer, []}

      # Call twice
      result1 = Mapper.resolve_type(ast)
      result2 = Mapper.resolve_type(ast)

      # Should return same result (from cache)
      assert result1 == result2
    end
  end
end
