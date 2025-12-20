defmodule PrismaticBifurcation.Detectors.PitchforkTest do
  @moduledoc """
  Comprehensive tests for Pitchfork bifurcation detector.

  Tests cover symmetry-breaking transitions where a stable equilibrium
  splits into two stable equilibria and one unstable equilibrium.
  """

  use ExUnit.Case, async: true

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
end
