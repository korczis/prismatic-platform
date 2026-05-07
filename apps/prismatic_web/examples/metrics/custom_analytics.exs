# Custom Analytics Implementation Example
#
# This example demonstrates how to build a custom analytics system
# on top of the Prismatic Metrics infrastructure, including:
# - Custom metric types (histograms, rates, counters)
# - Seasonal pattern detection
# - Forecasting
# - Custom dashboards
#
# Run with: mix run apps/prismatic_web/examples/metrics/custom_analytics.exs

defmodule CustomAnalytics do
  @moduledoc """
  Example: Building a custom analytics system using Prismatic Metrics.

  Demonstrates:
  1. Custom metric types (histograms, rates, rolling counters)
  2. Seasonal pattern analysis
  3. Simple forecasting
  4. Analytics dashboards
  """

  alias PrismaticWeb.Metrics.HistoryManager

  # ===========================================================================
  # Custom Metric Types
  # ===========================================================================

  defmodule CustomTypes do
    @moduledoc """
    Extended metric types beyond simple gauges.
    """

    alias PrismaticWeb.Metrics.HistoryManager

    # -------------------------------------------------------------------------
    # Histogram: Track value distributions
    # -------------------------------------------------------------------------

    @default_latency_buckets [10, 25, 50, 100, 250, 500, 1000, 2500, 5000]

    @doc """
    Record a value into a histogram with automatic bucket assignment.

    ## Example

        CustomTypes.histogram(:response_time, 150)
        # Records 150ms in the 250ms bucket

    """
    def histogram(name, value, opts \\ []) do
      buckets = Keyword.get(opts, :buckets, @default_latency_buckets)
      context = Keyword.get(opts, :context, %{})

      bucket = Enum.find(buckets, :infinity, &(value <= &1))

      HistoryManager.record_metric(name, value, Map.merge(context, %{
        type: :histogram,
        bucket: bucket,
        buckets: buckets
      }))
    end

    @doc """
    Get histogram distribution from recorded data.
    """
    def get_histogram_distribution(name, opts \\ []) do
      limit = Keyword.get(opts, :limit, 10_000)

      case HistoryManager.get_recent_history(name, limit: limit) do
        {:ok, history} ->
          # Filter to only histogram entries
          histogram_entries = Enum.filter(history, &(&1.context[:type] == :histogram))

          if histogram_entries == [] do
            {:error, :no_histogram_data}
          else
            # Get bucket configuration from first entry
            buckets = hd(histogram_entries).context[:buckets] || @default_latency_buckets

            # Count entries per bucket
            distribution = histogram_entries
            |> Enum.group_by(& &1.context[:bucket])
            |> Enum.map(fn {bucket, entries} ->
              count = length(entries)
              values = Enum.map(entries, & &1.value)
              {bucket, %{
                count: count,
                avg: if(count > 0, do: Enum.sum(values) / count, else: 0),
                min: Enum.min(values, fn -> 0 end),
                max: Enum.max(values, fn -> 0 end)
              }}
            end)
            |> Enum.sort_by(fn {bucket, _} ->
              if bucket == :infinity, do: Float.max_finite(), else: bucket
            end)

            total = length(histogram_entries)
            percentiles = calculate_percentiles(histogram_entries, [50, 90, 95, 99])

            {:ok, %{
              distribution: distribution,
              total_count: total,
              percentiles: percentiles,
              buckets: buckets
            }}
          end

        error -> error
      end
    end

    defp calculate_percentiles(entries, percentiles) do
      sorted = entries |> Enum.map(& &1.value) |> Enum.sort()
      count = length(sorted)

      if count == 0 do
        Enum.map(percentiles, &{:"p#{&1}", 0}) |> Enum.into(%{})
      else
        Enum.map(percentiles, fn p ->
          index = trunc(count * p / 100)
          {:"p#{p}", Enum.at(sorted, min(index, count - 1))}
        end)
        |> Enum.into(%{})
      end
    end

    # -------------------------------------------------------------------------
    # Rate: Track events per time unit
    # -------------------------------------------------------------------------

    @doc """
    Record an event for rate tracking.
    """
    def rate_event(name, context \\ %{}) do
      HistoryManager.record_metric(name, 1, Map.merge(context, %{
        type: :rate_event,
        recorded_at: DateTime.utc_now()
      }))
    end

    @doc """
    Calculate rate (events per second) over a time window.
    """
    def get_rate(name, window_seconds \\ 60) do
      since = DateTime.add(DateTime.utc_now(), -window_seconds)

      case HistoryManager.get_recent_history(name, limit: 10_000) do
        {:ok, history} ->
          recent = Enum.filter(history, fn entry ->
            DateTime.compare(entry.timestamp, since) in [:gt, :eq]
          end)

          count = length(recent)
          rate = count / window_seconds

          {:ok, %{
            count: count,
            rate_per_second: Float.round(rate, 3),
            rate_per_minute: Float.round(rate * 60, 2),
            window_seconds: window_seconds
          }}

        error -> error
      end
    end

    # -------------------------------------------------------------------------
    # Rolling Counter: Track cumulative values with deltas
    # -------------------------------------------------------------------------

    @doc """
    Record a counter value and automatically calculate delta from previous.
    """
    def counter(name, absolute_value, context \\ %{}) do
      delta = case HistoryManager.get_recent_history(name, limit: 1) do
        {:ok, [%{value: prev} | _]} -> absolute_value - prev
        _ -> absolute_value
      end

      HistoryManager.record_metric(name, absolute_value, Map.merge(context, %{
        type: :counter,
        delta: delta
      }))
    end

    @doc """
    Get counter statistics including growth rate.
    """
    def get_counter_stats(name, window_seconds \\ 3600) do
      since = DateTime.add(DateTime.utc_now(), -window_seconds)

      case HistoryManager.get_recent_history(name, limit: 1000) do
        {:ok, history} ->
          recent = Enum.filter(history, fn entry ->
            DateTime.compare(entry.timestamp, since) in [:gt, :eq]
          end)

          if length(recent) >= 2 do
            deltas = recent
            |> Enum.map(& &1.context[:delta])
            |> Enum.filter(&is_number/1)

            first_value = List.last(recent).value
            last_value = hd(recent).value

            {:ok, %{
              current_value: last_value,
              total_delta: last_value - first_value,
              delta_rate_per_second: Enum.sum(deltas) / window_seconds,
              sample_count: length(recent)
            }}
          else
            {:error, :insufficient_data}
          end

        error -> error
      end
    end
  end

  # ===========================================================================
  # Seasonal Pattern Analysis
  # ===========================================================================

  defmodule SeasonalAnalyzer do
    @moduledoc """
    Detect hourly, daily, and weekly patterns in metrics.
    """

    alias PrismaticWeb.Metrics.HistoryManager

    @doc """
    Analyze metric for seasonal patterns.
    """
    def analyze(metric_name, opts \\ []) do
      window_hours = Keyword.get(opts, :window_hours, 168)  # 1 week default
      since = DateTime.add(DateTime.utc_now(), -window_hours * 3600)

      case HistoryManager.get_recent_history(metric_name, limit: 50_000) do
        {:ok, history} ->
          filtered = Enum.filter(history, fn entry ->
            DateTime.compare(entry.timestamp, since) in [:gt, :eq]
          end)

          if length(filtered) < 24 do
            {:error, :insufficient_data}
          else
            hourly = analyze_hourly(filtered)
            daily = analyze_daily(filtered)
            weekly = analyze_weekly(filtered)
            strongest = determine_strongest_pattern(hourly, daily)

            {:ok, %{
              hourly: hourly,
              daily: daily,
              weekly: weekly,
              strongest_pattern: strongest,
              data_points: length(filtered),
              window_hours: window_hours
            }}
          end

        error -> error
      end
    end

    defp analyze_hourly(history) do
      by_hour = Enum.group_by(history, &(&1.timestamp.hour))

      0..23
      |> Enum.map(fn hour ->
        entries = Map.get(by_hour, hour, [])
        values = Enum.map(entries, & &1.value)
        {hour, calculate_stats(values)}
      end)
      |> Enum.into(%{})
    end

    defp analyze_daily(history) do
      by_day = Enum.group_by(history, fn entry ->
        Date.day_of_week(DateTime.to_date(entry.timestamp))
      end)

      1..7
      |> Enum.map(fn day ->
        entries = Map.get(by_day, day, [])
        values = Enum.map(entries, & &1.value)
        day_name = day_name(day)
        {day_name, calculate_stats(values)}
      end)
      |> Enum.into(%{})
    end

    defp analyze_weekly(history) do
      now = DateTime.utc_now()

      this_week = Enum.filter(history, fn entry ->
        DateTime.diff(entry.timestamp, now) > -7 * 24 * 3600
      end)

      last_week = Enum.filter(history, fn entry ->
        diff = DateTime.diff(entry.timestamp, now)
        diff <= -7 * 24 * 3600 and diff > -14 * 24 * 3600
      end)

      this_week_avg = avg(Enum.map(this_week, & &1.value))
      last_week_avg = avg(Enum.map(last_week, & &1.value))

      wow_change = if last_week_avg > 0 do
        (this_week_avg - last_week_avg) / last_week_avg * 100
      else
        0.0
      end

      %{
        this_week_avg: Float.round(this_week_avg, 2),
        last_week_avg: Float.round(last_week_avg, 2),
        week_over_week_change_percent: Float.round(wow_change, 1)
      }
    end

    defp calculate_stats([]), do: %{count: 0, avg: 0, min: 0, max: 0}
    defp calculate_stats(values) do
      %{
        count: length(values),
        avg: Float.round(avg(values), 2),
        min: Enum.min(values),
        max: Enum.max(values)
      }
    end

    defp avg([]), do: 0.0
    defp avg(values), do: Enum.sum(values) / length(values)

    defp day_name(1), do: :monday
    defp day_name(2), do: :tuesday
    defp day_name(3), do: :wednesday
    defp day_name(4), do: :thursday
    defp day_name(5), do: :friday
    defp day_name(6), do: :saturday
    defp day_name(7), do: :sunday

    defp determine_strongest_pattern(hourly, daily) do
      hourly_variance = variance(Map.values(hourly) |> Enum.map(& &1[:avg] || 0))
      daily_variance = variance(Map.values(daily) |> Enum.map(& &1[:avg] || 0))

      cond do
        hourly_variance > daily_variance * 1.5 -> :hourly
        daily_variance > hourly_variance * 1.5 -> :daily
        true -> :none
      end
    end

    defp variance([]), do: 0.0
    defp variance(values) do
      mean = avg(values)
      values
      |> Enum.map(&:math.pow(&1 - mean, 2))
      |> avg()
    end
  end

  # ===========================================================================
  # Simple Forecasting
  # ===========================================================================

  defmodule Forecaster do
    @moduledoc """
    Simple time-series forecasting using exponential smoothing.
    """

    alias PrismaticWeb.Metrics.HistoryManager

    @doc """
    Generate forecast for future values.
    """
    def forecast(metric_name, opts \\ []) do
      horizon = Keyword.get(opts, :horizon, 10)
      alpha = Keyword.get(opts, :alpha, 0.3)  # Smoothing factor
      history_limit = Keyword.get(opts, :history_limit, 100)

      case HistoryManager.get_recent_history(metric_name, limit: history_limit) do
        {:ok, history} when length(history) >= 5 ->
          # Get values in chronological order (oldest first)
          values = history |> Enum.map(& &1.value) |> Enum.reverse()

          # Simple exponential smoothing
          smoothed = exponential_smoothing(values, alpha)

          # Generate forecast
          last_smoothed = List.last(smoothed)
          forecast_values = for _ <- 1..horizon, do: last_smoothed

          # Calculate confidence intervals (simplified)
          std_dev = standard_deviation(values)
          confidence_band = 1.96 * std_dev  # 95% CI approximation

          {:ok, %{
            forecast: forecast_values,
            smoothed_history: smoothed,
            confidence_lower: Enum.map(forecast_values, &(&1 - confidence_band)),
            confidence_upper: Enum.map(forecast_values, &(&1 + confidence_band)),
            method: :exponential_smoothing,
            alpha: alpha,
            horizon: horizon,
            historical_points: length(values)
          }}

        {:ok, _} ->
          {:error, :insufficient_data}

        error -> error
      end
    end

    defp exponential_smoothing(values, alpha) do
      initial = hd(values)

      values
      |> Enum.reduce({initial, [initial]}, fn value, {prev_smoothed, acc} ->
        smoothed = alpha * value + (1 - alpha) * prev_smoothed
        {smoothed, [smoothed | acc]}
      end)
      |> elem(1)
      |> Enum.reverse()
    end

    defp standard_deviation(values) when length(values) < 2, do: 0.0
    defp standard_deviation(values) do
      mean = Enum.sum(values) / length(values)
      variance = values
      |> Enum.map(&:math.pow(&1 - mean, 2))
      |> Enum.sum()
      |> Kernel./(length(values) - 1)
      :math.sqrt(variance)
    end
  end

  # ===========================================================================
  # Analytics Dashboard
  # ===========================================================================

  defmodule Dashboard do
    @moduledoc """
    Comprehensive analytics dashboard data provider.
    """

    alias CustomAnalytics.{CustomTypes, Forecaster, SeasonalAnalyzer}
    alias PrismaticWeb.Metrics.HistoryManager

    def get_comprehensive_analytics(metric_name) do
      with {:ok, summary} <- HistoryManager.get_all_metrics_summary(),
           {:ok, analysis} <- HistoryManager.analyze_trends(metric_name),
           {:ok, histogram} <- CustomTypes.get_histogram_distribution(metric_name),
           {:ok, seasonal} <- SeasonalAnalyzer.analyze(metric_name),
           {:ok, forecast} <- Forecaster.forecast(metric_name) do

        {:ok, %{
          # Basic stats
          summary: Map.get(summary, metric_name, %{}),

          # Trend analysis from HistoryManager
          trend: analysis.trend,
          anomalies: analysis.anomalies,
          nabla: analysis.nabla_analysis,

          # Histogram distribution
          histogram: histogram,

          # Seasonal patterns
          seasonal: %{
            hourly_peak: find_peak(seasonal.hourly),
            daily_peak: find_peak(seasonal.daily),
            wow_change: seasonal.weekly.week_over_week_change_percent,
            strongest_pattern: seasonal.strongest_pattern
          },

          # Forecast
          forecast: %{
            next_values: Enum.take(forecast.forecast, 5),
            trend_direction: forecast_direction(forecast.forecast)
          },

          # Insights
          insights: generate_insights(analysis, seasonal, forecast)
        }}
      else
        {:error, reason} -> {:error, reason}
      end
    end

    defp find_peak(pattern_map) when is_map(pattern_map) do
      pattern_map
      |> Enum.max_by(fn {_, stats} -> stats[:avg] || 0 end, fn -> {:unknown, %{}} end)
      |> elem(0)
    end

    defp forecast_direction(values) when length(values) >= 2 do
      [first | rest] = values
      last = List.last(rest)
      cond do
        last > first * 1.05 -> :increasing
        last < first * 0.95 -> :decreasing
        true -> :stable
      end
    end
    defp forecast_direction(_), do: :unknown

    defp generate_insights(analysis, seasonal, forecast) do
      insights = []

      # Trend insight
      insights = case analysis.trend.direction do
        :increasing when analysis.trend.slope > 0.1 ->
          ["Metric is increasing rapidly - consider investigation" | insights]
        :decreasing when analysis.trend.slope < -0.1 ->
          ["Metric is decreasing - may indicate improvement" | insights]
        _ ->
          insights
      end

      # Uncertainty insight
      insights = if analysis.nabla_analysis.uncertainty > 0.3 do
        ["High uncertainty (#{Float.round(analysis.nabla_analysis.uncertainty * 100, 1)}%) - interpret with caution" | insights]
      else
        insights
      end

      # Seasonal insight
      insights = case seasonal.strongest_pattern do
        :hourly ->
          peak = find_peak(seasonal.hourly)
          ["Strong hourly pattern detected - peak at hour #{peak}" | insights]
        :daily ->
          peak = find_peak(seasonal.daily)
          ["Strong daily pattern detected - peak on #{peak}" | insights]
        _ ->
          insights
      end

      # WoW change insight
      wow = seasonal.weekly.week_over_week_change_percent
      insights = cond do
        wow > 20 -> ["Week-over-week increase of #{wow}% - significant growth" | insights]
        wow < -20 -> ["Week-over-week decrease of #{abs(wow)}% - investigate cause" | insights]
        true -> insights
      end

      # Forecast insight
      insights = case forecast_direction(forecast.forecast) do
        :increasing -> ["Forecast indicates continued increase" | insights]
        :decreasing -> ["Forecast indicates decline ahead" | insights]
        _ -> insights
      end

      Enum.reverse(insights)
    end
  end

  # ===========================================================================
  # Demo
  # ===========================================================================

  def run_demo do
    IO.puts("""

    ================================================================================
    Custom Analytics Demo
    ================================================================================

    This demo shows custom analytics features:
    1. Histogram metrics with percentiles
    2. Rate tracking
    3. Counter metrics with delta
    4. Seasonal pattern detection
    5. Simple forecasting
    6. Comprehensive dashboard

    """)

    # Ensure HistoryManager is running
    case Process.whereis(HistoryManager) do
      nil ->
        IO.puts("Starting HistoryManager...")
        {:ok, _} = HistoryManager.start_link([])
      _ ->
        IO.puts("HistoryManager already running.")
    end

    # Clear existing data for clean demo
    if :ets.whereis(:metrics_history) != :undefined do
      :ets.delete_all_objects(:metrics_history)
    end

    IO.puts("\n1. Recording histogram data (simulated latencies)...")
    Enum.each(1..200, fn i ->
      # Simulate bimodal latency distribution
      latency = if rem(i, 5) == 0 do
        500 + :rand.uniform(500)  # Slow requests
      else
        50 + :rand.uniform(100)   # Fast requests
      end
      CustomTypes.histogram(:response_time, latency)
      Process.sleep(5)
    end)
    IO.puts("   Recorded 200 histogram entries")

    IO.puts("\n2. Recording rate events...")
    Enum.each(1..100, fn _ ->
      CustomTypes.rate_event(:api_calls)
      Process.sleep(5)
    end)
    IO.puts("   Recorded 100 rate events")

    IO.puts("\n3. Recording counter data...")
    Enum.each(1..50, fn i ->
      CustomTypes.counter(:total_orders, i * 10)
      Process.sleep(10)
    end)
    IO.puts("   Recorded 50 counter entries")

    # Display histogram
    IO.puts("\n4. Histogram Distribution:")
    case CustomTypes.get_histogram_distribution(:response_time) do
      {:ok, dist} ->
        IO.puts("   Total samples: #{dist.total_count}")
        IO.puts("   Percentiles: #{inspect(dist.percentiles)}")
        IO.puts("   Distribution:")
        Enum.each(dist.distribution, fn {bucket, stats} ->
          bar_len = div(stats.count, 5)
          bar = String.duplicate("=", bar_len)
          IO.puts("     <=#{bucket}ms: #{bar} (#{stats.count})")
        end)
      {:error, reason} ->
        IO.puts("   Error: #{reason}")
    end

    # Display rate
    IO.puts("\n5. Rate Calculation:")
    case CustomTypes.get_rate(:api_calls, 10) do
      {:ok, rate} ->
        IO.puts("   Count (last 10s): #{rate.count}")
        IO.puts("   Rate: #{rate.rate_per_second}/sec (#{rate.rate_per_minute}/min)")
      {:error, reason} ->
        IO.puts("   Error: #{reason}")
    end

    # Display counter stats
    IO.puts("\n6. Counter Statistics:")
    case CustomTypes.get_counter_stats(:total_orders, 60) do
      {:ok, stats} ->
        IO.puts("   Current value: #{stats.current_value}")
        IO.puts("   Total delta: #{stats.total_delta}")
        IO.puts("   Delta rate: #{Float.round(stats.delta_rate_per_second, 2)}/sec")
      {:error, reason} ->
        IO.puts("   Error: #{reason}")
    end

    # Add more data with hourly variation for seasonal analysis
    IO.puts("\n7. Adding data with simulated time variation for seasonal analysis...")
    now = DateTime.utc_now()
    Enum.each(1..500, fn i ->
      # Simulate hourly pattern
      hour = rem(i, 24)
      hour_multiplier = :math.sin(hour / 24 * :math.pi() * 2) * 0.5 + 1  # Varies 0.5 to 1.5

      # Simulate daily pattern
      day = rem(div(i, 24), 7) + 1
      day_multiplier = if day in [6, 7], do: 0.5, else: 1.0  # Weekend dip

      base_value = 100
      value = base_value * hour_multiplier * day_multiplier + :rand.uniform(20)

      ts = DateTime.add(now, -i * 300)  # Every 5 minutes going back
      :ets.insert(:metrics_history, {
        {:seasonal_metric, ts},
        %{timestamp: ts, value: value, context: %{type: :histogram, bucket: 250, buckets: [100, 250, 500]}}
      })
    end)
    IO.puts("   Added 500 time-varied data points")

    # Seasonal analysis
    IO.puts("\n8. Seasonal Pattern Analysis:")
    case SeasonalAnalyzer.analyze(:seasonal_metric, window_hours: 168) do
      {:ok, seasonal} ->
        IO.puts("   Strongest pattern: #{seasonal.strongest_pattern}")
        IO.puts("   Week-over-week change: #{seasonal.weekly.week_over_week_change_percent}%")
        IO.puts("   Peak hour: #{find_peak_hour(seasonal.hourly)}")
        IO.puts("   Peak day: #{find_peak_day(seasonal.daily)}")
      {:error, reason} ->
        IO.puts("   Error: #{reason}")
    end

    # Forecasting
    IO.puts("\n9. Forecasting:")
    case Forecaster.forecast(:seasonal_metric, horizon: 5) do
      {:ok, forecast} ->
        IO.puts("   Method: #{forecast.method}")
        IO.puts("   Next 5 values: #{inspect(Enum.map(forecast.forecast, &Float.round(&1, 1)))}")
        IO.puts("   95% CI: #{inspect(Enum.map(Enum.zip(forecast.confidence_lower, forecast.confidence_upper), fn {l, u} -> {Float.round(l, 1), Float.round(u, 1)} end))}")
      {:error, reason} ->
        IO.puts("   Error: #{reason}")
    end

    # Comprehensive dashboard
    IO.puts("\n10. Comprehensive Dashboard:")
    case Dashboard.get_comprehensive_analytics(:seasonal_metric) do
      {:ok, analytics} ->
        IO.puts("   Trend: #{analytics.trend.direction} (confidence: #{Float.round(analytics.trend.confidence * 100, 1)}%)")
        IO.puts("   Uncertainty: #{Float.round(analytics.nabla.uncertainty * 100, 1)}%")
        IO.puts("   Strongest seasonal pattern: #{analytics.seasonal.strongest_pattern}")
        IO.puts("   WoW change: #{analytics.seasonal.wow_change}%")
        IO.puts("   Forecast direction: #{analytics.forecast.trend_direction}")
        IO.puts("   Insights:")
        Enum.each(analytics.insights, fn insight ->
          IO.puts("     - #{insight}")
        end)
      {:error, reason} ->
        IO.puts("   Error: #{reason}")
    end

    IO.puts("""

    ================================================================================
    Demo Complete!

    This demonstrates how to build sophisticated analytics on top of
    Prismatic Metrics. The key patterns shown:

    1. Custom metric types wrap HistoryManager with domain-specific logic
    2. Analyzers process historical data for patterns
    3. Forecasters use statistical methods for predictions
    4. Dashboards combine multiple data sources

    All of these can be used in your application to provide insights
    beyond simple metric recording.
    ================================================================================
    """)
  end

  defp find_peak_hour(hourly) do
    hourly
    |> Enum.max_by(fn {_, stats} -> stats[:avg] || 0 end, fn -> {0, %{}} end)
    |> elem(0)
  end

  defp find_peak_day(daily) do
    daily
    |> Enum.max_by(fn {_, stats} -> stats[:avg] || 0 end, fn -> {:unknown, %{}} end)
    |> elem(0)
  end
end

# Run the demo
CustomAnalytics.run_demo()
