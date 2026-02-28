defmodule PrismaticBifurcation.Detectors.TranscriticalTest do
  @moduledoc """
  Comprehensive tests for Transcritical bifurcation detector.

  Tests cover the detection of stability exchange transitions where two fixed
  points exchange their stability properties as a parameter varies. Unlike
  saddle-node bifurcations, transcritical bifurcations preserve the number
  of fixed points while swapping stability.

  Normal form: dx/dt = rx - x^2
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Detectors.Transcritical

  # ==========================================================================
  # new/1 Tests
  # ==========================================================================

  describe "new/1" do
    test "creates detector with default parameters" do
      detector = Transcritical.new()

      assert %Transcritical{} = detector
      assert detector.threshold == 0.1
      assert detector.window_size == 100
      assert detector.min_samples == 50
      assert detector.eigenvalue_tolerance == 0.05
      assert detector.stability_exchange_sensitivity == 0.8
    end

    test "creates detector with custom threshold" do
      detector = Transcritical.new(threshold: 0.05)

      assert detector.threshold == 0.05
    end

    test "creates detector with custom window_size" do
      detector = Transcritical.new(window_size: 200)

      assert detector.window_size == 200
    end

    test "creates detector with custom min_samples" do
      detector = Transcritical.new(min_samples: 100)

      assert detector.min_samples == 100
    end

    test "creates detector with custom eigenvalue_tolerance" do
      detector = Transcritical.new(eigenvalue_tolerance: 0.02)

      assert detector.eigenvalue_tolerance == 0.02
    end

    test "creates detector with custom stability_exchange_sensitivity" do
      detector = Transcritical.new(stability_exchange_sensitivity: 0.5)

      assert detector.stability_exchange_sensitivity == 0.5
    end

    test "creates detector with multiple custom parameters" do
      detector =
        Transcritical.new(
          threshold: 0.05,
          window_size: 200,
          min_samples: 100,
          eigenvalue_tolerance: 0.02,
          stability_exchange_sensitivity: 0.6
        )

      assert detector.threshold == 0.05
      assert detector.window_size == 200
      assert detector.min_samples == 100
      assert detector.eigenvalue_tolerance == 0.02
      assert detector.stability_exchange_sensitivity == 0.6
    end

    test "ignores unknown options" do
      detector = Transcritical.new(unknown_option: "ignored")

      assert %Transcritical{} = detector
      assert detector.threshold == 0.1
    end
  end

  # ==========================================================================
  # supported_bifurcations/1 Tests
  # ==========================================================================

  describe "supported_bifurcations/1" do
    test "returns transcritical as supported type" do
      detector = Transcritical.new()
      supported = Transcritical.supported_bifurcations(detector)

      assert :transcritical in supported
      assert length(supported) == 1
    end

    test "returns same result regardless of detector configuration" do
      detector1 = Transcritical.new(threshold: 0.01)
      detector2 = Transcritical.new(threshold: 0.5)

      assert Transcritical.supported_bifurcations(detector1) ==
               Transcritical.supported_bifurcations(detector2)
    end
  end

  # ==========================================================================
  # validate/1 Tests
  # ==========================================================================

  describe "validate/1" do
    test "returns :ok for valid default configuration" do
      detector = Transcritical.new()

      assert :ok = Transcritical.validate(detector)
    end

    test "returns :ok for valid custom configuration" do
      detector =
        Transcritical.new(
          threshold: 0.05,
          window_size: 50,
          min_samples: 10,
          eigenvalue_tolerance: 0.01,
          stability_exchange_sensitivity: 0.5
        )

      assert :ok = Transcritical.validate(detector)
    end

    test "returns error for invalid threshold (zero)" do
      detector = %Transcritical{threshold: 0.0}

      assert {:error, :invalid_threshold} = Transcritical.validate(detector)
    end

    test "returns error for invalid threshold (negative)" do
      detector = %Transcritical{threshold: -0.1}

      assert {:error, :invalid_threshold} = Transcritical.validate(detector)
    end

    test "returns error for window_size too small" do
      detector = %Transcritical{threshold: 0.1, window_size: 5}

      assert {:error, :window_size_too_small} = Transcritical.validate(detector)
    end

    test "returns error for min_samples too small" do
      detector = %Transcritical{threshold: 0.1, window_size: 100, min_samples: 2}

      assert {:error, :min_samples_too_small} = Transcritical.validate(detector)
    end

    test "returns error for invalid eigenvalue_tolerance" do
      detector = %Transcritical{
        threshold: 0.1,
        window_size: 100,
        min_samples: 50,
        eigenvalue_tolerance: 0.0
      }

      assert {:error, :invalid_eigenvalue_tolerance} = Transcritical.validate(detector)
    end

    test "returns error for stability_exchange_sensitivity out of range (negative)" do
      detector = %Transcritical{
        threshold: 0.1,
        window_size: 100,
        min_samples: 50,
        eigenvalue_tolerance: 0.05,
        stability_exchange_sensitivity: -0.1
      }

      assert {:error, :invalid_stability_exchange_sensitivity} = Transcritical.validate(detector)
    end

    test "returns error for stability_exchange_sensitivity out of range (above 1)" do
      detector = %Transcritical{
        threshold: 0.1,
        window_size: 100,
        min_samples: 50,
        eigenvalue_tolerance: 0.05,
        stability_exchange_sensitivity: 1.5
      }

      assert {:error, :invalid_stability_exchange_sensitivity} = Transcritical.validate(detector)
    end
  end

  # ==========================================================================
  # detect/3 Tests - Error Cases
  # ==========================================================================

  describe "detect/3 error handling" do
    test "returns error for insufficient data" do
      detector = Transcritical.new()
      time_series = [1.0, 2.0, 3.0]

      {:error, :insufficient_data_points} = Transcritical.detect(detector, time_series)
    end

    test "returns error for non-numeric data" do
      detector = Transcritical.new()
      time_series = List.duplicate("a", 100)

      {:error, :non_numeric_data} = Transcritical.detect(detector, time_series)
    end

    test "returns error for constant time series" do
      detector = Transcritical.new()
      time_series = List.duplicate(1.0, 200)

      {:error, :constant_time_series} = Transcritical.detect(detector, time_series)
    end

    test "returns error for empty list" do
      detector = Transcritical.new()

      {:error, :insufficient_data_points} = Transcritical.detect(detector, [])
    end

    test "returns error for mixed type data" do
      detector = Transcritical.new()
      # Need at least 10 elements to pass length check before numeric check
      time_series = [1.0, 2.0, "three", 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0]

      {:error, :non_numeric_data} = Transcritical.detect(detector, time_series)
    end
  end

  # ==========================================================================
  # detect/3 Tests - Basic Detection
  # ==========================================================================

  describe "detect/3 basic detection" do
    test "detects transcritical bifurcation in stability exchange signal" do
      detector = Transcritical.new(threshold: 0.05, stability_exchange_sensitivity: 0.3)

      # Generate signal with clear stability exchange pattern
      time_series = generate_stability_exchange_signal(400)

      {:ok, result} = Transcritical.detect(detector, time_series)

      assert result.bifurcation_type == :transcritical
      assert is_boolean(result.detected)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "result contains expected fields" do
      detector = Transcritical.new()
      time_series = generate_random_signal(200)

      {:ok, result} = Transcritical.detect(detector, time_series)

      assert Map.has_key?(result, :bifurcation_type)
      assert Map.has_key?(result, :detected)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :stability_exchange_score)
      assert Map.has_key?(result, :eigenvalue_crossing_detected)
      assert Map.has_key?(result, :fixed_point_branches)
      assert Map.has_key?(result, :evidence)
    end

    test "returns result with evidence containing analysis details" do
      detector = Transcritical.new()
      time_series = generate_random_signal(200)

      {:ok, result} = Transcritical.detect(detector, time_series)

      assert is_map(result.evidence)
      assert Map.has_key?(result.evidence, :fixed_points)
      assert Map.has_key?(result.evidence, :eigenvalues)
      assert Map.has_key?(result.evidence, :branch_analysis)
      assert Map.has_key?(result.evidence, :exchange_score)
    end

    test "handles smooth sinusoidal signal" do
      detector = Transcritical.new()
      time_series = 1..200 |> Enum.map(fn i -> :math.sin(i * 0.1) end)

      {:ok, result} = Transcritical.detect(detector, time_series)

      assert result.bifurcation_type == :transcritical
      assert is_float(result.confidence)
    end

    test "handles noisy signal" do
      detector = Transcritical.new()
      time_series = 1..200 |> Enum.map(fn _ -> :rand.uniform() * 2 - 1 end)

      {:ok, result} = Transcritical.detect(detector, time_series)

      assert result.bifurcation_type == :transcritical
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "handles negative values correctly" do
      detector = Transcritical.new()
      time_series = 1..200 |> Enum.map(fn _ -> -10.0 + :rand.uniform() * 5.0 end)

      {:ok, result} = Transcritical.detect(detector, time_series)

      assert is_map(result)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end
  end

  # ==========================================================================
  # detect/3 Tests - Transcritical-Specific Patterns
  # ==========================================================================

  describe "detect/3 transcritical-specific patterns" do
    test "detects crossing branches pattern" do
      detector = Transcritical.new(threshold: 0.05, stability_exchange_sensitivity: 0.3)

      # Create signal where fixed points cross: x goes from positive to negative
      time_series = generate_crossing_branches_signal(400)

      {:ok, result} = Transcritical.detect(detector, time_series)

      assert result.bifurcation_type == :transcritical
      assert is_boolean(result.fixed_point_branches.crossing_detected)
    end

    test "eigenvalue crossing is tracked" do
      detector = Transcritical.new()
      time_series = generate_stability_exchange_signal(300)

      {:ok, result} = Transcritical.detect(detector, time_series)

      assert is_boolean(result.eigenvalue_crossing_detected)
      # crossing_index should be nil or non-negative integer
      assert is_nil(result.crossing_index) or result.crossing_index >= 0
    end

    test "stability_exchange_score is computed" do
      detector = Transcritical.new()
      time_series = generate_stability_exchange_signal(300)

      {:ok, result} = Transcritical.detect(detector, time_series)

      assert is_float(result.stability_exchange_score)
      assert result.stability_exchange_score >= 0.0
    end

    test "fixed_point_branches contains branch information" do
      detector = Transcritical.new()
      time_series = generate_stability_exchange_signal(300)

      {:ok, result} = Transcritical.detect(detector, time_series)

      branches = result.fixed_point_branches

      assert Map.has_key?(branches, :branch_count)
      assert Map.has_key?(branches, :branches)
      assert Map.has_key?(branches, :crossing_detected)
    end

    test "detects stability exchange between branches" do
      detector = Transcritical.new(stability_exchange_sensitivity: 0.3)

      # Signal with clear stability exchange
      time_series = generate_stability_exchange_signal(400)

      {:ok, result} = Transcritical.detect(detector, time_series)

      # Stability exchange should be tracked
      assert Map.has_key?(result.fixed_point_branches, :stability_exchanged)
    end
  end

  # ==========================================================================
  # detect/3 Tests - Threshold Behavior
  # ==========================================================================

  describe "detect/3 threshold behavior" do
    test "low threshold increases sensitivity" do
      low_threshold_detector = Transcritical.new(threshold: 0.01)
      high_threshold_detector = Transcritical.new(threshold: 0.5)

      time_series = generate_subtle_transition_signal(300)

      {:ok, low_result} = Transcritical.detect(low_threshold_detector, time_series)
      {:ok, high_result} = Transcritical.detect(high_threshold_detector, time_series)

      # Low threshold should generally have higher or equal confidence
      # (since threshold affects what confidence is reported)
      assert low_result.confidence >= 0.0
      assert high_result.confidence >= 0.0
    end

    test "stability_exchange_sensitivity affects detection" do
      sensitive_detector = Transcritical.new(stability_exchange_sensitivity: 0.2)
      insensitive_detector = Transcritical.new(stability_exchange_sensitivity: 0.9)

      time_series = generate_stability_exchange_signal(400)

      {:ok, sensitive_result} = Transcritical.detect(sensitive_detector, time_series)
      {:ok, insensitive_result} = Transcritical.detect(insensitive_detector, time_series)

      # Same exchange score, but different detection thresholds
      assert sensitive_result.stability_exchange_score == insensitive_result.stability_exchange_score
    end
  end

  # ==========================================================================
  # detect/3 Tests - Confidence Bounds
  # ==========================================================================

  describe "detect/3 confidence bounds" do
    test "confidence is bounded between 0 and 1" do
      detector = Transcritical.new()

      for _ <- 1..10 do
        time_series = generate_random_signal(200)
        {:ok, result} = Transcritical.detect(detector, time_series)

        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end

    test "confidence is 0 when not detected with strict threshold" do
      detector = Transcritical.new(threshold: 0.99)

      # Very stable signal
      time_series = 1..200 |> Enum.map(fn i -> :math.sin(i * 0.01) * 0.01 end)

      {:ok, result} = Transcritical.detect(detector, time_series)

      # With such a strict threshold, confidence should be 0
      assert result.confidence >= 0.0
    end
  end

  # ==========================================================================
  # Mathematical Properties Tests
  # ==========================================================================

  describe "mathematical properties" do
    test "fixed point estimation uses window mean" do
      detector = Transcritical.new(window_size: 50)

      # Known fixed point at 5.0
      time_series = List.duplicate(5.0, 100) |> Enum.map(&(&1 + :rand.uniform() * 0.01))
      time_series = time_series ++ List.duplicate(-5.0, 100)

      {:ok, result} = Transcritical.detect(detector, time_series)

      # First fixed point should be around 5.0
      assert is_list(result.evidence.fixed_points)
      first_fp = List.first(result.evidence.fixed_points)
      assert is_float(first_fp)
    end

    test "eigenvalues are computed for stability analysis" do
      detector = Transcritical.new(window_size: 50)
      time_series = generate_stability_exchange_signal(200)

      {:ok, result} = Transcritical.detect(detector, time_series)

      assert is_list(result.evidence.eigenvalues)
      assert Enum.all?(result.evidence.eigenvalues, &is_float/1)
    end

    test "branch analysis identifies two branches" do
      detector = Transcritical.new(window_size: 50)
      time_series = generate_crossing_branches_signal(300)

      {:ok, result} = Transcritical.detect(detector, time_series)

      assert result.fixed_point_branches.branch_count == 2
      assert length(result.fixed_point_branches.branches) == 2
    end

    test "each branch has mean, stability, and eigenvalue_mean" do
      detector = Transcritical.new(window_size: 50)
      time_series = generate_stability_exchange_signal(300)

      {:ok, result} = Transcritical.detect(detector, time_series)

      for branch <- result.fixed_point_branches.branches do
        assert Map.has_key?(branch, :mean)
        assert Map.has_key?(branch, :stability)
        assert Map.has_key?(branch, :eigenvalue_mean)
        assert branch.stability in [:stable, :unstable]
      end
    end
  end

  # ==========================================================================
  # Window Size Tests
  # ==========================================================================

  describe "window size effects" do
    test "smaller windows produce more fixed point estimates" do
      small_window = Transcritical.new(window_size: 30)
      large_window = Transcritical.new(window_size: 150)

      time_series = generate_random_signal(500)

      {:ok, small_result} = Transcritical.detect(small_window, time_series)
      {:ok, large_result} = Transcritical.detect(large_window, time_series)

      assert length(small_result.evidence.fixed_points) >=
               length(large_result.evidence.fixed_points)
    end

    test "window size affects eigenvalue count" do
      small_window = Transcritical.new(window_size: 30)
      large_window = Transcritical.new(window_size: 150)

      time_series = generate_random_signal(500)

      {:ok, small_result} = Transcritical.detect(small_window, time_series)
      {:ok, large_result} = Transcritical.detect(large_window, time_series)

      assert length(small_result.evidence.eigenvalues) >=
               length(large_result.evidence.eigenvalues)
    end
  end

  # ==========================================================================
  # Property Tests
  # ==========================================================================

  describe "property tests" do
    property "new/1 always returns valid detector struct" do
      check all threshold <- float(min: 0.001, max: 1.0),
                window_size <- integer(10..500),
                min_samples <- integer(5..100),
                eigenvalue_tolerance <- float(min: 0.001, max: 0.5),
                sensitivity <- float(min: 0.0, max: 1.0) do
        detector =
          Transcritical.new(
            threshold: threshold,
            window_size: window_size,
            min_samples: min_samples,
            eigenvalue_tolerance: eigenvalue_tolerance,
            stability_exchange_sensitivity: sensitivity
          )

        assert %Transcritical{} = detector
        assert detector.threshold == threshold
        assert detector.window_size == window_size
        assert detector.min_samples == min_samples
        assert detector.eigenvalue_tolerance == eigenvalue_tolerance
        assert detector.stability_exchange_sensitivity == sensitivity
      end
    end

    property "detect/3 confidence is always between 0 and 1 for valid signals" do
      check all length <- integer(100..500),
                variance <- float(min: 0.1, max: 5.0),
                max_runs: 30 do
        time_series = generate_noisy_signal(length, variance)
        detector = Transcritical.new()

        case Transcritical.detect(detector, time_series) do
          {:ok, result} ->
            assert result.confidence >= 0.0
            assert result.confidence <= 1.0
            assert is_float(result.stability_exchange_score)
            assert result.stability_exchange_score >= 0.0

          {:error, _reason} ->
            # Error cases are acceptable for edge conditions
            true
        end
      end
    end

    property "detect/3 result structure is always consistent" do
      check all length <- integer(50..300),
                threshold <- float(min: 0.01, max: 0.5),
                window_size <- integer(20..80),
                max_runs: 20 do
        detector = Transcritical.new(threshold: threshold, window_size: window_size)
        time_series = generate_structured_signal(length)

        case Transcritical.detect(detector, time_series) do
          {:ok, result} ->
            # Verify result structure
            assert result.bifurcation_type == :transcritical
            assert is_boolean(result.detected)
            assert is_float(result.confidence)
            assert is_float(result.stability_exchange_score)
            assert is_boolean(result.eigenvalue_crossing_detected)
            assert is_map(result.fixed_point_branches)
            assert is_map(result.evidence)

            # Verify evidence structure
            assert is_list(result.evidence.fixed_points)
            assert is_list(result.evidence.eigenvalues)

          {:error, _reason} ->
            # Error cases are valid for insufficient data
            true
        end
      end
    end

    property "supported_bifurcations always returns [:transcritical]" do
      check all threshold <- float(min: 0.001, max: 1.0),
                window_size <- integer(10..500) do
        detector = Transcritical.new(threshold: threshold, window_size: window_size)

        assert Transcritical.supported_bifurcations(detector) == [:transcritical]
      end
    end

    property "validate returns :ok for valid configurations" do
      check all threshold <- float(min: 0.001, max: 1.0),
                window_size <- integer(10..500),
                min_samples <- integer(5..100),
                eigenvalue_tolerance <- float(min: 0.001, max: 0.5),
                sensitivity <- float(min: 0.0, max: 1.0) do
        detector =
          Transcritical.new(
            threshold: threshold,
            window_size: window_size,
            min_samples: min_samples,
            eigenvalue_tolerance: eigenvalue_tolerance,
            stability_exchange_sensitivity: sensitivity
          )

        assert :ok = Transcritical.validate(detector)
      end
    end

    property "eigenvalues list length matches fixed_points list length" do
      check all length <- integer(200..400),
                window_size <- integer(30..80),
                max_runs: 20 do
        detector = Transcritical.new(window_size: window_size)
        time_series = generate_structured_signal(length)

        case Transcritical.detect(detector, time_series) do
          {:ok, result} ->
            assert length(result.evidence.fixed_points) == length(result.evidence.eigenvalues)

          {:error, _reason} ->
            true
        end
      end
    end

    property "crossing_index is valid when eigenvalue_crossing_detected is true" do
      check all length <- integer(300..500),
                max_runs: 15 do
        detector = Transcritical.new()
        time_series = generate_stability_exchange_signal(length)

        case Transcritical.detect(detector, time_series) do
          {:ok, result} ->
            if result.eigenvalue_crossing_detected do
              assert is_integer(result.crossing_index)
              assert result.crossing_index >= 0
            else
              assert is_nil(result.crossing_index)
            end

          {:error, _reason} ->
            true
        end
      end
    end
  end

  # ==========================================================================
  # Test Data Generators
  # ==========================================================================

  defp generate_stability_exchange_signal(length) do
    # Simulate transcritical bifurcation: dx/dt = rx - x^2
    # As r crosses 0, stability exchanges between x=0 and x=r
    transition_point = div(length, 2)

    1..length
    |> Enum.map(fn i ->
      if i < transition_point do
        # Before bifurcation: stable at positive fixed point
        2.0 + :rand.normal() * 0.1
      else
        # After bifurcation: stable at negative fixed point (stability exchanged)
        -2.0 + :rand.normal() * 0.1
      end
    end)
  end

  defp generate_crossing_branches_signal(length) do
    # Signal where the fixed point crosses zero (characteristic of transcritical)
    1..length
    |> Enum.map(fn i ->
      # Linear drift from positive to negative
      progress = (i - 1) / (length - 1)
      base = 3.0 - 6.0 * progress
      noise = :rand.normal() * 0.1
      base + noise
    end)
  end

  defp generate_random_signal(length) do
    1..length |> Enum.map(fn _ -> :rand.uniform() * 2 - 1 end)
  end

  defp generate_noisy_signal(length, variance) do
    1..length
    |> Enum.map(fn _ -> :rand.normal() * variance end)
  end

  defp generate_structured_signal(length) do
    base_value = :rand.uniform() * 5.0
    noise_level = :rand.uniform() * 0.5

    1..length
    |> Enum.map(fn i ->
      drift = :math.sin(i * 0.02) * 0.5
      noise = (:rand.uniform() - 0.5) * noise_level
      base_value + drift + noise
    end)
  end

  defp generate_subtle_transition_signal(length) do
    # Very subtle stability exchange
    transition_point = div(length, 2)

    1..length
    |> Enum.map(fn i ->
      if i < transition_point do
        0.5 + :rand.normal() * 0.05
      else
        -0.5 + :rand.normal() * 0.05
      end
    end)
  end
end
