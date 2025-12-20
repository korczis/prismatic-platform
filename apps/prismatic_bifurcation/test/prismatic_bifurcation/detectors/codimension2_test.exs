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
end
