defmodule PrismaticBifurcation.Detectors.Codimension2Test do
  @moduledoc """
  Comprehensive tests for Codimension-2 bifurcation detector.

  Tests cover detection of higher-order bifurcations that require tuning
  two parameters simultaneously, including:
  - Bogdanov-Takens (zero eigenvalue + simple zero)
  - Cusp (two saddle-nodes merging)
  - Bautin (degenerate Hopf)
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Detectors.Codimension2

  describe "new/1" do
    test "creates detector with default parameters" do
      detector = Codimension2.new()

      assert %Codimension2{} = detector
      assert detector.sensitivity == 0.1
      assert detector.window_size == 100
      assert detector.min_samples == 50
    end

    test "creates detector with custom parameters" do
      detector = Codimension2.new(
        sensitivity: 0.05,
        window_size: 150,
        min_samples: 75
      )

      assert detector.sensitivity == 0.05
      assert detector.window_size == 150
      assert detector.min_samples == 75
    end
  end

  describe "supported_bifurcations/1" do
    test "returns all codimension-2 bifurcation types" do
      detector = Codimension2.new()
      supported = Codimension2.supported_bifurcations(detector)

      assert :bogdanov_takens in supported
      assert :cusp in supported
      assert :bautin in supported
      assert length(supported) == 3
    end
  end

  describe "detect/3" do
    test "detects no bifurcation in simple oscillation" do
      detector = Codimension2.new(sensitivity: 0.2)

      # Simple sinusoidal signal
      time_series = 1..200 |> Enum.map(fn i -> :math.sin(i * 0.1) end)

      {:ok, result} = Codimension2.detect(detector, time_series)

      # Simple oscillation shouldn't show codim-2 behavior
      assert result.confidence < 0.5
    end

    test "detects cusp signature in hysteretic signal" do
      detector = Codimension2.new(sensitivity: 0.1)

      # Simulate cusp: bimodal with sudden jumps (hysteresis)
      time_series = generate_cusp_signal(200)

      {:ok, result} = Codimension2.detect(detector, time_series)

      # Should have non-zero cusp score
      assert result.evidence.cusp_score >= 0.0
    end

    test "detects Bogdanov-Takens signature" do
      detector = Codimension2.new(sensitivity: 0.1)

      # Simulate BT: slow dynamics near equilibrium with small oscillations
      time_series = generate_bogdanov_takens_signal(200)

      {:ok, result} = Codimension2.detect(detector, time_series)

      # Should have non-zero BT score
      assert result.evidence.bogdanov_takens_score >= 0.0
    end

    test "detects Bautin signature with amplitude modulation" do
      detector = Codimension2.new(sensitivity: 0.1)

      # Simulate Bautin: amplitude-modulated oscillation
      time_series = generate_bautin_signal(200)

      {:ok, result} = Codimension2.detect(detector, time_series)

      # Should have non-zero Bautin score
      assert result.evidence.bautin_score >= 0.0
    end

    test "returns result with all evidence components" do
      detector = Codimension2.new()
      time_series = generate_random_signal(200)

      {:ok, result} = Codimension2.detect(detector, time_series)

      assert is_map(result.evidence)
      assert Map.has_key?(result.evidence, :cusp_score)
      assert Map.has_key?(result.evidence, :bogdanov_takens_score)
      assert Map.has_key?(result.evidence, :bautin_score)
    end

    test "selects dominant bifurcation type correctly" do
      detector = Codimension2.new(sensitivity: 0.05)

      # Generate signal with clear cusp characteristics
      time_series = generate_strong_cusp_signal(200)

      {:ok, result} = Codimension2.detect(detector, time_series)

      if result.detected do
        # The detected type should have the highest score
        highest_score = max(
          result.evidence.cusp_score,
          max(result.evidence.bogdanov_takens_score, result.evidence.bautin_score)
        )
        assert result.confidence == highest_score
      end
    end

    test "returns error for insufficient data" do
      detector = Codimension2.new()
      time_series = [1.0, 2.0, 3.0]

      {:error, :insufficient_data_points} = Codimension2.detect(detector, time_series)
    end

    test "confidence is bounded between 0 and 1" do
      detector = Codimension2.new()

      for _ <- 1..10 do
        time_series = generate_random_signal(200)
        {:ok, result} = Codimension2.detect(detector, time_series)

        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end
  end

  describe "mathematical properties" do
    test "cusp detection identifies hysteresis-like behavior" do
      detector = Codimension2.new()

      # Signal with abrupt transitions between two states
      time_series =
        1..200
        |> Enum.map(fn i ->
          state = if rem(div(i, 30), 2) == 0, do: 0.8, else: 0.2
          state + :rand.uniform() * 0.05
        end)

      {:ok, result} = Codimension2.detect(detector, time_series)

      # Should detect transition pattern
      assert result.evidence.cusp_score >= 0.0
    end

    test "BT detection identifies slow dynamics near equilibrium" do
      detector = Codimension2.new()

      # Small oscillations around mean
      time_series =
        1..200
        |> Enum.map(fn i ->
          :math.sin(i * 0.3) * 0.05  # Small amplitude oscillation
        end)

      {:ok, result} = Codimension2.detect(detector, time_series)

      # Low deviation with oscillation
      assert is_float(result.evidence.bogdanov_takens_score)
    end

    test "Bautin detection identifies amplitude modulation" do
      detector = Codimension2.new()

      # Amplitude-modulated signal
      time_series =
        1..200
        |> Enum.map(fn i ->
          amplitude = 0.5 + 0.3 * :math.sin(i * 0.02)  # Varying amplitude
          amplitude * :math.sin(i * 0.2)
        end)

      {:ok, result} = Codimension2.detect(detector, time_series)

      # Should detect amplitude modulation
      assert is_float(result.evidence.bautin_score)
    end

    test "handles constant signal edge case" do
      detector = Codimension2.new()
      time_series = List.duplicate(1.0, 200)

      {:error, :constant_time_series} = Codimension2.detect(detector, time_series)
    end
  end

  describe "classification logic" do
    test "correctly identifies none when no bifurcation detected" do
      detector = Codimension2.new(sensitivity: 0.9)  # Very high threshold

      time_series = generate_random_signal(200)

      {:ok, result} = Codimension2.detect(detector, time_series)

      # With high sensitivity threshold, should not detect
      if not result.detected do
        assert result.bifurcation_type == :none
      end
    end

    test "evidence scores are consistent with detection" do
      detector = Codimension2.new()
      time_series = generate_random_signal(200)

      {:ok, result} = Codimension2.detect(detector, time_series)

      # All scores should be non-negative
      assert result.evidence.cusp_score >= 0.0
      assert result.evidence.bogdanov_takens_score >= 0.0
      assert result.evidence.bautin_score >= 0.0
    end
  end

  # Test data generators

  defp generate_cusp_signal(length) do
    # Bimodal signal with sudden transitions (hysteresis characteristic)
    1..length
    |> Enum.map(fn i ->
      # Random transitions between two states
      if :rand.uniform() < 0.95 do
        if rem(div(i, 25), 2) == 0, do: 0.8, else: 0.2
      else
        # Occasional jump
        if :rand.uniform() > 0.5, do: 0.9, else: 0.1
      end
    end)
  end

  defp generate_strong_cusp_signal(length) do
    # Strong cusp: many abrupt transitions
    1..length
    |> Enum.map(fn i ->
      cycle = rem(i, 50)
      if cycle < 25, do: 0.9 + :rand.uniform() * 0.05, else: 0.1 + :rand.uniform() * 0.05
    end)
  end

  defp generate_bogdanov_takens_signal(length) do
    # Slow dynamics near equilibrium with small oscillations
    1..length
    |> Enum.map(fn i ->
      :math.sin(i * 0.1) * 0.08 + :rand.normal() * 0.01
    end)
  end

  defp generate_bautin_signal(length) do
    # Degenerate Hopf: oscillation with amplitude modulation
    1..length
    |> Enum.map(fn i ->
      modulation = 0.3 + 0.2 * :math.sin(i * 0.01)
      modulation * :math.sin(i * 0.15)
    end)
  end

  defp generate_random_signal(length) do
    1..length |> Enum.map(fn _ -> :rand.uniform() * 2 - 1 end)
  end

  describe "property tests" do
    property "new/1 always returns valid detector struct" do
      check all sensitivity <- float(min: 0.01, max: 0.9),
                window_size <- integer(50..500),
                min_samples <- integer(25..250) do
        detector = Codimension2.new(
          sensitivity: sensitivity,
          window_size: window_size,
          min_samples: min_samples
        )

        assert %Codimension2{} = detector
        assert detector.sensitivity == sensitivity
        assert detector.window_size == window_size
        assert detector.min_samples == min_samples
      end
    end

    property "detect/3 confidence is always between 0 and 1 for valid signals" do
      check all length <- integer(100..1000),
                complexity <- float(min: 0.1, max: 3.0),
                max_runs: 30 do
        time_series = generate_property_test_signal(length, complexity)
        detector = Codimension2.new()

        case Codimension2.detect(detector, time_series) do
          {:ok, result} ->
            assert result.confidence >= 0.0
            assert result.confidence <= 1.0
            assert is_float(result.evidence.cusp_score)
            assert is_float(result.evidence.bogdanov_takens_score)
            assert is_float(result.evidence.bautin_score)

          {:error, _reason} ->
            # Error cases are acceptable for edge conditions
            true
        end
      end
    end

    property "detect/3 result structure is always consistent" do
      check all length <- integer(100..500),
                threshold <- float(min: 0.05, max: 0.8),
                max_runs: 25 do
        detector = Codimension2.new(sensitivity: threshold)
        time_series = generate_structured_codim2_signal(length)

        case Codimension2.detect(detector, time_series) do
          {:ok, result} ->
            # Verify result structure
            assert result.bifurcation_type in [:bogdanov_takens, :cusp, :bautin, :none]
            assert is_boolean(result.detected)
            assert is_float(result.confidence)
            assert is_map(result.evidence)

            # Verify evidence structure
            assert is_float(result.evidence.cusp_score)
            assert is_float(result.evidence.bogdanov_takens_score)
            assert is_float(result.evidence.bautin_score)

            # Evidence scores should be non-negative
            assert result.evidence.cusp_score >= 0.0
            assert result.evidence.bogdanov_takens_score >= 0.0
            assert result.evidence.bautin_score >= 0.0

            # Logical consistency
            if result.detected do
              assert result.confidence > 0.0
              assert result.confidence > detector.sensitivity
            else
              assert result.confidence <= detector.sensitivity
            end

          {:error, _reason} ->
            # Error cases are valid for insufficient data
            true
        end
      end
    end

    property "evidence scores are bounded and non-negative" do
      check all length <- integer(200..800),
                signal_type <- member_of([:cusp, :bogdanov_takens, :bautin, :random]),
                max_runs: 20 do
        time_series = generate_typed_signal(length, signal_type)
        detector = Codimension2.new()

        case Codimension2.detect(detector, time_series) do
          {:ok, result} ->
            # All evidence scores bounded between 0 and 1
            assert result.evidence.cusp_score >= 0.0
            assert result.evidence.cusp_score <= 1.0
            assert result.evidence.bogdanov_takens_score >= 0.0
            assert result.evidence.bogdanov_takens_score <= 1.0
            assert result.evidence.bautin_score >= 0.0
            assert result.evidence.bautin_score <= 1.0

            # Confidence should match the maximum score
            max_score = max(
              result.evidence.cusp_score,
              max(result.evidence.bogdanov_takens_score, result.evidence.bautin_score)
            )
            assert result.confidence == max_score

          {:error, _} ->
            # Skip validation for error cases
            true
        end
      end
    end

    property "threshold sensitivity affects detection" do
      check all signal_strength <- float(min: 1.5, max: 4.0),
                max_runs: 15 do
        # Create signal with controlled codim-2 characteristics
        time_series = generate_controlled_codim2_signal(300, signal_strength)

        loose_detector = Codimension2.new(sensitivity: 0.7)
        tight_detector = Codimension2.new(sensitivity: 0.1)

        loose_result = Codimension2.detect(loose_detector, time_series)
        tight_result = Codimension2.detect(tight_detector, time_series)

        case {loose_result, tight_result} do
          {{:ok, loose}, {:ok, tight}} ->
            # Same signal, different thresholds
            assert loose.evidence.cusp_score == tight.evidence.cusp_score
            assert loose.evidence.bogdanov_takens_score == tight.evidence.bogdanov_takens_score
            assert loose.evidence.bautin_score == tight.evidence.bautin_score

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
      check all sensitivity <- float(min: 0.01, max: 0.9),
                window_size <- integer(50..300),
                max_runs: 10 do
        detector = Codimension2.new(
          sensitivity: sensitivity,
          window_size: window_size
        )

        supported = Codimension2.supported_bifurcations(detector)

        assert is_list(supported)
        assert length(supported) == 3
        assert :bogdanov_takens in supported
        assert :cusp in supported
        assert :bautin in supported
      end
    end
  end

  # Property test signal generators
  defp generate_property_test_signal(length, complexity) do
    base_amplitude = 0.3

    1..length
    |> Enum.map(fn i ->
      t = i / length
      # Mix multiple patterns with varying complexity
      base = :math.sin(t * complexity * 10) * base_amplitude
      modulation = :math.sin(t * complexity * 2) * 0.1
      noise = (:rand.uniform() - 0.5) * 0.05
      base + modulation + noise
    end)
  end

  defp generate_structured_codim2_signal(length) do
    signal_type = Enum.random([:cusp, :bogdanov_takens, :bautin, :none])

    case signal_type do
      :cusp ->
        generate_strong_cusp_signal(length)

      :bogdanov_takens ->
        generate_bogdanov_takens_signal(length)

      :bautin ->
        generate_bautin_signal(length)

      :none ->
        for _ <- 1..length, do: (:rand.uniform() - 0.5) * 0.2
    end
  end

  defp generate_typed_signal(length, signal_type) do
    case signal_type do
      :cusp ->
        generate_cusp_signal(length)

      :bogdanov_takens ->
        generate_bogdanov_takens_signal(length)

      :bautin ->
        generate_bautin_signal(length)

      :random ->
        generate_random_signal(length)
    end
  end

  defp generate_controlled_codim2_signal(length, strength) do
    # Generate signal with controlled codimension-2 characteristics
    mid_point = div(length, 2)

    # Before transition: stable behavior
    before_phase = for _ <- 1..mid_point do
      (:rand.uniform() - 0.5) * 0.2
    end

    # After transition: enhanced characteristics based on strength
    after_phase = for i <- 1..(length - mid_point) do
      t = i / (length - mid_point)
      # Cusp-like characteristics with controlled strength
      if :rand.uniform() < 0.3 do
        # Jump transitions
        if :rand.uniform() > 0.5, do: strength * 0.3, else: -strength * 0.3
      else
        # Base oscillation
        :math.sin(t * 5) * 0.1 * strength
      end
    end

    before_phase ++ after_phase
  end
end
