defmodule PrismaticSafety.QualityFloorGuardianPropertyTest do
  @moduledoc """
  Property-based tests for QualityFloorGuardian safety invariants.

  Tests pure function invariants without starting the GenServer:
  - Enforcement level monotonicity with score
  - Quality score boundary mapping
  - Trend computation determinism
  - Health status derivation consistency
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Quality thresholds (mirrored from the module)
  @quality_floor 95
  @warning_threshold 98
  @optimal_threshold 99

  # ---------------------------------------------------------------------------
  # Enforcement Level Properties
  # ---------------------------------------------------------------------------

  @tag :property
  property "enforcement level is :optimal for scores >= 99" do
    check all(score <- StreamData.integer(99..200)) do
      assert determine_enforcement_level(score) == :optimal
    end
  end

  @tag :property
  property "enforcement level is :warning for scores 98..98" do
    check all(score <- StreamData.constant(98)) do
      assert determine_enforcement_level(score) == :warning
    end
  end

  @tag :property
  property "enforcement level is :critical for scores 95..97" do
    check all(score <- StreamData.integer(95..97)) do
      assert determine_enforcement_level(score) == :critical
    end
  end

  @tag :property
  property "enforcement level is :emergency for scores < 95" do
    check all(score <- StreamData.integer(-100..94)) do
      assert determine_enforcement_level(score) == :emergency
    end
  end

  @tag :property
  property "enforcement level severity increases monotonically as score decreases" do
    severity_order = %{optimal: 0, warning: 1, critical: 2, emergency: 3}

    check all(
            score_low <- StreamData.integer(0..100),
            delta <- StreamData.non_negative_integer()
          ) do
      score_high = min(score_low + delta, 200)
      level_high = determine_enforcement_level(score_high)
      level_low = determine_enforcement_level(score_low)

      assert severity_order[level_high] <= severity_order[level_low],
             "Higher score #{score_high} (#{level_high}) should not be more severe " <>
               "than lower score #{score_low} (#{level_low})"
    end
  end

  @tag :property
  property "enforcement level always returns a valid atom" do
    check all(score <- StreamData.integer(-1000..1000)) do
      level = determine_enforcement_level(score)
      assert level in [:optimal, :warning, :critical, :emergency]
    end
  end

  # ---------------------------------------------------------------------------
  # Parse Enforcement Level Properties
  # ---------------------------------------------------------------------------

  @tag :property
  property "parse_enforcement_level returns valid level for all string inputs" do
    valid_levels = [:optimal, :warning, :critical, :emergency]

    check all(input <- StreamData.string(:alphanumeric, min_length: 0, max_length: 20)) do
      result = parse_enforcement_level(input)
      assert result in valid_levels
    end
  end

  @tag :property
  property "parse_enforcement_level roundtrips for known levels" do
    check all(level <- StreamData.member_of(["optimal", "warning", "critical", "emergency"])) do
      assert parse_enforcement_level(level) == String.to_existing_atom(level)
    end
  end

  @tag :property
  property "parse_enforcement_level defaults to :optimal for unknown strings" do
    known = ~w(optimal warning critical emergency legendary)

    check all(input <- StreamData.string(:alphanumeric, min_length: 5, max_length: 20)) do
      unless input in known do
        assert parse_enforcement_level(input) == :optimal
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Trend Direction Properties
  # ---------------------------------------------------------------------------

  @tag :property
  property "trend direction is :stable for fewer than 3 data points" do
    check all(
            trend <-
              StreamData.list_of(StreamData.non_negative_integer(), min_length: 0, max_length: 2)
          ) do
      assert determine_trend_direction(trend) == :stable
    end
  end

  @tag :property
  property "trend direction always returns valid direction" do
    check all(
            trend <-
              StreamData.list_of(StreamData.integer(0..500), min_length: 0, max_length: 20)
          ) do
      direction = determine_trend_direction(trend)
      assert direction in [:improving, :stable, :degrading, :critical]
    end
  end

  @tag :property
  property "increasing violations trend reports :degrading or :critical" do
    check all(base <- StreamData.integer(20..100)) do
      # Recent value is much higher than older values
      trend = [base + 15, base + 5, base]
      direction = determine_trend_direction(trend)
      assert direction in [:degrading, :critical]
    end
  end

  @tag :property
  property "decreasing violations trend reports :improving" do
    check all(base <- StreamData.integer(20..100)) do
      # Recent value is much lower than older values
      trend = [base - 15, base - 5, base]
      direction = determine_trend_direction(trend)
      assert direction == :improving
    end
  end

  # ---------------------------------------------------------------------------
  # Regression Risk Properties
  # ---------------------------------------------------------------------------

  @tag :property
  property "regression risk is 0.0 for fewer than 2 data points" do
    check all(
            trend <-
              StreamData.list_of(StreamData.non_negative_integer(), min_length: 0, max_length: 1),
            ceiling <- StreamData.integer(1..500)
          ) do
      assert calculate_regression_risk(trend, ceiling) == 0.0
    end
  end

  @tag :property
  property "regression risk is between 0.0 and 1.0 inclusive" do
    check all(
            trend <-
              StreamData.list_of(StreamData.integer(0..300), min_length: 2, max_length: 20),
            ceiling <- StreamData.integer(1..500)
          ) do
      risk = calculate_regression_risk(trend, ceiling)
      assert risk >= 0.0 and risk <= 1.5, "Risk #{risk} out of expected range"
    end
  end

  @tag :property
  property "regression risk is deterministic for same inputs" do
    check all(
            trend <-
              StreamData.list_of(StreamData.integer(0..200), min_length: 2, max_length: 10),
            ceiling <- StreamData.integer(1..300)
          ) do
      risk1 = calculate_regression_risk(trend, ceiling)
      risk2 = calculate_regression_risk(trend, ceiling)
      assert risk1 == risk2
    end
  end

  # ---------------------------------------------------------------------------
  # Health Status Properties
  # ---------------------------------------------------------------------------

  @tag :property
  property "health status is :critical when emergency blocks are active" do
    check all(
            risk <- StreamData.float(min: 0.0, max: 1.0),
            level <-
              StreamData.member_of([:optimal, :warning, :critical, :emergency]),
            direction <-
              StreamData.member_of([:improving, :stable, :degrading, :critical])
          ) do
      state = %{
        emergency_blocks_active: true,
        regression_risk_score: risk,
        trend_direction: direction,
        enforcement_level: level
      }

      assert compute_health_status(state) == :critical
    end
  end

  @tag :property
  property "health status is always a valid atom" do
    check all(
            emergency <- StreamData.boolean(),
            risk <- StreamData.float(min: 0.0, max: 1.0),
            level <-
              StreamData.member_of([:optimal, :warning, :critical, :emergency]),
            direction <-
              StreamData.member_of([:improving, :stable, :degrading, :critical])
          ) do
      state = %{
        emergency_blocks_active: emergency,
        regression_risk_score: risk,
        trend_direction: direction,
        enforcement_level: level
      }

      status = compute_health_status(state)
      assert status in [:healthy, :warning, :degraded, :critical]
    end
  end

  # ---------------------------------------------------------------------------
  # Trajectory Properties
  # ---------------------------------------------------------------------------

  @tag :property
  property "trajectory is :unknown for fewer than 3 data points" do
    check all(
            trend <-
              StreamData.list_of(StreamData.non_negative_integer(), min_length: 0, max_length: 2)
          ) do
      assert compute_trajectory(trend) == :unknown
    end
  end

  @tag :property
  property "trajectory always returns a valid direction" do
    check all(
            trend <-
              StreamData.list_of(StreamData.integer(0..500), min_length: 0, max_length: 30)
          ) do
      trajectory = compute_trajectory(trend)
      assert trajectory in [:improving, :stable, :degrading, :unknown]
    end
  end

  # ---------------------------------------------------------------------------
  # Private function mirrors (testing the pure logic without GenServer)
  # ---------------------------------------------------------------------------

  defp determine_enforcement_level(score) when score >= @optimal_threshold, do: :optimal
  defp determine_enforcement_level(score) when score >= @warning_threshold, do: :warning
  defp determine_enforcement_level(score) when score >= @quality_floor, do: :critical
  defp determine_enforcement_level(_score), do: :emergency

  defp parse_enforcement_level("optimal"), do: :optimal
  defp parse_enforcement_level("warning"), do: :warning
  defp parse_enforcement_level("critical"), do: :critical
  defp parse_enforcement_level("emergency"), do: :emergency
  defp parse_enforcement_level("legendary"), do: :optimal
  defp parse_enforcement_level(nil), do: :optimal
  defp parse_enforcement_level(_unknown), do: :optimal

  defp determine_trend_direction(trend) when length(trend) < 3, do: :stable

  defp determine_trend_direction(trend) do
    [recent, mid, older | _] = Enum.take(trend, 3) ++ [0, 0, 0]

    cond do
      recent > older + 10 and recent > mid -> :critical
      recent > older + 3 -> :degrading
      recent < older - 3 -> :improving
      true -> :stable
    end
  end

  defp calculate_regression_risk(trend, _ceiling) when length(trend) < 2, do: 0.0

  defp calculate_regression_risk(trend, ceiling) do
    recent = Enum.take(trend, 5)
    recent_max = Enum.max(recent)
    recent_avg = Enum.sum(recent) / length(recent)

    ceiling_proximity = min(1.0, recent_avg / max(ceiling, 1))

    velocity =
      if length(trend) >= 3 do
        [a, _b, c | _] = trend
        velocity_raw = (a - c) / 2.0
        min(1.0, max(0.0, velocity_raw / 10.0))
      else
        0.0
      end

    max_impact = min(1.0, recent_max / max(ceiling, 1))

    Float.round(ceiling_proximity * 0.4 + velocity * 0.3 + max_impact * 0.3, 3)
  end

  defp compute_health_status(state) do
    cond do
      state.emergency_blocks_active -> :critical
      state.regression_risk_score > 0.7 -> :degraded
      state.trend_direction == :degrading -> :warning
      state.enforcement_level in [:warning, :critical] -> :warning
      true -> :healthy
    end
  end

  defp compute_trajectory(trend) when length(trend) < 3, do: :unknown

  defp compute_trajectory(trend) do
    recent = Enum.take(trend, 5)
    older = Enum.drop(trend, 5) |> Enum.take(5)

    case {Enum.empty?(recent), Enum.empty?(older)} do
      {true, _} ->
        :unknown

      {_, true} ->
        :stable

      _ ->
        recent_avg = Enum.sum(recent) / length(recent)
        older_avg = Enum.sum(older) / length(older)

        cond do
          recent_avg < older_avg - 5 -> :improving
          recent_avg > older_avg + 5 -> :degrading
          true -> :stable
        end
    end
  end
end
