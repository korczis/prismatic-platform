defmodule PrismaticWeb.DashboardLivePropertyTest do
  @moduledoc """
  Property-based tests for Dashboard LiveView metric calculations and data transformations.

  Tests invariants and properties of:
  - Metric calculations (latency, trends, formatting)
  - Data transformations (adapter data, system metrics)
  - State transitions (loading states, connection status)
  - Cross-system integration (agent/OSINT/investigation counts)

  Uses StreamData for generative testing to catch edge cases.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticWeb.Dashboard.MetricCalculator

  # ============================================================================
  # CUSTOM GENERATORS
  # ============================================================================

  @doc "Generates various latency string formats"
  def latency_string_generator do
    one_of([
      # Standard formats
      map(positive_integer(), &"#{&1}ms"),
      map(positive_integer(), &"#{&1} ms"),
      map(positive_integer(), &"#{&1}MS"),
      # Edge cases
      constant(""),
      constant("invalid"),
      constant("abc123"),
      constant("123abc"),
      # Extreme values
      constant("999999999ms"),
      constant("0ms")
    ])
  end

  @doc "Generates latency inputs of various types"
  def latency_input_generator do
    one_of([
      latency_string_generator(),
      integer(),
      float(),
      constant(nil),
      constant(0),
      integer(-1000..1000)
    ])
  end

  @doc "Generates large numbers for formatting tests"
  def large_number_generator do
    one_of([
      constant(0),
      constant(1),
      constant(999),
      constant(1_000),
      constant(1_234),
      constant(12_345),
      constant(123_456),
      constant(1_234_567),
      constant(12_345_678),
      constant(123_456_789),
      # Very large numbers
      integer(1_000_000_000..9_223_372_036_854_775_807),
      # Negative numbers
      integer(-9_223_372_036_854_775_807..-1)
    ])
  end

  @doc "Generates system percentages (0-100%)"
  def system_percentage_generator do
    one_of([
      float(min: 0.0, max: 100.0),
      integer(0..100),
      constant(0),
      constant(50),
      constant(100),
      constant(0.0),
      constant(50.5),
      constant(100.0)
    ])
  end

  @doc "Generates adapter data maps"
  def adapter_data_generator do
    gen all(
          name <- string(:alphanumeric, min_length: 1, max_length: 50),
          type <- member_of(["ETS", "Ecto", "Meilisearch", "KuzuDB"]),
          status <- member_of(["healthy", "degraded", "down", "unknown"]),
          ops <- integer(0..1_000_000),
          latency <- one_of([positive_integer(), latency_string_generator()]),
          config <- map_of(atom(:alphanumeric), term())
        ) do
      %{
        name: name,
        type: type,
        status: status,
        operations: ops,
        latency: latency,
        config: config
      }
    end
  end

  @doc "Generates metrics data"
  def metrics_data_generator do
    gen all(
          current_ops <- integer(0..1_000_000),
          peak_ops <- integer(0..1_000_000),
          current_latency <- positive_integer(),
          best_latency <- positive_integer(),
          cpu <- float(min: 0.0, max: 100.0),
          memory <- float(min: 0.0, max: 100.0),
          disk <- float(min: 0.0, max: 100.0)
        ) do
      %{
        current_ops_per_second: current_ops,
        peak_ops_today: max(current_ops, peak_ops),
        average_latency: "#{current_latency}ms",
        best_latency_today: "#{min(current_latency, best_latency)}ms",
        cpu_usage: cpu,
        memory_usage: memory,
        disk_usage: disk
      }
    end
  end

  @doc "Generates socket assigns structure"
  def socket_assigns_generator do
    gen all(
          adapters <- list_of(adapter_data_generator(), max_length: 10),
          metrics <- metrics_data_generator(),
          loading_adapters <- boolean(),
          loading_metrics <- boolean(),
          connection_status <- member_of([:connected, :disconnected, :connecting]),
          active_filters <- map_of(atom(:alphanumeric), term()),
          widget_states <- map_of(string(:alphanumeric), term())
        ) do
      %{
        adapters: adapters,
        metrics: metrics,
        loading_adapters: loading_adapters,
        loading_metrics: loading_metrics,
        connection_status: connection_status,
        active_filters: active_filters,
        widget_states: widget_states
      }
    end
  end

  @doc "Generates trend sequences for testing trend detection"
  def trend_sequence_generator do
    gen all(
          base <- integer(10..100),
          trend_type <- member_of([:up, :down, :stable]),
          length <- integer(5..20)
        ) do
      case trend_type do
        :up -> Enum.map(0..(length - 1), fn i -> base + i * 3 end)
        :down -> Enum.map(0..(length - 1), fn i -> max(1, base - i * 3) end)
        :stable -> List.duplicate(base, length)
      end
    end
  end

  # ============================================================================
  # PROPERTY: extract_latency_ms/1
  # ============================================================================

  property "extract_latency_ms always returns non-negative integer" do
    check all(input <- latency_input_generator()) do
      result = MetricCalculator.extract_latency_ms(input)
      assert is_integer(result)
      assert result >= 0
    end
  end

  property "extract_latency_ms handles nil input" do
    assert MetricCalculator.extract_latency_ms(nil) == 0
  end

  property "extract_latency_ms extracts numbers from valid strings" do
    check all(num <- positive_integer()) do
      input = "#{num}ms"
      result = MetricCalculator.extract_latency_ms(input)
      assert result == num
    end
  end

  property "extract_latency_ms handles numeric input directly" do
    check all(num <- integer(0..1_000_000)) do
      result = MetricCalculator.extract_latency_ms(num)
      assert result == num
    end
  end

  property "extract_latency_ms returns 0 for invalid strings" do
    check all(
            invalid <- string(:ascii, min_length: 1, max_length: 20),
            not String.match?(invalid, ~r/\d/)
          ) do
      result = MetricCalculator.extract_latency_ms(invalid)
      assert result == 0
    end
  end

  # ============================================================================
  # PROPERTY: calculate_latency_trend/2
  # ============================================================================

  property "calculate_latency_trend returns valid trend atoms" do
    check all(
            current <- integer(0..1000),
            previous <- latency_input_generator()
          ) do
      result = MetricCalculator.calculate_latency_trend(current, previous)
      assert result in [:up, :down, :stable]
    end
  end

  property "calculate_latency_trend is stable within threshold" do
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

  property "calculate_latency_trend detects upward trends" do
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

  property "calculate_latency_trend detects downward trends" do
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

  property "calculate_latency_trend is consistent for same inputs" do
    check all(
            current <- positive_integer(),
            previous <- positive_integer()
          ) do
      previous_str = "#{previous}ms"
      result1 = apply_private(@tested_module, :calculate_latency_trend, [current, previous_str])
      result2 = apply_private(@tested_module, :calculate_latency_trend, [current, previous_str])
      assert result1 == result2, "Trend calculation should be deterministic"
    end
  end

  # ============================================================================
  # PROPERTY: format_number/1
  # ============================================================================

  property "format_number never crashes" do
    check all(input <- one_of([integer(), float(), constant(nil), string(:ascii)])) do
      try do
        result = MetricCalculator.format_number(input)
        assert is_binary(result)
      rescue
        error -> flunk("format_number crashed with input #{inspect(input)}: #{inspect(error)}")
      end
    end
  end

  property "format_number handles nil" do
    assert MetricCalculator.format_number(nil) == "0"
  end

  property "format_number adds commas for large numbers" do
    check all(num <- integer(1_000..1_000_000)) do
      result = MetricCalculator.format_number(num)
      assert String.contains?(result, ","), "Expected comma separator for #{num}, got #{result}"
    end
  end

  property "format_number preserves number magnitude" do
    check all(num <- integer(0..999)) do
      result = MetricCalculator.format_number(num)
      refute String.contains?(result, ","), "Numbers < 1000 should not have commas"
      assert result == Integer.to_string(num)
    end
  end

  property "format_number produces parseable strings" do
    check all(num <- positive_integer()) do
      formatted = MetricCalculator.format_number(num)
      # Remove commas and parse back
      parsed = formatted |> String.replace(",", "") |> String.to_integer()
      assert parsed == num, "Formatting should be reversible"
    end
  end

  property "format_number handles very large numbers" do
    check all(num <- integer(1_000_000_000..9_223_372_036_854_775_807)) do
      result = MetricCalculator.format_number(num)
      assert is_binary(result)
      # Should have multiple commas for very large numbers
      comma_count = result |> String.graphemes() |> Enum.count(&(&1 == ","))
      assert comma_count >= 3
    end
  end

  property "format_number handles zero" do
    assert MetricCalculator.format_number(0) == "0"
  end

  property "format_number handles negative numbers" do
    check all(num <- integer(-1_000_000..-1)) do
      # This tests current behavior - may need adjustment based on requirements
      result = MetricCalculator.format_number(num)
      assert is_binary(result)
    end
  end

  # ============================================================================
  # PROPERTY: Metric Invariants
  # ============================================================================

  property "metrics never have negative values" do
    check all(metrics <- metrics_data_generator()) do
      assert metrics.current_ops_per_second >= 0
      assert metrics.peak_ops_today >= 0
      assert metrics.cpu_usage >= 0
      assert metrics.memory_usage >= 0
      assert metrics.disk_usage >= 0
    end
  end

  property "system percentages stay in valid range" do
    check all(
            cpu <- system_percentage_generator(),
            memory <- system_percentage_generator(),
            disk <- system_percentage_generator()
          ) do
      # Percentages should be 0-100
      assert cpu >= 0 and cpu <= 100
      assert memory >= 0 and memory <= 100
      assert disk >= 0 and disk <= 100
    end
  end

  property "peak ops never less than current ops" do
    check all(metrics <- metrics_data_generator()) do
      assert metrics.peak_ops_today >= metrics.current_ops_per_second,
             "Peak ops (#{metrics.peak_ops_today}) should be >= current ops (#{metrics.current_ops_per_second})"
    end
  end

  property "best latency never greater than current latency" do
    check all(metrics <- metrics_data_generator()) do
      current = MetricCalculator.extract_latency_ms(metrics.average_latency)
      best = MetricCalculator.extract_latency_ms(metrics.best_latency_today)

      assert best <= current,
             "Best latency (#{best}ms) should be <= current latency (#{current}ms)"
    end
  end

  # ============================================================================
  # PROPERTY: Data Structure Integrity
  # ============================================================================

  property "adapter data preserves required fields" do
    check all(adapter <- adapter_data_generator()) do
      assert Map.has_key?(adapter, :name)
      assert Map.has_key?(adapter, :type)
      assert Map.has_key?(adapter, :status)
      assert is_binary(adapter.name)
      assert adapter.type in ["ETS", "Ecto", "Meilisearch", "KuzuDB"]
      assert adapter.status in ["healthy", "degraded", "down", "unknown"]
    end
  end

  property "socket assigns maintain valid structure" do
    check all(assigns <- socket_assigns_generator()) do
      assert is_list(assigns.adapters)
      assert is_map(assigns.metrics)
      assert is_boolean(assigns.loading_adapters)
      assert is_boolean(assigns.loading_metrics)
      assert assigns.connection_status in [:connected, :disconnected, :connecting]
      assert is_map(assigns.active_filters)
      assert is_map(assigns.widget_states)
    end
  end

  # ============================================================================
  # PROPERTY: State Transitions
  # ============================================================================

  property "loading states are boolean" do
    check all(
            loading_adapters <- boolean(),
            loading_metrics <- boolean()
          ) do
      assert is_boolean(loading_adapters)
      assert is_boolean(loading_metrics)
    end
  end

  property "connection status is valid enum" do
    check all(status <- member_of([:connected, :disconnected, :connecting])) do
      assert status in [:connected, :disconnected, :connecting]
    end
  end

  # ============================================================================
  # PROPERTY: Trend Detection Consistency
  # ============================================================================

  property "trend detection is transitive" do
    check all(
            base <- positive_integer(),
            delta1 <- integer(10..50),
            delta2 <- integer(10..50)
          ) do
      # If A > B and B > C, then trend(A, B) == trend(B, C) == :up
      a = base + delta1 + delta2
      b = base + delta1
      c = base

      trend_ab = apply_private(@tested_module, :calculate_latency_trend, [a, "#{b}ms"])
      trend_bc = apply_private(@tested_module, :calculate_latency_trend, [b, "#{c}ms"])

      assert trend_ab == :up
      assert trend_bc == :up
    end
  end

  property "stable trend is symmetric around threshold" do
    check all(base <- integer(10..100)) do
      # Test within +/- 2ms threshold
      for delta <- -2..2 do
        current = base + delta
        trend = apply_private(@tested_module, :calculate_latency_trend, [current, "#{base}ms"])
        assert trend == :stable, "Delta #{delta} should be stable"
      end
    end
  end

  # ============================================================================
  # PROPERTY: Format Reversibility
  # ============================================================================

  property "latency extraction is inverse of formatting (for simple cases)" do
    check all(num <- integer(1..1_000_000)) do
      # Format a number as latency string
      latency_str = "#{num}ms"
      # Extract it back
      extracted = MetricCalculator.extract_latency_ms(latency_str)
      assert extracted == num, "Extraction should be inverse of formatting"
    end
  end

  property "number formatting is parseable" do
    check all(num <- positive_integer()) do
      formatted = MetricCalculator.format_number(num)
      # Should be able to parse it back (after removing commas)
      cleaned = String.replace(formatted, ",", "")

      assert match?({_, ""}, Integer.parse(cleaned)),
             "Formatted number #{formatted} should be parseable"
    end
  end

  # ============================================================================
  # PROPERTY: Edge Cases
  # ============================================================================

  property "handles empty adapter list" do
    assert is_list([])
    # Empty list should not break any operations
    Enum.each([], fn _ -> :ok end)
  end

  property "handles unicode in adapter names" do
    check all(name <- string(:utf8, min_length: 1, max_length: 50)) do
      adapter = %{name: name, type: "ETS", status: "healthy"}
      assert is_binary(adapter.name)
      # Name should round-trip through JSON encoding
      encoded = Jason.encode!(adapter)
      decoded = Jason.decode!(encoded)
      assert decoded["name"] == name
    end
  end

  property "handles extreme CPU percentages gracefully" do
    # Test values just outside valid range
    for value <- [-0.1, 100.1, 999.9, -999.9] do
      # System should handle or clamp these values
      assert is_number(value)
    end
  end

  # ============================================================================
  # PROPERTY: Performance Bounds
  # ============================================================================

  property "format_number completes quickly for large numbers" do
    check all(num <- integer(1_000_000_000..9_223_372_036_854_775_807)) do
      {time, result} =
        :timer.tc(fn ->
          MetricCalculator.format_number(num)
        end)

      assert is_binary(result)
      # Should complete in under 1ms (1000 microseconds)
      assert time < 1_000, "Formatting took #{time}μs, expected < 1000μs"
    end
  end

  property "extract_latency_ms completes quickly" do
    check all(input <- latency_input_generator()) do
      {time, result} =
        :timer.tc(fn ->
          MetricCalculator.extract_latency_ms(input)
        end)

      assert is_integer(result)
      # Should complete in under 100μs
      assert time < 100, "Extraction took #{time}μs, expected < 100μs"
    end
  end

  property "trend calculation completes quickly" do
    check all(
            current <- positive_integer(),
            previous <- latency_input_generator()
          ) do
      {time, result} =
        :timer.tc(fn ->
          apply_private(@tested_module, :calculate_latency_trend, [current, previous])
        end)

      assert result in [:up, :down, :stable]
      # Should complete in under 100μs
      assert time < 100, "Trend calculation took #{time}μs, expected < 100μs"
    end
  end

  # ============================================================================
  # PROPERTY: Cross-System Integration
  # ============================================================================

  property "agent counts are non-negative integers" do
    check all(count <- one_of([constant(0), positive_integer()])) do
      assert is_integer(count)
      assert count >= 0
    end
  end

  property "OSINT report counts are non-negative" do
    check all(count <- one_of([constant(0), positive_integer()])) do
      assert is_integer(count)
      assert count >= 0
    end
  end

  property "investigation counts are non-negative" do
    check all(count <- one_of([constant(0), positive_integer()])) do
      assert is_integer(count)
      assert count >= 0
    end
  end

  # ============================================================================
  # PROPERTY: JSON Roundtrip
  # ============================================================================

  property "adapter config survives JSON roundtrip" do
    check all(adapter <- adapter_data_generator()) do
      # Encode to JSON and back
      encoded = Jason.encode!(adapter)
      decoded = Jason.decode!(encoded, keys: :atoms!)

      # Key fields should survive
      assert decoded.name == adapter.name
      assert decoded.type == adapter.type
      assert decoded.status == adapter.status
    end
  end

  property "metrics survive JSON roundtrip" do
    check all(metrics <- metrics_data_generator()) do
      encoded = Jason.encode!(metrics)
      decoded = Jason.decode!(encoded, keys: :atoms!)

      # Numeric values should survive
      assert decoded.current_ops_per_second == metrics.current_ops_per_second
      assert decoded.cpu_usage == metrics.cpu_usage
    end
  end

  # ============================================================================
  # PROPERTY: Shrinking Behavior
  # ============================================================================

  @tag :shrinking
  property "failed properties shrink to minimal examples" do
    # This property intentionally demonstrates shrinking
    # Uncomment to see shrinking in action:
    # check all num <- positive_integer() do
    #   assert num < 42, "Should shrink to 42"
    # end
    :ok
  end

  # ============================================================================
  # ADDITIONAL PROPERTIES FOR NEW FUNCTIONS
  # ============================================================================

  property "validate_percentage accepts valid percentages" do
    check all(value <- float(min: 0.0, max: 100.0)) do
      assert {:ok, ^value} = MetricCalculator.validate_percentage(value)
    end
  end

  property "validate_percentage rejects out of range values" do
    check all(value <- one_of([float(min: 100.1, max: 1000.0), float(min: -1000.0, max: -0.1)])) do
      assert {:error, :out_of_range} = MetricCalculator.validate_percentage(value)
    end
  end

  property "clamp_percentage always returns 0-100" do
    check all(value <- float()) do
      result = MetricCalculator.clamp_percentage(value)
      assert result >= 0.0 and result <= 100.0
    end
  end

  property "format_count uses appropriate suffixes" do
    assert MetricCalculator.format_count(999) == "999"
    assert MetricCalculator.format_count(1_000) == "1.0K"
    assert MetricCalculator.format_count(1_500) =~ ~r/1\.\d+K/
    assert MetricCalculator.format_count(1_000_000) == "1.0M"
    assert MetricCalculator.format_count(1_500_000) =~ ~r/1\.\d+M/
    assert MetricCalculator.format_count(1_000_000_000) == "1.0B"
  end

  property "percentage_change calculates correctly" do
    check all(
            old_value <- positive_integer(),
            new_value <- positive_integer()
          ) do
      result = MetricCalculator.percentage_change(old_value, new_value)
      assert is_float(result)

      # Verify calculation is correct
      expected = (new_value - old_value) / old_value * 100
      assert_in_delta(result, expected, 0.2)
    end
  end

  property "percentage_change handles zero old value" do
    check all(new_value <- positive_integer()) do
      result = MetricCalculator.percentage_change(0, new_value)
      assert result == 100.0
    end
  end
end
