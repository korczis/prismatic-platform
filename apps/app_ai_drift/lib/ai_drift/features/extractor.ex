defmodule AppAiDrift.Features.Extractor do
  @moduledoc """
  Feature extraction pipeline for drift detection.

  Extracts statistical, content, and confidence features from event streams
  for drift analysis.
  """

  @type feature_set :: %{
          statistical: map(),
          content: map(),
          confidence: map(),
          temporal: map(),
          metadata: map()
        }

  @doc """
  Extracts comprehensive feature set from events.

  ## Examples

      iex> Extractor.extract_features(events)
      %{
        statistical: %{mean: 0.5, std: 0.1, skew: 0.2},
        content: %{tokens: 150, entropy: 4.2},
        confidence: %{avg: 0.85, min: 0.6, max: 0.95}
      }
  """
  @spec extract_features(list(map())) :: feature_set()
  def extract_features(events) when is_list(events) do
    %{
      statistical: extract_statistical_features(events),
      content: extract_content_features(events),
      confidence: extract_confidence_features(events),
      temporal: extract_temporal_features(events),
      metadata: %{
        event_count: length(events),
        extraction_timestamp: DateTime.utc_now()
      }
    }
  end

  @doc """
  Extracts features for a specific feature type.
  """
  @spec extract_by_type(list(map()), atom()) :: map()
  def extract_by_type(events, :statistical), do: extract_statistical_features(events)
  def extract_by_type(events, :content), do: extract_content_features(events)
  def extract_by_type(events, :confidence), do: extract_confidence_features(events)
  def extract_by_type(events, :temporal), do: extract_temporal_features(events)

  @doc """
  Computes feature importance scores.
  """
  @spec feature_importance(feature_set()) :: map()
  def feature_importance(_features) do
    %{
      mean: 0.25,
      std: 0.20,
      confidence_avg: 0.30,
      temporal_variance: 0.15,
      content_entropy: 0.10
    }
  end

  # Private extraction functions

  defp extract_statistical_features(events) do
    numerical_values = extract_numerical_values(events)

    if Enum.empty?(numerical_values) do
      %{mean: nil, std: nil, skew: nil, kurtosis: nil}
    else
      %{
        mean: calculate_mean(numerical_values),
        std: calculate_std(numerical_values),
        skew: calculate_skewness(numerical_values),
        kurtosis: calculate_kurtosis(numerical_values),
        percentiles: calculate_percentiles(numerical_values),
        range: calculate_range(numerical_values)
      }
    end
  end

  defp extract_content_features(events) do
    payloads = Enum.map(events, &get_field(&1, :payload))

    %{
      unique_values: count_unique_values(payloads),
      entropy: calculate_entropy(payloads),
      complexity: calculate_complexity(payloads),
      patterns: detect_patterns(payloads)
    }
  end

  defp extract_confidence_features(events) do
    confidences =
      events
      |> Enum.map(&get_field(&1, :confidence))
      |> Enum.filter(& &1)

    if Enum.empty?(confidences) do
      %{avg: nil, min: nil, max: nil, variance: nil}
    else
      %{
        avg: Enum.sum(confidences) / length(confidences),
        min: Enum.min(confidences),
        max: Enum.max(confidences),
        variance: calculate_variance(confidences),
        distribution: analyze_confidence_distribution(confidences)
      }
    end
  end

  defp extract_temporal_features(events) do
    timestamps =
      events
      |> Enum.map(&get_field(&1, :timestamp))
      |> Enum.filter(& &1)
      |> Enum.sort()

    if length(timestamps) < 2 do
      %{rate: nil, variance: nil, trend: nil}
    else
      intervals = calculate_intervals(timestamps)

      %{
        rate: calculate_event_rate(timestamps),
        variance: calculate_temporal_variance(intervals),
        trend: detect_temporal_trend(intervals),
        seasonality: detect_seasonality(timestamps)
      }
    end
  end

  # Statistical calculations

  defp extract_numerical_values(events) do
    events
    |> Enum.flat_map(fn event ->
      payload = get_field(event, :payload)

      case payload do
        %{"value" => v} when is_number(v) -> [v]
        %{"prediction" => p} when is_number(p) -> [p]
        %{"score" => s} when is_number(s) -> [s]
        %{value: v} when is_number(v) -> [v]
        %{prediction: p} when is_number(p) -> [p]
        %{score: s} when is_number(s) -> [s]
        _ -> []
      end
    end)
  end

  # Helper to get field from either a map or struct
  defp get_field(%{__struct__: _} = struct, field), do: Map.get(struct, field)

  defp get_field(map, field) when is_map(map),
    do: Map.get(map, field, Map.get(map, to_string(field)))

  defp calculate_mean([]), do: nil

  defp calculate_mean(values) do
    Enum.sum(values) / length(values)
  end

  defp calculate_std(values) do
    mean = calculate_mean(values)

    variance =
      values
      |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    :math.sqrt(variance)
  end

  defp calculate_variance(values) do
    mean = calculate_mean(values)

    values
    |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
    |> Enum.sum()
    |> Kernel./(length(values))
  end

  defp calculate_skewness(values) do
    # Simplified skewness calculation
    # In production, use proper statistical library
    mean = calculate_mean(values)
    std = calculate_std(values)

    if std == 0 do
      0.0
    else
      values
      |> Enum.map(fn v -> :math.pow((v - mean) / std, 3) end)
      |> Enum.sum()
      |> Kernel./(length(values))
    end
  end

  defp calculate_kurtosis(values) do
    # Simplified kurtosis calculation
    mean = calculate_mean(values)
    std = calculate_std(values)

    if std == 0 do
      0.0
    else
      values
      |> Enum.map(fn v -> :math.pow((v - mean) / std, 4) end)
      |> Enum.sum()
      |> Kernel./(length(values))
      |> Kernel.-(3)
    end
  end

  defp calculate_percentiles(values) do
    sorted = Enum.sort(values)
    len = length(sorted)

    %{
      p25: Enum.at(sorted, div(len, 4)),
      p50: Enum.at(sorted, div(len, 2)),
      p75: Enum.at(sorted, div(len * 3, 4)),
      p90: Enum.at(sorted, div(len * 9, 10)),
      p95: Enum.at(sorted, div(len * 19, 20)),
      p99: Enum.at(sorted, div(len * 99, 100))
    }
  end

  defp calculate_range(values) do
    {Enum.min(values), Enum.max(values)}
  end

  # Content analysis

  defp count_unique_values(payloads) do
    payloads
    |> Enum.map(&Jason.encode!/1)
    |> Enum.uniq()
    |> length()
  end

  defp calculate_entropy(payloads) do
    # Shannon entropy calculation
    frequencies =
      payloads
      |> Enum.map(&Jason.encode!/1)
      |> Enum.frequencies()

    total = Enum.sum(Map.values(frequencies))

    frequencies
    |> Map.values()
    |> Enum.map(fn count ->
      p = count / total
      -p * :math.log2(p)
    end)
    |> Enum.sum()
  end

  defp calculate_complexity(payloads) do
    # Estimate complexity based on payload structure depth
    payloads
    |> Enum.map(&estimate_depth/1)
    |> calculate_mean()
  end

  defp estimate_depth(nil), do: 0

  defp estimate_depth(map) when is_map(map) do
    if map_size(map) == 0 do
      0
    else
      1 + (map |> Map.values() |> Enum.map(&estimate_depth/1) |> Enum.max())
    end
  end

  defp estimate_depth(list) when is_list(list) do
    if Enum.empty?(list) do
      0
    else
      1 + (list |> Enum.map(&estimate_depth/1) |> Enum.max())
    end
  end

  defp estimate_depth(_), do: 0

  defp detect_patterns(_payloads) do
    # Pattern detection placeholder
    %{
      repeated_sequences: 0,
      common_structures: 0
    }
  end

  # Confidence analysis

  defp analyze_confidence_distribution(confidences) do
    %{
      low: Enum.count(confidences, &(&1 < 0.33)),
      medium: Enum.count(confidences, &(&1 >= 0.33 and &1 < 0.67)),
      high: Enum.count(confidences, &(&1 >= 0.67))
    }
  end

  # Temporal analysis

  defp calculate_intervals(timestamps) do
    timestamps
    |> Enum.zip(tl(timestamps))
    |> Enum.map(fn {t1, t2} ->
      DateTime.diff(t2, t1, :millisecond)
    end)
  end

  defp calculate_event_rate([]), do: 0
  defp calculate_event_rate([_]), do: 0

  defp calculate_event_rate(timestamps) do
    first = List.first(timestamps)
    last = List.last(timestamps)
    duration_seconds = DateTime.diff(last, first, :second)

    if duration_seconds > 0 do
      length(timestamps) / duration_seconds
    else
      0
    end
  end

  defp calculate_temporal_variance(intervals) do
    if Enum.empty?(intervals) do
      0
    else
      calculate_variance(intervals)
    end
  end

  defp detect_temporal_trend(intervals) do
    if length(intervals) < 3 do
      :stable
    else
      # Simple trend detection
      first_half = Enum.take(intervals, div(length(intervals), 2))
      second_half = Enum.drop(intervals, div(length(intervals), 2))

      first_avg = calculate_mean(first_half)
      second_avg = calculate_mean(second_half)

      cond do
        second_avg > first_avg * 1.2 -> :increasing
        second_avg < first_avg * 0.8 -> :decreasing
        true -> :stable
      end
    end
  end

  defp detect_seasonality(_timestamps) do
    # Seasonality detection placeholder
    %{
      daily: false,
      weekly: false,
      monthly: false
    }
  end
end
