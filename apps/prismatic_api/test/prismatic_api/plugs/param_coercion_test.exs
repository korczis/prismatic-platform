defmodule PrismaticApi.Plugs.ParamCoercionTest do
  use ExUnit.Case, async: true

  alias PrismaticApi.Discovery.EndpointDef
  alias PrismaticApi.Plugs.ParamCoercion

  describe "coerce_to_type/2" do
    test "coerces string to string" do
      assert {:ok, "hello"} = ParamCoercion.coerce_to_type("hello", :string)
    end

    test "coerces string to integer" do
      assert {:ok, 123} = ParamCoercion.coerce_to_type("123", :integer)
      assert {:ok, -456} = ParamCoercion.coerce_to_type("-456", :integer)
    end

    test "returns error for invalid integer" do
      assert {:error, _} = ParamCoercion.coerce_to_type("abc", :integer)
      assert {:error, _} = ParamCoercion.coerce_to_type("12.34", :integer)
    end

    test "coerces string to float" do
      assert {:ok, 3.14} = ParamCoercion.coerce_to_type("3.14", :float)
      assert {:ok, -2.5} = ParamCoercion.coerce_to_type("-2.5", :float)
    end

    test "coerces integer to float" do
      assert {:ok, 5.0} = ParamCoercion.coerce_to_type(5, :float)
    end

    test "returns error for invalid float" do
      assert {:error, _} = ParamCoercion.coerce_to_type("abc", :float)
    end

    test "coerces string to boolean" do
      assert {:ok, true} = ParamCoercion.coerce_to_type("true", :boolean)
      assert {:ok, false} = ParamCoercion.coerce_to_type("false", :boolean)
      assert {:ok, true} = ParamCoercion.coerce_to_type("TRUE", :boolean)
      assert {:ok, false} = ParamCoercion.coerce_to_type("FALSE", :boolean)
      assert {:ok, true} = ParamCoercion.coerce_to_type("1", :boolean)
      assert {:ok, false} = ParamCoercion.coerce_to_type("0", :boolean)
    end

    test "coerces boolean to boolean" do
      assert {:ok, true} = ParamCoercion.coerce_to_type(true, :boolean)
      assert {:ok, false} = ParamCoercion.coerce_to_type(false, :boolean)
    end

    test "returns error for invalid boolean" do
      assert {:error, _} = ParamCoercion.coerce_to_type("maybe", :boolean)
    end

    test "coerces string to list (comma-separated)" do
      assert {:ok, ["a", "b", "c"]} = ParamCoercion.coerce_to_type("a,b,c", :list)
    end

    test "passes through list" do
      assert {:ok, [1, 2, 3]} = ParamCoercion.coerce_to_type([1, 2, 3], :list)
    end

    test "coerces string to datetime" do
      assert {:ok, %DateTime{}} = ParamCoercion.coerce_to_type("2026-01-31T12:00:00Z", :datetime)
    end

    test "returns error for invalid datetime" do
      assert {:error, _} = ParamCoercion.coerce_to_type("not-a-date", :datetime)
    end

    test "passes through maps" do
      assert {:ok, %{a: 1}} = ParamCoercion.coerce_to_type(%{a: 1}, :map)
    end
  end

  describe "coerce_value_auto/1" do
    test "coerces 'true' to boolean true" do
      assert true == ParamCoercion.coerce_value_auto("true")
    end

    test "coerces 'false' to boolean false" do
      assert false == ParamCoercion.coerce_value_auto("false")
    end

    test "coerces integer strings to integers" do
      assert 42 == ParamCoercion.coerce_value_auto("42")
      assert -10 == ParamCoercion.coerce_value_auto("-10")
    end

    test "coerces float strings to floats" do
      assert 3.14 == ParamCoercion.coerce_value_auto("3.14")
    end

    test "leaves other strings as strings" do
      assert "hello" == ParamCoercion.coerce_value_auto("hello")
    end

    test "passes through non-strings" do
      assert 42 == ParamCoercion.coerce_value_auto(42)
      assert [1, 2] == ParamCoercion.coerce_value_auto([1, 2])
    end
  end

  describe "extract_raw_params/2" do
    test "extracts query params for GET" do
      conn = %Plug.Conn{query_params: %{"key" => "value"}}
      assert %{"key" => "value"} = ParamCoercion.extract_raw_params(conn, :get)
    end

    test "merges query and body params for POST" do
      conn = %Plug.Conn{
        query_params: %{"q" => "query"},
        body_params: %{"b" => "body"}
      }

      result = ParamCoercion.extract_raw_params(conn, :post)
      assert result["q"] == "query"
      assert result["b"] == "body"
    end

    test "body params override query params for POST" do
      conn = %Plug.Conn{
        query_params: %{"key" => "from_query"},
        body_params: %{"key" => "from_body"}
      }

      result = ParamCoercion.extract_raw_params(conn, :post)
      assert result["key"] == "from_body"
    end
  end

  describe "build_function_args/2" do
    test "returns empty list for arity 0" do
      endpoint_def = %EndpointDef{
        module: TestModule,
        function: :test,
        arity: 0,
        app_name: "test",
        action_name: "test",
        http_method: :get,
        param_specs: []
      }

      assert {:ok, []} = ParamCoercion.build_function_args(endpoint_def, %{})
    end

    test "builds args from arity when param_specs is empty" do
      endpoint_def = %EndpointDef{
        module: TestModule,
        function: :test,
        arity: 1,
        app_name: "test",
        action_name: "test",
        http_method: :get,
        param_specs: [],
        has_opts_param: false
      }

      params = %{"id" => "123"}
      assert {:ok, [123]} = ParamCoercion.build_function_args(endpoint_def, params)
    end

    test "builds args with opts when has_opts_param is true" do
      endpoint_def = %EndpointDef{
        module: TestModule,
        function: :test,
        arity: 2,
        app_name: "test",
        action_name: "test",
        http_method: :get,
        param_specs: [],
        has_opts_param: true
      }

      params = %{"id" => "123", "extra" => "value"}
      assert {:ok, [123, opts]} = ParamCoercion.build_function_args(endpoint_def, params)
      assert Keyword.keyword?(opts)
    end
  end
end
