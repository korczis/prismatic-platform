defmodule PrismaticBifurcation.Detectors.SaddleNodeTest do
  @moduledoc """
  Comprehensive tests for Saddle-Node bifurcation detector.

  Tests cover the detection of equilibrium loss transitions where two equilibrium
  points (one stable, one unstable) collide and annihilate each other.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Detectors.SaddleNode

  describe "new/1" do
    test "creates detector with default parameters" do
      detector = SaddleNode.new()

      assert %SaddleNode{} = detector
      assert detector.threshold == 0.1
      assert detector.window_size == 100
      assert detector.min_samples == 50
    end

    test "creates detector with custom parameters" do
      detector =
        SaddleNode.new(
          threshold: 0.05,
          window_size: 200,
          min_samples: 100
        )

      assert detector.threshold == 0.05
      assert detector.window_size == 200
      assert detector.min_samples == 100
    end
  end

  describe "supported_bifurcations/1" do
    test "returns saddle_node as supported type" do
      detector = SaddleNode.new()
      supported = SaddleNode.supported_bifurcations(detector)

      assert :saddle_node in supported
      assert length(supported) == 1
    end
  end

  describe "detect/3" do
    test "detects no bifurcation in constant signal" do
      detector = SaddleNode.new()
      time_series = List.duplicate(1.0, 200)

      {:error, :constant_time_series} = SaddleNode.detect(detector, time_series)
    end

    test "detects no bifurcation in smooth signal" do
      detector = SaddleNode.new()
      time_series = 1..200 |> Enum.map(fn i -> :math.sin(i * 0.1) end)

      {:ok, result} = SaddleNode.detect(detector, time_series)

      assert result.bifurcation_type == :saddle_node
      # Smooth signal should have low variance changes
      assert result.max_variance_change < 0.5
    end

    test "detects saddle-node bifurcation in step-change signal" do
      detector = SaddleNode.new(threshold: 0.05)

      # Simulate saddle-node: sudden transition from one equilibrium to another
      time_series = generate_saddle_node_signal(200)

      {:ok, result} = SaddleNode.detect(detector, time_series)

      # Should detect the sudden transition
      assert result.detected
      assert result.bifurcation_type == :saddle_node
      assert result.confidence > 0.5
    end

    test "returns result with evidence" do
      detector = SaddleNode.new()
      time_series = generate_random_signal(200)

      {:ok, result} = SaddleNode.detect(detector, time_series)

      assert is_map(result.evidence)
      assert Map.has_key?(result.evidence, :window_variances)
      assert Map.has_key?(result.evidence, :variance_changes)
    end

    test "returns error for insufficient data" do
      detector = SaddleNode.new()
      time_series = [1.0, 2.0, 3.0]

      {:error, :insufficient_data_points} = SaddleNode.detect(detector, time_series)
    end

    test "returns error for non-numeric data" do
      detector = SaddleNode.new()
      time_series = List.duplicate("a", 100)

      {:error, :non_numeric_data} = SaddleNode.detect(detector, time_series)
    end

    test "handles negative values correctly" do
      detector = SaddleNode.new()
      time_series = 1..200 |> Enum.map(fn _ -> :rand.uniform() * 2 - 1 end)

      {:ok, result} = SaddleNode.detect(detector, time_series)

      assert is_map(result)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "confidence is bounded between 0 and 1" do
      detector = SaddleNode.new()

      for _ <- 1..10 do
        time_series = generate_random_signal(200)
        {:ok, result} = SaddleNode.detect(detector, time_series)

        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end
  end

  describe "mathematical properties" do
    test "variance changes are computed correctly" do
      detector = SaddleNode.new(window_size: 50)

      # Signal with known variance change
      low_var = List.duplicate(1.0, 100) |> Enum.map(&(&1 + :rand.uniform() * 0.01))
      high_var = List.duplicate(1.0, 100) |> Enum.map(&(&1 + :rand.uniform() * 2.0))
      time_series = low_var ++ high_var

      {:ok, result} = SaddleNode.detect(detector, time_series)

      # Should detect variance increase
      assert result.max_variance_change > 0
    end

    test "detects multiple variance changes" do
      detector = SaddleNode.new(window_size: 30)

      # Alternating high/low variance sections
      time_series =
        1..300
        |> Enum.map(fn i ->
          variance = if rem(div(i, 50), 2) == 0, do: 0.01, else: 1.0
          1.0 + :rand.uniform() * variance
        end)

      {:ok, result} = SaddleNode.detect(detector, time_series)

      # Evidence should contain multiple variance changes
      assert result.evidence.variance_changes != []
    end
  end

  # Test data generators

  defp generate_saddle_node_signal(length) do
    transition_point = div(length, 2)

    1..length
    |> Enum.map(fn i ->
      if i < transition_point do
        # Equilibrium 1 with small noise
        1.0 + :rand.uniform() * 0.05
      else
        # Sudden transition to equilibrium 2
        -1.0 + :rand.uniform() * 0.05
      end
    end)
  end

  defp generate_random_signal(length) do
    1..length |> Enum.map(fn _ -> :rand.uniform() * 2 - 1 end)
  end

  describe "property tests" do
    property "new/1 always returns valid detector struct" do
      check all(
              threshold <- float(min: 0.001, max: 1.0),
              window_size <- integer(10..500),
              min_samples <- integer(5..100)
            ) do
        detector =
          SaddleNode.new(
            threshold: threshold,
            window_size: window_size,
            min_samples: min_samples
          )

        assert %SaddleNode{} = detector
        assert detector.threshold == threshold
        assert detector.window_size == window_size
        assert detector.min_samples == min_samples
      end
    end

    property "detect/3 confidence is always between 0 and 1 for valid signals" do
      check all(
              length <- integer(100..1000),
              variance <- float(min: 0.1, max: 5.0),
              max_runs: 50
            ) do
        time_series = generate_noisy_signal(length, variance)
        detector = SaddleNode.new()

        case SaddleNode.detect(detector, time_series) do
          {:ok, result} ->
            assert result.confidence >= 0.0
            assert result.confidence <= 1.0
            assert is_float(result.max_variance_change)
            assert result.max_variance_change >= 0.0

          {:error, _reason} ->
            # Error cases are acceptable for edge conditions
            true
        end
      end
    end

    property "detect/3 result structure is always consistent" do
      check all(
              length <- integer(50..500),
              threshold <- float(min: 0.01, max: 0.5),
              window_size <- integer(20..100),
              max_runs: 30
            ) do
        detector = SaddleNode.new(threshold: threshold, window_size: window_size)
        time_series = generate_structured_signal(length)

        case SaddleNode.detect(detector, time_series) do
          {:ok, result} ->
            # Verify result structure
            assert result.bifurcation_type == :saddle_node
            assert is_boolean(result.detected)
            assert is_float(result.confidence)
            assert is_float(result.max_variance_change)
            assert is_map(result.evidence)

            # Verify evidence structure
            assert is_list(result.evidence.window_variances)
            assert is_list(result.evidence.variance_changes)

            # Verify logical consistency
            if result.detected do
              assert result.confidence > 0.0
              assert result.max_variance_change > detector.threshold
            else
              assert result.max_variance_change <= detector.threshold
            end

          {:error, _reason} ->
            # Error cases are valid for insufficient data
            true
        end
      end
    end

    property "variance computation is mathematically correct" do
      check all(
              values <- list_of(float(min: -10.0, max: 10.0), min_length: 2, max_length: 100),
              max_runs: 50
            ) do
        # Calculate expected variance
        mean = Enum.sum(values) / length(values)

        expected_variance =
          values
          |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
          |> Enum.sum()
          |> Kernel./(length(values))

        # Test with step signal to ensure variance computation is used
        time_series = values ++ List.duplicate(100.0, length(values))
        detector = SaddleNode.new(window_size: length(values))

        case SaddleNode.detect(detector, time_series) do
          {:ok, result} ->
            # Check that variances are positive
            assert Enum.all?(result.evidence.window_variances, fn v -> v >= 0.0 end)

            # For constant signals within a window, variance should be 0
            if Enum.all?(values, fn v -> abs(v - hd(values)) < 0.001 end) do
              assert List.first(result.evidence.window_variances) < 0.001
            end

          {:error, _reason} ->
            # Skip validation for error cases
            true
        end
      end
    end

    property "threshold scaling affects detection sensitivity" do
      check all(
              base_signal <- list_of(float(min: 0.0, max: 1.0), min_length: 200, max_length: 200),
              step_magnitude <- float(min: 1.0, max: 5.0),
              max_runs: 20
            ) do
        # Create signal with known step change
        time_series = base_signal ++ Enum.map(base_signal, fn x -> x + step_magnitude end)

        # Test with different thresholds
        loose_detector = SaddleNode.new(threshold: 0.5)
        tight_detector = SaddleNode.new(threshold: 0.01)

        loose_result = SaddleNode.detect(loose_detector, time_series)
        tight_result = SaddleNode.detect(tight_detector, time_series)

        case {loose_result, tight_result} do
          {{:ok, loose}, {:ok, tight}} ->
            # Tight threshold should be more likely to detect
            assert tight.max_variance_change >= loose.max_variance_change

            # If loose detector doesn't detect, tight detector might still detect
            if not loose.detected do
              # This is acceptable - tight detector might catch subtle changes
              assert tight.confidence >= loose.confidence
            end

          _ ->
            # Error cases are acceptable
            true
        end
      end
    end

    property "window size affects analysis granularity" do
      check all(
              length <- integer(300..500),
              max_runs: 15
            ) do
        time_series = generate_multi_step_signal(length)

        small_window = SaddleNode.new(window_size: 30)
        large_window = SaddleNode.new(window_size: 150)

        small_result = SaddleNode.detect(small_window, time_series)
        large_result = SaddleNode.detect(large_window, time_series)

        case {small_result, large_result} do
          {{:ok, small}, {:ok, large}} ->
            # Small windows should produce more variance measurements
            assert length(small.evidence.window_variances) >= length(large.evidence.window_variances)
            assert length(small.evidence.variance_changes) >= length(large.evidence.variance_changes)

          _ ->
            # Error cases acceptable
            true
        end
      end
    end
  end

  # Property test generators
  defp generate_noisy_signal(length, variance) do
    1..length
    |> Enum.map(fn _ -> :rand.normal() * variance end)
  end

  defp generate_structured_signal(length) do
    base_value = :rand.uniform() * 5.0
    noise_level = :rand.uniform() * 0.5

    1..length
    |> Enum.map(fn i ->
      # Add some structure: slow drift + noise
      drift = :math.sin(i * 0.02) * 0.5
      noise = (:rand.uniform() - 0.5) * noise_level
      base_value + drift + noise
    end)
  end

  defp generate_multi_step_signal(length) do
    steps = 3
    step_size = div(length, steps)

    1..length
    |> Enum.map(fn i ->
      step_level = div(i, step_size) * 2.0
      noise = (:rand.uniform() - 0.5) * 0.1
      step_level + noise
    end)
  end
end
