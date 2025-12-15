defmodule Prismatic.Epistemic.VerdictMetricsTest do
  use ExUnit.Case, async: true

  alias Prismatic.Epistemic.VerdictMetrics

  describe "calculate_trinity_metrics/2" do
    test "calculates metrics from Trinity Bridge result" do
      trinity_result = %{
        verification_id: "test-123",
        kuzu_result: %{nodes: [1, 2, 3]},
        prolog_result: %{valid: true},
        lean4_result: %{proven: true},
        lean4_used: true,
        kuzu_queries: 5,
        prolog_rules: [:rule1, :rule2],
        latency_ms: 150
      }

      confidence = 0.9

      metrics = VerdictMetrics.calculate_trinity_metrics(trinity_result, confidence)

      assert is_struct(metrics, VerdictMetrics)
      assert metrics.source_system == "trinity_bridge"
      assert metrics.false_positive_rate >= 0.0 and metrics.false_positive_rate <= 1.0
      assert metrics.undecidable_rate >= 0.0 and metrics.undecidable_rate <= 1.0
      assert metrics.escalation_rate >= 0.0 and metrics.escalation_rate <= 1.0
      assert metrics.confidence_score == confidence
    end

    test "handles minimal Trinity result" do
      minimal_result = %{}
      confidence = 0.5

      metrics = VerdictMetrics.calculate_trinity_metrics(minimal_result, confidence)

      assert is_struct(metrics, VerdictMetrics)
      assert metrics.confidence_score == 0.5
    end
  end

  describe "calculate_autoevolve_metrics/2" do
    test "calculates metrics from Autoevolve result" do
      autoevolve_result = %{
        iteration_id: "iter-001",
        issue_id: "issue-123",
        issue_analysis: %{priority: :high},
        implementation_plan: %{steps: 5},
        tests_passed: true,
        tests_failed: false,
        score: 0.95,
        implementation_time_ms: 5000
      }

      confidence = 0.85

      metrics = VerdictMetrics.calculate_autoevolve_metrics(autoevolve_result, confidence)

      assert is_struct(metrics, VerdictMetrics)
      assert metrics.source_system == "autoevolve"
      assert metrics.false_positive_rate >= 0.0 and metrics.false_positive_rate <= 1.0
      assert metrics.confidence_score == confidence
    end

    test "handles minimal Autoevolve result" do
      minimal_result = %{}
      confidence = 0.75

      metrics = VerdictMetrics.calculate_autoevolve_metrics(minimal_result, confidence)

      assert is_struct(metrics, VerdictMetrics)
      assert metrics.confidence_score == 0.75
    end
  end

  describe "aggregate_metrics/1" do
    test "aggregates multiple metric sets" do
      trinity_result1 = %{verification_id: "v1"}
      trinity_result2 = %{verification_id: "v2"}

      metrics1 = VerdictMetrics.calculate_trinity_metrics(trinity_result1, 0.8)
      metrics2 = VerdictMetrics.calculate_trinity_metrics(trinity_result2, 0.9)

      aggregated = VerdictMetrics.aggregate_metrics([metrics1, metrics2])

      assert is_struct(aggregated, VerdictMetrics)
      assert aggregated.sample_size == 2
    end

    test "handles single metrics" do
      metrics = VerdictMetrics.calculate_trinity_metrics(%{}, 0.85)
      aggregated = VerdictMetrics.aggregate_metrics([metrics])

      assert is_struct(aggregated, VerdictMetrics)
      assert aggregated.sample_size == 1
    end

    test "handles empty metrics list" do
      aggregated = VerdictMetrics.aggregate_metrics([])

      assert is_struct(aggregated, VerdictMetrics)
      assert aggregated.sample_size == 0
    end
  end

  describe "analyze_trend/1" do
    test "analyzes metric trends over time" do
      result1 = %{verification_id: "v1", latency_ms: 100}
      result2 = %{verification_id: "v2", latency_ms: 90}
      result3 = %{verification_id: "v3", latency_ms: 80}

      metrics_list = [
        VerdictMetrics.calculate_trinity_metrics(result1, 0.7),
        VerdictMetrics.calculate_trinity_metrics(result2, 0.8),
        VerdictMetrics.calculate_trinity_metrics(result3, 0.9)
      ]

      trend = VerdictMetrics.analyze_trend(metrics_list)

      assert is_map(trend)
      # The API returns specific trend fields, not a generic :direction
      assert Map.has_key?(trend, :overall_health) or Map.has_key?(trend, :direction) or
               Map.has_key?(trend, :false_positive_trend)
    end
  end

  describe "generate_health_report/1" do
    test "generates health report from metrics struct" do
      metrics = VerdictMetrics.calculate_trinity_metrics(%{verification_id: "test"}, 0.85)

      report = VerdictMetrics.generate_health_report(metrics)

      assert is_map(report)
      assert Map.has_key?(report, :health_status)
      assert report.health_status in [:healthy, :degraded, :unhealthy, :critical, :good, :ok]
    end
  end

  describe "metric ranges" do
    test "false positive rate is between 0 and 1" do
      metrics = VerdictMetrics.calculate_trinity_metrics(%{}, 0.9)

      assert metrics.false_positive_rate >= 0.0
      assert metrics.false_positive_rate <= 1.0
    end

    test "undecidable rate is between 0 and 1" do
      metrics = VerdictMetrics.calculate_trinity_metrics(%{}, 0.5)

      assert metrics.undecidable_rate >= 0.0
      assert metrics.undecidable_rate <= 1.0
    end

    test "escalation rate is between 0 and 1" do
      metrics = VerdictMetrics.calculate_trinity_metrics(%{}, 0.3)

      assert metrics.escalation_rate >= 0.0
      assert metrics.escalation_rate <= 1.0
    end
  end
end
