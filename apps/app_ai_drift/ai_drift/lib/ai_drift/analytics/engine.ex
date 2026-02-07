defmodule AppAiDrift.Analytics.Engine do
  @moduledoc """
  Analytics engine for trend and distribution analysis
  """

  alias AppAiDrift.Storage.EventStore

  @doc """
  Calculate trend data for a metric over time
  """
  @spec calculate_trends(map()) :: {:ok, map()} | {:error, term()}
  def calculate_trends(
        %{
          "system_id" => system_id,
          "tenant_id" => tenant_id,
          "metric" => metric
        } = params
      ) do
    with {:ok, start_date} <- parse_date(params["start_date"], days_ago: 30),
         {:ok, end_date} <- parse_date(params["end_date"], days_ago: 0),
         {:ok, events} <- get_events_in_range(system_id, tenant_id, start_date, end_date),
         {:ok, data_points} <- extract_metric_values(events, metric),
         {:ok, trend_analysis} <- analyze_trend(data_points) do
      {:ok,
       %{
         system_id: system_id,
         tenant_id: tenant_id,
         metric: metric,
         data_points: format_data_points(data_points),
         trend: determine_trend(trend_analysis),
         statistics: trend_analysis,
         period: %{
           start: DateTime.to_iso8601(start_date),
           end: DateTime.to_iso8601(end_date)
         }
       }}
    end
  end

  @doc """
  Calculate distribution data for a metric
  """
  @spec calculate_distribution(map()) :: {:ok, map()} | {:error, term()}
  def calculate_distribution(%{
        "system_id" => system_id,
        "tenant_id" => tenant_id,
        "metric" => metric
      }) do
    # Get last 30 days of data by default
    end_date = DateTime.utc_now()
    start_date = DateTime.add(end_date, -30, :day)

    with {:ok, events} <- get_events_in_range(system_id, tenant_id, start_date, end_date),
         {:ok, values} <- extract_metric_values(events, metric, values_only: true),
         {:ok, distribution} <- analyze_distribution(values) do
      {:ok,
       %{
         system_id: system_id,
         tenant_id: tenant_id,
         metric: metric,
         histogram: distribution.histogram,
         percentiles: distribution.percentiles,
         statistics: %{
           mean: distribution.mean,
           median: distribution.median,
           std: distribution.std,
           skewness: distribution.skewness,
           kurtosis: distribution.kurtosis,
           min: distribution.min,
           max: distribution.max,
           count: distribution.count
         }
       }}
    end
  end

  # Private functions

  defp parse_date(nil, days_ago: days) do
    {:ok, DateTime.add(DateTime.utc_now(), -days, :day)}
  end

  defp parse_date(date_string, _opts) when is_binary(date_string) do
    case DateTime.from_iso8601(date_string) do
      {:ok, datetime, _offset} -> {:ok, datetime}
      {:error, _} -> {:error, :invalid_date_format}
    end
  end

  defp get_events_in_range(system_id, tenant_id, start_date, end_date) do
    # Use the existing EventStore API which filters by tenant_id
    # We'll need to further filter by system_id in memory
    case EventStore.get_events(tenant_id, start_date, end_date) do
      {:ok, events} ->
        # Filter by system_id
        filtered = Enum.filter(events, &(&1.system_id == system_id))
        {:ok, filtered}

      error ->
        error
    end
  end

  defp extract_metric_values([], _metric), do: {:ok, []}

  defp extract_metric_values(events, metric, opts \\ []) do
    values_only = Keyword.get(opts, :values_only, false)

    data_points =
      events
      |> Enum.map(fn event ->
        case extract_metric_from_event(event, metric) do
          {:ok, value} ->
            if values_only do
              value
            else
              %{
                timestamp: event.timestamp,
                value: value,
                event_id: event.id
              }
            end

          _ ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    {:ok, data_points}
  end

  defp extract_metric_from_event(event, metric) do
    # Extract directly from payload since that's where our test data is
    extract_from_data(event.payload, metric)
  end

  defp extract_from_data(data, metric) do
    case get_in(data, String.split(metric, ".")) do
      nil -> {:error, :metric_not_found}
      value when is_number(value) -> {:ok, value}
      value -> parse_number(value)
    end
  end

  defp parse_number(value) when is_binary(value) do
    case Float.parse(value) do
      {num, _} -> {:ok, num}
      :error -> {:error, :non_numeric_value}
    end
  end

  defp parse_number(_), do: {:error, :non_numeric_value}

  defp analyze_trend([]), do: {:ok, %{mean: 0.0, std: 0.0, slope: 0.0}}

  defp analyze_trend(data_points) when is_list(data_points) do
    values =
      if is_map(List.first(data_points)) do
        Enum.map(data_points, & &1.value)
      else
        data_points
      end

    if Enum.empty?(values) do
      {:ok, %{mean: 0.0, std: 0.0, slope: 0.0}}
    else
      mean = Enum.sum(values) / length(values)
      variance = Enum.map(values, fn v -> :math.pow(v - mean, 2) end) |> Enum.sum()
      std = :math.sqrt(variance / length(values))

      # Calculate linear regression slope
      slope = calculate_slope(values)

      {:ok, %{mean: mean, std: std, slope: slope}}
    end
  end

  defp calculate_slope(values) when length(values) < 2, do: 0.0

  defp calculate_slope(values) do
    n = length(values)
    x = Enum.to_list(1..n)
    y = values

    x_mean = Enum.sum(x) / n
    y_mean = Enum.sum(y) / n

    numerator =
      Enum.zip(x, y)
      |> Enum.map(fn {xi, yi} -> (xi - x_mean) * (yi - y_mean) end)
      |> Enum.sum()

    denominator =
      x
      |> Enum.map(fn xi -> :math.pow(xi - x_mean, 2) end)
      |> Enum.sum()

    if denominator == 0, do: 0.0, else: numerator / denominator
  end

  defp determine_trend(%{slope: slope}) do
    cond do
      slope > 0.1 -> "increasing"
      slope < -0.1 -> "decreasing"
      true -> "stable"
    end
  end

  defp format_data_points(data_points) when is_list(data_points) do
    if is_map(List.first(data_points)) do
      Enum.map(data_points, fn dp ->
        %{
          timestamp: DateTime.to_iso8601(dp.timestamp),
          value: dp.value
        }
      end)
    else
      # Just values, create indexed points
      data_points
      |> Enum.with_index()
      |> Enum.map(fn {value, idx} ->
        %{
          index: idx,
          value: value
        }
      end)
    end
  end

  defp analyze_distribution([]) do
    # Return valid structure with zero/default values for empty data
    {:ok,
     %{
       mean: 0.0,
       median: 0.0,
       std: 0.0,
       skewness: 0.0,
       kurtosis: 0.0,
       min: 0.0,
       max: 0.0,
       count: 0,
       histogram: [],
       percentiles: %{
         "p25" => 0.0,
         "p50" => 0.0,
         "p75" => 0.0,
         "p90" => 0.0,
         "p95" => 0.0,
         "p99" => 0.0
       }
     }}
  end

  defp analyze_distribution(values) when is_list(values) do
    sorted = Enum.sort(values)
    n = length(sorted)

    mean = Enum.sum(sorted) / n
    median = calculate_median(sorted)
    variance = Enum.map(sorted, fn v -> :math.pow(v - mean, 2) end) |> Enum.sum()
    std = :math.sqrt(variance / n)

    # Calculate skewness and kurtosis
    {skewness, kurtosis} = calculate_moments(sorted, mean, std)

    # Calculate histogram
    histogram = calculate_histogram(sorted, 10)

    # Calculate percentiles
    percentiles = %{
      "p25" => calculate_percentile(sorted, 0.25),
      "p50" => median,
      "p75" => calculate_percentile(sorted, 0.75),
      "p90" => calculate_percentile(sorted, 0.90),
      "p95" => calculate_percentile(sorted, 0.95),
      "p99" => calculate_percentile(sorted, 0.99)
    }

    {:ok,
     %{
       mean: mean,
       median: median,
       std: std,
       skewness: skewness,
       kurtosis: kurtosis,
       min: List.first(sorted) * 1.0,
       max: List.last(sorted) * 1.0,
       count: n,
       histogram: histogram,
       percentiles: percentiles
     }}
  end

  defp calculate_median(sorted) do
    n = length(sorted)
    mid = div(n, 2)

    if rem(n, 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2
    else
      Enum.at(sorted, mid)
    end
  end

  defp calculate_percentile(sorted, p) do
    n = length(sorted)
    idx = round(p * (n - 1))
    Enum.at(sorted, idx)
  end

  defp calculate_moments(_values, _mean, std) when std == 0 do
    {0.0, 0.0}
  end

  defp calculate_moments(values, mean, std) do
    n = length(values)

    m3 =
      values
      |> Enum.map(fn v -> :math.pow((v - mean) / std, 3) end)
      |> Enum.sum()

    m4 =
      values
      |> Enum.map(fn v -> :math.pow((v - mean) / std, 4) end)
      |> Enum.sum()

    skewness = m3 / n
    kurtosis = m4 / n - 3

    {skewness, kurtosis}
  end

  defp calculate_histogram(values, num_bins) do
    min = List.first(values)
    max = List.last(values)

    if min == max do
      # All values are the same
      [%{bin_start: min, bin_end: max, count: length(values)}]
    else
      bin_width = (max - min) / num_bins

      bins =
        for i <- 0..(num_bins - 1) do
          bin_start = min + i * bin_width
          bin_end = min + (i + 1) * bin_width

          count =
            values
            |> Enum.count(fn v ->
              if i == num_bins - 1 do
                v >= bin_start and v <= bin_end
              else
                v >= bin_start and v < bin_end
              end
            end)

          %{
            bin_start: bin_start,
            bin_end: bin_end,
            count: count
          }
        end

      bins
    end
  end
end
