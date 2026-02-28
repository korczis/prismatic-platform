defmodule Prismatic.AIAD.Quality.HistoricalAnalyzer do
  @moduledoc """
  Historical analysis engine for the Mycelial Quality Organism.

  Analyzes historical quality data to identify:
  - Quality trends over time
  - Recurring failure patterns
  - Performance degradation
  - Gate stress accumulation
  - Weak signal emergence

  Supports the adaptive strictness and self-evolution capabilities
  by providing data-driven insights into quality system performance.

  ## Usage

      historical_data = HistoricalAnalyzer.analyze_recent_runs(10)
      trends = HistoricalAnalyzer.analyze_quality_trends(historical_data)
      patterns = HistoricalAnalyzer.detect_failure_patterns(historical_data)
  """

  alias Prismatic.AIAD.Quality.DigestCalculator

  @evidence_base_dir ".aiad/quality/evidence"
  @default_analysis_depth 10
  @trend_analysis_window 30  # days

  def analyze_recent_runs(depth \\ @default_analysis_depth) do
    evidence_bundles = get_recent_evidence_bundles(depth)

    %{
      total_runs: length(evidence_bundles),
      time_span: calculate_time_span(evidence_bundles),
      quality_metrics: analyze_quality_metrics(evidence_bundles),
      performance_metrics: analyze_performance_metrics(evidence_bundles),
      failure_patterns: analyze_failure_patterns(evidence_bundles),
      trend_data: calculate_trend_data(evidence_bundles),
      weak_signals: detect_weak_signals(evidence_bundles)
    }
  end

  def analyze_quality_trends(historical_data) do
    %{
      overall_trend: calculate_overall_quality_trend(historical_data),
      gate_specific_trends: calculate_gate_trends(historical_data),
      success_rate_trend: calculate_success_rate_trend(historical_data),
      performance_trend: calculate_performance_trend(historical_data),
      regression_points: identify_regression_points(historical_data),
      improvement_points: identify_improvement_points(historical_data)
    }
  end

  def detect_failure_patterns(historical_data) do
    %{
      recurring_gates: find_recurring_gate_failures(historical_data),
      time_based_patterns: find_time_based_patterns(historical_data),
      correlation_patterns: find_correlation_patterns(historical_data),
      escalation_patterns: find_escalation_patterns(historical_data),
      environmental_factors: find_environmental_patterns(historical_data)
    }
  end

  def analyze_gate_stress_evolution(historical_data, gate_name) do
    gate_runs = extract_gate_runs(historical_data, gate_name)

    %{
      stress_timeline: calculate_stress_timeline(gate_runs),
      failure_frequency: calculate_failure_frequency(gate_runs),
      performance_degradation: detect_performance_degradation(gate_runs),
      threshold_pressure: analyze_threshold_pressure(gate_runs),
      adaptation_recommendations: recommend_adaptations(gate_runs)
    }
  end

  def generate_quality_forecast(historical_data, forecast_days \\ 30) do
    %{
      predicted_success_rate: forecast_success_rate(historical_data, forecast_days),
      risk_assessment: assess_future_risks(historical_data),
      recommended_actions: recommend_preventive_actions(historical_data),
      confidence_intervals: calculate_forecast_confidence(historical_data),
      trigger_predictions: predict_escalation_triggers(historical_data)
    }
  end

  # ============================================================================
  # EVIDENCE BUNDLE OPERATIONS
  # ============================================================================

  defp get_recent_evidence_bundles(depth) do
    history_dir = Path.join(@evidence_base_dir, "history")

    if File.exists?(history_dir) do
      history_dir
      |> File.ls!()
      |> Enum.sort(:desc)  # Most recent first
      |> Enum.take(depth)
      |> Enum.map(&load_evidence_bundle/1)
      |> Enum.filter(&(&1 != nil))
    else
      []
    end
  end

  defp load_evidence_bundle(bundle_name) do
    bundle_path = Path.join([@evidence_base_dir, "history", bundle_name])
    report_path = Path.join(bundle_path, "report.json")

    if File.exists?(report_path) do
      try do
        report_content = File.read!(report_path)
        report_data = Jason.decode!(report_content)

        # Add bundle metadata
        Map.merge(report_data, %{
          "bundle_id" => bundle_name,
          "bundle_path" => bundle_path
        })
      rescue
        _ -> nil
      end
    else
      nil
    end
  end

  # ============================================================================
  # QUALITY METRICS ANALYSIS
  # ============================================================================

  defp analyze_quality_metrics(evidence_bundles) do
    %{
      average_success_rate: calculate_average_success_rate(evidence_bundles),
      gate_failure_rates: calculate_gate_failure_rates(evidence_bundles),
      violation_counts: aggregate_violation_counts(evidence_bundles),
      quality_score_progression: calculate_quality_score_progression(evidence_bundles),
      taint_frequency: calculate_taint_frequency(evidence_bundles)
    }
  end

  defp calculate_average_success_rate(evidence_bundles) do
    if Enum.empty?(evidence_bundles) do
      0.0
    else
      success_rates = Enum.map(evidence_bundles, fn bundle ->
        bundle["summary"]["success_rate"] || 0.0
      end)

      Enum.sum(success_rates) / length(success_rates)
    end
  end

  defp calculate_gate_failure_rates(evidence_bundles) do
    all_gates = extract_all_gate_results(evidence_bundles)

    all_gates
    |> Enum.group_by(& &1["name"])
    |> Enum.map(fn {gate_name, gate_runs} ->
      failures = Enum.count(gate_runs, &(not &1["passed"]))
      total = length(gate_runs)
      failure_rate = if total > 0, do: failures / total, else: 0.0

      {gate_name, %{
        failure_rate: failure_rate,
        total_runs: total,
        failures: failures
      }}
    end)
    |> Enum.into(%{})
  end

  defp aggregate_violation_counts(evidence_bundles) do
    evidence_bundles
    |> Enum.flat_map(fn bundle ->
      bundle["gates"] || []
    end)
    |> Enum.flat_map(fn gate ->
      gate["violations"] || []
    end)
    |> Enum.group_by(& &1["type"])
    |> Enum.map(fn {type, violations} ->
      {type, length(violations)}
    end)
    |> Enum.into(%{})
  end

  defp calculate_quality_score_progression(evidence_bundles) do
    evidence_bundles
    |> Enum.map(fn bundle ->
      timestamp = bundle["timestamp"]
      success_rate = bundle["summary"]["success_rate"] || 0.0

      %{
        timestamp: timestamp,
        success_rate: success_rate,
        quality_score: success_rate * 100
      }
    end)
    |> Enum.sort_by(& &1.timestamp)
  end

  defp calculate_taint_frequency(evidence_bundles) do
    tainted_runs = Enum.count(evidence_bundles, fn bundle ->
      bundle["execution_context"]["taint_status"] != "clean"
    end)

    total_runs = length(evidence_bundles)

    if total_runs > 0 do
      tainted_runs / total_runs
    else
      0.0
    end
  end

  # ============================================================================
  # PERFORMANCE METRICS ANALYSIS
  # ============================================================================

  defp analyze_performance_metrics(evidence_bundles) do
    %{
      average_duration: calculate_average_duration(evidence_bundles),
      duration_trend: calculate_duration_trend(evidence_bundles),
      gate_performance: analyze_gate_performance(evidence_bundles),
      timeout_frequency: calculate_timeout_frequency(evidence_bundles),
      performance_outliers: identify_performance_outliers(evidence_bundles)
    }
  end

  defp calculate_average_duration(evidence_bundles) do
    if Enum.empty?(evidence_bundles) do
      0
    else
      durations = Enum.map(evidence_bundles, fn bundle ->
        bundle["summary"]["total_duration_ms"] || 0
      end)

      Enum.sum(durations) / length(durations)
    end
  end

  defp calculate_duration_trend(evidence_bundles) do
    evidence_bundles
    |> Enum.map(fn bundle ->
      %{
        timestamp: bundle["timestamp"],
        duration: bundle["summary"]["total_duration_ms"] || 0
      }
    end)
    |> Enum.sort_by(& &1.timestamp)
  end

  defp analyze_gate_performance(evidence_bundles) do
    all_gates = extract_all_gate_results(evidence_bundles)

    all_gates
    |> Enum.group_by(& &1["name"])
    |> Enum.map(fn {gate_name, gate_runs} ->
      durations = Enum.map(gate_runs, & &1["duration_ms"] || 0)

      {gate_name, %{
        average_duration: Enum.sum(durations) / length(durations),
        max_duration: Enum.max(durations, fn -> 0 end),
        min_duration: Enum.min(durations, fn -> 0 end),
        runs: length(gate_runs)
      }}
    end)
    |> Enum.into(%{})
  end

  defp calculate_timeout_frequency(evidence_bundles) do
    # Count runs that exceeded time budgets
    # This would require comparing actual duration vs configured time budget
    0.0  # Placeholder
  end

  defp identify_performance_outliers(evidence_bundles) do
    durations = Enum.map(evidence_bundles, fn bundle ->
      bundle["summary"]["total_duration_ms"] || 0
    end)

    if length(durations) > 2 do
      mean = Enum.sum(durations) / length(durations)
      variance = Enum.sum(Enum.map(durations, fn d -> :math.pow(d - mean, 2) end)) / length(durations)
      std_dev = :math.sqrt(variance)

      threshold = mean + 2 * std_dev  # 2 standard deviations

      evidence_bundles
      |> Enum.filter(fn bundle ->
        (bundle["summary"]["total_duration_ms"] || 0) > threshold
      end)
      |> Enum.map(& &1["bundle_id"])
    else
      []
    end
  end

  # ============================================================================
  # FAILURE PATTERN ANALYSIS
  # ============================================================================

  defp analyze_failure_patterns(evidence_bundles) do
    %{
      most_failing_gates: find_most_failing_gates(evidence_bundles),
      failure_sequences: find_failure_sequences(evidence_bundles),
      temporal_patterns: find_temporal_failure_patterns(evidence_bundles),
      environmental_correlations: find_environmental_correlations(evidence_bundles)
    }
  end

  defp find_most_failing_gates(evidence_bundles) do
    all_gates = extract_all_gate_results(evidence_bundles)

    all_gates
    |> Enum.filter(&(not &1["passed"]))
    |> Enum.group_by(& &1["name"])
    |> Enum.map(fn {gate_name, failures} ->
      {gate_name, length(failures)}
    end)
    |> Enum.sort_by(fn {_name, count} -> count end, :desc)
    |> Enum.take(5)
  end

  defp find_failure_sequences(evidence_bundles) do
    # Analyze sequences of gate failures to find patterns
    evidence_bundles
    |> Enum.map(fn bundle ->
      failed_gates = (bundle["gates"] || [])
      |> Enum.filter(&(not &1["passed"]))
      |> Enum.map(& &1["name"])

      %{
        timestamp: bundle["timestamp"],
        failed_gates: failed_gates,
        sequence: Enum.join(failed_gates, " -> ")
      }
    end)
    |> Enum.filter(&(length(&1.failed_gates) > 0))
  end

  defp find_temporal_failure_patterns(evidence_bundles) do
    # Group failures by time of day, day of week, etc.
    # Placeholder implementation
    %{
      hourly_distribution: %{},
      daily_distribution: %{},
      weekly_distribution: %{}
    }
  end

  defp find_environmental_correlations(evidence_bundles) do
    # Analyze correlation between environment factors and failures
    # Placeholder implementation
    %{
      git_branch_correlation: %{},
      user_correlation: %{},
      host_correlation: %{}
    }
  end

  # ============================================================================
  # TREND CALCULATIONS
  # ============================================================================

  defp calculate_trend_data(evidence_bundles) do
    evidence_bundles
    |> Enum.map(fn bundle ->
      %{
        timestamp: bundle["timestamp"],
        success_rate: bundle["summary"]["success_rate"] || 0.0,
        total_gates: bundle["summary"]["total_gates"] || 0,
        failed_gates: bundle["summary"]["failed"] || 0,
        duration: bundle["summary"]["total_duration_ms"] || 0
      }
    end)
    |> Enum.sort_by(& &1.timestamp)
  end

  defp calculate_overall_quality_trend(historical_data) do
    trend_data = historical_data[:trend_data] || []

    if length(trend_data) < 2 do
      :insufficient_data
    else
      first_point = List.first(trend_data)
      last_point = List.last(trend_data)

      quality_change = last_point.success_rate - first_point.success_rate

      cond do
        quality_change > 0.05 -> :improving
        quality_change < -0.05 -> :declining
        true -> :stable
      end
    end
  end

  defp calculate_gate_trends(historical_data) do
    # Analyze trends for individual gates
    # Placeholder implementation
    %{}
  end

  defp calculate_success_rate_trend(historical_data) do
    trend_data = historical_data[:trend_data] || []

    success_rates = Enum.map(trend_data, & &1.success_rate)

    if length(success_rates) >= 2 do
      calculate_linear_trend(success_rates)
    else
      0.0
    end
  end

  defp calculate_performance_trend(historical_data) do
    trend_data = historical_data[:trend_data] || []

    durations = Enum.map(trend_data, & &1.duration)

    if length(durations) >= 2 do
      calculate_linear_trend(durations)
    else
      0.0
    end
  end

  defp identify_regression_points(historical_data) do
    # Identify points where quality significantly dropped
    trend_data = historical_data[:trend_data] || []

    Enum.with_index(trend_data)
    |> Enum.filter(fn {point, index} ->
      if index > 0 do
        previous_point = Enum.at(trend_data, index - 1)
        quality_drop = previous_point.success_rate - point.success_rate
        quality_drop > 0.1  # 10% drop threshold
      else
        false
      end
    end)
    |> Enum.map(fn {point, _index} -> point end)
  end

  defp identify_improvement_points(historical_data) do
    # Identify points where quality significantly improved
    trend_data = historical_data[:trend_data] || []

    Enum.with_index(trend_data)
    |> Enum.filter(fn {point, index} ->
      if index > 0 do
        previous_point = Enum.at(trend_data, index - 1)
        quality_improvement = point.success_rate - previous_point.success_rate
        quality_improvement > 0.1  # 10% improvement threshold
      else
        false
      end
    end)
    |> Enum.map(fn {point, _index} -> point end)
  end

  # ============================================================================
  # WEAK SIGNAL DETECTION
  # ============================================================================

  defp detect_weak_signals(evidence_bundles) do
    %{
      performance_degradation: detect_performance_degradation_signals(evidence_bundles),
      failure_rate_increase: detect_failure_rate_signals(evidence_bundles),
      new_violation_types: detect_new_violation_signals(evidence_bundles),
      environmental_changes: detect_environmental_signals(evidence_bundles),
      threshold_pressure: detect_threshold_pressure_signals(evidence_bundles)
    }
  end

  defp detect_performance_degradation_signals(evidence_bundles) do
    durations = Enum.map(evidence_bundles, fn bundle ->
      bundle["summary"]["total_duration_ms"] || 0
    end)

    if length(durations) >= 5 do
      recent_avg = Enum.take(durations, 3) |> Enum.sum() |> div(3)
      historical_avg = Enum.drop(durations, 3) |> Enum.sum() |> div(length(durations) - 3)

      if recent_avg > historical_avg * 1.2 do  # 20% increase
        [%{
          type: :performance_degradation,
          severity: :medium,
          description: "Recent performance degradation detected",
          metrics: %{recent_avg: recent_avg, historical_avg: historical_avg}
        }]
      else
        []
      end
    else
      []
    end
  end

  defp detect_failure_rate_signals(evidence_bundles) do
    # Detect increasing failure rates
    []  # Placeholder
  end

  defp detect_new_violation_signals(evidence_bundles) do
    # Detect new types of violations appearing
    []  # Placeholder
  end

  defp detect_environmental_signals(evidence_bundles) do
    # Detect changes in environment that might affect quality
    []  # Placeholder
  end

  defp detect_threshold_pressure_signals(evidence_bundles) do
    # Detect gates that are approaching their thresholds
    []  # Placeholder
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  defp extract_all_gate_results(evidence_bundles) do
    evidence_bundles
    |> Enum.flat_map(fn bundle ->
      (bundle["gates"] || [])
      |> Enum.map(fn gate ->
        Map.put(gate, "bundle_timestamp", bundle["timestamp"])
      end)
    end)
  end

  defp extract_gate_runs(historical_data, gate_name) do
    historical_data[:quality_metrics][:gate_failure_rates][gate_name] || []
  end

  defp calculate_time_span(evidence_bundles) do
    if length(evidence_bundles) >= 2 do
      timestamps = Enum.map(evidence_bundles, & &1["timestamp"])
      earliest = Enum.min(timestamps)
      latest = Enum.max(timestamps)

      # Return time span in hours
      DateTime.diff(DateTime.from_iso8601!(latest), DateTime.from_iso8601!(earliest), :hour)
    else
      0
    end
  end

  defp calculate_linear_trend(values) when length(values) >= 2 do
    # Simple linear trend calculation
    n = length(values)
    sum_x = Enum.sum(1..n)
    sum_y = Enum.sum(values)
    sum_xy = Enum.with_index(values, 1) |> Enum.sum(fn {y, x} -> x * y end)
    sum_x2 = Enum.sum(Enum.map(1..n, fn x -> x * x end))

    # Calculate slope (trend)
    numerator = n * sum_xy - sum_x * sum_y
    denominator = n * sum_x2 - sum_x * sum_x

    if denominator != 0 do
      numerator / denominator
    else
      0.0
    end
  end

  defp calculate_linear_trend(_values), do: 0.0

  # Placeholder implementations for advanced analysis
  defp find_recurring_gate_failures(_historical_data), do: []
  defp find_time_based_patterns(_historical_data), do: []
  defp find_correlation_patterns(_historical_data), do: []
  defp find_escalation_patterns(_historical_data), do: []
  defp find_environmental_patterns(_historical_data), do: []

  defp calculate_stress_timeline(_gate_runs), do: []
  defp calculate_failure_frequency(_gate_runs), do: 0.0
  defp detect_performance_degradation(_gate_runs), do: false
  defp analyze_threshold_pressure(_gate_runs), do: %{}
  defp recommend_adaptations(_gate_runs), do: []

  defp forecast_success_rate(_historical_data, _forecast_days), do: 0.0
  defp assess_future_risks(_historical_data), do: []
  defp recommend_preventive_actions(_historical_data), do: []
  defp calculate_forecast_confidence(_historical_data), do: %{}
  defp predict_escalation_triggers(_historical_data), do: []
end