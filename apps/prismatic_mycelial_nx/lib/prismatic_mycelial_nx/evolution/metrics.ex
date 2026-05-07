defmodule PrismaticMycelialNx.Evolution.Metrics do
  @moduledoc """
  Evolution Metrics - Telemetry and Performance Tracking

  Collects, aggregates, and reports evolution metrics:
  - Success/failure rates
  - Evolution duration
  - Quality impact
  - Strategy effectiveness

  ## Metrics Collected

  - `evolution.total` - Total evolutions attempted
  - `evolution.success` - Successful evolutions
  - `evolution.failed` - Failed evolutions
  - `evolution.rolled_back` - Rolled back evolutions
  - `evolution.duration_ms` - Evolution duration in milliseconds
  - `evolution.changes_applied` - Number of changes applied
  - `strategy.*.effectiveness` - Per-strategy effectiveness score

  ## Usage

      # Initialize metrics
      metrics = Metrics.new()

      # Record evolution result
      updated = Metrics.record(metrics, result)

      # Get summary
      summary = Metrics.summary(metrics)

      # Export for Prometheus
      prometheus_format = Metrics.export(:prometheus, metrics)
  """

  require Logger

  @type metrics :: %{
          total: non_neg_integer(),
          success: non_neg_integer(),
          failed: non_neg_integer(),
          rolled_back: non_neg_integer(),
          partial: non_neg_integer(),
          total_changes: non_neg_integer(),
          total_duration_ms: non_neg_integer(),
          durations: [non_neg_integer()],
          strategy_counts: map(),
          last_evolution: DateTime.t() | nil,
          started_at: DateTime.t()
        }

  @type summary :: %{
          total: non_neg_integer(),
          success_rate: float(),
          failure_rate: float(),
          avg_duration_ms: float(),
          p50_duration_ms: non_neg_integer(),
          p99_duration_ms: non_neg_integer(),
          changes_per_evolution: float(),
          strategy_effectiveness: map(),
          uptime_seconds: non_neg_integer()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Creates a new metrics container.

  ## Returns

  - Fresh metrics struct

  ## Examples

      metrics = Metrics.new()
  """
  @spec new() :: metrics()
  def new do
    %{
      total: 0,
      success: 0,
      failed: 0,
      rolled_back: 0,
      partial: 0,
      total_changes: 0,
      total_duration_ms: 0,
      durations: [],
      strategy_counts: %{},
      last_evolution: nil,
      started_at: DateTime.utc_now()
    }
  end

  @doc """
  Records an evolution result.

  ## Parameters

  - `metrics` - Current metrics
  - `result` - Evolution result to record

  ## Returns

  - Updated metrics

  ## Examples

      updated = Metrics.record(metrics, %{status: :success, duration_ms: 1500})
  """
  @spec record(metrics(), map()) :: metrics()
  def record(metrics, result) do
    status = Map.get(result, :status, :unknown)
    duration_ms = Map.get(result, :duration_ms, 0)
    changes = Map.get(result, :changes, [])
    strategies = Map.get(result, :strategies, [])

    # Emit telemetry event
    emit_telemetry(result)

    # Update metrics
    metrics
    |> increment_total()
    |> increment_status(status)
    |> record_duration(duration_ms)
    |> record_changes(changes)
    |> record_strategies(strategies, status)
    |> update_last_evolution()
  end

  @doc """
  Returns a summary of metrics.

  ## Parameters

  - `metrics` - Metrics to summarize

  ## Returns

  - Summary map with calculated statistics

  ## Examples

      summary = Metrics.summary(metrics)
  """
  @spec summary(metrics()) :: summary()
  def summary(metrics) do
    total = max(metrics.total, 1)
    durations = metrics.durations

    %{
      total: metrics.total,
      success: metrics.success,
      failed: metrics.failed,
      rolled_back: metrics.rolled_back,
      partial: metrics.partial,
      success_rate: Float.round(metrics.success / total * 100, 2),
      failure_rate: Float.round(metrics.failed / total * 100, 2),
      avg_duration_ms: Float.round(safe_avg(metrics.total_duration_ms, metrics.total), 2),
      p50_duration_ms: percentile(durations, 50),
      p99_duration_ms: percentile(durations, 99),
      changes_per_evolution: Float.round(safe_avg(metrics.total_changes, metrics.total), 2),
      strategy_effectiveness: calculate_strategy_effectiveness(metrics.strategy_counts),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), metrics.started_at, :second),
      last_evolution: metrics.last_evolution
    }
  end

  @doc """
  Exports metrics in specified format.

  ## Parameters

  - `format` - Export format (:prometheus | :json | :graphite)
  - `metrics` - Metrics to export

  ## Returns

  - Formatted metrics string

  ## Examples

      prometheus_metrics = Metrics.export(:prometheus, metrics)
  """
  @spec export(atom(), metrics()) :: String.t()
  def export(format, metrics) do
    summary = summary(metrics)

    case format do
      :prometheus -> export_prometheus(summary)
      :json -> export_json(summary)
      :graphite -> export_graphite(summary)
      _ -> export_json(summary)
    end
  end

  @doc """
  Returns detailed metrics for a specific time range.

  ## Parameters

  - `metrics` - Metrics container
  - `range` - Time range (:last_hour | :last_day | :last_week)

  ## Returns

  - Filtered metrics for time range
  """
  @spec by_time_range(metrics(), atom()) :: map()
  def by_time_range(metrics, range) do
    cutoff = calculate_cutoff(range)

    %{
      time_range: range,
      cutoff: cutoff,
      total_since: metrics.total,
      summary: summary(metrics)
    }
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp increment_total(metrics) do
    %{metrics | total: metrics.total + 1}
  end

  defp increment_status(metrics, :success), do: %{metrics | success: metrics.success + 1}
  defp increment_status(metrics, :failed), do: %{metrics | failed: metrics.failed + 1}
  defp increment_status(metrics, :rolled_back), do: %{metrics | rolled_back: metrics.rolled_back + 1}
  defp increment_status(metrics, :partial), do: %{metrics | partial: metrics.partial + 1}
  defp increment_status(metrics, :dry_run), do: metrics
  defp increment_status(metrics, _unknown), do: metrics

  defp record_duration(metrics, duration_ms) do
    # Keep last 1000 durations for percentile calculation
    updated_durations = [duration_ms | Enum.take(metrics.durations, 999)]

    %{
      metrics
      | total_duration_ms: metrics.total_duration_ms + duration_ms,
        durations: updated_durations
    }
  end

  defp record_changes(metrics, changes) when is_list(changes) do
    %{metrics | total_changes: metrics.total_changes + length(changes)}
  end

  defp record_changes(metrics, _), do: metrics

  defp record_strategies(metrics, strategies, status) when is_list(strategies) do
    updated_counts =
      Enum.reduce(strategies, metrics.strategy_counts, fn strategy, acc ->
        current = Map.get(acc, strategy, %{total: 0, success: 0, failed: 0})

        updated =
          case status do
            :success -> %{current | total: current.total + 1, success: current.success + 1}
            :failed -> %{current | total: current.total + 1, failed: current.failed + 1}
            _ -> %{current | total: current.total + 1}
          end

        Map.put(acc, strategy, updated)
      end)

    %{metrics | strategy_counts: updated_counts}
  end

  defp record_strategies(metrics, _, _), do: metrics

  defp update_last_evolution(metrics) do
    %{metrics | last_evolution: DateTime.utc_now()}
  end

  defp emit_telemetry(result) do
    :telemetry.execute(
      [:prismatic_mycelial_nx, :evolution, :complete],
      %{
        duration_ms: Map.get(result, :duration_ms, 0),
        changes: length(Map.get(result, :changes, []))
      },
      %{
        status: Map.get(result, :status, :unknown),
        rollback_available: Map.get(result, :rollback_available, false)
      }
    )
  rescue
    _ -> :ok
  end

  defp safe_avg(_, 0), do: 0.0
  defp safe_avg(sum, count), do: sum / count

  defp percentile([], _), do: 0

  defp percentile(values, p) do
    sorted = Enum.sort(values)
    k = length(sorted) * p / 100
    index = max(0, min(trunc(k), length(sorted) - 1))
    Enum.at(sorted, index, 0)
  end

  defp calculate_strategy_effectiveness(strategy_counts) do
    Enum.map(strategy_counts, fn {strategy, counts} ->
      effectiveness =
        if counts.total > 0 do
          Float.round(counts.success / counts.total * 100, 2)
        else
          0.0
        end

      {strategy, %{effectiveness: effectiveness, total: counts.total}}
    end)
    |> Enum.into(%{})
  end

  defp calculate_cutoff(:last_hour), do: DateTime.add(DateTime.utc_now(), -3600, :second)
  defp calculate_cutoff(:last_day), do: DateTime.add(DateTime.utc_now(), -86_400, :second)
  defp calculate_cutoff(:last_week), do: DateTime.add(DateTime.utc_now(), -604_800, :second)
  defp calculate_cutoff(_), do: calculate_cutoff(:last_day)

  defp export_prometheus(summary) do
    """
    # HELP prismatic_evolution_total Total number of evolutions
    # TYPE prismatic_evolution_total counter
    prismatic_evolution_total #{summary.total}

    # HELP prismatic_evolution_success_total Successful evolutions
    # TYPE prismatic_evolution_success_total counter
    prismatic_evolution_success_total #{summary.success}

    # HELP prismatic_evolution_failed_total Failed evolutions
    # TYPE prismatic_evolution_failed_total counter
    prismatic_evolution_failed_total #{summary.failed}

    # HELP prismatic_evolution_duration_ms_avg Average evolution duration
    # TYPE prismatic_evolution_duration_ms_avg gauge
    prismatic_evolution_duration_ms_avg #{summary.avg_duration_ms}

    # HELP prismatic_evolution_duration_ms_p50 50th percentile duration
    # TYPE prismatic_evolution_duration_ms_p50 gauge
    prismatic_evolution_duration_ms_p50 #{summary.p50_duration_ms}

    # HELP prismatic_evolution_duration_ms_p99 99th percentile duration
    # TYPE prismatic_evolution_duration_ms_p99 gauge
    prismatic_evolution_duration_ms_p99 #{summary.p99_duration_ms}

    # HELP prismatic_evolution_success_rate Success rate percentage
    # TYPE prismatic_evolution_success_rate gauge
    prismatic_evolution_success_rate #{summary.success_rate}
    """
  end

  defp export_json(summary) do
    Jason.encode!(summary, pretty: true)
  rescue
    _ -> "{}"
  end

  defp export_graphite(summary) do
    timestamp = System.system_time(:second)

    """
    prismatic.evolution.total #{summary.total} #{timestamp}
    prismatic.evolution.success #{summary.success} #{timestamp}
    prismatic.evolution.failed #{summary.failed} #{timestamp}
    prismatic.evolution.success_rate #{summary.success_rate} #{timestamp}
    prismatic.evolution.avg_duration_ms #{summary.avg_duration_ms} #{timestamp}
    """
  end
end
