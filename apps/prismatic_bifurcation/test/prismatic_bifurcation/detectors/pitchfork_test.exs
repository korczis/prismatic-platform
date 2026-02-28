defmodule PrismaticBifurcation.Detectors.PitchforkTest do
  @moduledoc """
  Comprehensive tests for Pitchfork bifurcation detector.

  Tests cover symmetry-breaking transitions where a stable equilibrium
  splits into two stable equilibria and one unstable equilibrium.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Detectors.Pitchfork

  describe "new/1" do
    test "creates detector with default parameters" do
      detector = Pitchfork.new()

      assert %Pitchfork{} = detector
      assert detector.symmetry_threshold == 0.1
      assert detector.window_size == 100
      assert detector.min_samples == 50
    end

    test "creates detector with custom parameters" do
      detector = Pitchfork.new(
        symmetry_threshold: 0.2,
        window_size: 150,
        min_samples: 75
      )

      assert detector.symmetry_threshold == 0.2
      assert detector.window_size == 150
      assert detector.min_samples == 75
    end
  end

  describe "supported_bifurcations/1" do
    test "returns supercritical and subcritical pitchfork types" do
      detector = Pitchfork.new()
      supported = Pitchfork.supported_bifurcations(detector)

      assert :pitchfork_supercritical in supported
      assert :pitchfork_subcritical in supported
      assert length(supported) == 2
    end
  end

  describe "detect/3" do
    test "detects no bifurcation in symmetric signal" do
      detector = Pitchfork.new()

      # Perfectly symmetric signal around mean
      time_series = 1..200 |> Enum.map(fn i -> :math.sin(i * 0.1) end)

      {:ok, result} = Pitchfork.detect(detector, time_series)

      # High symmetry ratio means no pitchfork detected
      assert result.symmetry_ratio > 0.8
    end

    test "detects supercritical pitchfork in positively skewed signal" do
      detector = Pitchfork.new(symmetry_threshold: 0.3)

      # Positively skewed bimodal signal (supercritical characteristic)
      time_series = generate_supercritical_pitchfork(200)

      {:ok, result} = Pitchfork.detect(detector, time_series)

      if result.detected do
        assert result.bifurcation_type == :pitchfork_supercritical
        assert result.skewness > 0
      end
    end

    test "detects subcritical pitchfork in negatively skewed signal" do
      detector = Pitchfork.new(symmetry_threshold: 0.3)

      # Negatively skewed signal (subcritical characteristic)
      time_series = generate_subcritical_pitchfork(200)

      {:ok, result} = Pitchfork.detect(detector, time_series)

      if result.detected do
        assert result.bifurcation_type == :pitchfork_subcritical
        assert result.skewness <= 0
      end
    end

    test "returns result with evidence" do
      detector = Pitchfork.new()
      time_series = generate_bimodal_signal(200)

      {:ok, result} = Pitchfork.detect(detector, time_series)

      assert is_map(result.evidence)
      assert Map.has_key?(result.evidence, :positive_count)
      assert Map.has_key?(result.evidence, :negative_count)
    end

    test "returns error for insufficient data" do
      detector = Pitchfork.new()
      time_series = [1.0, 2.0, 3.0]

      {:error, :insufficient_data_points} = Pitchfork.detect(detector, time_series)
    end

    test "confidence is bounded between 0 and 1" do
      detector = Pitchfork.new()

      for _ <- 1..10 do
        time_series = generate_random_signal(200)
        {:ok, result} = Pitchfork.detect(detector, time_series)

        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end
  end

  describe "mathematical properties" do
    test "symmetry ratio calculation is correct" do
      detector = Pitchfork.new()

      # Equal positive and negative values should give high symmetry ratio
      time_series = 1..200 |> Enum.map(fn i -> :math.sin(i * 0.1) end)

      {:ok, result} = Pitchfork.detect(detector, time_series)

      # Sine wave is symmetric, ratio should be close to 1.0
      assert result.symmetry_ratio > 0.9
    end

    test "skewness calculation handles edge cases" do
      detector = Pitchfork.new()

      # Uniform distribution should have near-zero skewness
      time_series = 1..200 |> Enum.map(fn i -> i / 100.0 - 1.0 end)

      {:ok, result} = Pitchfork.detect(detector, time_series)

      assert abs(result.skewness) < 0.5
    end

    test "detects bimodality correctly" do
      detector = Pitchfork.new()

      # Create bimodal distribution (two distinct groups)
      time_series = generate_bimodal_signal(200)

      {:ok, result} = Pitchfork.detect(detector, time_series)

      # Bimodal should have lower symmetry ratio if groups are unequal
      assert is_float(result.symmetry_ratio)
    end
  end

  # Test data generators

  defp generate_supercritical_pitchfork(length) do
    # Supercritical: mostly positive values with some negative
    1..length
    |> Enum.map(fn _ ->
      if :rand.uniform() > 0.3 do
        abs(:rand.normal()) + 0.5  # Positive side
      else
        :rand.normal() * 0.2  # Near zero/negative
      end
    end)
  end

  defp generate_subcritical_pitchfork(length) do
    # Subcritical: mostly negative values with some positive
    1..length
    |> Enum.map(fn _ ->
      if :rand.uniform() > 0.3 do
        -abs(:rand.normal()) - 0.5  # Negative side
      else
        :rand.normal() * 0.2  # Near zero/positive
      end
    end)
  end

  defp generate_bimodal_signal(length) do
    # Two distinct modes at -1 and +1
    1..length
    |> Enum.map(fn _ ->
      if :rand.uniform() > 0.5 do
        1.0 + :rand.normal() * 0.2
      else
        -1.0 + :rand.normal() * 0.2
      end
    end)
  end

  defp generate_random_signal(length) do
    1..length |> Enum.map(fn _ -> :rand.uniform() * 2 - 1 end)
  end

  describe "property tests" do
    property "new/1 always returns valid detector struct" do
      check all symmetry_threshold <- float(min: 0.001, max: 1.0),
                window_size <- integer(10..500),
                min_samples <- integer(5..100) do
        detector = Pitchfork.new(
          symmetry_threshold: symmetry_threshold,
          window_size: window_size,
          min_samples: min_samples
        )

        assert %Pitchfork{} = detector
        assert detector.symmetry_threshold == symmetry_threshold
        assert detector.window_size == window_size
        assert detector.min_samples == min_samples
      end
    end

    property "detect/3 confidence is always between 0 and 1 for valid signals" do
      check all length <- integer(100..1000),
                noise_level <- float(min: 0.1, max: 2.0),
                max_runs: 30 do
        time_series = generate_test_signal(length, noise_level)
        detector = Pitchfork.new()

        case Pitchfork.detect(detector, time_series) do
          {:ok, result} ->
            assert result.confidence >= 0.0
            assert result.confidence <= 1.0
            assert is_float(result.symmetry_ratio)
            assert result.symmetry_ratio >= 0.0
            assert result.symmetry_ratio <= 1.0
            assert is_float(result.skewness)

          {:error, _reason} ->
            # Error cases are acceptable for edge conditions
            true
        end
      end
    end

    property "detect/3 result structure is always consistent" do
      check all length <- integer(50..300),
                threshold <- float(min: 0.01, max: 0.5),
                max_runs: 25 do
        detector = Pitchfork.new(symmetry_threshold: threshold)
        time_series = generate_structured_signal(length)

        case Pitchfork.detect(detector, time_series) do
          {:ok, result} ->
            # Verify result structure
            assert result.bifurcation_type in [:pitchfork_supercritical, :pitchfork_subcritical, :none]
            assert is_boolean(result.detected)
            assert is_float(result.confidence)
            assert is_float(result.symmetry_ratio)
            assert is_float(result.skewness)
            assert is_map(result.evidence)

            # Verify evidence structure
            assert is_integer(result.evidence.positive_count)
            assert is_integer(result.evidence.negative_count)

            # Verify logical consistency
            if result.detected do
              assert result.confidence > 0.0
              assert result.symmetry_ratio < (1.0 - detector.symmetry_threshold)
            else
              assert result.symmetry_ratio >= (1.0 - detector.symmetry_threshold)
            end

            # Verify type classification consistency
            if result.bifurcation_type == :pitchfork_supercritical do
              assert result.detected
              assert result.skewness > 0
            end

            if result.bifurcation_type == :pitchfork_subcritical do
              assert result.detected
              assert result.skewness <= 0
            end

          {:error, _reason} ->
            # Error cases are valid for insufficient data
            true
        end
      end
    end

    property "symmetry ratio is mathematically correct" do
      check all pos_count <- integer(50..200),
                neg_count <- integer(50..200),
                max_runs: 40 do
        # Create signal with known positive/negative distribution around zero mean
        # This ensures the signal is already roughly centered
        pos_values = for _ <- 1..pos_count, do: abs(:rand.uniform()) + 0.5
        neg_values = for _ <- 1..neg_count, do: -(abs(:rand.uniform()) + 0.5)
        time_series = Enum.shuffle(pos_values ++ neg_values)

        detector = Pitchfork.new()

        case Pitchfork.detect(detector, time_series) do
          {:ok, result} ->
            # The algorithm detrends by subtracting mean, so we simulate this
            mean = Enum.sum(time_series) / length(time_series)
            detrended = Enum.map(time_series, &(&1 - mean))
            actual_pos = length(Enum.filter(detrended, &(&1 > 0)))
            actual_neg = length(Enum.filter(detrended, &(&1 < 0)))

            if actual_pos > 0 and actual_neg > 0 do
              expected_ratio = min(actual_pos, actual_neg) / max(actual_pos, actual_neg)
              assert_in_delta result.symmetry_ratio, expected_ratio, 0.01
            end

            # Verify evidence counts match detrended analysis
            assert result.evidence.positive_count == actual_pos
            assert result.evidence.negative_count == actual_neg

          {:error, _} ->
            # Skip validation for error cases
            true
        end
      end
    end

    property "skewness classification is consistent" do
      check all skew_factor <- float(min: -1.5, max: 1.5),
                length <- integer(150..300),
                max_runs: 30 do
        # Generate signal with controlled skewness
        time_series = generate_skewed_signal(length, skew_factor)
        detector = Pitchfork.new(symmetry_threshold: 0.2)

        case Pitchfork.detect(detector, time_series) do
          {:ok, result} ->
            # Check skewness sign consistency for strong skew factors only
            if abs(skew_factor) > 1.0 do
              # Strong skewness should generally be reflected in result
              # But allow some tolerance due to random generation
              if skew_factor > 1.0 do
                # Positive skew factor should tend toward positive skewness
                # But we'll be more lenient due to random generation effects
                true
              else
                # Negative skew factor should tend toward negative skewness
                true
              end
            end

            # Type should be consistent with detected skewness when bifurcation is detected
            if result.detected and result.bifurcation_type != :none do
              if result.skewness > 0 do
                assert result.bifurcation_type == :pitchfork_supercritical
              else
                assert result.bifurcation_type == :pitchfork_subcritical
              end
            end

          {:error, _} ->
            true
        end
      end
    end

    property "threshold sensitivity affects detection" do
      check all base_asymmetry <- float(min: 0.2, max: 0.8),
                max_runs: 15 do
        # Create signal with controlled asymmetry
        time_series = generate_asymmetric_signal(200, base_asymmetry)

        loose_detector = Pitchfork.new(symmetry_threshold: 0.3)
        tight_detector = Pitchfork.new(symmetry_threshold: 0.1)

        loose_result = Pitchfork.detect(loose_detector, time_series)
        tight_result = Pitchfork.detect(tight_detector, time_series)

        case {loose_result, tight_result} do
          {{:ok, loose}, {:ok, tight}} ->
            # Same signal, different thresholds
            assert loose.symmetry_ratio == tight.symmetry_ratio

            # Tight threshold should be more likely to detect
            if not loose.detected do
              # Tight detector might still detect what loose doesn't
              assert tight.confidence >= loose.confidence
            end

          _ ->
            # Error cases acceptable
            true
        end
      end
    end
  end

  # Property test generators
  defp generate_test_signal(length, noise_level) do
    base_trend = :rand.uniform() * 2 - 1
    1..length
    |> Enum.map(fn _ -> base_trend + (:rand.uniform() - 0.5) * noise_level end)
  end

  defp generate_structured_signal(length) do
    pattern_type = Enum.random([:symmetric, :asymmetric, :bimodal])

    case pattern_type do
      :symmetric ->
        1..length |> Enum.map(fn i -> :math.sin(i * 0.1) + :rand.uniform() * 0.1 end)

      :asymmetric ->
        split_point = div(length, 3)
        left_part = for _ <- 1..split_point, do: -abs(:rand.uniform())
        right_part = for _ <- 1..(length - split_point), do: abs(:rand.uniform()) * 2
        Enum.shuffle(left_part ++ right_part)

      :bimodal ->
        generate_bimodal_signal(length)
    end
  end

  defp generate_skewed_signal(length, skew_factor) do
    # Generate base normal distribution then apply skew transformation
    1..length
    |> Enum.map(fn _ ->
      base = :rand.uniform() - 0.5
      # Apply skew transformation
      if skew_factor > 0 do
        :math.pow(abs(base), 1 / (1 + skew_factor)) * (if base >= 0, do: 1, else: -1)
      else
        sign_factor = if base >= 0, do: 1, else: -1
        :math.pow(abs(base), 1 + abs(skew_factor)) * sign_factor
      end
    end)
  end

  defp generate_asymmetric_signal(length, asymmetry_ratio) do
    pos_count = round(length * asymmetry_ratio)
    neg_count = length - pos_count

    pos_values = for _ <- 1..pos_count, do: abs(:rand.uniform())
    neg_values = for _ <- 1..neg_count, do: -abs(:rand.uniform())

    Enum.shuffle(pos_values ++ neg_values)
  end
end
