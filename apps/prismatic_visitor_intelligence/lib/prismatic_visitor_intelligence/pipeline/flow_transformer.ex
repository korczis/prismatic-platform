defmodule PrismaticVisitorIntelligence.Pipeline.FlowTransformer do
  @moduledoc """
  Flow-based data transformation pipeline for visitor analytics.

  Provides parallel data processing with automatic partitioning,
  windowing, and aggregation for real-time analytics computation.

  ## Architecture

  ```
  Events
    │
    ▼
  ┌─────────────────────────────────────────────────────────────────────┐
  │                     FLOW TRANSFORMER                                 │
  ├─────────────────────────────────────────────────────────────────────┤
  │                                                                      │
  │  ┌────────────────────────────────────────────────────────────────┐│
  │  │                   from_enumerable/1                            ││
  │  │  - Creates parallel flow from event list                       ││
  │  │  - Configurable stages (default: System.schedulers_online())   ││
  │  └────────────────────────────────────────────────────────────────┘│
  │                              │                                      │
  │                              ▼                                      │
  │  ┌────────────────────────────────────────────────────────────────┐│
  │  │                   Transformations                               ││
  │  │  - filter/2: Remove invalid events                             ││
  │  │  - map/2: Transform event data                                 ││
  │  │  - partition/2: Group by session/company/page                  ││
  │  └────────────────────────────────────────────────────────────────┘│
  │                              │                                      │
  │                              ▼                                      │
  │  ┌────────────────────────────────────────────────────────────────┐│
  │  │                   Aggregations                                  ││
  │  │  - reduce/3: Aggregate metrics per partition                   ││
  │  │  - emit/1: Emit intermediate/final results                     ││
  │  └────────────────────────────────────────────────────────────────┘│
  │                              │                                      │
  │                              ▼                                      │
  │  ┌────────────────────────────────────────────────────────────────┐│
  │  │                   Window Operations                             ││
  │  │  - Tumbling windows (1 minute, 5 minute, 1 hour)               ││
  │  │  - Sliding windows for moving averages                         ││
  │  │  - Session windows for visitor tracking                        ││
  │  └────────────────────────────────────────────────────────────────┘│
  │                                                                      │
  └─────────────────────────────────────────────────────────────────────┘
    │
    ▼
  Analytics Results
  ```

  ## Features

  - **Parallel Processing**: Utilizes all CPU cores
  - **Backpressure**: GenStage-based flow control
  - **Windowing**: Time-based aggregation windows
  - **Partitioning**: Efficient grouping by key
  - **Composable**: Chain transformations fluently
  """

  require Logger

  alias PrismaticVisitorIntelligence.Scoring.{EngagementScorer, IntentAnalyzer}

  @default_stages System.schedulers_online()
  @default_max_demand 1000

  @type analytics_result :: %{
          total_events: non_neg_integer(),
          unique_sessions: non_neg_integer(),
          unique_companies: non_neg_integer(),
          page_views_by_path: map(),
          engagement_distribution: map(),
          intent_distribution: map(),
          top_referrers: [map()],
          top_pages: [map()],
          processing_time_ms: non_neg_integer()
        }

  # Public API

  @doc """
  Process a batch of events for analytics.

  ## Examples

      {:ok, analytics} = FlowTransformer.process_analytics_batch(events)

  """
  @spec process_analytics_batch([map()]) :: {:ok, analytics_result()} | {:error, term()}
  def process_analytics_batch(events) when is_list(events) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result =
        events
        |> from_enumerable()
        |> filter_valid_events()
        |> transform_events()
        |> compute_analytics()

      duration = System.monotonic_time(:millisecond) - start_time

      analytics = Map.put(result, :processing_time_ms, duration)

      emit_analytics_telemetry(analytics)

      {:ok, analytics}
    rescue
      error ->
        Logger.error("[FlowTransformer] Analytics processing failed: #{inspect(error)}")
        {:error, error}
    end
  end

  @doc """
  Create a Flow from an enumerable with default configuration.

  ## Examples

      flow = FlowTransformer.from_enumerable(events)
      |> FlowTransformer.filter_valid_events()
      |> Enum.to_list()

  """
  @spec from_enumerable(Enumerable.t(), keyword()) :: Flow.t()
  def from_enumerable(enumerable, opts \\ []) do
    stages = Keyword.get(opts, :stages, @default_stages)
    max_demand = Keyword.get(opts, :max_demand, @default_max_demand)

    Flow.from_enumerable(enumerable,
      stages: stages,
      max_demand: max_demand
    )
  end

  @doc """
  Filter out invalid events.
  """
  @spec filter_valid_events(Flow.t()) :: Flow.t()
  def filter_valid_events(flow) do
    Flow.filter(flow, fn event ->
      is_map(event) and
        Map.has_key?(event, :ip_address) and
        Map.has_key?(event, :page_url)
    end)
  end

  @doc """
  Transform events with enrichment data.
  """
  @spec transform_events(Flow.t()) :: Flow.t()
  def transform_events(flow) do
    Flow.map(flow, fn event ->
      event
      |> add_computed_fields()
      |> add_scoring()
    end)
  end

  @doc """
  Partition flow by session_id.
  """
  @spec partition_by_session(Flow.t()) :: Flow.t()
  def partition_by_session(flow) do
    Flow.partition(flow, key: fn event -> Map.get(event, :session_id, "unknown") end)
  end

  @doc """
  Partition flow by company_id.
  """
  @spec partition_by_company(Flow.t()) :: Flow.t()
  def partition_by_company(flow) do
    Flow.partition(flow, key: fn event -> Map.get(event, :company_id, "unknown") end)
  end

  @doc """
  Partition flow by page path.
  """
  @spec partition_by_page(Flow.t()) :: Flow.t()
  def partition_by_page(flow) do
    Flow.partition(flow, key: fn event ->
      case Map.get(event, :page_url) do
        nil -> "/"
        url -> URI.parse(url).path || "/"
      end
    end)
  end

  @doc """
  Compute session aggregates.
  """
  @spec aggregate_sessions(Flow.t()) :: Flow.t()
  def aggregate_sessions(flow) do
    flow
    |> partition_by_session()
    |> Flow.reduce(fn -> %{} end, fn event, acc ->
      session_id = Map.get(event, :session_id)

      session = Map.get(acc, session_id, %{
        session_id: session_id,
        page_views: 0,
        first_seen: Map.get(event, :timestamp),
        last_seen: Map.get(event, :timestamp),
        pages: [],
        engagement_scores: [],
        intent_scores: []
      })

      updated_session = %{session |
        page_views: session.page_views + 1,
        last_seen: max_timestamp(session.last_seen, Map.get(event, :timestamp)),
        pages: [Map.get(event, :page_url) | session.pages] |> Enum.take(100),
        engagement_scores: [Map.get(event, :engagement_score) | session.engagement_scores] |> Enum.take(100),
        intent_scores: [Map.get(event, :intent_score) | session.intent_scores] |> Enum.take(100)
      }

      Map.put(acc, session_id, updated_session)
    end)
  end

  @doc """
  Compute page analytics.
  """
  @spec aggregate_pages(Flow.t()) :: Flow.t()
  def aggregate_pages(flow) do
    flow
    |> partition_by_page()
    |> Flow.reduce(fn -> %{} end, fn event, acc ->
      path = get_page_path(Map.get(event, :page_url))

      page_stats = Map.get(acc, path, %{
        path: path,
        views: 0,
        unique_sessions: MapSet.new(),
        avg_time_on_page: 0.0,
        bounce_count: 0
      })

      updated_stats = %{page_stats |
        views: page_stats.views + 1,
        unique_sessions: MapSet.put(page_stats.unique_sessions, Map.get(event, :session_id))
      }

      Map.put(acc, path, updated_stats)
    end)
  end

  @doc """
  Calculate real-time metrics from a batch.
  """
  @spec calculate_realtime_metrics([map()]) :: map()
  def calculate_realtime_metrics(events) do
    events
    |> from_enumerable(stages: 4)
    |> Flow.reduce(fn -> init_metrics() end, &accumulate_metrics/2)
    |> Flow.emit(:state)
    |> Enum.reduce(init_metrics(), &merge_metrics/2)
  end

  # Private functions

  defp compute_analytics(flow) do
    events = Enum.to_list(flow)

    %{
      total_events: length(events),
      unique_sessions: events |> Enum.map(&Map.get(&1, :session_id)) |> Enum.uniq() |> length(),
      unique_companies: events |> Enum.map(&Map.get(&1, :company_id)) |> Enum.reject(&is_nil/1) |> Enum.uniq() |> length(),
      page_views_by_path: compute_page_views(events),
      engagement_distribution: compute_engagement_distribution(events),
      intent_distribution: compute_intent_distribution(events),
      top_referrers: compute_top_referrers(events),
      top_pages: compute_top_pages(events)
    }
  end

  defp add_computed_fields(event) do
    event
    |> Map.put_new(:page_path, get_page_path(Map.get(event, :page_url)))
    |> Map.put_new(:referrer_domain, get_domain(Map.get(event, :referrer)))
    |> Map.put_new(:hour_of_day, get_hour(Map.get(event, :timestamp)))
    |> Map.put_new(:day_of_week, get_day_of_week(Map.get(event, :timestamp)))
  end

  defp add_scoring(event) do
    engagement_score = EngagementScorer.calculate(event)
    intent_score = IntentAnalyzer.calculate(event)

    event
    |> Map.put(:engagement_score, engagement_score)
    |> Map.put(:intent_score, intent_score)
  rescue
    _ ->
      event
      |> Map.put(:engagement_score, 0.0)
      |> Map.put(:intent_score, 0.0)
  end

  defp compute_page_views(events) do
    events
    |> Enum.group_by(&get_page_path(Map.get(&1, :page_url)))
    |> Enum.map(fn {path, evts} -> {path, length(evts)} end)
    |> Enum.into(%{})
  end

  defp compute_engagement_distribution(events) do
    events
    |> Enum.map(&Map.get(&1, :engagement_score))
    |> Enum.reject(&is_nil/1)
    |> Enum.group_by(&score_bucket/1)
    |> Enum.map(fn {bucket, scores} -> {bucket, length(scores)} end)
    |> Enum.into(%{})
  end

  defp compute_intent_distribution(events) do
    events
    |> Enum.map(&Map.get(&1, :intent_score))
    |> Enum.reject(&is_nil/1)
    |> Enum.group_by(&score_bucket/1)
    |> Enum.map(fn {bucket, scores} -> {bucket, length(scores)} end)
    |> Enum.into(%{})
  end

  defp compute_top_referrers(events) do
    events
    |> Enum.map(&get_domain(Map.get(&1, :referrer)))
    |> Enum.reject(&is_nil/1)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_domain, count} -> -count end)
    |> Enum.take(10)
    |> Enum.map(fn {domain, count} -> %{domain: domain, count: count} end)
  end

  defp compute_top_pages(events) do
    events
    |> Enum.map(&get_page_path(Map.get(&1, :page_url)))
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_path, count} -> -count end)
    |> Enum.take(10)
    |> Enum.map(fn {path, count} -> %{path: path, count: count} end)
  end

  defp score_bucket(score) when is_float(score) do
    cond do
      score < 0.2 -> "0-20%"
      score < 0.4 -> "20-40%"
      score < 0.6 -> "40-60%"
      score < 0.8 -> "60-80%"
      true -> "80-100%"
    end
  end

  defp score_bucket(_), do: "unknown"

  defp get_page_path(nil), do: "/"

  defp get_page_path(url) when is_binary(url) do
    URI.parse(url).path || "/"
  end

  defp get_domain(nil), do: nil

  defp get_domain(url) when is_binary(url) do
    URI.parse(url).host
  end

  defp get_hour(nil), do: 0

  defp get_hour(%DateTime{} = dt), do: dt.hour

  defp get_hour(_), do: 0

  defp get_day_of_week(nil), do: 0

  defp get_day_of_week(%DateTime{} = dt) do
    Date.day_of_week(DateTime.to_date(dt))
  end

  defp get_day_of_week(_), do: 0

  defp max_timestamp(nil, ts), do: ts
  defp max_timestamp(ts, nil), do: ts

  defp max_timestamp(%DateTime{} = ts1, %DateTime{} = ts2) do
    if DateTime.compare(ts1, ts2) == :gt, do: ts1, else: ts2
  end

  defp max_timestamp(ts1, _ts2), do: ts1

  defp init_metrics do
    %{
      total_events: 0,
      unique_sessions: MapSet.new(),
      unique_ips: MapSet.new(),
      page_views: %{},
      total_engagement: 0.0,
      total_intent: 0.0
    }
  end

  defp accumulate_metrics(event, metrics) do
    %{metrics |
      total_events: metrics.total_events + 1,
      unique_sessions: MapSet.put(metrics.unique_sessions, Map.get(event, :session_id)),
      unique_ips: MapSet.put(metrics.unique_ips, Map.get(event, :ip_address)),
      total_engagement: metrics.total_engagement + (Map.get(event, :engagement_score, 0.0)),
      total_intent: metrics.total_intent + (Map.get(event, :intent_score, 0.0))
    }
  end

  defp merge_metrics(m1, m2) do
    %{
      total_events: m1.total_events + m2.total_events,
      unique_sessions: MapSet.union(m1.unique_sessions, m2.unique_sessions),
      unique_ips: MapSet.union(m1.unique_ips, m2.unique_ips),
      page_views: Map.merge(m1.page_views, m2.page_views, fn _k, v1, v2 -> v1 + v2 end),
      total_engagement: m1.total_engagement + m2.total_engagement,
      total_intent: m1.total_intent + m2.total_intent
    }
  end

  defp emit_analytics_telemetry(analytics) do
    :telemetry.execute(
      [:prismatic, :visitor_intelligence, :flow, :analytics],
      %{
        total_events: analytics.total_events,
        unique_sessions: analytics.unique_sessions,
        processing_time_ms: analytics.processing_time_ms
      },
      %{}
    )
  end
end
