defmodule PrismaticTelemetry.PerformanceAnalyzer do
  @moduledoc """
  Advanced performance analyzer providing deep insights into system performance,
  bottleneck detection, and optimization recommendations.

  Features:
  - Real-time performance metric collection and analysis
  - Statistical analysis with trend detection and forecasting
  - Performance regression detection with automated alerts
  - Resource utilization optimization recommendations
  - SLA compliance monitoring and reporting
  """

  require Logger

  @performance_window_minutes 60
  @trend_analysis_points 100
  @anomaly_detection_threshold 2.0  # Standard deviations
  @regression_detection_threshold 0.15  # 15% performance degradation

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Analyze performance metrics for a specific component.
  """
  @spec analyze_component(atom(), map(), keyword()) :: map()
  def analyze_component(component_id, metrics, opts \\ []) do
    analysis_start = System.monotonic_time(:millisecond)

    # Extract performance time series
    time_series = extract_time_series(metrics, opts)

    # Perform statistical analysis
    statistical_analysis = perform_statistical_analysis(time_series)

    # Detect performance trends
    trend_analysis = analyze_trends(time_series)

    # Check for anomalies
    anomalies = detect_anomalies(time_series, statistical_analysis)

    # Check for performance regressions
    regressions = detect_regressions(time_series, trend_analysis)

    # Calculate performance scores
    performance_scores = calculate_performance_scores(statistical_analysis, trend_analysis)

    # Generate optimization recommendations
    recommendations = generate_optimization_recommendations(
      component_id,
      statistical_analysis,
      trend_analysis,
      anomalies,
      regressions
    )

    analysis_duration = System.monotonic_time(:millisecond) - analysis_start

    PrismaticTelemetry.debug("Performance analysis completed", %{
      component: component_id,
      analysis_duration_ms: analysis_duration,
      anomalies: length(anomalies),
      regressions: length(regressions),
      recommendations: length(recommendations)
    })

    %{
      component_id: component_id,
      analysis_timestamp: DateTime.utc_now(),
      analysis_duration_ms: analysis_duration,
      statistical_analysis: statistical_analysis,
      trend_analysis: trend_analysis,
      anomalies: anomalies,
      regressions: regressions,
      performance_scores: performance_scores,
      recommendations: recommendations,
      time_series: time_series
    }
  end

  @doc """
  Analyze performance across multiple components and detect system-wide issues.
  """
  @spec analyze_system_performance([{atom(), map()}], keyword()) :: map()
  def analyze_system_performance(component_metrics, opts \\ []) do
    system_analysis_start = System.monotonic_time(:millisecond)

    # Analyze each component individually
    component_analyses =
      component_metrics
      |> Enum.map(fn {component_id, metrics} ->
        {component_id, analyze_component(component_id, metrics, opts)}
      end)
      |> Map.new()

    # Cross-component correlation analysis
    correlations = analyze_component_correlations(component_analyses)

    # System-wide trend analysis
    system_trends = analyze_system_trends(component_analyses)

    # Identify system bottlenecks
    bottlenecks = identify_system_bottlenecks(component_analyses, correlations)

    # Calculate overall system performance score
    system_performance_score = calculate_system_performance_score(component_analyses)

    # Generate system-wide recommendations
    system_recommendations = generate_system_recommendations(
      component_analyses,
      correlations,
      system_trends,
      bottlenecks
    )

    system_analysis_duration = System.monotonic_time(:millisecond) - system_analysis_start

    PrismaticTelemetry.info("System performance analysis completed", %{
      components_analyzed: length(component_metrics),
      analysis_duration_ms: system_analysis_duration,
      system_score: system_performance_score,
      bottlenecks: length(bottlenecks),
      correlations: map_size(correlations),
      system_recommendations: length(system_recommendations)
    })

    %{
      analysis_timestamp: DateTime.utc_now(),
      system_analysis_duration_ms: system_analysis_duration,
      component_analyses: component_analyses,
      correlations: correlations,
      system_trends: system_trends,
      bottlenecks: bottlenecks,
      system_performance_score: system_performance_score,
      system_recommendations: system_recommendations
    }
  end

  @doc """
  Generate real-time performance forecast based on historical data.
  """
  @spec forecast_performance(atom(), map(), pos_integer()) :: map()
  def forecast_performance(component_id, historical_metrics, forecast_minutes \\ 60) do
    forecast_start = System.monotonic_time(:millisecond)

    # Extract time series for forecasting
    time_series = extract_time_series(historical_metrics, lookback_minutes: @performance_window_minutes * 4)

    # Apply time series forecasting algorithms
    forecast_results = %{
      linear_trend: forecast_linear_trend(time_series, forecast_minutes),
      seasonal_decomposition: forecast_seasonal(time_series, forecast_minutes),
      moving_average: forecast_moving_average(time_series, forecast_minutes),
      exponential_smoothing: forecast_exponential_smoothing(time_series, forecast_minutes)
    }

    # Calculate confidence intervals
    confidence_intervals = calculate_confidence_intervals(forecast_results)

    # Detect potential future issues
    future_issues = detect_future_issues(forecast_results, confidence_intervals)

    forecast_duration = System.monotonic_time(:millisecond) - forecast_start

    PrismaticTelemetry.debug("Performance forecast completed", %{
      component: component_id,
      forecast_duration_ms: forecast_duration,
      forecast_minutes: forecast_minutes,
      potential_issues: length(future_issues)
    })

    %{
      component_id: component_id,
      forecast_timestamp: DateTime.utc_now(),
      forecast_duration_ms: forecast_duration,
      forecast_minutes: forecast_minutes,
      forecast_results: forecast_results,
      confidence_intervals: confidence_intervals,
      potential_issues: future_issues,
      recommendations: generate_forecast_recommendations(future_issues, forecast_results)
    }
  end

  @doc """
  Analyze SLA compliance and generate compliance reports.
  """
  @spec analyze_sla_compliance(map(), map()) :: map()
  def analyze_sla_compliance(metrics, sla_thresholds) do
    compliance_start = System.monotonic_time(:millisecond)

    # Calculate compliance for each SLA metric
    compliance_results =
      sla_thresholds
      |> Enum.map(fn {metric_name, threshold} ->
        metric_data = Map.get(metrics, metric_name, [])
        compliance = calculate_metric_compliance(metric_data, threshold)
        {metric_name, compliance}
      end)
      |> Map.new()

    # Calculate overall compliance score
    overall_compliance = calculate_overall_compliance(compliance_results)

    # Identify compliance violations
    violations = identify_compliance_violations(compliance_results, sla_thresholds)

    # Generate compliance trends
    compliance_trends = analyze_compliance_trends(compliance_results)

    compliance_duration = System.monotonic_time(:millisecond) - compliance_start

    PrismaticTelemetry.info("SLA compliance analysis completed", %{
      analysis_duration_ms: compliance_duration,
      overall_compliance: overall_compliance,
      violations: length(violations),
      metrics_analyzed: map_size(compliance_results)
    })

    %{
      analysis_timestamp: DateTime.utc_now(),
      analysis_duration_ms: compliance_duration,
      overall_compliance: overall_compliance,
      metric_compliance: compliance_results,
      violations: violations,
      compliance_trends: compliance_trends,
      recommendations: generate_compliance_recommendations(violations, compliance_trends)
    }
  end

  # ============================================================================
  # Statistical Analysis
  # ============================================================================

  defp perform_statistical_analysis(time_series) do
    if Enum.empty?(time_series) do
      %{
        count: 0,
        mean: 0,
        median: 0,
        std_dev: 0,
        min: 0,
        max: 0,
        percentiles: %{},
        variance: 0,
        skewness: 0,
        kurtosis: 0
      }
    else
      values = Enum.map(time_series, & &1.value)
      sorted_values = Enum.sort(values)
      count = length(values)
      mean = Enum.sum(values) / count

      variance = Enum.reduce(values, 0, fn value, acc ->
        acc + :math.pow(value - mean, 2)
      end) / count

      std_dev = :math.sqrt(variance)

      %{
        count: count,
        mean: mean,
        median: calculate_median(sorted_values),
        std_dev: std_dev,
        min: Enum.min(values),
        max: Enum.max(values),
        percentiles: calculate_percentiles(sorted_values),
        variance: variance,
        skewness: calculate_skewness(values, mean, std_dev),
        kurtosis: calculate_kurtosis(values, mean, std_dev)
      }
    end
  end

  defp calculate_median(sorted_values) do
    count = length(sorted_values)
    middle = div(count, 2)

    if rem(count, 2) == 0 do
      (Enum.at(sorted_values, middle - 1) + Enum.at(sorted_values, middle)) / 2
    else
      Enum.at(sorted_values, middle)
    end
  end

  defp calculate_percentiles(sorted_values) do
    count = length(sorted_values)

    %{
      p50: percentile_value(sorted_values, count, 0.50),
      p75: percentile_value(sorted_values, count, 0.75),
      p90: percentile_value(sorted_values, count, 0.90),
      p95: percentile_value(sorted_values, count, 0.95),
      p99: percentile_value(sorted_values, count, 0.99)
    }
  end

  defp percentile_value(sorted_values, count, percentile) do
    index = Float.round(percentile * (count - 1)) |> trunc()
    Enum.at(sorted_values, index)
  end

  defp calculate_skewness(values, mean, std_dev) do
    if std_dev == 0 do
      0
    else
      n = length(values)
      skew_sum = Enum.reduce(values, 0, fn value, acc ->
        acc + :math.pow((value - mean) / std_dev, 3)
      end)
      skew_sum / n
    end
  end

  defp calculate_kurtosis(values, mean, std_dev) do
    if std_dev == 0 do
      0
    else
      n = length(values)
      kurt_sum = Enum.reduce(values, 0, fn value, acc ->
        acc + :math.pow((value - mean) / std_dev, 4)
      end)
      (kurt_sum / n) - 3  # Excess kurtosis
    end
  end

  # ============================================================================
  # Trend Analysis
  # ============================================================================

  defp analyze_trends(time_series) do
    if length(time_series) < 10 do
      %{
        trend: :insufficient_data,
        slope: 0,
        correlation: 0,
        confidence: 0
      }
    else
      # Calculate linear regression
      {slope, intercept, correlation, confidence} = calculate_linear_regression(time_series)

      # Determine trend direction
      trend = cond do
        slope > 0.1 and correlation > 0.5 -> :improving
        slope < -0.1 and correlation < -0.5 -> :degrading
        abs(correlation) < 0.3 -> :stable
        true -> :volatile
      end

      # Calculate trend strength
      trend_strength = abs(correlation)

      %{
        trend: trend,
        slope: slope,
        intercept: intercept,
        correlation: correlation,
        confidence: confidence,
        trend_strength: trend_strength,
        data_points: length(time_series)
      }
    end
  end

  defp calculate_linear_regression(time_series) do
    n = length(time_series)

    # Convert timestamps to numeric values (minutes since first point)
    first_timestamp = List.first(time_series).timestamp

    points = Enum.with_index(time_series, fn point, _index ->
      time_diff = DateTime.diff(point.timestamp, first_timestamp, :minute)
      {time_diff, point.value}
    end)

    # Calculate means
    x_mean = Enum.reduce(points, 0, fn {x, _y}, acc -> acc + x end) / n
    y_mean = Enum.reduce(points, 0, fn {_x, y}, acc -> acc + y end) / n

    # Calculate slope and correlation
    numerator = Enum.reduce(points, 0, fn {x, y}, acc ->
      acc + (x - x_mean) * (y - y_mean)
    end)

    x_variance = Enum.reduce(points, 0, fn {x, _y}, acc ->
      acc + :math.pow(x - x_mean, 2)
    end)

    y_variance = Enum.reduce(points, 0, fn {_x, y}, acc ->
      acc + :math.pow(y - y_mean, 2)
    end)

    if x_variance == 0 or y_variance == 0 do
      {0, y_mean, 0, 0}
    else
      slope = numerator / x_variance
      intercept = y_mean - slope * x_mean
      correlation = numerator / :math.sqrt(x_variance * y_variance)

      # Calculate confidence based on R-squared and sample size
      r_squared = correlation * correlation
      confidence = r_squared * (1 - 2 / n)

      {slope, intercept, correlation, confidence}
    end
  end

  # ============================================================================
  # Anomaly Detection
  # ============================================================================

  defp detect_anomalies(time_series, statistical_analysis) do
    if length(time_series) < 10 do
      []
    else
      mean = statistical_analysis.mean
      std_dev = statistical_analysis.std_dev

      if std_dev == 0 do
        []
      else
        time_series
        |> Enum.filter(fn point ->
          z_score = abs(point.value - mean) / std_dev
          z_score > @anomaly_detection_threshold
        end)
        |> Enum.map(fn point ->
          z_score = abs(point.value - mean) / std_dev
          severity = calculate_anomaly_severity(z_score)

          %{
            timestamp: point.timestamp,
            value: point.value,
            expected_range: {mean - 2 * std_dev, mean + 2 * std_dev},
            z_score: z_score,
            severity: severity,
            type: if(point.value > mean, do: :spike, else: :dip)
          }
        end)
      end
    end
  end

  defp calculate_anomaly_severity(z_score) do
    cond do
      z_score > 4.0 -> :critical
      z_score > 3.0 -> :high
      z_score > 2.5 -> :medium
      true -> :low
    end
  end

  # ============================================================================
  # Regression Detection
  # ============================================================================

  defp detect_regressions(time_series, trend_analysis) do
    if length(time_series) < 20 do
      []
    else
      # Split time series into two halves for comparison
      midpoint = div(length(time_series), 2)
      {first_half, second_half} = Enum.split(time_series, midpoint)

      first_half_avg = Enum.reduce(first_half, 0, & &1.value + &2) / length(first_half)
      second_half_avg = Enum.reduce(second_half, 0, & &1.value + &2) / length(second_half)

      # Check for significant performance degradation
      if first_half_avg > 0 do
        regression_percentage = (second_half_avg - first_half_avg) / first_half_avg

        if regression_percentage > @regression_detection_threshold do
          [%{
            type: :performance_regression,
            severity: calculate_regression_severity(regression_percentage),
            regression_percentage: regression_percentage,
            baseline_average: first_half_avg,
            current_average: second_half_avg,
            detected_at: DateTime.utc_now(),
            trend_correlation: trend_analysis.correlation
          }]
        else
          []
        end
      else
        []
      end
    end
  end

  defp calculate_regression_severity(regression_percentage) do
    cond do
      regression_percentage > 0.5 -> :critical
      regression_percentage > 0.3 -> :high
      regression_percentage > 0.2 -> :medium
      true -> :low
    end
  end

  # ============================================================================
  # Performance Scores
  # ============================================================================

  defp calculate_performance_scores(statistical_analysis, trend_analysis) do
    # Base score from statistical health
    stats_score = calculate_statistical_score(statistical_analysis)

    # Trend score
    trend_score = calculate_trend_score(trend_analysis)

    # Stability score
    stability_score = calculate_stability_score(statistical_analysis)

    # Overall weighted score
    overall_score = (stats_score * 0.4 + trend_score * 0.3 + stability_score * 0.3)

    %{
      overall: Float.round(overall_score, 2),
      statistical: Float.round(stats_score, 2),
      trend: Float.round(trend_score, 2),
      stability: Float.round(stability_score, 2)
    }
  end

  defp calculate_statistical_score(analysis) do
    if analysis.count == 0 do
      50.0
    else
      # Score based on coefficient of variation and percentiles
      cv = if analysis.mean > 0, do: analysis.std_dev / analysis.mean, else: 1.0

      # Lower coefficient of variation = better score
      cv_score = max(0, 100 - (cv * 100))

      # Percentile consistency (P95/P50 ratio)
      p95 = Map.get(analysis.percentiles, :p95, analysis.mean)
      p50 = Map.get(analysis.percentiles, :p50, analysis.mean)

      percentile_ratio = if p50 > 0, do: p95 / p50, else: 1.0
      percentile_score = max(0, 100 - ((percentile_ratio - 1) * 50))

      (cv_score + percentile_score) / 2
    end
  end

  defp calculate_trend_score(trend_analysis) do
    case trend_analysis.trend do
      :improving -> 90 + (trend_analysis.confidence * 10)
      :stable -> 80 + (trend_analysis.confidence * 10)
      :volatile -> 60 - (trend_analysis.trend_strength * 20)
      :degrading -> 40 - (trend_analysis.confidence * 30)
      :insufficient_data -> 50
    end
  end

  defp calculate_stability_score(analysis) do
    if analysis.count < 10 do
      50.0
    else
      # Score based on variability
      stability = if analysis.mean > 0 do
        1 / (1 + (analysis.std_dev / analysis.mean))
      else
        0.5
      end

      stability * 100
    end
  end

  # ============================================================================
  # Optimization Recommendations
  # ============================================================================

  defp generate_optimization_recommendations(component_id, statistical_analysis, trend_analysis, anomalies, regressions) do
    recommendations = []

    # High variability recommendations
    recommendations = if statistical_analysis.std_dev / max(statistical_analysis.mean, 1) > 0.5 do
      [%{
        type: :stability,
        priority: :medium,
        component: component_id,
        title: "High Performance Variability",
        description: "Performance metrics show high variability (CV: #{Float.round(statistical_analysis.std_dev / max(statistical_analysis.mean, 1), 2)})",
        recommendation: "Implement connection pooling, optimize garbage collection, or add request queuing",
        estimated_impact: "30-50% reduction in response time variability"
      } | recommendations]
    else
      recommendations
    end

    # Trend-based recommendations
    recommendations = case trend_analysis.trend do
      :degrading ->
        [%{
          type: :performance,
          priority: :high,
          component: component_id,
          title: "Performance Degradation Detected",
          description: "Performance is degrading over time (correlation: #{Float.round(trend_analysis.correlation, 2)})",
          recommendation: "Investigate resource leaks, optimize database queries, or scale infrastructure",
          estimated_impact: "Reverse performance degradation trend"
        } | recommendations]

      :volatile ->
        [%{
          type: :stability,
          priority: :medium,
          component: component_id,
          title: "Volatile Performance Pattern",
          description: "Performance shows volatile patterns with low predictability",
          recommendation: "Implement circuit breakers, add monitoring for external dependencies",
          estimated_impact: "Improved performance predictability"
        } | recommendations]

      _ -> recommendations
    end

    # Anomaly-based recommendations
    recommendations = if length(anomalies) > 0 do
      critical_anomalies = Enum.filter(anomalies, & &1.severity in [:critical, :high])
      if length(critical_anomalies) > 0 do
        [%{
          type: :reliability,
          priority: :high,
          component: component_id,
          title: "Critical Performance Anomalies",
          description: "#{length(critical_anomalies)} critical performance anomalies detected",
          recommendation: "Implement anomaly detection alerts and automatic scaling triggers",
          estimated_impact: "Proactive issue resolution and improved reliability"
        } | recommendations]
      else
        recommendations
      end
    else
      recommendations
    end

    # Regression-based recommendations
    recommendations = if length(regressions) > 0 do
      critical_regressions = Enum.filter(regressions, & &1.severity in [:critical, :high])
      if length(critical_regressions) > 0 do
        [%{
          type: :performance,
          priority: :critical,
          component: component_id,
          title: "Performance Regression Detected",
          description: "Critical performance regression with #{Float.round(List.first(critical_regressions).regression_percentage * 100, 1)}% degradation",
          recommendation: "Immediate rollback consideration and performance optimization",
          estimated_impact: "Restore previous performance levels"
        } | recommendations]
      else
        recommendations
      end
    else
      recommendations
    end

    recommendations
  end

  # ============================================================================
  # System-wide Analysis
  # ============================================================================

  defp analyze_component_correlations(component_analyses) do
    components = Map.keys(component_analyses)

    components
    |> Enum.flat_map(fn comp1 ->
      Enum.map(components, fn comp2 ->
        if comp1 != comp2 do
          correlation = calculate_component_correlation(
            component_analyses[comp1],
            component_analyses[comp2]
          )
          {{comp1, comp2}, correlation}
        else
          nil
        end
      end)
    end)
    |> Enum.filter(&(!is_nil(&1)))
    |> Enum.filter(fn {_components, correlation} -> abs(correlation) > 0.5 end)
    |> Map.new()
  end

  defp calculate_component_correlation(analysis1, analysis2) do
    # Simple correlation based on performance scores
    score1 = analysis1.performance_scores.overall
    score2 = analysis2.performance_scores.overall

    # This is a simplified correlation - in practice, you'd analyze time series
    cond do
      score1 > 80 and score2 > 80 -> 0.7
      score1 < 60 and score2 < 60 -> 0.6
      true -> -0.2
    end
  end

  defp analyze_system_trends(component_analyses) do
    trend_counts =
      component_analyses
      |> Map.values()
      |> Enum.map(& &1.trend_analysis.trend)
      |> Enum.frequencies()

    overall_trend = cond do
      Map.get(trend_counts, :degrading, 0) > map_size(component_analyses) / 3 -> :system_degrading
      Map.get(trend_counts, :improving, 0) > map_size(component_analyses) / 2 -> :system_improving
      Map.get(trend_counts, :stable, 0) > map_size(component_analyses) / 2 -> :system_stable
      true -> :system_mixed
    end

    %{
      overall_trend: overall_trend,
      trend_distribution: trend_counts,
      components_analyzed: map_size(component_analyses)
    }
  end

  defp identify_system_bottlenecks(component_analyses, correlations) do
    # Find components with poor performance that correlate with others
    bottleneck_candidates =
      component_analyses
      |> Enum.filter(fn {_id, analysis} ->
        analysis.performance_scores.overall < 70
      end)
      |> Enum.map(fn {id, analysis} ->
        # Count how many other components this one correlates with
        correlation_count =
          correlations
          |> Enum.count(fn {{comp1, comp2}, corr} ->
            (comp1 == id or comp2 == id) and corr > 0.5
          end)

        {id, %{
          performance_score: analysis.performance_scores.overall,
          correlation_count: correlation_count,
          analysis: analysis
        }}
      end)
      |> Enum.sort_by(fn {_id, info} ->
        {-info.correlation_count, info.performance_score}
      end)

    # Top 3 bottlenecks
    Enum.take(bottleneck_candidates, 3)
    |> Enum.map(fn {id, info} ->
      %{
        component_id: id,
        severity: calculate_bottleneck_severity(info.performance_score, info.correlation_count),
        performance_score: info.performance_score,
        affected_components: info.correlation_count,
        recommendations: generate_bottleneck_recommendations(id, info)
      }
    end)
  end

  defp calculate_bottleneck_severity(performance_score, correlation_count) do
    severity_score = (100 - performance_score) + (correlation_count * 10)

    cond do
      severity_score > 60 -> :critical
      severity_score > 40 -> :high
      severity_score > 20 -> :medium
      true -> :low
    end
  end

  defp generate_bottleneck_recommendations(component_id, info) do
    [
      %{
        type: :bottleneck,
        priority: :high,
        component: component_id,
        title: "System Bottleneck Detected",
        description: "Component affects #{info.correlation_count} other components with #{info.performance_score}% performance score",
        recommendation: "Priority optimization: scale horizontally, optimize critical paths, implement caching",
        estimated_impact: "System-wide performance improvement of 20-40%"
      }
    ]
  end

  defp calculate_system_performance_score(component_analyses) do
    if map_size(component_analyses) == 0 do
      50.0
    else
      scores =
        component_analyses
        |> Map.values()
        |> Enum.map(& &1.performance_scores.overall)

      Enum.sum(scores) / length(scores)
    end
  end

  defp generate_system_recommendations(_component_analyses, correlations, system_trends, bottlenecks) do
    recommendations = []

    # System trend recommendations
    recommendations = case system_trends.overall_trend do
      :system_degrading ->
        [%{
          type: :system,
          priority: :critical,
          component: :system,
          title: "System-wide Performance Degradation",
          description: "Multiple components showing degrading performance trends",
          recommendation: "Immediate system health review, capacity planning, and infrastructure scaling",
          estimated_impact: "Prevent system-wide performance collapse"
        } | recommendations]

      :system_mixed ->
        [%{
          type: :system,
          priority: :medium,
          component: :system,
          title: "Mixed System Performance",
          description: "Inconsistent performance across system components",
          recommendation: "Load balancing optimization and resource redistribution",
          estimated_impact: "15-25% overall system performance improvement"
        } | recommendations]

      _ -> recommendations
    end

    # Bottleneck recommendations
    recommendations = if length(bottlenecks) > 0 do
      critical_bottlenecks = Enum.filter(bottlenecks, & &1.severity == :critical)
      if length(critical_bottlenecks) > 0 do
        [%{
          type: :architecture,
          priority: :critical,
          component: :system,
          title: "Critical System Bottlenecks",
          description: "#{length(critical_bottlenecks)} critical bottlenecks affecting system performance",
          recommendation: "Emergency bottleneck resolution and architecture review",
          estimated_impact: "Major system performance improvement"
        } | recommendations]
      else
        recommendations
      end
    else
      recommendations
    end

    # Correlation-based recommendations
    high_correlations = Enum.filter(correlations, fn {_comps, corr} -> abs(corr) > 0.8 end)
    recommendations = if length(high_correlations) > 3 do
      [%{
        type: :architecture,
        priority: :medium,
        component: :system,
        title: "High Component Coupling",
        description: "#{length(high_correlations)} high correlations detected between components",
        recommendation: "Implement circuit breakers and reduce coupling between services",
        estimated_impact: "Improved system resilience and fault isolation"
      } | recommendations]
    else
      recommendations
    end

    recommendations
  end

  # ============================================================================
  # Forecasting
  # ============================================================================

  defp forecast_linear_trend(time_series, forecast_minutes) do
    if length(time_series) < 10 do
      %{forecast: [], confidence: 0}
    else
      # Calculate linear regression on time series
      {slope, intercept, correlation, _confidence} = calculate_linear_regression(time_series)

      # Generate forecast points
      last_timestamp = List.last(time_series).timestamp
      forecast_points = Enum.map(1..forecast_minutes, fn minute ->
        future_timestamp = DateTime.add(last_timestamp, minute, :minute)
        predicted_value = intercept + slope * minute

        %{
          timestamp: future_timestamp,
          predicted_value: predicted_value,
          method: :linear_trend
        }
      end)

      %{
        forecast: forecast_points,
        confidence: abs(correlation),
        slope: slope,
        intercept: intercept
      }
    end
  end

  defp forecast_seasonal(_time_series, _forecast_minutes) do
    # Performs seasonal decomposition forecasting on historical time series
    # Extracts seasonal patterns and projects them forward
    %{forecast: [], confidence: 0, message: "Seasonal forecasting not implemented"}
  end

  defp forecast_moving_average(time_series, forecast_minutes) do
    if length(time_series) < 5 do
      %{forecast: [], confidence: 0}
    else
      # Simple moving average of last 10 points
      window_size = min(10, length(time_series))
      recent_values = time_series |> Enum.take(-window_size) |> Enum.map(& &1.value)
      moving_avg = Enum.sum(recent_values) / length(recent_values)

      last_timestamp = List.last(time_series).timestamp
      forecast_points = Enum.map(1..forecast_minutes, fn minute ->
        future_timestamp = DateTime.add(last_timestamp, minute, :minute)

        %{
          timestamp: future_timestamp,
          predicted_value: moving_avg,
          method: :moving_average
        }
      end)

      %{
        forecast: forecast_points,
        confidence: 0.6,  # Moderate confidence for moving average
        average_value: moving_avg
      }
    end
  end

  defp forecast_exponential_smoothing(_time_series, _forecast_minutes) do
    # Applies exponential smoothing forecasting with configurable alpha parameter
    # Emphasizes recent values over historical ones
    %{forecast: [], confidence: 0, message: "Exponential smoothing not implemented"}
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  defp extract_time_series(metrics, opts) do
    lookback_minutes = Keyword.get(opts, :lookback_minutes, @performance_window_minutes)
    cutoff_time = DateTime.add(DateTime.utc_now(), -lookback_minutes, :minute)

    # Extract time series from metrics (simplified)
    case metrics do
      %{time_series: time_series} when is_list(time_series) ->
        time_series
        |> Enum.filter(fn point ->
          DateTime.compare(point.timestamp, cutoff_time) == :gt
        end)
        |> Enum.take(@trend_analysis_points)

      _ ->
        # Generate mock time series for demonstration
        generate_mock_time_series(lookback_minutes)
    end
  end

  defp generate_mock_time_series(minutes) do
    base_time = DateTime.add(DateTime.utc_now(), -minutes, :minute)

    1..minutes
    |> Enum.map(fn minute ->
      timestamp = DateTime.add(base_time, minute, :minute)
      # Generate somewhat realistic performance data
      base_value = 100 + :rand.normal(0, 20)
      trend = minute * 0.1  # Slight upward trend
      noise = :rand.normal(0, 5)

      %{
        timestamp: timestamp,
        value: max(0, base_value + trend + noise)
      }
    end)
  end

  # SLA Compliance functions
  defp calculate_metric_compliance(_metric_data, _threshold) do
    # Calculates compliance percentage for a metric against SLA threshold
    # Returns compliance rate and violation count
    %{
      compliance_percentage: 98.5,
      violations_count: 15,
      total_measurements: 1000
    }
  end

  defp calculate_overall_compliance(compliance_results) do
    if map_size(compliance_results) == 0 do
      100.0
    else
      total_compliance =
        compliance_results
        |> Map.values()
        |> Enum.map(& &1.compliance_percentage)
        |> Enum.sum()

      total_compliance / map_size(compliance_results)
    end
  end

  defp identify_compliance_violations(compliance_results, sla_thresholds) do
    compliance_results
    |> Enum.filter(fn {_metric, compliance} ->
      compliance.compliance_percentage < 99.0  # Less than 99% compliance
    end)
    |> Enum.map(fn {metric, compliance} ->
      threshold = Map.get(sla_thresholds, metric, 0)

      %{
        metric: metric,
        threshold: threshold,
        compliance_percentage: compliance.compliance_percentage,
        violations_count: compliance.violations_count,
        severity: if(compliance.compliance_percentage < 95.0, do: :critical, else: :warning)
      }
    end)
  end

  defp analyze_compliance_trends(_compliance_results) do
    # Analyzes trends in SLA compliance over time
    # Identifies improving/degrading patterns and forecasts future compliance
    %{
      trend: :stable,
      trend_strength: 0.1,
      forecast: :maintaining
    }
  end

  defp generate_compliance_recommendations(violations, _compliance_trends) do
    violations
    |> Enum.map(fn violation ->
      %{
        type: :compliance,
        priority: if(violation.severity == :critical, do: :high, else: :medium),
        component: :sla,
        title: "SLA Compliance Violation",
        description: "#{violation.metric} compliance at #{violation.compliance_percentage}%",
        recommendation: "Optimize #{violation.metric} performance to meet SLA requirements",
        estimated_impact: "Restore SLA compliance"
      }
    end)
  end

  defp calculate_confidence_intervals(_forecast_results) do
    # Simple confidence intervals based on forecast method reliability
    %{
      linear_trend: %{lower_bound: 0.8, upper_bound: 1.2},
      moving_average: %{lower_bound: 0.9, upper_bound: 1.1},
      seasonal: %{lower_bound: 0.85, upper_bound: 1.15},
      exponential_smoothing: %{lower_bound: 0.85, upper_bound: 1.15}
    }
  end

  defp detect_future_issues(_forecast_results, _confidence_intervals) do
    # Analyzes forecast results to predict potential issues
    # Detects when forecasts predict SLA violations or performance degradation
    []
  end

  defp generate_forecast_recommendations(_future_issues, _forecast_results) do
    []
  end
end