defmodule AppAiEvoMonitor.BifurcationDetectorTest do
  use ExUnit.Case, async: true

  alias AppAiEvoMonitor.BifurcationDetector

  describe "detect/2" do
    test "routes to hopf detector" do
      series = [0.1, 0.1, 0.1, 0.1, 0.5, 0.8, 0.2, 0.9]
      result = BifurcationDetector.detect(series, :hopf)
      assert is_boolean(result.detected)
      assert is_float(result.confidence)
    end

    test "routes to saddle_node detector" do
      series = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      result = BifurcationDetector.detect(series, :saddle_node)
      assert is_boolean(result.detected)
    end

    test "routes to pitchfork detector" do
      series = [0.5, 0.5, 0.5, 0.1, 0.9, 0.1, 0.9, 0.1]
      result = BifurcationDetector.detect(series, :pitchfork)
      assert is_boolean(result.detected)
    end

    test "routes to transcritical detector" do
      series = [0.1, 0.2, 0.3, 0.4, 0.3, 0.2, 0.1, 0.0]
      result = BifurcationDetector.detect(series, :transcritical)
      assert is_boolean(result.detected)
    end

    test "returns not detected for insufficient data" do
      result = BifurcationDetector.detect([0.1, 0.2], :hopf)
      assert result.detected == false
      assert result.details.reason == :insufficient_data
    end

    test "handles invalid input" do
      result = BifurcationDetector.detect("not a list", :hopf)
      assert result.detected == false
    end
  end

  describe "hopf/1" do
    test "detects bifurcation when variance increases sharply" do
      # Stable first half, volatile second half
      stable = List.duplicate(0.5, 10)
      volatile = Enum.map(1..10, fn i -> 0.5 + :math.sin(i) * 0.4 end)
      series = stable ++ volatile

      result = BifurcationDetector.hopf(series)
      assert result.detected == true
      assert result.type == :hopf
      assert result.confidence > 0.0
      assert is_integer(result.point) or result.point == nil
      assert is_float(result.details.variance_ratio)
    end

    test "does not detect in stable series" do
      series = List.duplicate(0.5, 20)
      result = BifurcationDetector.hopf(series)
      assert result.detected == false
      assert result.type == :none
    end

    test "returns confidence between 0 and 1" do
      series = [0.1, 0.1, 0.1, 0.1, 0.5, 0.8, 0.2, 0.9]
      result = BifurcationDetector.hopf(series)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "handles series with zero variance in first half" do
      series = [0.5, 0.5, 0.5, 0.5, 0.1, 0.9, 0.2, 0.8]
      result = BifurcationDetector.hopf(series)
      assert result.detected == true
      assert result.details.variance_first_half == 0.0
    end

    test "returns insufficient data for short series" do
      result = BifurcationDetector.hopf([0.1])
      assert result.detected == false
    end
  end

  describe "saddle_node/1" do
    test "detects sudden mean shift" do
      series = [0.1, 0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9, 0.9]
      result = BifurcationDetector.saddle_node(series)
      assert result.detected == true
      assert result.type == :saddle_node
      assert result.details.max_mean_change > 0.3
    end

    test "does not detect in stable series" do
      series = [0.5, 0.51, 0.49, 0.5, 0.5, 0.49, 0.51, 0.5]
      result = BifurcationDetector.saddle_node(series)
      assert result.detected == false
    end

    test "identifies correct change point" do
      series = [0.1, 0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9, 0.9]
      result = BifurcationDetector.saddle_node(series)

      if result.detected and result.point != nil do
        assert result.point >= 2
        assert result.point <= 8
      end
    end

    test "returns insufficient data for short series" do
      result = BifurcationDetector.saddle_node([0.1, 0.9])
      assert result.detected == false
    end
  end

  describe "pitchfork/1" do
    test "detects bimodal distribution" do
      # Values split into two groups
      series = [0.1, 0.9, 0.1, 0.9, 0.1, 0.9, 0.1, 0.9]
      result = BifurcationDetector.pitchfork(series)
      assert result.detected == true
      assert result.type == :pitchfork
    end

    test "does not detect in unimodal distribution" do
      series = [0.5, 0.51, 0.49, 0.5, 0.52, 0.48, 0.5, 0.51]
      result = BifurcationDetector.pitchfork(series)
      assert result.detected == false
    end

    test "includes skewness and kurtosis in details" do
      series = [0.1, 0.9, 0.1, 0.9, 0.1, 0.9, 0.1, 0.9]
      result = BifurcationDetector.pitchfork(series)
      assert is_float(result.details.skewness)
      assert is_float(result.details.kurtosis)
      assert is_float(result.details.bimodality_coefficient)
    end

    test "returns insufficient data for short series" do
      result = BifurcationDetector.pitchfork([0.1])
      assert result.detected == false
    end
  end

  describe "transcritical/1" do
    test "detects trend reversal" do
      # Strong increasing then strong decreasing pattern with clear slope change
      series = [0.0, 0.1, 0.2, 0.3, 0.5, 0.7, 0.9, 1.0, 0.8, 0.6, 0.4, 0.2, 0.0, -0.2, -0.4, -0.6]
      result = BifurcationDetector.transcritical(series)
      assert result.detected == true
      assert result.type == :transcritical
    end

    test "does not detect in monotonic series" do
      series = [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.1, 1.2]
      result = BifurcationDetector.transcritical(series)
      assert result.detected == false
    end

    test "includes slope information in details" do
      series = [0.0, 0.1, 0.2, 0.3, 0.5, 0.7, 0.9, 1.0, 0.8, 0.6, 0.4, 0.2, 0.0, -0.2, -0.4, -0.6]
      result = BifurcationDetector.transcritical(series)
      assert is_list(result.details.slopes)
      assert is_integer(result.details.sign_changes_count)
    end

    test "returns insufficient data for short series" do
      result = BifurcationDetector.transcritical([0.1, 0.2])
      assert result.detected == false
    end
  end

  describe "analyze_variance/1" do
    test "detects increasing variance" do
      stable = List.duplicate(0.5, 10)
      volatile = Enum.map(1..10, fn i -> 0.5 + :math.sin(i) * 0.5 end)
      series = stable ++ volatile

      result = BifurcationDetector.analyze_variance(series)
      assert result.trend == :increasing
      assert is_list(result.values)
      assert is_float(result.mean_variance)
    end

    test "handles stable series" do
      series = List.duplicate(0.5, 20)
      result = BifurcationDetector.analyze_variance(series)
      assert result.trend == :stable
    end

    test "returns unknown for insufficient data" do
      result = BifurcationDetector.analyze_variance([0.1])
      assert result.trend == :unknown
    end
  end

  describe "analyze_mean_shift/1" do
    test "identifies shifts" do
      series = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      result = BifurcationDetector.analyze_mean_shift(series)
      assert result.max_shift > 0.0
      assert is_list(result.shifts)
    end

    test "returns no shifts for stable series" do
      series = [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5]
      result = BifurcationDetector.analyze_mean_shift(series)
      assert result.max_shift == 0.0
    end

    test "returns empty for insufficient data" do
      result = BifurcationDetector.analyze_mean_shift([0.1])
      assert result.shifts == []
    end
  end
end
