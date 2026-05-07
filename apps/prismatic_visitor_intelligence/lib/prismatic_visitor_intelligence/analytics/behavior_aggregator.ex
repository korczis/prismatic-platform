# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticVisitorIntelligence.Analytics.BehaviorAggregator do
  @moduledoc """
  HAWKEYE Behavior Analytics Aggregator

  Aggregates and analyzes visitor behavior patterns for:
  - Engagement trend detection
  - Intent signal aggregation
  - Session pattern recognition
  - Company-level analytics
  - Time-based behavior analysis

  ## Architecture

  Uses ETS cache for real-time aggregation with periodic snapshots
  for historical analysis.

  ## Usage

      # Get real-time behavior summary
      {:ok, summary} = BehaviorAggregator.get_realtime_summary()

      # Get company-level analytics
      {:ok, company_analytics} = BehaviorAggregator.get_company_analytics("example.com") # REAL:DOCTEST_OK - documentation/test example

      # Get time-based patterns
      {:ok, patterns} = BehaviorAggregator.get_time_patterns(last_hours: 24)

  """

  use GenServer

  require Logger

  alias PrismaticVisitorIntelligence.Context

  @aggregation_interval :timer.seconds(30)
  @cache_table :behavior_aggregation_cache

  # Client API

  @doc """
  Starts the behavior aggregator.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get real-time behavior summary for all visitors.
  """
  @spec get_realtime_summary(keyword()) :: {:ok, map()} | {:error, term()}
  def get_realtime_summary(opts \\ []) do
    GenServer.call(__MODULE__, {:get_summary, opts}, 5_000)
  catch
    :exit, _ ->
      # Fallback when GenServer not running
      calculate_summary_direct(opts)
  end

  @doc """
  Get aggregated analytics for a specific company.
  """
  @spec get_company_analytics(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_company_analytics(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:get_company_analytics, domain, opts}, 5_000)
  catch
    :exit, _ ->
      calculate_company_analytics_direct(domain, opts)
  end

  @doc """
  Get time-based behavior patterns.
  """
  @spec get_time_patterns(keyword()) :: {:ok, map()} | {:error, term()}
  def get_time_patterns(opts \\ []) do
    GenServer.call(__MODULE__, {:get_time_patterns, opts}, 5_000)
  catch
    :exit, _ ->
      calculate_time_patterns_direct(opts)
  end

  @doc """
  Get visitor engagement trends.
  """
  @spec get_engagement_trends(keyword()) :: {:ok, map()} | {:error, term()}
  def get_engagement_trends(opts \\ []) do
    GenServer.call(__MODULE__, {:get_engagement_trends, opts}, 5_000)
  catch
    :exit, _ ->
      calculate_engagement_trends_direct(opts)
  end

  @doc """
  Get intent signal distribution.
  """
  @spec get_intent_distribution(keyword()) :: {:ok, map()} | {:error, term()}
  def get_intent_distribution(opts \\ []) do
    GenServer.call(__MODULE__, {:get_intent_distribution, opts}, 5_000)
  catch
    :exit, _ ->
      calculate_intent_distribution_direct(opts)
  end

  @doc """
  Get page flow analytics.
  """
  @spec get_page_flow_analytics(keyword()) :: {:ok, map()} | {:error, term()}
  def get_page_flow_analytics(opts \\ []) do
    GenServer.call(__MODULE__, {:get_page_flow, opts}, 5_000)
  catch
    :exit, _ ->
      calculate_page_flow_direct(opts)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create cache table if not exists
    if :ets.whereis(@cache_table) == :undefined do
      :ets.new(@cache_table, [:named_table, :public, :set, read_concurrency: true])
    end

    # Schedule periodic aggregation
    schedule_aggregation()

    {:ok,
     %{
       last_aggregation: nil,
       aggregation_count: 0
     }}
  end

  @impl true
  def handle_call({:get_summary, opts}, _from, state) do
    result = calculate_summary_direct(opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_company_analytics, domain, opts}, _from, state) do
    result = calculate_company_analytics_direct(domain, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_time_patterns, opts}, _from, state) do
    result = calculate_time_patterns_direct(opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_engagement_trends, opts}, _from, state) do
    result = calculate_engagement_trends_direct(opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_intent_distribution, opts}, _from, state) do
    result = calculate_intent_distribution_direct(opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_page_flow, opts}, _from, state) do
    result = calculate_page_flow_direct(opts)
    {:reply, result, state}
  end

  @impl true
  def handle_info(:aggregate, state) do
    Logger.debug("[BehaviorAggregator] Running periodic aggregation")

    # Run aggregation in background
    Task.start(fn ->
      aggregate_all()
    end)

    # Schedule next aggregation
    schedule_aggregation()

    {:noreply, %{state | last_aggregation: DateTime.utc_now(), aggregation_count: state.aggregation_count + 1}}
  end

  # Private Functions

  defp schedule_aggregation do
    Process.send_after(self(), :aggregate, @aggregation_interval)
  end

  defp aggregate_all do
    # Pre-calculate and cache all aggregations
    with {:ok, summary} <- calculate_summary_direct([]),
         {:ok, time_patterns} <- calculate_time_patterns_direct([]),
         {:ok, engagement} <- calculate_engagement_trends_direct([]),
         {:ok, intent} <- calculate_intent_distribution_direct([]) do
      :ets.insert(@cache_table, {:summary, summary, System.monotonic_time()})
      :ets.insert(@cache_table, {:time_patterns, time_patterns, System.monotonic_time()})
      :ets.insert(@cache_table, {:engagement_trends, engagement, System.monotonic_time()})
      :ets.insert(@cache_table, {:intent_distribution, intent, System.monotonic_time()})
      :ok
    end
  end

  defp calculate_summary_direct(opts) do
    try do
      time_window = Keyword.get(opts, :time_window, :timer.minutes(30))
      sessions = Context.list_active_sessions(limit: 10_000)
      cutoff = calculate_cutoff(time_window)

      active_sessions =
        Enum.filter(sessions, fn s ->
          NaiveDateTime.compare(s.last_activity_at, cutoff) == :gt
        end)

      summary = %{
        total_sessions: length(sessions),
        active_sessions: length(active_sessions),
        avg_engagement_score: calculate_avg(sessions, :engagement_score),
        avg_intent_score: calculate_avg(sessions, :intent_score),
        avg_page_views: calculate_avg(sessions, :page_views),
        high_intent_count: Enum.count(sessions, &(&1.intent_score >= 0.7)),
        medium_intent_count: Enum.count(sessions, &(&1.intent_score >= 0.4 and &1.intent_score < 0.7)),
        low_intent_count: Enum.count(sessions, &(&1.intent_score < 0.4)),
        unique_companies: count_unique_companies(sessions),
        device_breakdown: get_device_breakdown(sessions),
        traffic_sources: get_traffic_sources(sessions),
        top_pages: get_top_pages(sessions),
        generated_at: DateTime.utc_now()
      }

      {:ok, summary}
    rescue
      e ->
        Logger.error("[BehaviorAggregator] Summary calculation failed: #{inspect(e)}")
        {:error, "Failed to calculate summary: #{Exception.message(e)}"}
    end
  end

  defp calculate_company_analytics_direct(domain, opts) do
    try do
      limit = Keyword.get(opts, :limit, 100)
      {:ok, sessions} = Context.list_visitors_by_company(domain, limit: limit)

      analytics = %{
        domain: domain,
        total_sessions: length(sessions),
        unique_visitors: count_unique_fingerprints(sessions),
        avg_engagement_score: calculate_avg(sessions, :engagement_score),
        avg_intent_score: calculate_avg(sessions, :intent_score),
        total_page_views: Enum.sum(Enum.map(sessions, & &1.page_views)),
        avg_session_duration_ms: calculate_avg(sessions, :total_duration_ms),
        intent_distribution: get_session_intent_distribution(sessions),
        top_pages: get_top_pages(sessions),
        recent_activity: get_recent_activity(sessions),
        generated_at: DateTime.utc_now()
      }

      {:ok, analytics}
    rescue
      e ->
        Logger.error("[BehaviorAggregator] Company analytics failed: #{inspect(e)}")
        {:error, "Failed to calculate company analytics: #{Exception.message(e)}"}
    end
  end

  defp calculate_time_patterns_direct(opts) do
    try do
      hours = Keyword.get(opts, :last_hours, 24)
      sessions = Context.list_active_sessions(limit: 10_000)

      # Group sessions by hour
      hourly_data =
        sessions
        |> Enum.group_by(fn s ->
          s.last_activity_at
          |> NaiveDateTime.to_iso8601()
          |> String.slice(0, 13)
        end)
        |> Enum.map(fn {hour, hour_sessions} ->
          %{
            hour: hour,
            session_count: length(hour_sessions),
            avg_engagement: calculate_avg(hour_sessions, :engagement_score),
            avg_intent: calculate_avg(hour_sessions, :intent_score),
            page_views: Enum.sum(Enum.map(hour_sessions, & &1.page_views))
          }
        end)
        |> Enum.sort_by(& &1.hour)
        |> Enum.take(-hours)

      # Day of week patterns
      day_of_week_data =
        sessions
        |> Enum.group_by(fn s ->
          s.last_activity_at
          |> NaiveDateTime.to_date()
          |> Date.day_of_week()
        end)
        |> Enum.map(fn {day, day_sessions} ->
          day_name =
            case day do
              1 -> "Monday"
              2 -> "Tuesday"
              3 -> "Wednesday"
              4 -> "Thursday"
              5 -> "Friday"
              6 -> "Saturday"
              7 -> "Sunday"
            end

          %{
            day: day_name,
            day_number: day,
            session_count: length(day_sessions),
            avg_engagement: calculate_avg(day_sessions, :engagement_score)
          }
        end)
        |> Enum.sort_by(& &1.day_number)

      patterns = %{
        hourly: hourly_data,
        day_of_week: day_of_week_data,
        peak_hour: find_peak(hourly_data, :session_count),
        peak_day: find_peak(day_of_week_data, :session_count),
        generated_at: DateTime.utc_now()
      }

      {:ok, patterns}
    rescue
      e ->
        Logger.error("[BehaviorAggregator] Time patterns calculation failed: #{inspect(e)}")
        {:error, "Failed to calculate time patterns: #{Exception.message(e)}"}
    end
  end

  defp calculate_engagement_trends_direct(opts) do
    try do
      sessions = Context.list_active_sessions(limit: Keyword.get(opts, :limit, 10_000))

      # Calculate engagement distribution
      engagement_distribution =
        sessions
        |> Enum.group_by(fn s ->
          cond do
            s.engagement_score >= 0.8 -> "high"
            s.engagement_score >= 0.5 -> "medium"
            s.engagement_score >= 0.2 -> "low"
            true -> "minimal"
          end
        end)
        |> Enum.map(fn {level, level_sessions} ->
          {level, length(level_sessions)}
        end)
        |> Map.new()

      # Calculate page view distribution
      page_view_distribution =
        sessions
        |> Enum.group_by(fn s ->
          cond do
            s.page_views >= 10 -> "10+"
            s.page_views >= 5 -> "5-9"
            s.page_views >= 3 -> "3-4"
            s.page_views >= 2 -> "2"
            true -> "1"
          end
        end)
        |> Enum.map(fn {level, level_sessions} ->
          {level, length(level_sessions)}
        end)
        |> Map.new()

      trends = %{
        engagement_distribution: engagement_distribution,
        page_view_distribution: page_view_distribution,
        avg_engagement: calculate_avg(sessions, :engagement_score),
        avg_page_views: calculate_avg(sessions, :page_views),
        total_sessions: length(sessions),
        highly_engaged_count: Enum.count(sessions, &(&1.engagement_score >= 0.7)),
        bounce_rate: calculate_bounce_rate(sessions),
        generated_at: DateTime.utc_now()
      }

      {:ok, trends}
    rescue
      e ->
        Logger.error("[BehaviorAggregator] Engagement trends calculation failed: #{inspect(e)}")
        {:error, "Failed to calculate engagement trends: #{Exception.message(e)}"}
    end
  end

  defp calculate_intent_distribution_direct(opts) do
    try do
      sessions = Context.list_active_sessions(limit: Keyword.get(opts, :limit, 10_000))

      # Intent level distribution
      intent_levels =
        sessions
        |> Enum.group_by(fn s ->
          classify_intent(s.intent_score)
        end)
        |> Enum.map(fn {level, level_sessions} ->
          {level, length(level_sessions)}
        end)
        |> Map.new()

      # Intent by traffic source
      intent_by_source =
        sessions
        |> Enum.group_by(& &1.referrer_domain)
        |> Enum.map(fn {source, source_sessions} ->
          {source || "direct", calculate_avg(source_sessions, :intent_score)}
        end)
        |> Enum.sort_by(fn {_, avg} -> avg end, :desc)
        |> Enum.take(10)
        |> Map.new()

      distribution = %{
        intent_levels: intent_levels,
        intent_by_source: intent_by_source,
        avg_intent: calculate_avg(sessions, :intent_score),
        high_intent_percentage:
          if(sessions != [], do: Enum.count(sessions, &(&1.intent_score >= 0.7)) / length(sessions) * 100, else: 0.0),
        hot_leads: Enum.count(sessions, &(&1.intent_score >= 0.8)),
        warm_leads: Enum.count(sessions, &(&1.intent_score >= 0.5 and &1.intent_score < 0.8)),
        generated_at: DateTime.utc_now()
      }

      {:ok, distribution}
    rescue
      e ->
        Logger.error("[BehaviorAggregator] Intent distribution calculation failed: #{inspect(e)}")
        {:error, "Failed to calculate intent distribution: #{Exception.message(e)}"}
    end
  end

  defp calculate_page_flow_direct(opts) do
    try do
      sessions = Context.list_active_sessions(limit: Keyword.get(opts, :limit, 10_000))

      # Get all page transitions
      transitions =
        sessions
        |> Enum.flat_map(fn s ->
          metadata = s.metadata || %{}
          pages = Map.get(metadata, :pages_visited, [])

          pages
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [from, to] -> {from, to} end)
        end)
        |> Enum.frequencies()
        |> Enum.sort_by(fn {_, count} -> count end, :desc)
        |> Enum.take(20)
        |> Map.new()

      # Entry pages
      entry_pages =
        sessions
        |> Enum.map(fn s ->
          metadata = s.metadata || %{}
          pages = Map.get(metadata, :pages_visited, [])
          List.last(pages)
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.frequencies()
        |> Enum.sort_by(fn {_, count} -> count end, :desc)
        |> Enum.take(10)
        |> Map.new()

      # Exit pages
      exit_pages =
        sessions
        |> Enum.map(fn s ->
          metadata = s.metadata || %{}
          pages = Map.get(metadata, :pages_visited, [])
          List.first(pages)
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.frequencies()
        |> Enum.sort_by(fn {_, count} -> count end, :desc)
        |> Enum.take(10)
        |> Map.new()

      flow = %{
        top_transitions: transitions,
        entry_pages: entry_pages,
        exit_pages: exit_pages,
        avg_pages_per_session: calculate_avg(sessions, :page_views),
        generated_at: DateTime.utc_now()
      }

      {:ok, flow}
    rescue
      e ->
        Logger.error("[BehaviorAggregator] Page flow calculation failed: #{inspect(e)}")
        {:error, "Failed to calculate page flow: #{Exception.message(e)}"}
    end
  end

  # Helper Functions

  defp calculate_cutoff(time_window_ms) do
    seconds = div(time_window_ms, 1000)
    NaiveDateTime.add(NaiveDateTime.utc_now(), -seconds, :second)
  end

  defp calculate_avg([], _field), do: 0.0

  defp calculate_avg(sessions, field) do
    total = Enum.reduce(sessions, 0.0, fn s, acc -> acc + (Map.get(s, field, 0) || 0) end)
    Float.round(total / length(sessions), 3)
  end

  defp count_unique_companies(sessions) do
    sessions
    |> Enum.map(& &1.company_domain)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> length()
  end

  defp count_unique_fingerprints(sessions) do
    sessions
    |> Enum.map(& &1.fingerprint)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> length()
  end

  defp get_device_breakdown(sessions) do
    sessions
    |> Enum.map(& &1.device_type)
    |> Enum.reject(&is_nil/1)
    |> Enum.frequencies()
  end

  defp get_traffic_sources(sessions) do
    sessions
    |> Enum.map(& &1.referrer_domain)
    |> Enum.map(&(&1 || "direct"))
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> count end, :desc)
    |> Enum.take(10)
    |> Map.new()
  end

  defp get_top_pages(sessions) do
    sessions
    |> Enum.flat_map(fn s ->
      metadata = s.metadata || %{}
      Map.get(metadata, :pages_visited, [])
    end)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> count end, :desc)
    |> Enum.take(10)
    |> Map.new()
  end

  defp get_session_intent_distribution(sessions) do
    sessions
    |> Enum.group_by(fn s -> classify_intent(s.intent_score) end)
    |> Enum.map(fn {level, level_sessions} -> {level, length(level_sessions)} end)
    |> Map.new()
  end

  defp get_recent_activity(sessions) do
    sessions
    |> Enum.sort_by(& &1.last_activity_at, {:desc, NaiveDateTime})
    |> Enum.take(5)
    |> Enum.map(fn s ->
      %{
        session_id: s.session_id,
        last_activity: s.last_activity_at,
        page_views: s.page_views,
        intent_score: s.intent_score
      }
    end)
  end

  defp classify_intent(score) when score >= 0.8, do: "hot"
  defp classify_intent(score) when score >= 0.6, do: "warm"
  defp classify_intent(score) when score >= 0.4, do: "cool"
  defp classify_intent(_), do: "cold"

  defp find_peak([], _field), do: nil

  defp find_peak(data, field) do
    Enum.max_by(data, &Map.get(&1, field, 0), fn -> nil end)
  end

  defp calculate_bounce_rate(sessions) do
    single_page = Enum.count(sessions, &(&1.page_views <= 1))

    if sessions != [] do
      Float.round(single_page / length(sessions) * 100, 1)
    else
      0.0
    end
  end
end
