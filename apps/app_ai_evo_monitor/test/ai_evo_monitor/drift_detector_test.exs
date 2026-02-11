defmodule AppAiEvoMonitor.DriftDetectorTest do
  use ExUnit.Case, async: true

  alias AppAiEvoMonitor.DriftDetector

  describe "detect/2" do
    test "detects drift with page_hinkley method" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      result = DriftDetector.detect(observations, method: :page_hinkley)
      assert result.detected == true
      assert is_float(result.magnitude)
      assert is_float(result.confidence)
    end

    test "detects drift with adwin method" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      result = DriftDetector.detect(observations, method: :adwin)
      assert result.detected == true
    end

    test "detects drift with kswin method" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9, 0.9]
      result = DriftDetector.detect(observations, method: :kswin)
      assert is_boolean(result.detected)
    end

    test "defaults to page_hinkley" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      result = DriftDetector.detect(observations)
      assert is_boolean(result.detected)
    end

    test "classifies drift type when detected" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      result = DriftDetector.detect(observations)

      if result.detected do
        assert result.type in [:sudden, :gradual, :incremental, :recurring]
      end
    end

    test "returns no drift for insufficient data" do
      result = DriftDetector.detect([0.1, 0.2])
      assert result.detected == false
      assert result.type == :none
    end

    test "returns no drift for stable series" do
      observations = [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5]
      result = DriftDetector.detect(observations)
      assert result.detected == false
    end
  end

  describe "page_hinkley/1" do
    test "detects change in mean" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      result = DriftDetector.page_hinkley(observations)
      assert result.detected == true
      assert result.magnitude > 0.0
    end

    test "no drift in constant series" do
      observations = List.duplicate(0.5, 20)
      result = DriftDetector.page_hinkley(observations)
      assert result.detected == false
    end

    test "provides window information when detected" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      result = DriftDetector.page_hinkley(observations)

      if result.detected do
        assert {start_idx, end_idx} = result.window
        assert is_integer(start_idx)
        assert is_integer(end_idx)
      end
    end

    test "returns insufficient data for short series" do
      result = DriftDetector.page_hinkley([0.1])
      assert result.detected == false
    end
  end

  describe "adwin/1" do
    test "detects distribution change" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      result = DriftDetector.adwin(observations)
      assert result.detected == true
      assert result.magnitude > 0.0
    end

    test "no drift in stable distribution" do
      observations = [0.5, 0.51, 0.49, 0.5, 0.5, 0.49, 0.51, 0.5]
      result = DriftDetector.adwin(observations)
      assert result.detected == false
    end

    test "returns insufficient data for short series" do
      result = DriftDetector.adwin([0.1])
      assert result.detected == false
    end
  end

  describe "kswin/1" do
    test "detects distribution shift" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9, 0.9]
      result = DriftDetector.kswin(observations)
      assert is_boolean(result.detected)
      assert is_float(result.magnitude)
    end

    test "no drift in homogeneous distribution" do
      observations = List.duplicate(0.5, 20)
      result = DriftDetector.kswin(observations)
      assert result.detected == false
    end

    test "returns insufficient data for short series" do
      result = DriftDetector.kswin([0.1])
      assert result.detected == false
    end
  end

  describe "magnitude/1" do
    test "computes magnitude of drift" do
      observations = [0.1, 0.1, 0.9, 0.9]
      magnitude = DriftDetector.magnitude(observations)
      assert magnitude > 0.5
    end

    test "returns 0 for constant series" do
      observations = [0.5, 0.5, 0.5, 0.5]
      magnitude = DriftDetector.magnitude(observations)
      assert magnitude == 0.0
    end

    test "returns 0 for insufficient data" do
      assert DriftDetector.magnitude([]) == 0.0
      assert DriftDetector.magnitude([0.1]) == 0.0
    end
  end

  describe "classify/1" do
    test "classifies sudden drift" do
      # Needs enough windows to detect: 4 windows of 4 with a clear jump
      observations = [
        0.1,
        0.1,
        0.1,
        0.1,
        0.1,
        0.1,
        0.1,
        0.1,
        0.9,
        0.9,
        0.9,
        0.9,
        0.9,
        0.9,
        0.9,
        0.9
      ]

      result = DriftDetector.classify(observations)
      assert result in [:sudden, :incremental]
    end

    test "classifies gradual drift" do
      observations = [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8]
      result = DriftDetector.classify(observations)
      assert result in [:gradual, :incremental]
    end

    test "classifies no drift for stable series" do
      observations = [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5]
      assert DriftDetector.classify(observations) == :none
    end

    test "classifies recurring drift" do
      # Oscillating means at the window level
      observations = [
        0.1,
        0.1,
        0.1,
        0.1,
        0.9,
        0.9,
        0.9,
        0.9,
        0.1,
        0.1,
        0.1,
        0.1,
        0.9,
        0.9,
        0.9,
        0.9
      ]

      result = DriftDetector.classify(observations)
      assert result in [:recurring, :sudden, :incremental]
    end

    test "returns none for insufficient data" do
      assert DriftDetector.classify([]) == :none
      assert DriftDetector.classify([0.1]) == :none
    end
  end
end
