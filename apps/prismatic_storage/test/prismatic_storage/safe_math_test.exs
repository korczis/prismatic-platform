defmodule PrismaticStorage.SafeMathTest do
  use ExUnit.Case, async: true
  doctest PrismaticStorage.SafeMath

  alias PrismaticStorage.SafeMath

  describe "safe_round/2" do
    test "rounds a float to given precision" do
      assert SafeMath.safe_round(3.14159, 2) == 3.14
      assert SafeMath.safe_round(3.14159, 0) == 3.0
    end

    test "returns 0.0 for nil or invalid input" do
      assert SafeMath.safe_round(nil, 2) == 0.0
      assert SafeMath.safe_round("invalid", 2) == 0.0
    end
  end

  describe "safe_divide/3" do
    test "divides two numbers safely" do
      assert SafeMath.safe_divide(10, 2) == 5.0
      assert SafeMath.safe_divide(10, 4) == 2.5
    end

    test "returns default on zero division" do
      assert SafeMath.safe_divide(10, 0, 42) == 42
      assert SafeMath.safe_divide(10, 0) == 0.0
    end

    test "returns default on invalid input" do
      assert SafeMath.safe_divide("bad", 2, 99) == 99
      assert SafeMath.safe_divide(10, "bad", 99) == 99
    end
  end

  describe "bytes_to_mb/2" do
    test "converts bytes to megabytes" do
      assert SafeMath.bytes_to_mb(1_048_576) == 1.0
      assert SafeMath.bytes_to_mb(2_097_152, 3) == 2.0
    end

    test "handles zero and invalid input" do
      assert SafeMath.bytes_to_mb(0) == 0.0
      assert SafeMath.bytes_to_mb(nil) == 0.0
    end
  end

  describe "safe_percentage/3" do
    test "calculates percentage safely" do
      assert SafeMath.safe_percentage(50, 200) == 25.0
      assert SafeMath.safe_percentage(1, 3, 1) == 33.3
    end

    test "returns 0.0 for zero or invalid total" do
      assert SafeMath.safe_percentage(10, 0) == 0.0
      assert SafeMath.safe_percentage(10, nil) == 0.0
    end
  end

  describe "format_large_number/1" do
    test "formats numbers with K/M suffixes" do
      assert SafeMath.format_large_number(1_500_000) == "1.5M"
      assert SafeMath.format_large_number(12_000) == "12.0K"
      assert SafeMath.format_large_number(999) == "999"
    end

    test "returns 0 for invalid input" do
      assert SafeMath.format_large_number(nil) == "0"
      assert SafeMath.format_large_number("bad") == "0"
    end
  end
end
