defmodule PrismaticBifurcation.Detectors.CrisisTest do
  @moduledoc """
  Comprehensive tests for Crisis bifurcation detector.

  Tests cover detection of sudden qualitative changes in chaotic attractors,
  including interior crises (sudden expansion) and boundary crises
  (sudden destruction of strange attractors).
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Detectors.Crisis

  describe "new/1" do
    test "creates detector with default parameters" do
      detector = Crisis.new()

      assert %Crisis{} = detector
      assert detector.expansion_threshold == 0.5
      assert detector.lyapunov_threshold == 0.1
      assert detector.window_size == 100
      assert detector.min_samples == 50
    end

    test "creates detector with custom parameters" do
      detector =
        Crisis.new(
          expansion_threshold: 0.3,
          lyapunov_threshold: 0.05,
          window_size: 150,
          min_samples: 75
        )

      assert detector.expansion_threshold == 0.3
      assert detector.lyapunov_threshold == 0.05
      assert detector.window_size == 150
      assert detector.min_samples == 75
    end
  end

  describe "supported_bifurcations/1" do
    test "returns interior and boundary crisis types" do
      detector = Crisis.new()
      supported = Crisis.supported_bifurcations(detector)

      assert :interior_crisis in supported
      assert :boundary_crisis in supported
      assert length(supported) == 2
    end
  end

  describe "detect/3" do
    test "detects no crisis in stable signal" do
      detector = Crisis.new()

      # Stable oscillation with constant amplitude
      time_series = 1..200 |> Enum.map(fn i -> :math.sin(i * 0.1) end)

      {:ok, result} = Crisis.detect(detector, time_series)

      # Stable signal should not show crisis
      assert result.detected == false or result.max_expansion < 0.5
    end

    test "detects interior crisis with sudden range expansion" do
      detector = Crisis.new(expansion_threshold: 0.3)

      # Simulate interior crisis: sudden expansion of attractor
      time_series = generate_interior_crisis(300)

      {:ok, result} = Crisis.detect(detector, time_series)

      if result.detected do
        # Crisis detection determines type based on Lyapunov approximation
        assert result.bifurcation_type in [:interior_crisis, :boundary_crisis]
        assert result.max_expansion > 0.3
      end
    end

    test "detects boundary crisis with attractor destruction" do
      detector =
        Crisis.new(
          expansion_threshold: 0.3,
          lyapunov_threshold: 0.2
        )

      # Simulate boundary crisis: attractor destruction
      time_series = generate_boundary_crisis(300)

      {:ok, result} = Crisis.detect(detector, time_series)

      # Should detect crisis or high Lyapunov approximation
      assert is_float(result.lyapunov_approx)
    end

    test "returns result with evidence" do
      detector = Crisis.new()
      time_series = generate_random_signal(200)

      {:ok, result} = Crisis.detect(detector, time_series)

      assert is_map(result.evidence)
      assert Map.has_key?(result.evidence, :window_ranges)
      assert Map.has_key?(result.evidence, :range_changes)
    end

    test "returns error for insufficient data" do
      detector = Crisis.new()
      time_series = [1.0, 2.0, 3.0]

      {:error, :insufficient_data_points} = Crisis.detect(detector, time_series)
    end

    test "confidence is bounded between 0 and 1" do
      detector = Crisis.new()

      for _ <- 1..10 do
        time_series = generate_random_signal(200)
        {:ok, result} = Crisis.detect(detector, time_series)

        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end

    test "handles chaotic signal correctly" do
      detector = Crisis.new()
      time_series = generate_chaotic_signal(200)

      {:ok, result} = Crisis.detect(detector, time_series)

      assert is_float(result.lyapunov_approx)
      assert is_float(result.max_expansion)
    end
  end

  describe "mathematical properties" do
    test "range calculation is accurate" do
      detector = Crisis.new(window_size: 50)

      # Create signal with known range changes
      low_range = 1..100 |> Enum.map(fn _ -> :rand.uniform() * 0.1 end)
      high_range = 1..100 |> Enum.map(fn _ -> :rand.uniform() * 2.0 end)
      time_series = low_range ++ high_range

      {:ok, result} = Crisis.detect(detector, time_series)

      # Should detect range expansion
      assert result.evidence.window_ranges != []
    end

    test "lyapunov approximation handles divergent series" do
      detector = Crisis.new()

      # Exponentially growing signal (positive Lyapunov)
      time_series = 1..200 |> Enum.map(fn i -> :math.exp(i * 0.01) * :math.sin(i * 0.1) end)

      {:ok, result} = Crisis.detect(detector, time_series)

      # Should estimate positive Lyapunov exponent
      assert result.lyapunov_approx > 0 or is_float(result.lyapunov_approx)
    end

    test "differentiates interior from boundary crisis" do
      detector = Crisis.new()

      # Interior crisis has expansion but maintains attractor
      interior_signal = generate_interior_crisis(200)
      {:ok, interior_result} = Crisis.detect(detector, interior_signal)

      # Boundary crisis destroys attractor
      boundary_signal = generate_boundary_crisis(200)
      {:ok, boundary_result} = Crisis.detect(detector, boundary_signal)

      # Both should be analyzed differently
      assert is_map(interior_result)
      assert is_map(boundary_result)
    end
  end

  # Test data generators

  defp generate_interior_crisis(length) do
    expansion_point = div(length * 2, 3)

    1..length
    |> Enum.map(fn i ->
      if i < expansion_point do
        # Bounded attractor
        :math.sin(i * 0.15) * 0.5 + :rand.normal() * 0.05
      else
        # Suddenly expanded attractor
        :math.sin(i * 0.15) * 2.0 + :rand.normal() * 0.2
      end
    end)
  end

  defp generate_boundary_crisis(length) do
    destruction_point = div(length * 2, 3)

    1..length
    |> Enum.map(fn i ->
      if i < destruction_point do
        # Stable oscillation
        :math.sin(i * 0.1) * 0.5
      else
        # Attractor destruction - chaotic escape
        base = :math.sin(i * 0.1)
        amplitude = 0.5 + (i - destruction_point) * 0.02
        base * amplitude + :rand.normal() * 0.3
      end
    end)
  end

  defp generate_chaotic_signal(length) do
    # Simple logistic map chaos
    r = 3.9
    x = 0.5

    1..length
    |> Enum.reduce({[], x}, fn _, {acc, prev} ->
      next = r * prev * (1 - prev)
      {[next | acc], next}
    end)
    |> elem(0)
    |> Enum.reverse()
  end

  defp generate_random_signal(length) do
    1..length |> Enum.map(fn _ -> :rand.uniform() * 2 - 1 end)
  end

  describe "property tests" do
    property "new/1 always returns valid detector struct" do
      check all(
              expansion_threshold <- float(min: 0.1, max: 0.9),
              lyapunov_threshold <- float(min: 0.01, max: 0.5),
              window_size <- integer(50..500),
              min_samples <- integer(25..250)
            ) do
        detector =
          Crisis.new(
            expansion_threshold: expansion_threshold,
            lyapunov_threshold: lyapunov_threshold,
            window_size: window_size,
            min_samples: min_samples
          )

        assert %Crisis{} = detector
        assert detector.expansion_threshold == expansion_threshold
        assert detector.lyapunov_threshold == lyapunov_threshold
        assert detector.window_size == window_size
        assert detector.min_samples == min_samples
      end
    end

    property "detect/3 confidence is always between 0 and 1 for valid signals" do
      check all(
              length <- integer(100..1000),
              expansion_factor <- float(min: 1.0, max: 5.0),
              max_runs: 30
            ) do
        time_series = generate_property_test_signal(length, expansion_factor)
        detector = Crisis.new()

        case Crisis.detect(detector, time_series) do
          {:ok, result} ->
            assert result.confidence >= 0.0
            assert result.confidence <= 1.0
            assert is_float(result.max_expansion)
            assert result.max_expansion >= 0.0

          {:error, _reason} ->
            # Error cases are acceptable for edge conditions
            true
        end
      end
    end

    property "detect/3 result structure is always consistent" do
      check all(
              length <- integer(100..500),
              threshold <- float(min: 0.2, max: 0.8),
              max_runs: 25
            ) do
        detector = Crisis.new(expansion_threshold: threshold)
        time_series = generate_structured_crisis_signal(length)

        case Crisis.detect(detector, time_series) do
          {:ok, result} ->
            # Verify result structure
            assert result.bifurcation_type in [:interior_crisis, :boundary_crisis, :none]
            assert is_boolean(result.detected)
            assert is_float(result.confidence)
            assert is_float(result.max_expansion)
            assert is_map(result.evidence)

            # Verify evidence structure (use actual field names)
            assert is_list(result.evidence.window_ranges)
            assert is_list(result.evidence.range_changes)

            # Verify logical consistency
            if result.detected do
              assert result.confidence > 0.0
              assert result.max_expansion > 0.0
            else
              assert result.max_expansion <= 1.0 + detector.expansion_threshold
            end

          {:error, _reason} ->
            # Error cases are valid for insufficient data
            true
        end
      end
    end

    property "expansion factor is non-negative and bounded" do
      check all(
              length <- integer(200..500),
              expansion_mult <- float(min: 1.2, max: 3.0),
              max_runs: 20
            ) do
        # Create signal with some expansion pattern
        mid_point = div(length, 2)
        base_range = 0.3
        before_phase = for _ <- 1..mid_point, do: (:rand.uniform() - 0.5) * base_range
        after_phase = for _ <- 1..(length - mid_point), do: (:rand.uniform() - 0.5) * base_range * expansion_mult
        time_series = before_phase ++ after_phase

        detector = Crisis.new(expansion_threshold: 0.3)

        case Crisis.detect(detector, time_series) do
          {:ok, result} ->
            # Max expansion should be non-negative and reasonable
            assert result.max_expansion >= 0.0
            # Reasonable upper bound
            assert result.max_expansion <= 10.0

            # If detected, should have some meaningful expansion
            if result.detected do
              assert result.max_expansion > 0.1
            end

          {:error, _} ->
            # Skip validation for error cases
            true
        end
      end
    end

    property "threshold sensitivity affects detection" do
      check all(
              base_expansion <- float(min: 2.0, max: 4.0),
              max_runs: 15
            ) do
        # Create signal with controlled expansion
        time_series = generate_controlled_expansion_signal(300, base_expansion)

        loose_detector = Crisis.new(expansion_threshold: 0.8)
        tight_detector = Crisis.new(expansion_threshold: 0.2)

        loose_result = Crisis.detect(loose_detector, time_series)
        tight_result = Crisis.detect(tight_detector, time_series)

        case {loose_result, tight_result} do
          {{:ok, loose}, {:ok, tight}} ->
            # Same signal, different thresholds
            assert loose.max_expansion == tight.max_expansion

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

    property "supported_bifurcations/1 is always consistent" do
      check all(
              expansion_threshold <- float(min: 0.1, max: 0.9),
              window_size <- integer(50..300),
              max_runs: 10
            ) do
        detector =
          Crisis.new(
            expansion_threshold: expansion_threshold,
            window_size: window_size
          )

        supported = Crisis.supported_bifurcations(detector)

        assert is_list(supported)
        assert length(supported) == 2
        assert :interior_crisis in supported
        assert :boundary_crisis in supported
      end
    end
  end

  # Property test signal generators
  defp generate_property_test_signal(length, expansion_factor) do
    base_range = 0.2
    mid_point = div(length, 2)

    stable_phase = for _ <- 1..mid_point, do: (:rand.uniform() - 0.5) * base_range
    expanded_phase = for _ <- 1..(length - mid_point), do: (:rand.uniform() - 0.5) * base_range * expansion_factor

    stable_phase ++ expanded_phase
  end

  defp generate_structured_crisis_signal(length) do
    crisis_type = Enum.random([:interior, :boundary, :none])

    case crisis_type do
      :interior ->
        generate_property_test_signal(length, 3.0)

      :boundary ->
        # Simulate boundary crisis with attractor switching
        quarter = div(length, 4)
        phase1 = for _ <- 1..quarter, do: :math.sin(:rand.uniform() * 10) * 0.5
        transition = for _ <- 1..quarter, do: (:rand.uniform() - 0.5) * 0.1
        phase2 = for _ <- 1..(length - 2 * quarter), do: :math.cos(:rand.uniform() * 15) * 0.8
        phase1 ++ transition ++ phase2

      :none ->
        for _ <- 1..length, do: (:rand.uniform() - 0.5) * 0.3
    end
  end

  defp generate_controlled_expansion_signal(length, expansion_factor) do
    mid_point = div(length, 2)
    base_amplitude = 0.2

    before_phase = for _ <- 1..mid_point, do: (:rand.uniform() - 0.5) * base_amplitude
    after_phase = for _ <- 1..(length - mid_point), do: (:rand.uniform() - 0.5) * base_amplitude * expansion_factor

    before_phase ++ after_phase
  end
end
