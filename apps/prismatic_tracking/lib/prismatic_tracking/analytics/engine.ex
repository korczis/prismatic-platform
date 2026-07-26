defmodule PrismaticTracking.Analytics.Engine do
  @moduledoc """
  Analytics engine for tracking detection system.

  Collects, processes, and stores analytics data from tracking
  analysis sessions for reporting and trend analysis.

  ## Features

  - Session analytics aggregation
  - Historical trend analysis
  - Privacy score trends
  - Tracker prevalence statistics
  """

  use GenServer

  require Logger

  @risk_levels [:low, :medium, :high, :critical]
  @max_history 1000

  @doc """
  Start the analytics engine.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("[PrismaticTracking.Analytics.Engine] Analytics engine started")
    {:ok, initial_state()}
  end

  defp initial_state do
    %{
      sessions_analyzed: 0,
      trackers_detected: 0,
      privacy_score_sum: 0.0,
      privacy_score_count: 0,
      risk_score_sum: 0.0,
      risk_score_count: 0,
      tracker_count_sum: 0,
      tracker_count_count: 0,
      duration_ms_sum: 0,
      duration_ms_count: 0,
      risk_level_distribution: Map.new(@risk_levels, &{&1, 0}),
      privacy_score_distribution: %{excellent: 0, good: 0, moderate: 0, poor: 0, critical: 0},
      tracker_category_distribution: %{},
      tracker_domain_counts: %{},
      session_history: [],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, {:ok, build_stats(state)}, state}
  end

  @impl true
  def handle_call(:get_report, _from, state) do
    report = %{
      summary: build_stats(state),
      top_trackers: top_trackers(state, 10),
      trends: build_trends(state),
      session_history_size: length(state.session_history)
    }

    {:reply, {:ok, report}, state}
  end

  @impl true
  def handle_call({:get_windowed_stats, window}, _from, state) do
    {:reply, {:ok, build_windowed_stats(state, window)}, state}
  end

  @impl true
  def handle_call({:get_top_trackers, n}, _from, state) do
    {:reply, {:ok, top_trackers(state, n)}, state}
  end

  @impl true
  def handle_call(:get_privacy_distribution, _from, state) do
    {:reply, {:ok, state.privacy_score_distribution}, state}
  end

  @impl true
  def handle_cast(:reset, _state) do
    {:noreply, initial_state()}
  end

  @impl true
  def handle_cast({:record_session, session_data}, state) when is_map(session_data) do
    {:noreply, record(state, session_data)}
  end

  def handle_cast({:record_session, _session_data}, state) do
    # Non-map payloads (nil, strings, arbitrary terms from property tests) are
    # ignored rather than crashing the analytics engine.
    {:noreply, state}
  end

  defp record(state, session_data) do
    tracker_count = numeric(session_data[:tracker_count])
    now = System.system_time(:second)

    entry = %{
      tracker_count: tracker_count,
      privacy_score: numeric(session_data[:privacy_score]),
      risk_score: numeric(session_data[:risk_score]),
      duration_ms: numeric(session_data[:duration_ms]),
      recorded_at: now
    }

    %{
      state
      | sessions_analyzed: state.sessions_analyzed + 1,
        trackers_detected: state.trackers_detected + (tracker_count || 0),
        session_history: Enum.take(state.session_history ++ [entry], -@max_history)
    }
    |> accumulate(:privacy_score_sum, :privacy_score_count, session_data[:privacy_score])
    |> accumulate(:risk_score_sum, :risk_score_count, session_data[:risk_score])
    |> accumulate(:tracker_count_sum, :tracker_count_count, session_data[:tracker_count])
    |> accumulate(:duration_ms_sum, :duration_ms_count, session_data[:duration_ms])
    |> update_risk_level_distribution(session_data[:risk_level])
    |> update_privacy_score_distribution(session_data[:privacy_score])
    |> update_tracker_category_distribution(session_data[:categories])
    |> update_tracker_domain_counts(session_data[:tracker_domains])
  end

  defp numeric(value) when is_number(value), do: value
  defp numeric(_), do: nil

  defp accumulate(state, sum_key, count_key, value) when is_number(value) do
    state
    |> Map.put(sum_key, Map.get(state, sum_key) + value)
    |> Map.put(count_key, Map.get(state, count_key) + 1)
  end

  defp accumulate(state, _sum_key, _count_key, _value), do: state

  defp update_risk_level_distribution(state, level) when level in @risk_levels do
    %{state | risk_level_distribution: Map.update!(state.risk_level_distribution, level, &(&1 + 1))}
  end

  defp update_risk_level_distribution(state, _level), do: state

  defp update_privacy_score_distribution(state, score) when is_number(score) do
    bucket = privacy_bucket(score)
    %{state | privacy_score_distribution: Map.update!(state.privacy_score_distribution, bucket, &(&1 + 1))}
  end

  defp update_privacy_score_distribution(state, _score), do: state

  defp privacy_bucket(score) when score >= 90, do: :excellent
  defp privacy_bucket(score) when score >= 70, do: :good
  defp privacy_bucket(score) when score >= 50, do: :moderate
  defp privacy_bucket(score) when score >= 30, do: :poor
  defp privacy_bucket(_score), do: :critical

  defp update_tracker_category_distribution(state, categories) when is_map(categories) do
    updated =
      Enum.reduce(categories, state.tracker_category_distribution, fn {category, trackers}, acc ->
        count = if is_list(trackers), do: length(trackers), else: 1
        Map.update(acc, category, count, &(&1 + count))
      end)

    %{state | tracker_category_distribution: updated}
  end

  defp update_tracker_category_distribution(state, _categories), do: state

  defp update_tracker_domain_counts(state, domains) when is_list(domains) do
    updated =
      Enum.reduce(domains, state.tracker_domain_counts, fn domain, acc ->
        Map.update(acc, domain, 1, &(&1 + 1))
      end)

    %{state | tracker_domain_counts: updated}
  end

  defp update_tracker_domain_counts(state, _domains), do: state

  defp build_stats(state) do
    %{
      sessions_analyzed: state.sessions_analyzed,
      trackers_detected: state.trackers_detected,
      average_privacy_score: safe_avg(state.privacy_score_sum, state.privacy_score_count),
      average_risk_score: safe_avg(state.risk_score_sum, state.risk_score_count),
      average_tracker_count: safe_avg(state.tracker_count_sum, state.tracker_count_count),
      average_duration_ms: safe_avg(state.duration_ms_sum, state.duration_ms_count),
      risk_level_distribution: state.risk_level_distribution,
      privacy_score_distribution: state.privacy_score_distribution,
      tracker_category_distribution: state.tracker_category_distribution,
      started_at: state.started_at,
      uptime_seconds: max(System.system_time(:second) - DateTime.to_unix(state.started_at), 0)
    }
  end

  defp safe_avg(_sum, 0), do: 0.0
  defp safe_avg(sum, count), do: sum / count

  defp top_trackers(state, n) do
    state.tracker_domain_counts
    |> Enum.sort_by(fn {_domain, count} -> count end, :desc)
    |> Enum.take(n)
  end

  defp build_windowed_stats(state, window) do
    cutoff =
      case window do
        :all -> nil
        :last_hour -> System.system_time(:second) - 3600
        :last_day -> System.system_time(:second) - 86_400
        _ -> nil
      end

    sessions =
      case cutoff do
        nil -> state.session_history
        cutoff -> Enum.filter(state.session_history, &(&1.recorded_at >= cutoff))
      end

    %{
      window: window,
      sessions: length(sessions),
      avg_privacy_score: window_avg(sessions, :privacy_score),
      avg_risk_score: window_avg(sessions, :risk_score),
      avg_tracker_count: window_avg(sessions, :tracker_count)
    }
  end

  defp window_avg(sessions, field) do
    values = sessions |> Enum.map(&Map.get(&1, field)) |> Enum.filter(&is_number/1)

    case values do
      [] -> 0.0
      _ -> Enum.sum(values) / length(values)
    end
  end

  defp build_trends(state) do
    %{
      privacy_trend: trend(state.session_history, :privacy_score, true),
      risk_trend: trend(state.session_history, :risk_score, false),
      tracker_trend: trend(state.session_history, :tracker_count, false)
    }
  end

  defp trend(history, field, higher_is_better) do
    n = length(history)

    if n < 2 do
      :stable
    else
      {first_half, second_half} = Enum.split(history, div(n, 2))
      a1 = window_avg(first_half, field)
      a2 = window_avg(second_half, field)
      diff = a2 - a1
      threshold = abs(a1) * 0.05 + 0.01

      cond do
        abs(diff) <= threshold -> :stable
        (diff > 0) == higher_is_better -> :improving
        true -> :declining
      end
    end
  end

  @doc """
  Get current analytics statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  @doc """
  Get a comprehensive analytics report (summary, top trackers, trends).
  """
  def get_report do
    GenServer.call(__MODULE__, :get_report, 15_000)
  end

  @doc """
  Get stats scoped to a time window (`:all`, `:last_hour`, `:last_day`).
  """
  def get_windowed_stats(window) do
    GenServer.call(__MODULE__, {:get_windowed_stats, window}, 15_000)
  end

  @doc """
  Get the top `n` trackers by observed frequency.
  """
  def get_top_trackers(n) do
    GenServer.call(__MODULE__, {:get_top_trackers, n}, 15_000)
  end

  @doc """
  Get the privacy score distribution buckets.
  """
  def get_privacy_distribution do
    GenServer.call(__MODULE__, :get_privacy_distribution, 15_000)
  end

  @doc """
  Record a completed analysis session.
  """
  def record_session(session_data) do
    GenServer.cast(__MODULE__, {:record_session, session_data})
  end

  @doc """
  Clears all accumulated analytics data.
  """
  def reset do
    GenServer.cast(__MODULE__, :reset)
    :ok
  end
end
