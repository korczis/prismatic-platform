defmodule PrismaticOverride.DriftMonitor do
  @moduledoc """
  Monitors for moral drift patterns in override detection.

  Provides continuous monitoring of moral reasoning patterns
  to detect gradual shifts that may indicate moral disengagement.

  ## Features

  - Baseline establishment for moral reasoning patterns
  - Drift detection using sliding windows
  - Alert generation for significant deviations
  - Historical trend analysis
  """

  use GenServer
  require Logger

  @type drift_alert :: %{
          type: atom(),
          severity: :low | :medium | :high | :critical,
          detected_at: DateTime.t(),
          metrics: map(),
          description: String.t()
        }

  # ETS table for metrics storage
  @metrics_table :prismatic_override_drift_metrics
  @alerts_table :prismatic_override_drift_alerts

  # Configuration
  @check_interval_ms 30_000  # 30 seconds
  @window_size 100  # Number of samples in sliding window
  @drift_threshold 0.3  # 30% deviation triggers alert

  ## Client API

  @doc """
  Starts the DriftMonitor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a moral reasoning metric.
  """
  @spec record_metric(atom(), float()) :: :ok
  def record_metric(metric_type, value) when is_atom(metric_type) and is_number(value) do
    ensure_tables_exist()

    entry = %{
      type: metric_type,
      value: value,
      recorded_at: DateTime.utc_now()
    }

    :ets.insert(@metrics_table, {System.unique_integer([:positive]), entry})
    :ok
  end

  @doc """
  Gets current drift status for all monitored metrics.
  """
  @spec get_drift_status() :: map()
  def get_drift_status do
    ensure_tables_exist()

    metrics = get_recent_metrics(@window_size)

    metrics
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, entries} ->
      values = Enum.map(entries, & &1.value)
      {type, calculate_drift_metrics(values)}
    end)
    |> Enum.into(%{})
  end

  @doc """
  Gets active alerts.
  """
  @spec get_alerts(keyword()) :: [drift_alert()]
  def get_alerts(opts \\ []) do
    ensure_tables_exist()

    limit = Keyword.get(opts, :limit, 50)
    since = Keyword.get(opts, :since)

    @alerts_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, alert} -> alert end)
    |> filter_alerts_by_time(since)
    |> Enum.sort_by(& &1.detected_at, {:desc, DateTime})
    |> Enum.take(limit)
  end

  @doc """
  Clears all metrics and alerts.
  """
  @spec reset() :: :ok
  def reset do
    ensure_tables_exist()
    :ets.delete_all_objects(@metrics_table)
    :ets.delete_all_objects(@alerts_table)
    Logger.info("[PrismaticOverride.DriftMonitor] Reset complete")
    :ok
  end

  @doc """
  Gets statistics about the monitor.
  """
  @spec stats() :: map()
  def stats do
    ensure_tables_exist()

    %{
      total_metrics: :ets.info(@metrics_table, :size),
      total_alerts: :ets.info(@alerts_table, :size),
      check_interval_ms: @check_interval_ms,
      window_size: @window_size,
      drift_threshold: @drift_threshold
    }
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    ensure_tables_exist()

    state = %{
      check_interval: Keyword.get(opts, :check_interval, @check_interval_ms),
      window_size: Keyword.get(opts, :window_size, @window_size),
      threshold: Keyword.get(opts, :threshold, @drift_threshold),
      started_at: DateTime.utc_now()
    }

    schedule_check(state.check_interval)

    Logger.info("[PrismaticOverride.DriftMonitor] Started - monitoring moral drift patterns")

    {:ok, state}
  end

  @impl true
  def handle_info(:check_drift, state) do
    check_for_drift(state)
    schedule_check(state.check_interval)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp ensure_tables_exist do
    if :ets.whereis(@metrics_table) == :undefined do
      :ets.new(@metrics_table, [:named_table, :public, :ordered_set])
    end

    if :ets.whereis(@alerts_table) == :undefined do
      :ets.new(@alerts_table, [:named_table, :public, :set])
    end

    :ok
  end

  defp schedule_check(interval) do
    Process.send_after(self(), :check_drift, interval)
  end

  defp get_recent_metrics(count) do
    @metrics_table
    |> :ets.tab2list()
    |> Enum.sort_by(fn {id, _} -> id end, :desc)
    |> Enum.take(count)
    |> Enum.map(fn {_id, metric} -> metric end)
  end

  defp calculate_drift_metrics(values) when length(values) < 2 do
    %{
      mean: if(values == [], do: 0.0, else: hd(values)),
      std_dev: 0.0,
      drift_score: 0.0,
      sample_count: length(values)
    }
  end

  defp calculate_drift_metrics(values) do
    n = length(values)
    mean = Enum.sum(values) / n

    variance =
      values
      |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(n)

    std_dev = :math.sqrt(variance)

    # Calculate drift as deviation from first half to second half
    half = div(n, 2)
    {first_half, second_half} = Enum.split(values, half)

    first_mean = if first_half == [], do: 0, else: Enum.sum(first_half) / length(first_half)
    second_mean = if second_half == [], do: 0, else: Enum.sum(second_half) / length(second_half)

    drift_score =
      if first_mean == 0 do
        0.0
      else
        abs(second_mean - first_mean) / first_mean
      end

    %{
      mean: Float.round(mean, 4),
      std_dev: Float.round(std_dev, 4),
      drift_score: Float.round(drift_score, 4),
      sample_count: n
    }
  end

  defp check_for_drift(state) do
    drift_status = get_drift_status()

    Enum.each(drift_status, fn {type, metrics} ->
      if metrics.drift_score > state.threshold do
        generate_alert(type, metrics, state.threshold)
      end
    end)
  end

  defp generate_alert(type, metrics, threshold) do
    severity = calculate_severity(metrics.drift_score, threshold)

    alert = %{
      type: type,
      severity: severity,
      detected_at: DateTime.utc_now(),
      metrics: metrics,
      description: "Drift detected for #{type}: score #{metrics.drift_score} exceeds threshold #{threshold}"
    }

    alert_id = System.unique_integer([:positive])
    :ets.insert(@alerts_table, {alert_id, alert})

    Logger.warning("[PrismaticOverride.DriftMonitor] #{severity} drift alert: #{alert.description}")
  end

  defp calculate_severity(drift_score, threshold) do
    ratio = drift_score / threshold

    cond do
      ratio >= 3.0 -> :critical
      ratio >= 2.0 -> :high
      ratio >= 1.5 -> :medium
      true -> :low
    end
  end

  defp filter_alerts_by_time(alerts, nil), do: alerts

  defp filter_alerts_by_time(alerts, since) do
    Enum.filter(alerts, fn alert ->
      DateTime.compare(alert.detected_at, since) in [:gt, :eq]
    end)
  end
end
