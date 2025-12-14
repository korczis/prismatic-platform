defmodule Prismatic.Epistemic.VerdictMetricsTest do
  use ExUnit.Case, async: true

  alias Prismatic.Epistemic.VerdictMetrics

  describe "calculate_trinity_metrics/2" do
    test "calculates metrics from Trinity verdicts" do
      verdicts = [
        %{decision: :accept, confidence: 0.9},
        %{decision: :reject, confidence: 0.8},
        %{decision: :undecidable, confidence: 0.5}
      ]

      ground_truth = [true, false, nil]

      metrics = VerdictMetrics.calculate_trinity_metrics(verdicts, ground_truth)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :false_positive_rate)
      assert Map.has_key?(metrics, :undecidable_rate)
      assert Map.has_key?(metrics, :escalation_rate)
    end
  end

  describe "calculate_autoevolve_metrics/2" do
    test "calculates metrics from Autoevolve verdicts" do
      verdicts = [
        %{decision: :accept, confidence: 0.95},
        %{decision: :accept, confidence: 0.85}
      ]

      ground_truth = [true, true]

      metrics = VerdictMetrics.calculate_autoevolve_metrics(verdicts, ground_truth)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :false_positive_rate)
    end
  end

  describe "aggregate_metrics/1" do
    test "aggregates multiple metric sets" do
      metrics_list = [
        %{false_positive_rate: 0.1, undecidable_rate: 0.05},
        %{false_positive_rate: 0.15, undecidable_rate: 0.08}
      ]

      aggregated = VerdictMetrics.aggregate_metrics(metrics_list)

      assert is_map(aggregated)
      assert Map.has_key?(aggregated, :avg_false_positive_rate)
      assert Map.has_key?(aggregated, :avg_undecidable_rate)
    end

    test "handles empty metrics list" do
      aggregated = VerdictMetrics.aggregate_metrics([])

      assert is_map(aggregated)
    end
  end

  describe "analyze_trend/1" do
    test "analyzes metric trends over time" do
      metrics_series = [
        %{timestamp: ~U[2024-01-01 00:00:00Z], false_positive_rate: 0.1},
        %{timestamp: ~U[2024-01-02 00:00:00Z], false_positive_rate: 0.08},
        %{timestamp: ~U[2024-01-03 00:00:00Z], false_positive_rate: 0.06}
      ]

      trend = VerdictMetrics.analyze_trend(metrics_series)

      assert is_map(trend)
      assert Map.has_key?(trend, :direction)
      assert trend.direction in [:improving, :degrading, :stable]
    end
  end

  describe "generate_health_report/1" do
    test "generates health report from metrics" do
      metrics = %{
        false_positive_rate: 0.05,
        undecidable_rate: 0.10,
        escalation_rate: 0.02
      }

      report = VerdictMetrics.generate_health_report(metrics)

      assert is_map(report)
      assert Map.has_key?(report, :health_status)
      assert report.health_status in [:healthy, :degraded, :unhealthy, :critical]
    end
  end

  describe "metric ranges" do
    test "false positive rate is between 0 and 1" do
      verdicts = [%{decision: :accept, confidence: 0.9}]
      ground_truth = [true]

      metrics = VerdictMetrics.calculate_trinity_metrics(verdicts, ground_truth)

      assert metrics.false_positive_rate >= 0.0
      assert metrics.false_positive_rate <= 1.0
    end

    test "undecidable rate is between 0 and 1" do
      verdicts = [%{decision: :undecidable, confidence: 0.5}]
      ground_truth = [nil]

      metrics = VerdictMetrics.calculate_trinity_metrics(verdicts, ground_truth)

      assert metrics.undecidable_rate >= 0.0
      assert metrics.undecidable_rate <= 1.0
    end

    test "escalation rate is between 0 and 1" do
      verdicts = [%{decision: :escalate, confidence: 0.5}]
      ground_truth = [nil]

      metrics = VerdictMetrics.calculate_trinity_metrics(verdicts, ground_truth)

      assert metrics.escalation_rate >= 0.0
      assert metrics.escalation_rate <= 1.0
    end
  end
end
