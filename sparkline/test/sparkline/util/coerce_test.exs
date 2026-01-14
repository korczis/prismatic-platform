defmodule Sparkline.Util.CoerceTest do
  use ExUnit.Case, async: true

  alias Sparkline.Util.Coerce

  describe "to_float/2" do
    test "converts floats directly" do
      assert Coerce.to_float(3.14) == 3.14
      assert Coerce.to_float(0.0) == 0.0
      assert Coerce.to_float(-2.5) == -2.5
    end

    test "converts integers to floats" do
      assert Coerce.to_float(42) == 42.0
      assert Coerce.to_float(0) == 0.0
      assert Coerce.to_float(-10) == -10.0
    end

    test "converts Decimal to float" do
      decimal = Decimal.new("3.14")
      assert Coerce.to_float(decimal) == 3.14
    end

    test "parses float strings" do
      assert Coerce.to_float("3.14") == 3.14
      assert Coerce.to_float("0.001") == 0.001
      assert Coerce.to_float("-2.5") == -2.5
    end

    test "parses integer strings as floats" do
      # This is the critical fix for the mock provider bug
      assert Coerce.to_float("4") == 4.0
      assert Coerce.to_float("2024") == 2024.0
      assert Coerce.to_float("42") == 42.0
      assert Coerce.to_float("0") == 0.0
    end

    test "handles percentage strings" do
      assert Coerce.to_float("70%") == 0.7
      assert Coerce.to_float("100%") == 1.0
      assert Coerce.to_float("2.5%") == 0.025
    end

    test "handles currency strings" do
      assert Coerce.to_float("$0.01") == 0.01
      assert Coerce.to_float("$100.50") == 100.50
      assert Coerce.to_float("€50") == 50.0
      assert Coerce.to_float("£25.25") == 25.25
    end

    test "returns default for non-numeric strings" do
      assert Coerce.to_float("N/A", 0.0) == 0.0
      assert Coerce.to_float("n/a", 1.0) == 1.0
      assert Coerce.to_float("NA", 0.5) == 0.5
      assert Coerce.to_float("-", 99.0) == 99.0
      assert Coerce.to_float("--", 0.0) == 0.0
      assert Coerce.to_float("undefined", 0.0) == 0.0
      assert Coerce.to_float("null", 0.0) == 0.0
      assert Coerce.to_float("nil", 0.0) == 0.0
    end

    test "handles empty strings" do
      assert Coerce.to_float("", 5.0) == 5.0
      assert Coerce.to_float("   ", 10.0) == 10.0
    end

    test "handles nil" do
      assert Coerce.to_float(nil) == 0.0
      assert Coerce.to_float(nil, 42.0) == 42.0
    end

    test "handles other types with default" do
      assert Coerce.to_float(:atom, 1.0) == 1.0
      assert Coerce.to_float(%{}, 2.0) == 2.0
      assert Coerce.to_float([1, 2], 3.0) == 3.0
    end
  end

  describe "to_integer/2" do
    test "converts integers directly" do
      assert Coerce.to_integer(42) == 42
      assert Coerce.to_integer(0) == 0
      assert Coerce.to_integer(-10) == -10
    end

    test "truncates floats" do
      assert Coerce.to_integer(3.14) == 3
      assert Coerce.to_integer(3.99) == 3
      assert Coerce.to_integer(-2.5) == -2
    end

    test "parses integer strings" do
      assert Coerce.to_integer("42") == 42
      assert Coerce.to_integer("0") == 0
      assert Coerce.to_integer("-10") == -10
    end

    test "parses float strings and truncates" do
      assert Coerce.to_integer("3.14") == 3
      assert Coerce.to_integer("3.99") == 3
    end

    test "returns default for non-numeric" do
      assert Coerce.to_integer("N/A") == 0
      assert Coerce.to_integer("N/A", 99) == 99
      assert Coerce.to_integer(nil, 42) == 42
    end
  end

  describe "to_string/2" do
    test "returns strings directly" do
      assert Coerce.to_string("hello") == "hello"
      assert Coerce.to_string("") == ""
    end

    test "converts atoms" do
      assert Coerce.to_string(:atom) == "atom"
      assert Coerce.to_string(:ok) == "ok"
    end

    test "converts numbers" do
      assert Coerce.to_string(42) == "42"
      assert Coerce.to_string(3.14) == "3.14"
    end

    test "handles nil with default" do
      assert Coerce.to_string(nil) == ""
      assert Coerce.to_string(nil, "default") == "default"
    end
  end

  describe "to_boolean/1" do
    test "handles boolean values" do
      assert Coerce.to_boolean(true) == true
      assert Coerce.to_boolean(false) == false
    end

    test "handles string booleans" do
      assert Coerce.to_boolean("true") == true
      assert Coerce.to_boolean("false") == false
      assert Coerce.to_boolean("1") == true
      assert Coerce.to_boolean("0") == false
    end

    test "handles numeric booleans" do
      assert Coerce.to_boolean(1) == true
      assert Coerce.to_boolean(0) == false
    end

    test "handles nil and other values as false" do
      assert Coerce.to_boolean(nil) == false
      assert Coerce.to_boolean("") == false
      assert Coerce.to_boolean("unknown") == false
      assert Coerce.to_boolean(42) == false
    end
  end
end
