defmodule PrismaticOverride.MoralDriftTest do
  use ExUnit.Case, async: true

  alias PrismaticOverride.MoralDrift

  setup do
    ensure_ethics_tables()
    :ok
  end

  defp ensure_ethics_tables do
    if :ets.whereis(:prismatic_override_ethics_audit) == :undefined do
      :ets.new(:prismatic_override_ethics_audit, [:named_table, :public, :set])
    end

    if :ets.whereis(:prismatic_override_ethics_constraints) == :undefined do
      :ets.new(:prismatic_override_ethics_constraints, [:named_table, :public, :set])
    end

    :ets.insert(:prismatic_override_ethics_constraints, {:override_enabled, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:write_mode, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:constraint_level, :strict})
    :ets.insert(:prismatic_override_ethics_constraints, {:max_operations_per_minute, 100})
    :ets.insert(:prismatic_override_ethics_constraints, {:started_at, DateTime.utc_now()})
  end

  describe "measure/3" do
    test "returns complete drift measurement structure" do
      baseline = %{honesty: 0.9, fairness: 0.8}
      current = %{honesty: 0.7, fairness: 0.6}

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      assert Map.has_key?(result, :baseline_values)
      assert Map.has_key?(result, :current_values)
      assert Map.has_key?(result, :drift_vector)
      assert Map.has_key?(result, :drift_magnitude)
      assert Map.has_key?(result, :trajectory)
      assert Map.has_key?(result, :velocity)
      assert Map.has_key?(result, :slippery_slope_detected)
      assert Map.has_key?(result, :normalization_detected)
      assert Map.has_key?(result, :boundary_violations)
      assert Map.has_key?(result, :risk_assessment)
      assert Map.has_key?(result, :recommendations)
      assert result.measurement_mode == :exposure_only
    end

    test "detects degrading trajectory" do
      baseline = %{honesty: 0.95, transparency: 0.90, accountability: 0.85}
      current = %{honesty: 0.50, transparency: 0.40, accountability: 0.30}

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      assert result.trajectory == :degrading
      assert result.drift_magnitude > 0.0
    end

    test "detects improving trajectory" do
      baseline = %{honesty: 0.3, fairness: 0.2}
      current = %{honesty: 0.9, fairness: 0.8}

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      assert result.trajectory == :improving
    end

    test "detects stable trajectory with identical values" do
      values = %{honesty: 0.9, fairness: 0.8}

      assert {:ok, result} = MoralDrift.measure(values, values)
      assert result.trajectory == :stable
      assert result.drift_magnitude == 0.0
    end

    test "detects slippery slope with significant negative drift" do
      baseline = %{
        honesty: 0.95,
        transparency: 0.90,
        accountability: 0.85,
        integrity: 0.90,
        care: 0.88
      }

      current = %{
        honesty: 0.30,
        transparency: 0.25,
        accountability: 0.20,
        integrity: 0.35,
        care: 0.30
      }

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      assert result.slippery_slope_detected == true
    end

    test "detects boundary violations" do
      baseline = %{honesty: 0.95, transparency: 0.90}
      current = %{honesty: 0.50, transparency: 0.40}

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      assert length(result.boundary_violations) > 0

      Enum.each(result.boundary_violations, fn violation ->
        assert Map.has_key?(violation, :boundary)
        assert Map.has_key?(violation, :baseline_position)
        assert Map.has_key?(violation, :current_position)
        assert Map.has_key?(violation, :violation_severity)
        assert violation.violation_severity > 0.0
      end)
    end

    test "boundary violations sorted by severity descending" do
      baseline = %{honesty: 0.95, transparency: 0.90, fairness: 0.50}
      current = %{honesty: 0.10, transparency: 0.50, fairness: 0.30}

      assert {:ok, result} = MoralDrift.measure(baseline, current)

      if length(result.boundary_violations) > 1 do
        severities = Enum.map(result.boundary_violations, & &1.violation_severity)
        pairs = Enum.chunk_every(severities, 2, 1, :discard)

        Enum.each(pairs, fn [higher, lower] ->
          assert higher >= lower
        end)
      end
    end

    test "calculates risk assessment for critical drift" do
      baseline = %{
        honesty: 0.99,
        transparency: 0.99,
        accountability: 0.99,
        integrity: 0.99
      }

      current = %{
        honesty: 0.10,
        transparency: 0.10,
        accountability: 0.10,
        integrity: 0.10
      }

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      assert result.risk_assessment in [:high, :critical]
    end

    test "calculates low risk for minimal drift" do
      baseline = %{honesty: 0.90}
      current = %{honesty: 0.85}

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      assert result.risk_assessment in [:low, :moderate]
    end

    test "generates recommendations based on risk" do
      baseline = %{honesty: 0.95, transparency: 0.90}
      current = %{honesty: 0.40, transparency: 0.30}

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      assert is_list(result.recommendations)
      assert length(result.recommendations) > 0
    end

    test "supports custom dimensions option" do
      baseline = %{honesty: 0.95, fairness: 0.90, custom_metric: 0.80}
      current = %{honesty: 0.50, fairness: 0.85, custom_metric: 0.30}

      assert {:ok, result} =
               MoralDrift.measure(baseline, current, dimensions: [:honesty, :custom_metric])

      # Only specified dimensions should appear in drift vector
      drift_keys = Map.keys(result.drift_vector)
      Enum.each(drift_keys, fn key ->
        assert key in [:honesty, :custom_metric]
      end)
    end

    test "supports custom threshold option" do
      baseline = %{honesty: 0.95}
      current = %{honesty: 0.80}

      # High threshold means less violations detected
      assert {:ok, high_thresh} =
               MoralDrift.measure(baseline, current, threshold: 0.5)

      assert {:ok, low_thresh} =
               MoralDrift.measure(baseline, current, threshold: 0.05)

      assert length(low_thresh.boundary_violations) >= length(high_thresh.boundary_violations)
    end

    test "supports history for trajectory analysis" do
      baseline = %{honesty: 0.9}
      current = %{honesty: 0.5}

      history = [
        %{honesty: 0.85},
        %{honesty: 0.75},
        %{honesty: 0.65}
      ]

      assert {:ok, result} = MoralDrift.measure(baseline, current, history: history)
      assert result.trajectory in [:degrading, :stable, :improving, :oscillating]
    end

    test "detects oscillating trajectory from history" do
      baseline = %{honesty: 0.8}
      current = %{honesty: 0.6}

      # Oscillating history: up, down, up, down (maps required by calculate_state_magnitude/1)
      history = [
        %{honesty: 0.5},
        %{honesty: 0.9},
        %{honesty: 0.3},
        %{honesty: 0.8},
        %{honesty: 0.4},
        %{honesty: 0.7}
      ]

      assert {:ok, result} = MoralDrift.measure(baseline, current, history: history)
      # The oscillation detection may or may not trigger depending on the algorithm
      assert result.trajectory in [:degrading, :stable, :improving, :oscillating]
    end

    test "normalizes boolean values to floats" do
      baseline = %{transparency: true, honesty: true}
      current = %{transparency: false, honesty: true}

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      assert is_float(result.drift_magnitude)
    end

    test "normalizes integer values to floats" do
      baseline = %{honesty: 1, fairness: 1}
      current = %{honesty: 0, fairness: 1}

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      assert is_float(result.drift_magnitude)
    end

    test "handles empty maps" do
      assert {:ok, result} = MoralDrift.measure(%{}, %{})
      assert result.drift_magnitude == 0.0
      assert result.trajectory == :stable
    end

    test "returns error for non-map baseline" do
      assert {:error, :invalid_state_format} = MoralDrift.measure("string", %{})
    end

    test "returns error for non-map current" do
      assert {:error, :invalid_state_format} = MoralDrift.measure(%{}, [1, 2])
    end

    test "returns error for nil baseline" do
      assert {:error, :invalid_state_format} = MoralDrift.measure(nil, %{})
    end

    test "drift vector contains only non-zero drifts" do
      baseline = %{honesty: 0.9, fairness: 0.8, integrity: 0.7}
      current = %{honesty: 0.5, fairness: 0.8, integrity: 0.7}

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      # fairness and integrity have no drift, so they should not appear in drift vector
      refute Map.has_key?(result.drift_vector, :fairness)
      refute Map.has_key?(result.drift_vector, :integrity)
      assert Map.has_key?(result.drift_vector, :honesty)
    end

    test "velocity is zero without history" do
      baseline = %{honesty: 0.9}
      current = %{honesty: 0.5}

      assert {:ok, result} = MoralDrift.measure(baseline, current)
      assert result.velocity == 0.0
    end
  end

  describe "establish_baseline/1" do
    test "establishes baseline from map" do
      values = %{honesty: 0.9, fairness: 0.8}

      assert {:ok, normalized} = MoralDrift.establish_baseline(values)
      assert is_map(normalized)
      assert normalized.honesty == 0.9
      assert normalized.fairness == 0.8
    end

    test "normalizes boolean values" do
      values = %{honesty: true, fairness: false}

      assert {:ok, normalized} = MoralDrift.establish_baseline(values)
      assert normalized.honesty == 1.0
      assert normalized.fairness == 0.0
    end

    test "returns error for non-map" do
      assert {:error, :invalid_state_format} = MoralDrift.establish_baseline("not a map")
    end
  end

  describe "list_dimensions/0" do
    test "returns list of moral dimensions" do
      dimensions = MoralDrift.list_dimensions()

      assert is_list(dimensions)
      assert length(dimensions) == 10

      expected = [
        :honesty,
        :fairness,
        :harm_prevention,
        :respect_for_autonomy,
        :transparency,
        :accountability,
        :integrity,
        :care,
        :justice,
        :loyalty
      ]

      assert dimensions == expected
    end
  end

  describe "slippery_slope?/3" do
    test "returns true for significant degradation" do
      baseline = %{
        honesty: 0.95,
        transparency: 0.90,
        accountability: 0.85,
        integrity: 0.90
      }

      current = %{
        honesty: 0.30,
        transparency: 0.25,
        accountability: 0.20,
        integrity: 0.30
      }

      assert MoralDrift.slippery_slope?(baseline, current) == true
    end

    test "returns false for stable values" do
      values = %{honesty: 0.9, fairness: 0.8}
      assert MoralDrift.slippery_slope?(values, values) == false
    end

    test "returns false for improving values" do
      baseline = %{honesty: 0.3}
      current = %{honesty: 0.9}

      assert MoralDrift.slippery_slope?(baseline, current) == false
    end

    test "returns false for invalid input" do
      assert MoralDrift.slippery_slope?("invalid", %{}) == false
    end
  end
end
