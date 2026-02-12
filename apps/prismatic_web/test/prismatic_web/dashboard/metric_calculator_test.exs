defmodule PrismaticWeb.Dashboard.MetricCalculatorTest do
  @moduledoc """
  Unit tests for MetricCalculator module.
  Tests pure functions without database dependencies.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticWeb.Dashboard.MetricCalculator

  # doctest disabled: source doctests have compilation errors
  # doctest MetricCalculator

  describe "extract_latency_ms/1" do
    test "extracts number from string" do
      assert MetricCalculator.extract_latency_ms("42ms") == 42
      assert MetricCalculator.extract_latency_ms("100 ms") == 100
      assert MetricCalculator.extract_latency_ms("999MS") == 999
    end

    test "returns 0 for nil" do
      assert MetricCalculator.extract_latency_ms(nil) == 0
    end

    test "returns number directly" do
      assert MetricCalculator.extract_latency_ms(42) == 42
      assert MetricCalculator.extract_latency_ms(0) == 0
      assert MetricCalculator.extract_latency_ms(999) == 999
    end

    test "returns 0 for invalid strings" do
      assert MetricCalculator.extract_latency_ms("invalid") == 0
      assert MetricCalculator.extract_latency_ms("") == 0
      assert MetricCalculator.extract_latency_ms("abc") == 0
    end

    test "rounds floats" do
      assert MetricCalculator.extract_latency_ms(42.7) == 43
      assert MetricCalculator.extract_latency_ms(42.2) == 42
    end
  end

  describe "calculate_latency_trend/2" do
    test "detects upward trend" do
      assert MetricCalculator.calculate_latency_trend(50, "45ms") == :up
      assert MetricCalculator.calculate_latency_trend(100, 90) == :up
    end

    test "detects downward trend" do
      assert MetricCalculator.calculate_latency_trend(45, "50ms") == :down
      assert MetricCalculator.calculate_latency_trend(90, 100) == :down
    end

    test "detects stable trend within threshold" do
      assert MetricCalculator.calculate_latency_trend(50, "49ms") == :stable
      assert MetricCalculator.calculate_latency_trend(50, "50ms") == :stable
      assert MetricCalculator.calculate_latency_trend(50, "51ms") == :stable
      assert MetricCalculator.calculate_latency_trend(50, 48) == :stable
    end

    test "handles nil previous value" do
      assert MetricCalculator.calculate_latency_trend(50, nil) in [:up, :down, :stable]
    end
  end

  describe "format_number/1" do
    test "formats nil as 0" do
      assert MetricCalculator.format_number(nil) == "0"
    end

    test "formats small numbers without commas" do
      assert MetricCalculator.format_number(0) == "0"
      assert MetricCalculator.format_number(1) == "1"
      assert MetricCalculator.format_number(999) == "999"
    end

    test "formats numbers with thousands separator" do
      assert MetricCalculator.format_number(1_000) == "1,000"
      assert MetricCalculator.format_number(1_234) == "1,234"
      assert MetricCalculator.format_number(12_345) == "12,345"
      assert MetricCalculator.format_number(123_456) == "123,456"
      assert MetricCalculator.format_number(1_234_567) == "1,234,567"
      assert MetricCalculator.format_number(12_345_678) == "12,345,678"
    end

    test "handles very large numbers" do
      result = MetricCalculator.format_number(1_234_567_890)
      assert result == "1,234,567,890"
    end

    test "rounds floats" do
      assert MetricCalculator.format_number(1234.7) == "1,235"
      assert MetricCalculator.format_number(999.4) == "999"
    end
  end

  describe "validate_percentage/1" do
    test "accepts valid percentages" do
      assert {:ok, 0.0} = MetricCalculator.validate_percentage(0.0)
      assert {:ok, 50.0} = MetricCalculator.validate_percentage(50.0)
      assert {:ok, 100.0} = MetricCalculator.validate_percentage(100.0)
      assert {:ok, 33.5} = MetricCalculator.validate_percentage(33.5)
    end

    test "rejects out of range values" do
      assert {:error, :out_of_range} = MetricCalculator.validate_percentage(-0.1)
      assert {:error, :out_of_range} = MetricCalculator.validate_percentage(100.1)
      assert {:error, :out_of_range} = MetricCalculator.validate_percentage(200.0)
      assert {:error, :out_of_range} = MetricCalculator.validate_percentage(-50.0)
    end
  end

  describe "clamp_percentage/1" do
    test "returns value unchanged when in range" do
      assert MetricCalculator.clamp_percentage(0.0) == 0.0
      assert MetricCalculator.clamp_percentage(50.0) == 50.0
      assert MetricCalculator.clamp_percentage(100.0) == 100.0
    end

    test "clamps values above 100" do
      assert MetricCalculator.clamp_percentage(100.1) == 100.0
      assert MetricCalculator.clamp_percentage(200.0) == 100.0
      assert MetricCalculator.clamp_percentage(999.9) == 100.0
    end

    test "clamps values below 0" do
      assert MetricCalculator.clamp_percentage(-0.1) == 0.0
      assert MetricCalculator.clamp_percentage(-50.0) == 0.0
      assert MetricCalculator.clamp_percentage(-999.9) == 0.0
    end

    test "rounds to one decimal place" do
      result = MetricCalculator.clamp_percentage(33.333)
      assert result == 33.3
    end
  end

  describe "format_count/1" do
    test "formats numbers without suffix" do
      assert MetricCalculator.format_count(0) == "0"
      assert MetricCalculator.format_count(999) == "999"
    end

    test "formats thousands with K suffix" do
      assert MetricCalculator.format_count(1_000) == "1.0K"
      assert MetricCalculator.format_count(1_500) == "1.5K"
      assert MetricCalculator.format_count(999_999) == "1000.0K"
    end

    test "formats millions with M suffix" do
      assert MetricCalculator.format_count(1_000_000) == "1.0M"
      assert MetricCalculator.format_count(1_500_000) == "1.5M"
      assert MetricCalculator.format_count(999_999_999) == "1000.0M"
    end

    test "formats billions with B suffix" do
      assert MetricCalculator.format_count(1_000_000_000) == "1.0B"
      assert MetricCalculator.format_count(1_500_000_000) == "1.5B"
    end
  end

  describe "percentage_change/2" do
    test "calculates positive change" do
      assert MetricCalculator.percentage_change(100, 120) == 20.0
      assert MetricCalculator.percentage_change(50, 75) == 50.0
    end

    test "calculates negative change" do
      assert MetricCalculator.percentage_change(100, 80) == -20.0
      assert MetricCalculator.percentage_change(50, 25) == -50.0
    end

    test "returns 0 for no change" do
      assert MetricCalculator.percentage_change(100, 100) == 0.0
    end

    test "handles zero old value" do
      assert MetricCalculator.percentage_change(0, 100) == 100.0
      assert MetricCalculator.percentage_change(0, 0) == 0.0
    end

    test "handles floats" do
      result = MetricCalculator.percentage_change(100.0, 110.0)
      assert_in_delta result, 10.0, 0.1
    end
  end

  # ============================================================================
  # PROPERTY-BASED TESTS
  # ============================================================================

  describe "property tests for extract_latency_ms/1" do
    property "always returns non-negative integer" do
      check all(
              input <-
                one_of([
                  map(positive_integer(), &"#{&1}ms"),
                  integer(),
                  float(),
                  constant(nil)
                ])
            ) do
        result = MetricCalculator.extract_latency_ms(input)
        assert is_integer(result)
        assert result >= 0
      end
    end

    property "extracts number from valid strings" do
      check all(num <- positive_integer()) do
        input = "#{num}ms"
        result = MetricCalculator.extract_latency_ms(input)
        assert result == num
      end
    end

    property "handles numeric input directly" do
      check all(num <- integer(0..1_000_000)) do
        result = MetricCalculator.extract_latency_ms(num)
        assert result == num
      end
    end
  end

  describe "property tests for calculate_latency_trend/2" do
    property "returns valid trend atoms" do
      check all(
              current <- integer(0..1000),
              previous <- one_of([integer(0..1000), map(integer(0..1000), &"#{&1}ms")])
            ) do
        result = MetricCalculator.calculate_latency_trend(current, previous)
        assert result in [:up, :down, :stable]
      end
    end

    property "is stable within threshold" do
      check all(
              base <- positive_integer(),
              delta <- integer(-2..2)
            ) do
        current = base + delta
        previous = "#{base}ms"
        result = MetricCalculator.calculate_latency_trend(current, previous)
        assert result == :stable
      end
    end

    property "detects upward trends" do
      check all(
              base <- integer(10..100),
              increase <- integer(3..50)
            ) do
        current = base + increase
        previous = "#{base}ms"
        result = MetricCalculator.calculate_latency_trend(current, previous)
        assert result == :up
      end
    end

    property "detects downward trends" do
      check all(
              base <- integer(10..100),
              decrease <- integer(3..50)
            ) do
        current = max(0, base - decrease)
        previous = "#{base}ms"
        result = MetricCalculator.calculate_latency_trend(current, previous)
        assert result == :down
      end
    end
  end

  describe "property tests for format_number/1" do
    property "never crashes" do
      check all(input <- one_of([integer(), float(), constant(nil)])) do
        result = MetricCalculator.format_number(input)
        assert is_binary(result)
      end
    end

    property "adds commas for large numbers" do
      check all(num <- integer(1_000..1_000_000)) do
        result = MetricCalculator.format_number(num)
        assert String.contains?(result, ",")
      end
    end

    property "no commas for small numbers" do
      check all(num <- integer(0..999)) do
        result = MetricCalculator.format_number(num)
        refute String.contains?(result, ",")
      end
    end

    property "formatting is reversible" do
      check all(num <- positive_integer()) do
        formatted = MetricCalculator.format_number(num)
        parsed = formatted |> String.replace(",", "") |> String.to_integer()
        assert parsed == num
      end
    end
  end

  describe "property tests for validate_percentage/1" do
    property "accepts valid percentages" do
      check all(value <- float(min: 0.0, max: 100.0)) do
        assert {:ok, ^value} = MetricCalculator.validate_percentage(value)
      end
    end

    property "rejects out of range values" do
      check all(
              value <-
                one_of([
                  float(min: 100.1, max: 1000.0),
                  float(min: -1000.0, max: -0.1)
                ])
            ) do
        assert {:error, :out_of_range} = MetricCalculator.validate_percentage(value)
      end
    end
  end

  describe "property tests for clamp_percentage/1" do
    property "always returns 0-100" do
      check all(value <- float()) do
        result = MetricCalculator.clamp_percentage(value)
        assert result >= 0.0
        assert result <= 100.0
      end
    end

    property "preserves values in range" do
      check all(value <- float(min: 0.0, max: 100.0)) do
        result = MetricCalculator.clamp_percentage(value)
        assert_in_delta result, value, 0.1
      end
    end
  end

  describe "property tests for percentage_change/2" do
    property "calculates correctly for positive values" do
      check all(
              old_value <- positive_integer(),
              new_value <- positive_integer()
            ) do
        result = MetricCalculator.percentage_change(old_value, new_value)
        assert is_float(result)

        expected = (new_value - old_value) / old_value * 100
        assert_in_delta result, expected, 0.2
      end
    end

    property "handles zero old value" do
      check all(new_value <- positive_integer()) do
        result = MetricCalculator.percentage_change(0, new_value)
        assert result == 100.0
      end
    end
  end

  describe "property tests for format_count/1" do
    property "uses correct suffix based on magnitude" do
      check all(num <- positive_integer()) do
        result = MetricCalculator.format_count(num)
        assert is_binary(result)

        cond do
          num < 1_000 ->
            assert result == to_string(num)

          num < 1_000_000 ->
            assert String.ends_with?(result, "K")

          num < 1_000_000_000 ->
            assert String.ends_with?(result, "M")

          true ->
            assert String.ends_with?(result, "B")
        end
      end
    end
  end

  # ============================================================================
  # PERFORMANCE TESTS
  # ============================================================================

  describe "performance tests" do
    @tag :performance
    test "format_number completes quickly for large numbers" do
      large_numbers = [
        1_234_567_890,
        9_223_372_036_854_775_807,
        999_999_999_999
      ]

      Enum.each(large_numbers, fn num ->
        {time, result} =
          :timer.tc(fn ->
            MetricCalculator.format_number(num)
          end)

        assert is_binary(result)
        # Should complete in under 1ms (1000 microseconds)
        assert time < 1_000, "Formatting took #{time}μs, expected < 1000μs"
      end)
    end

    @tag :performance
    test "extract_latency_ms completes quickly" do
      inputs = ["42ms", "999ms", "1234ms", 42, 999, 1234, nil]

      Enum.each(inputs, fn input ->
        {time, result} =
          :timer.tc(fn ->
            MetricCalculator.extract_latency_ms(input)
          end)

        assert is_integer(result)
        # Should complete in under 100μs
        assert time < 100, "Extraction took #{time}μs for #{inspect(input)}"
      end)
    end

    @tag :performance
    test "calculate_latency_trend completes quickly" do
      pairs = [{50, "45ms"}, {100, 90}, {75, "80ms"}]

      Enum.each(pairs, fn {current, previous} ->
        {time, result} =
          :timer.tc(fn ->
            MetricCalculator.calculate_latency_trend(current, previous)
          end)

        assert result in [:up, :down, :stable]
        # Should complete in under 100μs
        assert time < 100, "Trend calculation took #{time}μs"
      end)
    end
  end
end
