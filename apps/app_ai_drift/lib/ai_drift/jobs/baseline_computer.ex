defmodule AppAiDrift.Jobs.BaselineComputer do
  @moduledoc """
  Background job for recomputing baselines periodically.

  Runs hourly to update rolling baselines and detect seasonal patterns.
  Ensures baselines stay fresh and accurately represent current system behavior.
  """

  use Oban.Worker,
    queue: :default,
    max_attempts: 3,
    priority: 1

  require Logger

  alias AppAiDrift.Detection.BaselineManager
  alias AppAiDrift.Core.Event
  alias AppAiDrift.Repo

  import Ecto.Query

  # 7 days
  @rolling_window_hours 24 * 7
  # 52 weeks
  @seasonal_lookback_days 52 * 7
  @batch_size 1000

  @impl Oban.Worker
  def perform(%Oban.Job{args: args} = job) do
    Logger.info("[BaselineComputer] Starting baseline recomputation", job_id: job.id)

    system_id = args["system_id"]
    tenant_id = args["tenant_id"]
    baseline_type = args["baseline_type"] || "all"

    try do
      result =
        case baseline_type do
          "all" ->
            compute_all_baselines(system_id, tenant_id)

          "rolling" ->
            compute_rolling_baseline(system_id, tenant_id)

          "seasonal" ->
            compute_seasonal_baseline(system_id, tenant_id)

          "initial" ->
            compute_initial_baseline(system_id, tenant_id)

          invalid ->
            {:error, {:invalid_baseline_type, invalid}}
        end

      case result do
        {:ok, metrics} ->
          Logger.info("[BaselineComputer] Baseline computation completed",
            metrics: metrics,
            job_id: job.id
          )

          :telemetry.execute(
            [:ai_drift, :jobs, :baseline_computer, :completed],
            metrics,
            %{job_id: job.id, baseline_type: baseline_type}
          )

          {:ok, metrics}

        {:error, reason} ->
          Logger.error("[BaselineComputer] Baseline computation failed",
            reason: reason,
            job_id: job.id
          )

          :telemetry.execute(
            [:ai_drift, :jobs, :baseline_computer, :failed],
            %{count: 1},
            %{job_id: job.id, reason: reason}
          )

          {:error, reason}
      end
    rescue
      error ->
        Logger.error("[BaselineComputer] Unexpected error during baseline computation",
          error: inspect(error),
          job_id: job.id
        )

        {:error, :computation_failed}
    end
  end

  @doc """
  Compute all baseline types for a system.
  """
  def compute_all_baselines(system_id, tenant_id) do
    with {:ok, rolling} <- compute_rolling_baseline(system_id, tenant_id),
         {:ok, seasonal} <- compute_seasonal_baseline(system_id, tenant_id),
         {:ok, _} <- update_baseline_manager(system_id, tenant_id) do
      {:ok,
       %{
         rolling_baseline: rolling,
         seasonal_baseline: seasonal,
         system_id: system_id,
         tenant_id: tenant_id,
         computed_at: DateTime.utc_now()
       }}
    end
  end

  @doc """
  Compute rolling baseline from recent events.
  """
  def compute_rolling_baseline(system_id, tenant_id) do
    cutoff = DateTime.utc_now() |> DateTime.add(-@rolling_window_hours, :hour)

    events =
      Event
      |> where([e], e.system_id == ^system_id)
      |> where([e], e.tenant_id == ^tenant_id)
      |> where([e], e.timestamp >= ^cutoff)
      |> where([e], e.event_type == :inference)
      |> order_by([e], asc: e.timestamp)
      |> limit(@batch_size)
      |> Repo.all()

    if length(events) >= 100 do
      features = extract_features(events)
      distribution = compute_distribution(features)

      baseline = %{
        type: :rolling,
        system_id: system_id,
        tenant_id: tenant_id,
        features: features,
        distribution: distribution,
        event_count: length(events),
        window_start: cutoff,
        window_end: DateTime.utc_now(),
        computed_at: DateTime.utc_now()
      }

      # Store baseline in BaselineManager
      BaselineManager.update_baseline(system_id, tenant_id, :rolling, baseline)

      {:ok, baseline}
    else
      {:error, :insufficient_data}
    end
  end

  @doc """
  Compute seasonal baseline from historical data.
  """
  def compute_seasonal_baseline(system_id, tenant_id) do
    now = DateTime.utc_now()

    # Get same period from previous years/seasons
    seasonal_periods = get_seasonal_periods(now, @seasonal_lookback_days)

    seasonal_data =
      Enum.flat_map(seasonal_periods, fn {start_date, end_date} ->
        Event
        |> where([e], e.system_id == ^system_id)
        |> where([e], e.tenant_id == ^tenant_id)
        |> where([e], e.timestamp >= ^start_date and e.timestamp <= ^end_date)
        |> where([e], e.event_type == :inference)
        |> limit(@batch_size)
        |> Repo.all()
      end)

    if length(seasonal_data) >= 100 do
      features = extract_features(seasonal_data)
      patterns = detect_seasonal_patterns(features, seasonal_periods)

      baseline = %{
        type: :seasonal,
        system_id: system_id,
        tenant_id: tenant_id,
        features: features,
        patterns: patterns,
        event_count: length(seasonal_data),
        periods_analyzed: length(seasonal_periods),
        computed_at: DateTime.utc_now()
      }

      # Store baseline in BaselineManager
      BaselineManager.update_baseline(system_id, tenant_id, :seasonal, baseline)

      {:ok, baseline}
    else
      {:error, :insufficient_seasonal_data}
    end
  end

  @doc """
  Compute initial baseline for a new system.
  """
  def compute_initial_baseline(system_id, tenant_id) do
    # Get first 30 days of data for initial baseline
    first_event =
      Event
      |> where([e], e.system_id == ^system_id)
      |> where([e], e.tenant_id == ^tenant_id)
      |> order_by([e], asc: e.timestamp)
      |> limit(1)
      |> Repo.one()

    if first_event do
      cutoff = DateTime.add(first_event.timestamp, 30, :day)

      events =
        Event
        |> where([e], e.system_id == ^system_id)
        |> where([e], e.tenant_id == ^tenant_id)
        |> where([e], e.timestamp <= ^cutoff)
        |> where([e], e.event_type == :inference)
        |> Repo.all()

      if length(events) >= 100 do
        features = extract_features(events)
        distribution = compute_distribution(features)

        baseline = %{
          type: :initial,
          system_id: system_id,
          tenant_id: tenant_id,
          features: features,
          distribution: distribution,
          event_count: length(events),
          period_start: first_event.timestamp,
          period_end: cutoff,
          computed_at: DateTime.utc_now()
        }

        # Store baseline in BaselineManager
        BaselineManager.update_baseline(system_id, tenant_id, :initial, baseline)

        {:ok, baseline}
      else
        {:error, :insufficient_initial_data}
      end
    else
      {:error, :no_events_found}
    end
  end

  # Helper function to extract features from events
  defp extract_features(events) do
    confidences = Enum.map(events, & &1.confidence) |> Enum.reject(&is_nil/1)

    %{
      confidence: %{
        mean: calculate_mean(confidences),
        std: calculate_std(confidences),
        min: Enum.min(confidences, fn -> 0.0 end),
        max: Enum.max(confidences, fn -> 1.0 end)
      },
      event_rate: calculate_event_rate(events),
      unique_values: count_unique_values(events),
      timestamp_distribution: analyze_timestamps(events)
    }
  end

  # Helper function to compute distribution characteristics
  defp compute_distribution(features) do
    %{
      type: :empirical,
      parameters: features,
      computed_at: DateTime.utc_now()
    }
  end

  # Helper function to get seasonal periods for analysis
  defp get_seasonal_periods(reference_date, _lookback_days) do
    # Get same week from past 4 quarters
    Enum.map([90, 180, 270, 365], fn days_back ->
      start_date = DateTime.add(reference_date, -days_back - 3, :day)
      end_date = DateTime.add(reference_date, -days_back + 3, :day)
      {start_date, end_date}
    end)
  end

  # Helper function to detect seasonal patterns
  defp detect_seasonal_patterns(features, periods) do
    %{
      has_weekly_pattern: detect_weekly_pattern(features),
      has_monthly_pattern: detect_monthly_pattern(features),
      has_quarterly_pattern: length(periods) >= 4,
      detected_at: DateTime.utc_now()
    }
  end

  # Statistics helpers
  defp calculate_mean([]), do: 0.0
  defp calculate_mean(values), do: Enum.sum(values) / length(values)

  defp calculate_std([]), do: 0.0

  defp calculate_std(values) do
    mean = calculate_mean(values)
    variance = Enum.map(values, fn x -> :math.pow(x - mean, 2) end) |> calculate_mean()
    :math.sqrt(variance)
  end

  defp calculate_event_rate([]), do: 0.0

  defp calculate_event_rate(events) do
    case {List.first(events), List.last(events)} do
      {first, last} when first != nil and last != nil ->
        time_diff = DateTime.diff(last.timestamp, first.timestamp, :hour)
        if time_diff > 0, do: length(events) / time_diff, else: 0.0

      _ ->
        0.0
    end
  end

  defp count_unique_values(events) do
    events
    |> Enum.flat_map(fn e -> Map.keys(e.payload || %{}) end)
    |> Enum.uniq()
    |> length()
  end

  defp analyze_timestamps(events) do
    timestamps = Enum.map(events, & &1.timestamp)

    %{
      count: length(timestamps),
      first: List.first(timestamps),
      last: List.last(timestamps),
      # Simplified for now
      distribution: "uniform"
    }
  end

  # Simplified
  defp detect_weekly_pattern(_features), do: false
  # Simplified
  defp detect_monthly_pattern(_features), do: false

  # Update the BaselineManager GenServer with new baselines
  defp update_baseline_manager(system_id, tenant_id) do
    BaselineManager.refresh_baselines(system_id, tenant_id)
    {:ok, :baselines_refreshed}
  end

  @doc """
  Schedule baseline recomputation for all active systems.
  """
  def schedule_all_systems do
    # Get all unique system/tenant pairs from recent events
    active_systems =
      Event
      |> where([e], e.timestamp >= ago(24, "hour"))
      |> group_by([e], [e.system_id, e.tenant_id])
      |> select([e], {e.system_id, e.tenant_id})
      |> Repo.all()

    jobs =
      Enum.map(active_systems, fn {system_id, tenant_id} ->
        %{
          system_id: system_id,
          tenant_id: tenant_id,
          baseline_type: "all"
        }
        |> __MODULE__.new()
      end)

    Oban.insert_all(jobs)

    {:ok, length(jobs)}
  end

  @doc """
  Get baseline computation statistics.
  """
  def baseline_stats(system_id, tenant_id) do
    BaselineManager.get_baseline_stats(system_id, tenant_id)
  end
end
