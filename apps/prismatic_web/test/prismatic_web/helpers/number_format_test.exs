defmodule PrismaticWeb.Helpers.NumberFormatTest do
  @moduledoc """
  Pins the output of the formatter that replaced the `number` package.

  Every expected string below was produced by `number` 1.0.5
  (`Number.Delimit.number_to_delimited/2`, `Number.Currency.number_to_currency/2`)
  for the same input, so a change here is a visible change on a dashboard.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Helpers.NumberFormat

  doctest PrismaticWeb.Helpers.NumberFormat

  describe ~s{number_to_delimited/1 defaults (precision 2, "," delimiter, "." separator)} do
    test "returns nil for nil" do
      assert NumberFormat.number_to_delimited(nil) == nil
    end

    test "appends two decimal places to integers" do
      assert NumberFormat.number_to_delimited(0) == "0.00"
      assert NumberFormat.number_to_delimited(7) == "7.00"
      assert NumberFormat.number_to_delimited(999) == "999.00"
      assert NumberFormat.number_to_delimited(1000) == "1,000.00"
      assert NumberFormat.number_to_delimited(12_345_678) == "12,345,678.00"
      assert NumberFormat.number_to_delimited(184_650_000) == "184,650,000.00"
    end

    test "keeps the sign of negative integers outside the grouping" do
      assert NumberFormat.number_to_delimited(-1) == "-1.00"
      assert NumberFormat.number_to_delimited(-999) == "-999.00"
      assert NumberFormat.number_to_delimited(-1000) == "-1,000.00"
      assert NumberFormat.number_to_delimited(-123_456) == "-123,456.00"
    end

    test "rounds floats half-up to two places" do
      assert NumberFormat.number_to_delimited(998.999) == "999.00"
      assert NumberFormat.number_to_delimited(12_345_678.05) == "12,345,678.05"
      assert NumberFormat.number_to_delimited(-234_234.234) == "-234,234.23"
      assert NumberFormat.number_to_delimited(0.005) == "0.01"
      assert NumberFormat.number_to_delimited(2.675) == "2.68"
      assert NumberFormat.number_to_delimited(1.0) == "1.00"
      assert NumberFormat.number_to_delimited(0.1) == "0.10"
    end

    test "carries a rounding overflow into a new thousands group" do
      assert NumberFormat.number_to_delimited(999.999) == "1,000.00"
      assert NumberFormat.number_to_delimited(999_999.999) == "1,000,000.00"
    end

    test "keeps the sign of a negative value that rounds to zero" do
      assert NumberFormat.number_to_delimited(-0.001) == "-0.00"
    end

    test "expands floats printed in scientific notation" do
      assert NumberFormat.number_to_delimited(1.0e20) == "100,000,000,000,000,000,000.00"
      assert NumberFormat.number_to_delimited(1.5e-7) == "0.00"
    end

    test "formats decimals" do
      assert NumberFormat.number_to_delimited(Decimal.new("9998.2")) == "9,998.20"
      assert NumberFormat.number_to_delimited(Decimal.new("50.0")) == "50.00"
      assert NumberFormat.number_to_delimited(Decimal.new("-1234.565")) == "-1,234.57"
      assert NumberFormat.number_to_delimited(Decimal.new("1E+3")) == "1,000.00"

      assert NumberFormat.number_to_delimited(Decimal.new("123456789555555555555555555555555")) ==
               "123,456,789,555,555,555,555,555,555,555,555.00"
    end

    test "formats numeric strings" do
      assert NumberFormat.number_to_delimited("998.999") == "999.00"
      assert NumberFormat.number_to_delimited("-234234.234") == "-234,234.23"
      assert NumberFormat.number_to_delimited("12345678") == "12,345,678.00"
    end

    test "raises on input that is not a number" do
      assert_raise Decimal.Error, fn -> NumberFormat.number_to_delimited("abc") end
      assert_raise FunctionClauseError, fn -> NumberFormat.number_to_delimited(:atom) end
      assert_raise FunctionClauseError, fn -> NumberFormat.number_to_delimited(Decimal.new("NaN")) end
    end
  end

  describe "number_to_delimited/2 options used by the application" do
    test "precision: 0 drops the fraction and the separator" do
      assert NumberFormat.number_to_delimited(0, precision: 0) == "0"
      assert NumberFormat.number_to_delimited(1_234_567, precision: 0) == "1,234,567"
      assert NumberFormat.number_to_delimited(-1_234_567, precision: 0) == "-1,234,567"
      assert NumberFormat.number_to_delimited(1234.5, precision: 0) == "1,235"
      assert NumberFormat.number_to_delimited(1234.4, precision: 0) == "1,234"
      assert NumberFormat.number_to_delimited(Decimal.new("50.0"), precision: 0) == "50"
    end

    test "precision: 2 is the default" do
      assert NumberFormat.number_to_delimited(1234, precision: 2) == "1,234.00"
      assert NumberFormat.number_to_delimited(1234.5678, precision: 2) == "1,234.57"
    end

    test "delimiter: \",\" is the default" do
      assert NumberFormat.number_to_delimited(12_345_678, delimiter: ",") == "12,345,678.00"
    end

    test "custom delimiter and separator" do
      assert NumberFormat.number_to_delimited(12_345_678, delimiter: ".") == "12.345.678.00"
      assert NumberFormat.number_to_delimited(12_345_678.05, separator: " ") == "12,345,678 05"

      assert NumberFormat.number_to_delimited(98_765_432.98, delimiter: " ", separator: ",") ==
               "98 765 432,98"
    end

    test "higher precision pads with zeros" do
      assert NumberFormat.number_to_delimited(1234, precision: 4) == "1,234.0000"
      assert NumberFormat.number_to_delimited(1234.5, precision: 3) == "1,234.500"
    end
  end

  describe "number_to_currency/1" do
    test "returns nil for nil" do
      assert NumberFormat.number_to_currency(nil) == nil
    end

    test "prefixes the dollar sign and keeps two decimal places" do
      assert NumberFormat.number_to_currency(0) == "$0.00"
      assert NumberFormat.number_to_currency(1000) == "$1,000.00"
      assert NumberFormat.number_to_currency(1_234_567_890.50) == "$1,234,567,890.50"
      assert NumberFormat.number_to_currency(1_234_567_890.506) == "$1,234,567,890.51"
      assert NumberFormat.number_to_currency(Decimal.new("50.0")) == "$50.00"
    end

    test "puts the minus sign before the unit" do
      assert NumberFormat.number_to_currency(-1000) == "-$1,000.00"
      assert NumberFormat.number_to_currency(-234_234.23) == "-$234,234.23"
      assert NumberFormat.number_to_currency(Decimal.new("-100.01")) == "-$100.01"
    end
  end

  describe "number_to_currency/2" do
    test "accepts a unit and the delimiting options" do
      assert NumberFormat.number_to_currency(1000, unit: "£") == "£1,000.00"
      assert NumberFormat.number_to_currency(1_234_567_890.506, precision: 3) == "$1,234,567,890.506"

      assert NumberFormat.number_to_currency(1_234_567_890.50,
               unit: "R$",
               separator: ",",
               delimiter: ""
             ) == "R$1234567890,50"
    end
  end
end
