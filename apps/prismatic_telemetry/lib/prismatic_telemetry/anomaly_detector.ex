defmodule PrismaticTelemetry.AnomalyDetector do
  @moduledoc """
  Advanced anomaly detection system for Prismatic Platform monitoring.

  Uses statistical analysis and machine learning techniques to detect:
  - Performance degradation patterns
  - Unusual error rates
  - Resource consumption anomalies
  - Behavioral pattern changes
  - Predictive failure indicators
  """

  @type anomaly :: %{
    metric: String.t(),
    severity: float(),
    expected_range: {float(), float()},
    actual_value: float(),
    anomaly_type: :spike | :dip | :trend_change | :variance_increase,
    confidence: float(),
    timestamp: DateTime.t(),
    metadata: map()
  }

  @type detector_state :: %{
    metric_baselines: map(),
    moving_averages: map(),
    variance_trackers: map(),
    trend_analyzers: map(),
    learning_window: pos_integer(),
    sensitivity: float(),
    last_updated: DateTime.t()
  }

  # Configuration constants
  @learning_window 1000  # Number of data points for baseline learning
  @sensitivity 0.7  # Anomaly detection sensitivity (0.0 to 1.0)
  @variance_threshold 2.5  # Standard deviations for anomaly detection
  @trend_threshold 0.3  # Threshold for trend change detection

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Create a new anomaly detector instance.
  """
  @spec new(keyword()) :: detector_state()
  def new(opts \\ []) do
    %{
      metric_baselines: %{},
      moving_averages: %{},
      variance_trackers: %{},
      trend_analyzers: %{},
      learning_window: Keyword.get(opts, :learning_window, @learning_window),
      sensitivity: Keyword.get(opts, :sensitivity, @sensitivity),
      last_updated: DateTime.utc_now()
    }
  end

  @doc """
  Detect anomalies in the given performance metrics.
  """
  @spec detect_anomalies(detector_state(), map()) :: %{
    anomalies: [anomaly()],
    updated_detector: detector_state()
  }
  def detect_anomalies(detector, performance_metrics) do
    # Update detector with new metrics data
    updated_detector = update_detector_with_metrics(detector, performance_metrics)

    # Analyze each metric for anomalies
    anomalies =
      performance_metrics
      |> Enum.flat_map(fn {metric_name, metric_data} ->
        detect_metric_anomalies(updated_detector, metric_name, metric_data)
      end)
      |> Enum.sort_by(& &1.severity, :desc)

    %{
      anomalies: anomalies,
      updated_detector: %{updated_detector | last_updated: DateTime.utc_now()}
    }
  end

  @doc """
  Get current baselines for all tracked metrics.
  """
  @spec get_baselines(detector_state()) :: map()
  def get_baselines(detector) do
    detector.metric_baselines
    |> Enum.map(fn {metric, baseline} ->
      {metric, %{
        mean: baseline.mean,
        std_dev: baseline.std_dev,
        min: baseline.min,
        max: baseline.max,
        sample_count: baseline.sample_count
      }}
    end)
    |> Map.new()
  end

  @doc """
  Check if a specific metric value is anomalous.
  """
  @spec is_anomalous?(detector_state(), String.t(), float()) :: {boolean(), float()}
  def is_anomalous?(detector, metric_name, value) do
    case Map.get(detector.metric_baselines, metric_name) do
      nil ->
        {false, 0.0}  # No baseline yet

      baseline ->
        z_score = calculate_z_score(value, baseline.mean, baseline.std_dev)
        anomalous = abs(z_score) > @variance_threshold
        severity = calculate_severity(z_score)

        {anomalous, severity}
    end
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp update_detector_with_metrics(detector, performance_metrics) do
    Enum.reduce(performance_metrics, detector, fn {metric_name, metric_data}, acc_detector ->
      # Extract numeric values from metric data
      values = extract_numeric_values(metric_data)

      if length(values) > 0 do
        # Update baseline statistics
        updated_baseline = update_baseline(
          Map.get(acc_detector.metric_baselines, metric_name),
          values
        )

        # Update moving averages
        updated_moving_avg = update_moving_average(
          Map.get(acc_detector.moving_averages, metric_name),
          values
        )

        # Update variance tracking
        updated_variance = update_variance_tracker(
          Map.get(acc_detector.variance_trackers, metric_name),
          values
        )

        # Update trend analysis
        updated_trend = update_trend_analyzer(
          Map.get(acc_detector.trend_analyzers, metric_name),
          values
        )

        %{acc_detector |
          metric_baselines: Map.put(acc_detector.metric_baselines, metric_name, updated_baseline),
          moving_averages: Map.put(acc_detector.moving_averages, metric_name, updated_moving_avg),
          variance_trackers: Map.put(acc_detector.variance_trackers, metric_name, updated_variance),
          trend_analyzers: Map.put(acc_detector.trend_analyzers, metric_name, updated_trend)
        }
      else
        acc_detector
      end
    end)
  end

  defp detect_metric_anomalies(detector, metric_name, metric_data) do
    values = extract_numeric_values(metric_data)

    if length(values) == 0 do
      []
    else
      anomalies = []

      # Statistical anomaly detection
      statistical_anomalies = detect_statistical_anomalies(detector, metric_name, values)

      # Trend change detection
      trend_anomalies = detect_trend_anomalies(detector, metric_name, values)

      # Variance change detection
      variance_anomalies = detect_variance_anomalies(detector, metric_name, values)

      # Combine all anomaly types
      anomalies ++ statistical_anomalies ++ trend_anomalies ++ variance_anomalies
    end
  end

  defp detect_statistical_anomalies(detector, metric_name, values) do
    baseline = Map.get(detector.metric_baselines, metric_name)

    if baseline && baseline.sample_count >= 30 do
      # Find values that are statistical outliers
      Enum.flat_map(values, fn value ->
        z_score = calculate_z_score(value, baseline.mean, baseline.std_dev)

        if abs(z_score) > @variance_threshold do
          severity = calculate_severity(z_score)

          if severity >= detector.sensitivity do
            anomaly_type = if z_score > 0, do: :spike, else: :dip

            [%{
              metric: metric_name,
              severity: severity,
              expected_range: {
                baseline.mean - @variance_threshold * baseline.std_dev,
                baseline.mean + @variance_threshold * baseline.std_dev
              },
              actual_value: value,
              anomaly_type: anomaly_type,
              confidence: min(severity, 1.0),
              timestamp: DateTime.utc_now(),
              metadata: %{
                z_score: z_score,
                baseline_mean: baseline.mean,
                baseline_std_dev: baseline.std_dev
              }
            }]
          else
            []
          end
        else
          []
        end
      end)
    else
      []  # Not enough data for statistical analysis
    end
  end

  defp detect_trend_anomalies(detector, metric_name, values) do
    trend_analyzer = Map.get(detector.trend_analyzers, metric_name)

    if trend_analyzer && length(trend_analyzer.recent_values) >= 10 do
      current_trend = calculate_trend(values)
      historical_trend = trend_analyzer.average_trend

      trend_change = abs(current_trend - historical_trend)

      if trend_change > @trend_threshold do
        severity = min(trend_change / @trend_threshold, 1.0) * detector.sensitivity

        if severity >= detector.sensitivity do
          [%{
            metric: metric_name,
            severity: severity,
            expected_range: {historical_trend - @trend_threshold, historical_trend + @trend_threshold},
            actual_value: current_trend,
            anomaly_type: :trend_change,
            confidence: severity,
            timestamp: DateTime.utc_now(),
            metadata: %{
              current_trend: current_trend,
              historical_trend: historical_trend,
              trend_change: trend_change
            }
          }]
        else
          []
        end
      else
        []
      end
    else
      []
    end
  end

  defp detect_variance_anomalies(detector, metric_name, values) do
    variance_tracker = Map.get(detector.variance_trackers, metric_name)

    if variance_tracker && length(variance_tracker.variance_history) >= 5 do
      current_variance = calculate_variance(values)
      historical_avg_variance = Enum.sum(variance_tracker.variance_history) / length(variance_tracker.variance_history)

      variance_change_ratio = if historical_avg_variance > 0 do
        current_variance / historical_avg_variance
      else
        1.0
      end

      # Detect significant increase in variance (instability)
      if variance_change_ratio > 2.0 do
        severity = min((variance_change_ratio - 1.0) / 2.0, 1.0) * detector.sensitivity

        if severity >= detector.sensitivity do
          [%{
            metric: metric_name,
            severity: severity,
            expected_range: {0, historical_avg_variance * 2.0},
            actual_value: current_variance,
            anomaly_type: :variance_increase,
            confidence: severity,
            timestamp: DateTime.utc_now(),
            metadata: %{
              current_variance: current_variance,
              historical_avg_variance: historical_avg_variance,
              variance_change_ratio: variance_change_ratio
            }
          }]
        else
          []
        end
      else
        []
      end
    else
      []
    end
  end

  # ============================================================================
  # Data Processing
  # ============================================================================

  defp extract_numeric_values(metric_data) when is_list(metric_data) do
    metric_data
    |> Enum.flat_map(&extract_numeric_from_entry/1)
    |> Enum.filter(&is_number/1)
    |> Enum.map(&to_float/1)
  end

  defp extract_numeric_values(_), do: []

  defp extract_numeric_from_entry(%{measurements: measurements}) when is_map(measurements) do
    measurements
    |> Map.values()
    |> Enum.filter(&is_number/1)
  end

  defp extract_numeric_from_entry(%{duration: duration}) when is_number(duration) do
    [duration]
  end

  defp extract_numeric_from_entry(%{value: value}) when is_number(value) do
    [value]
  end

  defp extract_numeric_from_entry(%{count: count}) when is_number(count) do
    [count]
  end

  defp extract_numeric_from_entry(_), do: []

  defp to_float(value) when is_integer(value), do: value * 1.0
  defp to_float(value) when is_float(value), do: value
  defp to_float(_), do: 0.0

  # ============================================================================
  # Statistical Calculations
  # ============================================================================

  defp update_baseline(nil, values) do
    mean = Enum.sum(values) / length(values)
    variance = calculate_variance_from_mean(values, mean)
    std_dev = :math.sqrt(variance)

    %{
      mean: mean,
      std_dev: std_dev,
      variance: variance,
      min: Enum.min(values),
      max: Enum.max(values),
      sample_count: length(values),
      recent_values: Enum.take(values, -50)  # Keep last 50 values
    }
  end

  defp update_baseline(baseline, new_values) do
    # Incremental update using weighted average
    total_samples = baseline.sample_count + length(new_values)
    weight_old = baseline.sample_count / total_samples
    weight_new = length(new_values) / total_samples

    new_mean = Enum.sum(new_values) / length(new_values)
    updated_mean = baseline.mean * weight_old + new_mean * weight_new

    # Update other statistics
    all_recent_values = (baseline.recent_values ++ new_values) |> Enum.take(-100)
    updated_variance = calculate_variance_from_mean(all_recent_values, updated_mean)
    updated_std_dev = :math.sqrt(updated_variance)

    %{baseline |
      mean: updated_mean,
      std_dev: updated_std_dev,
      variance: updated_variance,
      min: min(baseline.min, Enum.min(new_values)),
      max: max(baseline.max, Enum.max(new_values)),
      sample_count: min(total_samples, 10_000),  # Cap to prevent memory bloat
      recent_values: all_recent_values
    }
  end

  defp update_moving_average(nil, values) do
    %{
      short_term: Enum.sum(values) / length(values),  # Current window
      long_term: Enum.sum(values) / length(values),   # Historical
      history: [Enum.sum(values) / length(values)]
    }
  end

  defp update_moving_average(moving_avg, new_values) do
    new_avg = Enum.sum(new_values) / length(new_values)
    updated_history = [new_avg | moving_avg.history] |> Enum.take(50)

    short_term_window = Enum.take(updated_history, 5)
    long_term_window = updated_history

    %{
      short_term: Enum.sum(short_term_window) / length(short_term_window),
      long_term: Enum.sum(long_term_window) / length(long_term_window),
      history: updated_history
    }
  end

  defp update_variance_tracker(nil, values) do
    %{
      variance_history: [calculate_variance(values)],
      recent_variances: [calculate_variance(values)]
    }
  end

  defp update_variance_tracker(tracker, new_values) do
    new_variance = calculate_variance(new_values)
    updated_history = [new_variance | tracker.variance_history] |> Enum.take(20)

    %{
      variance_history: updated_history,
      recent_variances: Enum.take(updated_history, 5)
    }
  end

  defp update_trend_analyzer(nil, values) do
    %{
      recent_values: values,
      average_trend: 0.0,
      trend_history: [calculate_trend(values)]
    }
  end

  defp update_trend_analyzer(analyzer, new_values) do
    current_trend = calculate_trend(new_values)
    updated_trend_history = [current_trend | analyzer.trend_history] |> Enum.take(10)
    updated_recent_values = (analyzer.recent_values ++ new_values) |> Enum.take(-50)

    average_trend = Enum.sum(updated_trend_history) / length(updated_trend_history)

    %{
      recent_values: updated_recent_values,
      average_trend: average_trend,
      trend_history: updated_trend_history
    }
  end

  defp calculate_z_score(value, mean, std_dev) when std_dev > 0 do
    (value - mean) / std_dev
  end

  defp calculate_z_score(_, _, _), do: 0.0

  defp calculate_severity(z_score) do
    # Convert z-score to severity (0.0 to 1.0)
    normalized = abs(z_score) / 5.0  # Normalize by 5 standard deviations
    min(normalized, 1.0)
  end

  defp calculate_variance(values) when length(values) > 1 do
    mean = Enum.sum(values) / length(values)
    calculate_variance_from_mean(values, mean)
  end

  defp calculate_variance([_]), do: 0.0
  defp calculate_variance([]), do: 0.0

  defp calculate_variance_from_mean(values, mean) when length(values) > 1 do
    sum_squared_diffs = Enum.sum(Enum.map(values, fn x -> :math.pow(x - mean, 2) end))
    sum_squared_diffs / (length(values) - 1)
  end

  defp calculate_variance_from_mean(_, _), do: 0.0

  defp calculate_trend(values) when length(values) >= 2 do
    # Simple linear trend calculation
    indexed_values = Enum.with_index(values, 1)
    n = length(values)

    sum_x = Enum.sum(1..n)
    sum_y = Enum.sum(values)
    sum_xy = Enum.sum(Enum.map(indexed_values, fn {value, index} -> value * index end))
    sum_x2 = Enum.sum(Enum.map(1..n, fn x -> x * x end))

    # Linear regression slope
    numerator = n * sum_xy - sum_x * sum_y
    denominator = n * sum_x2 - sum_x * sum_x

    if denominator != 0 do
      numerator / denominator
    else
      0.0
    end
  end

  defp calculate_trend(_), do: 0.0
end