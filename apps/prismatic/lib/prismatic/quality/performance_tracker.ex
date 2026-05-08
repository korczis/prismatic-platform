defmodule Prismatic.Quality.PerformanceTracker do
  @moduledoc """
  Performance trend tracking and analysis for quality scoring integration.

  Tracks benchmark performance over time and calculates quality score
  contributions based on performance thresholds and trends.

  ## Features

  - **Trend Analysis**: Tracks performance over multiple runs
  - **Quality Score Integration**: Contributes to overall quality score
  - **Regression Detection**: Automatic detection of performance degradation
  - **Historical Comparison**: Compare against baseline and historical data
  - **CI/CD Integration**: JSON output for pipeline integration

  ## Quality Score Contribution

  Performance contributes up to 15 points to the overall quality score:
  - 15 points: All benchmarks within target thresholds
  - 10 points: All benchmarks within warning thresholds
  - 5 points: Some benchmarks exceed warning but within critical
  - 0 points: Any benchmark exceeds critical threshold

  ## Usage

      # Load latest benchmark results
      {:ok, results} = PerformanceTracker.load_latest_results()

      # Calculate quality contribution
      score = PerformanceTracker.calculate_quality_contribution(results)

      # Get trend analysis
      {:ok, trends} = PerformanceTracker.analyze_trends(days: 7)

      # Check for regressions
      {:ok, regressions} = PerformanceTracker.detect_regressions()
  """

  require Logger

  @baseline_path ".claude/reports/performance/.benchmark_baseline.json"
  @history_path ".claude/reports/performance/.benchmark_history.json"
  @max_history_entries 100

  # Performance thresholds (in microseconds) - mirrors benchmark.ex
  # EVOLVED 2025-12-02: Adjusted thresholds for realistic platform scale (6,000+ files, 1.46M LOC)
  # Previous thresholds were designed for smaller codebases and caused false positives
  @thresholds %{
    # Quality gate scans - increased for large codebase scanning (seconds range is expected)
    quality_gate_full_scan: %{target: 30_000_000, warning: 60_000_000, critical: 120_000_000},
    memory_safety_scan: %{target: 15_000_000, warning: 30_000_000, critical: 60_000_000},
    unsafe_map_access_scan: %{target: 60_000_000, warning: 120_000_000, critical: 180_000_000},
    datetime_precision_scan: %{target: 15_000_000, warning: 30_000_000, critical: 60_000_000},
    timing_patterns_scan: %{target: 60_000_000, warning: 120_000_000, critical: 180_000_000},
    # Pattern matching - kept reasonable
    pattern_match_1k_lines: %{target: 10_000, warning: 25_000, critical: 100_000},
    # ETS operations - microsecond precision (kept as-is)
    ets_put: %{target: 1, warning: 5, critical: 50},
    ets_get: %{target: 1, warning: 3, critical: 25},
    ets_batch_100: %{target: 50, warning: 150, critical: 500}
  }

  @type benchmark_result :: %{
          name: String.t(),
          category: String.t(),
          avg_us: float(),
          p99_us: float(),
          memory_bytes: non_neg_integer()
        }

  @type performance_status :: :excellent | :good | :warning | :critical

  @doc """
  Loads the latest benchmark results from the baseline file.
  """
  @spec load_latest_results() :: {:ok, map()} | {:error, :not_found | :parse_error}
  def load_latest_results do
    case File.read(@baseline_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> {:ok, data}
          {:error, _} -> {:error, :parse_error}
        end

      {:error, :enoent} ->
        {:error, :not_found}

      {:error, _} ->
        {:error, :not_found}
    end
  end

  @doc """
  Calculates the quality score contribution from performance benchmarks.

  Returns a score between 0 and 15 based on benchmark results.
  """
  @spec calculate_quality_contribution(map()) :: non_neg_integer()
  def calculate_quality_contribution(results) when is_map(results) do
    benchmarks = Map.get(results, "benchmarks", %{})

    if Enum.empty?(benchmarks) do
      # No benchmarks run yet, neutral contribution
      10
    else
      statuses =
        benchmarks
        |> Enum.map(fn {key, stats} ->
          get_benchmark_status(key, stats)
        end)

      critical_count = Enum.count(statuses, &(&1 == :critical))
      warning_count = Enum.count(statuses, &(&1 == :warning))
      good_count = Enum.count(statuses, &(&1 == :good))
      excellent_count = Enum.count(statuses, &(&1 == :excellent))

      cond do
        critical_count > 0 -> 0
        warning_count > 3 -> 3
        warning_count > 0 -> 7
        good_count > excellent_count -> 12
        true -> 15
      end
    end
  end

  def calculate_quality_contribution(_), do: 10

  @doc """
  Gets the status of a specific benchmark based on thresholds.
  """
  @spec get_benchmark_status(String.t(), map()) :: performance_status()
  def get_benchmark_status(key, stats) do
    avg_us = get_avg_us(stats)
    threshold_key = extract_threshold_key(key)

    case Map.get(@thresholds, threshold_key) do
      nil ->
        :good

      %{target: target, warning: warning, critical: critical} ->
        cond do
          avg_us > critical -> :critical
          avg_us > warning -> :warning
          avg_us > target -> :good
          true -> :excellent
        end
    end
  end

  @doc """
  Analyzes performance trends over the specified time period.
  """
  @spec analyze_trends(keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_trends(opts \\ []) do
    days = Keyword.get(opts, :days, 7)

    case load_history() do
      {:ok, history} ->
        cutoff =
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.add(-days * 86_400, :second)

        recent_entries =
          history
          |> Enum.filter(fn entry ->
            case DateTime.from_iso8601(entry["timestamp"]) do
              {:ok, ts, _} -> DateTime.compare(ts, cutoff) == :gt
              _ -> false
            end
          end)

        trends = calculate_trends(recent_entries)
        {:ok, trends}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Detects performance regressions compared to baseline.
  """
  @spec detect_regressions() :: {:ok, [map()]} | {:error, term()}
  def detect_regressions do
    with {:ok, current} <- load_latest_results(),
         {:ok, history} <- load_history() do
      baseline =
        history
        |> Enum.take(10)
        |> calculate_baseline_averages()

      current_benchmarks = Map.get(current, "benchmarks", %{})

      regressions =
        current_benchmarks
        |> Enum.flat_map(fn {key, stats} ->
          current_avg = get_avg_us(stats)
          baseline_avg = Map.get(baseline, key, current_avg)

          if baseline_avg > 0 and current_avg > baseline_avg * 1.2 do
            [
              %{
                benchmark: key,
                current_us: current_avg,
                baseline_us: baseline_avg,
                regression_pct: Float.round((current_avg - baseline_avg) / baseline_avg * 100, 1)
              }
            ]
          else
            []
          end
        end)

      {:ok, regressions}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Adds a benchmark result to the history.
  """
  @spec add_to_history(map()) :: :ok | {:error, term()}
  def add_to_history(result) do
    history =
      case load_history() do
        {:ok, h} -> h
        {:error, _} -> []
      end

    entry = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      benchmarks: Map.get(result, "benchmarks", result)
    }

    updated_history =
      [entry | history]
      |> Enum.take(@max_history_entries)

    save_history(updated_history)
  end

  @doc """
  Generates a performance summary for quality gate reporting.
  """
  @spec generate_summary() :: map()
  def generate_summary do
    case load_latest_results() do
      {:ok, results} ->
        quality_contribution = calculate_quality_contribution(results)
        benchmarks = Map.get(results, "benchmarks", %{})

        statuses =
          benchmarks
          |> Enum.map(fn {key, stats} ->
            {key, get_benchmark_status(key, stats)}
          end)
          |> Enum.into(%{})

        critical = Enum.count(statuses, fn {_, s} -> s == :critical end)
        warning = Enum.count(statuses, fn {_, s} -> s == :warning end)
        good = Enum.count(statuses, fn {_, s} -> s == :good end)
        excellent = Enum.count(statuses, fn {_, s} -> s == :excellent end)

        %{
          quality_contribution: quality_contribution,
          total_benchmarks: map_size(benchmarks),
          status_counts: %{
            critical: critical,
            warning: warning,
            good: good,
            excellent: excellent
          },
          statuses: statuses,
          timestamp: Map.get(results, "timestamp")
        }

      {:error, _} ->
        %{
          quality_contribution: 10,
          total_benchmarks: 0,
          status_counts: %{critical: 0, warning: 0, good: 0, excellent: 0},
          statuses: %{},
          timestamp: nil,
          error: :no_benchmarks_available
        }
    end
  end

  # Private functions

  @spec load_history() :: {:ok, [map()]} | {:error, term()}
  defp load_history do
    case File.read(@history_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} when is_list(data) -> {:ok, data}
          {:ok, _} -> {:ok, []}
          {:error, _} -> {:error, :parse_error}
        end

      {:error, :enoent} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec save_history([map()]) :: :ok | {:error, term()}
  defp save_history(history) do
    # Ensure directory exists
    @history_path |> Path.dirname() |> File.mkdir_p!()

    case File.write(@history_path, Jason.encode!(history, pretty: true)) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @spec calculate_trends([map()]) :: map()
  defp calculate_trends(entries) do
    entries_count = Enum.count(entries)

    if entries_count < 2 do
      %{
        trend: :insufficient_data,
        data_points: entries_count,
        message: "Need at least 2 data points for trend analysis"
      }
    else
      do_calculate_trends(entries, entries_count)
    end
  end

  defp do_calculate_trends(entries, entries_count) do
    # Group by benchmark name and calculate trends
    all_benchmarks =
      entries
      |> Enum.flat_map(fn entry ->
        Map.get(entry, "benchmarks", %{})
        |> Enum.map(fn {k, v} -> {k, v, entry["timestamp"]} end)
      end)
      |> Enum.group_by(fn {k, _, _} -> k end)

    trends =
      all_benchmarks
      |> Enum.map(fn {name, data} ->
        values =
          data
          |> Enum.map(fn {_, stats, _} -> get_avg_us(stats) end)
          |> Enum.filter(&(&1 > 0))

        trend_direction = calculate_trend_direction(values)

        {name,
         %{
           trend: trend_direction,
           samples: Enum.count(values),
           first: List.first(values),
           last: List.last(values),
           change_pct: calculate_change_pct(values)
         }}
      end)
      |> Enum.into(%{})

    overall_trend = determine_overall_trend(Map.values(trends))

    %{
      overall: overall_trend,
      data_points: entries_count,
      benchmarks: trends
    }
  end

  @spec calculate_trend_direction([float()]) :: :improving | :stable | :degrading
  defp calculate_trend_direction(values) when values == [] or tl(values) == [], do: :stable

  defp calculate_trend_direction(values) do
    first = List.first(values)
    last = List.last(values)

    change_pct = (last - first) / first * 100

    cond do
      change_pct < -10 -> :improving
      change_pct > 10 -> :degrading
      true -> :stable
    end
  end

  @spec calculate_change_pct([float()]) :: float()
  defp calculate_change_pct(values) when values == [] or tl(values) == [], do: 0.0

  defp calculate_change_pct(values) do
    first = List.first(values)
    last = List.last(values)

    if first > 0 do
      Float.round((last - first) / first * 100, 1)
    else
      0.0
    end
  end

  @spec determine_overall_trend([map()]) :: :improving | :stable | :degrading | :mixed
  defp determine_overall_trend(trends) do
    improving = Enum.count(trends, &(&1.trend == :improving))
    degrading = Enum.count(trends, &(&1.trend == :degrading))
    total = Enum.count(trends)

    cond do
      total == 0 -> :stable
      improving > total * 0.6 -> :improving
      degrading > total * 0.6 -> :degrading
      improving > 0 and degrading > 0 -> :mixed
      true -> :stable
    end
  end

  @spec calculate_baseline_averages([map()]) :: map()
  defp calculate_baseline_averages(entries) when entries == [], do: %{}

  defp calculate_baseline_averages(entries) do
    entries
    |> Enum.flat_map(fn entry ->
      Map.get(entry, "benchmarks", %{})
      |> Enum.to_list()
    end)
    |> Enum.group_by(fn {k, _} -> k end, fn {_, v} -> v end)
    |> Enum.map(fn {key, values} ->
      avg =
        values
        |> Enum.map(&get_avg_us/1)
        |> Enum.filter(&(&1 > 0))
        |> then(fn vals ->
          if vals != [], do: Enum.sum(vals) / Enum.count(vals), else: 0
        end)

      {key, avg}
    end)
    |> Enum.into(%{})
  end

  @spec get_avg_us(map()) :: float()
  defp get_avg_us(stats) when is_map(stats) do
    Map.get(stats, "avg_us", 0) || Map.get(stats, :avg_us, 0) || 0
  end

  defp get_avg_us(_), do: 0

  # Known threshold keys - allowlist for safe atom conversion
  # This prevents memory leaks from dynamic atom creation
  @known_threshold_keys ~w(
    quality_gate_full_scan memory_safety_scan unsafe_map_access_scan
    datetime_precision_scan timing_patterns_scan pattern_match_1k_lines
    ets_put ets_get ets_batch_100 full_scan pattern_ ets_ unknown
  )a

  @spec extract_threshold_key(String.t()) :: atom()
  defp extract_threshold_key(key) do
    normalized =
      key
      |> String.replace(~r/^[a-z_]+_quality_gate_/, "")
      |> String.replace(~r/^[a-z_]+_pattern_/, "pattern_")
      |> String.replace(~r/^[a-z_]+_storage_ets_/, "ets_")

    # Safe atom conversion using existing atom check
    if normalized in Enum.map(@known_threshold_keys, &Atom.to_string/1) do
      String.to_existing_atom(normalized)
    else
      :unknown
    end
  rescue
    ArgumentError -> :unknown
  end
end
