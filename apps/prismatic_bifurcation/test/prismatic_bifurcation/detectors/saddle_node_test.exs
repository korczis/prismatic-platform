defmodule PrismaticBifurcation.Detectors.SaddleNodeTest do
  @moduledoc """
  Comprehensive tests for Saddle-Node bifurcation detector.

  Tests cover the detection of equilibrium loss transitions where two equilibrium
  points (one stable, one unstable) collide and annihilate each other.
  """

  use ExUnit.Case, async: true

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
      detector = SaddleNode.new(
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
      assert length(result.evidence.variance_changes) > 0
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
end
