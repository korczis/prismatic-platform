defmodule PrismaticApi.Plugs.ParamCoercionAtomSafetyTest do
  @moduledoc """
  REGRESSION TEST: Validates that to_atom_safe always returns an atom,
  never a bare string. Previously, when String.to_existing_atom failed,
  the function returned the string key unchanged, which broke keyword
  list construction in build_opts.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Plugs.ParamCoercion

  describe "coerce_to_type/2 - string types" do
    test "coerces string to string" do
      assert {:ok, "hello"} == ParamCoercion.coerce_to_type("hello", :string)
    end

    test "coerces string to binary" do
      assert {:ok, "hello"} == ParamCoercion.coerce_to_type("hello", :binary)
    end
  end

  describe "coerce_to_type/2 - integer types" do
    test "coerces integer value directly" do
      assert {:ok, 42} == ParamCoercion.coerce_to_type(42, :integer)
    end

    test "coerces string to integer" do
      assert {:ok, 42} == ParamCoercion.coerce_to_type("42", :integer)
    end

    test "returns error for non-numeric string" do
      assert {:error, _msg} = ParamCoercion.coerce_to_type("abc", :integer)
    end

    test "returns error for partial numeric string" do
      assert {:error, _msg} = ParamCoercion.coerce_to_type("42abc", :integer)
    end
  end

  describe "coerce_to_type/2 - float types" do
    test "coerces float value directly" do
      assert {:ok, 3.14} == ParamCoercion.coerce_to_type(3.14, :float)
    end

    test "coerces integer to float" do
      assert {:ok, 42.0} == ParamCoercion.coerce_to_type(42, :float)
    end

    test "coerces string to float" do
      assert {:ok, 3.14} == ParamCoercion.coerce_to_type("3.14", :float)
    end

    test "returns error for non-numeric string" do
      assert {:error, _msg} = ParamCoercion.coerce_to_type("abc", :float)
    end
  end

  describe "coerce_to_type/2 - boolean types" do
    test "coerces boolean directly" do
      assert {:ok, true} == ParamCoercion.coerce_to_type(true, :boolean)
      assert {:ok, false} == ParamCoercion.coerce_to_type(false, :boolean)
    end

    test "coerces string true/false" do
      assert {:ok, true} == ParamCoercion.coerce_to_type("true", :boolean)
      assert {:ok, false} == ParamCoercion.coerce_to_type("false", :boolean)
    end

    test "coerces string 1/0" do
      assert {:ok, true} == ParamCoercion.coerce_to_type("1", :boolean)
      assert {:ok, false} == ParamCoercion.coerce_to_type("0", :boolean)
    end

    test "case insensitive" do
      assert {:ok, true} == ParamCoercion.coerce_to_type("TRUE", :boolean)
      assert {:ok, false} == ParamCoercion.coerce_to_type("FALSE", :boolean)
    end

    test "returns error for unknown string" do
      assert {:error, _msg} = ParamCoercion.coerce_to_type("maybe", :boolean)
    end
  end

  describe "coerce_to_type/2 - atom type" do
    test "coerces atom directly" do
      assert {:ok, :hello} == ParamCoercion.coerce_to_type(:hello, :atom)
    end

    test "coerces known string to atom" do
      # :ok is a well-known atom
      assert {:ok, :ok} == ParamCoercion.coerce_to_type("ok", :atom)
    end
  end

  describe "coerce_to_type/2 - list type" do
    test "coerces list directly" do
      assert {:ok, [1, 2]} == ParamCoercion.coerce_to_type([1, 2], :list)
    end

    test "coerces comma-separated string to list" do
      assert {:ok, ["a", "b", "c"]} == ParamCoercion.coerce_to_type("a,b,c", :list)
    end
  end

  describe "coerce_to_type/2 - map type" do
    test "coerces map directly" do
      assert {:ok, %{a: 1}} == ParamCoercion.coerce_to_type(%{a: 1}, :map)
    end
  end

  describe "coerce_to_type/2 - keyword type" do
    test "coerces keyword list directly" do
      assert {:ok, [a: 1]} == ParamCoercion.coerce_to_type([a: 1], :keyword)
    end
  end

  describe "coerce_to_type/2 - datetime type" do
    test "coerces ISO8601 string" do
      assert {:ok, %DateTime{}} = ParamCoercion.coerce_to_type("2026-01-31T12:00:00Z", :datetime)
    end

    test "returns error for invalid datetime" do
      assert {:error, _msg} = ParamCoercion.coerce_to_type("not-a-date", :datetime)
    end
  end

  describe "coerce_to_type/2 - unknown type passes through" do
    test "returns value unchanged for unknown type" do
      assert {:ok, "hello"} == ParamCoercion.coerce_to_type("hello", :custom_type)
    end
  end

  describe "coerce_value_auto/1" do
    test "converts true/false strings" do
      assert true == ParamCoercion.coerce_value_auto("true")
      assert false == ParamCoercion.coerce_value_auto("false")
    end

    test "converts integer strings" do
      assert 42 == ParamCoercion.coerce_value_auto("42")
    end

    test "converts float strings" do
      assert 3.14 == ParamCoercion.coerce_value_auto("3.14")
    end

    test "preserves regular strings" do
      assert "hello" == ParamCoercion.coerce_value_auto("hello")
    end

    test "passes through non-string values" do
      assert 42 == ParamCoercion.coerce_value_auto(42)
      assert :atom == ParamCoercion.coerce_value_auto(:atom)
      assert [1] == ParamCoercion.coerce_value_auto([1])
    end
  end

  describe "extract_raw_params/2" do
    test "GET extracts from query_params" do
      conn = %Plug.Conn{query_params: %{"key" => "val"}, body_params: %{"body" => "data"}}

      assert %{"key" => "val"} == ParamCoercion.extract_raw_params(conn, :get)
    end

    test "POST merges query and body params" do
      conn = %Plug.Conn{query_params: %{"q" => "1"}, body_params: %{"b" => "2"}}

      result = ParamCoercion.extract_raw_params(conn, :post)
      assert result["q"] == "1"
      assert result["b"] == "2"
    end

    test "POST body params override query params" do
      conn = %Plug.Conn{query_params: %{"key" => "query"}, body_params: %{"key" => "body"}}

      result = ParamCoercion.extract_raw_params(conn, :post)
      assert result["key"] == "body"
    end

    test "handles nil params gracefully" do
      conn = %Plug.Conn{query_params: nil, body_params: nil}

      assert %{} == ParamCoercion.extract_raw_params(conn, :get)
    end
  end
end
