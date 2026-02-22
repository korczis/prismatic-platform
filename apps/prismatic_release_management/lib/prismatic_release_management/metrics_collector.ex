defmodule PrismaticReleaseManagement.MetricsCollector do
  @moduledoc """
  Comprehensive metrics collection for release management operations.

  Collects, stores, and analyzes metrics across the entire release lifecycle
  including version management, quality gates, Git operations, and overall
  release performance. Provides insights for continuous improvement.

  ## Metric Categories

  * **Release Metrics** - Frequency, duration, success rates
  * **Quality Metrics** - Quality gate scores, failure patterns
  * **Performance Metrics** - Execution times, resource usage
  * **Git Metrics** - Commit frequency, change patterns
  * **Team Metrics** - Author contributions, collaboration patterns

  ## Storage

  Metrics are stored in ETS tables with periodic persistence to disk
  for durability across restarts. Historical data is maintained for
  trend analysis and performance optimization.

  """
  use GenServer

  require Logger

  alias PrismaticReleaseManagement.Telemetry

  @type metric :: %{
          name: String.t(),
          value: number(),
          timestamp: DateTime.t(),
          tags: map(),
          metadata: map()
        }

  @type aggregated_metric :: %{
          name: String.t(),
          count: non_neg_integer(),
          min: number(),
          max: number(),
          avg: float(),
          sum: number(),
          percentiles: map(),
          period: atom()
        }

  # ETS table names
  @metrics_table :release_metrics
  @aggregates_table :release_aggregates
  @events_table :release_events

  # Metrics persistence file
  @metrics_file "priv/release_management/metrics.json"

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the metrics collector GenServer.

  ## Examples

      iex> {:ok, pid} = PrismaticReleaseManagement.MetricsCollector.start_link([])
      iex> is_pid(pid)
      true

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record a metric value with tags and metadata.

  ## Parameters

  * `name` - Metric name (string)
  * `value` - Numeric value
  * `tags` - Classification tags (map)
  * `metadata` - Additional context (map)

  ## Returns

  * `:ok` - Metric recorded successfully
  * `{:error, reason}` - Recording failed

  ## Examples

      # Record release duration
      :ok = MetricsCollector.record_metric(
        "release.duration",
        120.5,
        %{version_type: :patch, success: true},
        %{version: "1.0.1", commit_count: 15}
      )

      # Record quality score
      :ok = MetricsCollector.record_metric(
        "quality.score",
        0.95,
        %{category: :overall, strict: true},
        %{failed_gates: [], warning_count: 2}
      )

  """
  @spec record_metric(String.t(), number(), map(), map()) :: :ok | {:error, term()}
  def record_metric(name, value, tags \\ %{}, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:record_metric, name, value, tags, metadata})
  end

  @doc """
  Collect comprehensive release metrics for a time period.

  ## Parameters

  * `period` - Time period (`:day`, `:week`, `:month`, `:year`, `:all`)
  * `options` - Collection options

  ## Options

  * `:categories` - Specific metric categories to collect
  * `:include_raw` - Include raw metric data (default: false)
  * `:aggregation` - Aggregation level (`:summary`, `:detailed`)

  ## Returns

  * `{:ok, metrics}` - Collected metrics data
  * `{:error, reason}` - Collection failed

  ## Examples

      # Get monthly metrics
      {:ok, metrics} = MetricsCollector.collect_metrics(:month)

      # Get detailed weekly metrics with raw data
      {:ok, metrics} = MetricsCollector.collect_metrics(:week, %{
        include_raw: true,
        aggregation: :detailed
      })

  """
  @spec collect_metrics(atom(), map()) :: {:ok, map()} | {:error, term()}
  def collect_metrics(period, options \\ %{}) do
    GenServer.call(__MODULE__, {:collect_metrics, period, options})
  end

  @doc """
  Get aggregated metrics for specific metric names.

  ## Parameters

  * `metric_names` - List of metric names to aggregate
  * `period` - Time period for aggregation
  * `options` - Aggregation options

  ## Returns

  * `{:ok, aggregated_metrics}` - Aggregated metric data
  * `{:error, reason}` - Aggregation failed

  ## Examples

      # Get release duration aggregates
      {:ok, aggregates} = MetricsCollector.get_aggregates(
        ["release.duration", "quality.score"],
        :week
      )

  """
  @spec get_aggregates([String.t()], atom(), map()) :: {:ok, [aggregated_metric()]} | {:error, term()}
  def get_aggregates(metric_names, period, options \\ %{}) do
    GenServer.call(__MODULE__, {:get_aggregates, metric_names, period, options})
  end

  @doc """
  Record a release event with contextual information.

  ## Parameters

  * `event_type` - Type of event (`:release_started`, `:release_completed`, etc.)
  * `data` - Event data
  * `metadata` - Additional context

  ## Returns

  * `:ok` - Event recorded successfully
  * `{:error, reason}` - Recording failed

  ## Examples

      # Record release start
      :ok = MetricsCollector.record_event(
        :release_started,
        %{version: "1.0.1", version_type: :patch},
        %{initiator: "automated", branch: "main"}
      )

  """
  @spec record_event(atom(), map(), map()) :: :ok | {:error, term()}
  def record_event(event_type, data, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:record_event, event_type, data, metadata})
  end

  @doc """
  Get performance insights and recommendations.

  ## Parameters

  * `period` - Analysis period
  * `options` - Analysis options

  ## Returns

  * `{:ok, insights}` - Performance insights and recommendations
  * `{:error, reason}` - Analysis failed

  ## Examples

      {:ok, insights} = MetricsCollector.get_insights(:month)

  """
  @spec get_insights(atom(), map()) :: {:ok, map()} | {:error, term()}
  def get_insights(period, options \\ %{}) do
    GenServer.call(__MODULE__, {:get_insights, period, options})
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("Starting PrismaticReleaseManagement.MetricsCollector")

    # Create ETS tables
    :ets.new(@metrics_table, [:named_table, :public, :bag])
    :ets.new(@aggregates_table, [:named_table, :public, :set])
    :ets.new(@events_table, [:named_table, :public, :bag])

    # Load existing metrics from disk
    load_metrics_from_disk()

    # Schedule periodic tasks
    schedule_aggregation()
    schedule_persistence()

    state = %{
      metrics_count: 0,
      last_aggregation: DateTime.utc_now(),
      last_persistence: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:record_metric, name, value, tags, metadata}, _from, state) do
    metric = %{
      name: name,
      value: value,
      timestamp: DateTime.utc_now(),
      tags: tags,
      metadata: metadata
    }

    # Store in ETS
    :ets.insert(@metrics_table, {name, metric})

    # Emit telemetry event
    Telemetry.emit(
      [:release, :metrics, :recorded],
      %{value: value},
      %{name: name, tags: tags}
    )

    updated_state = %{state | metrics_count: state.metrics_count + 1}

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:collect_metrics, period, options}, _from, state) do
    case perform_metrics_collection(period, options) do
      {:ok, metrics} -> {:reply, {:ok, metrics}, state}
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_aggregates, metric_names, period, options}, _from, state) do
    case compute_aggregates(metric_names, period, options) do
      {:ok, aggregates} -> {:reply, {:ok, aggregates}, state}
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:record_event, event_type, data, metadata}, _from, state) do
    event = %{
      event_type: event_type,
      data: data,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    }

    :ets.insert(@events_table, {event_type, event})

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get_insights, period, options}, _from, state) do
    case generate_insights(period, options) do
      {:ok, insights} -> {:reply, {:ok, insights}, state}
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_info(:aggregate_metrics, state) do
    Logger.debug("Running metric aggregation")
    perform_metric_aggregation()
    schedule_aggregation()

    updated_state = %{state | last_aggregation: DateTime.utc_now()}
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:persist_metrics, state) do
    Logger.debug("Persisting metrics to disk")
    persist_metrics_to_disk()
    schedule_persistence()

    updated_state = %{state | last_persistence: DateTime.utc_now()}
    {:noreply, updated_state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec perform_metrics_collection(atom(), map()) :: {:ok, map()} | {:error, term()}
  defp perform_metrics_collection(period, options) do
    time_range = get_time_range(period)
    categories = Map.get(options, :categories, :all)
    include_raw = Map.get(options, :include_raw, false)

    # Collect raw metrics within time range
    raw_metrics = collect_raw_metrics(time_range, categories)

    # Compute aggregations
    aggregated_metrics = aggregate_metrics_by_category(raw_metrics)

    # Build comprehensive metrics response
    metrics = %{
      period: period,
      time_range: time_range,
      total_metrics: length(raw_metrics),
      categories: Map.keys(aggregated_metrics),
      aggregated: aggregated_metrics,
      insights: generate_quick_insights(aggregated_metrics),
      timestamp: DateTime.utc_now()
    }

    # Optionally include raw data
    final_metrics = if include_raw do
      Map.put(metrics, :raw_data, raw_metrics)
    else
      metrics
    end

    {:ok, final_metrics}
  end

  @spec get_time_range(atom()) :: {DateTime.t(), DateTime.t()}
  defp get_time_range(:all) do
    # Return very wide range for all-time metrics
    {DateTime.from_unix!(0), DateTime.utc_now()}
  end

  defp get_time_range(period) do
    now = DateTime.utc_now()

    days_back = case period do
      :day -> 1
      :week -> 7
      :month -> 30
      :year -> 365
      _ -> 7  # Default to week
    end

    start_time = DateTime.add(now, -days_back * 24 * 60 * 60, :second)
    {start_time, now}
  end

  @spec collect_raw_metrics({DateTime.t(), DateTime.t()}, atom() | [String.t()]) :: [metric()]
  defp collect_raw_metrics({start_time, end_time}, categories) do
    :ets.tab2list(@metrics_table)
    |> Enum.map(fn {_name, metric} -> metric end)
    |> Enum.filter(fn metric ->
      DateTime.compare(metric.timestamp, start_time) != :lt and
      DateTime.compare(metric.timestamp, end_time) != :gt
    end)
    |> maybe_filter_categories(categories)
  end

  @spec maybe_filter_categories([metric()], atom() | [String.t()]) :: [metric()]
  defp maybe_filter_categories(metrics, :all), do: metrics

  defp maybe_filter_categories(metrics, categories) when is_list(categories) do
    category_set = MapSet.new(categories)
    Enum.filter(metrics, fn metric ->
      metric_category = extract_metric_category(metric.name)
      MapSet.member?(category_set, metric_category)
    end)
  end

  @spec extract_metric_category(String.t()) :: String.t()
  defp extract_metric_category(metric_name) do
    metric_name
    |> String.split(".")
    |> List.first()
    |> Kernel.||("unknown")
  end

  @spec aggregate_metrics_by_category([metric()]) :: map()
  defp aggregate_metrics_by_category(metrics) do
    metrics
    |> Enum.group_by(fn metric -> extract_metric_category(metric.name) end)
    |> Enum.map(fn {category, category_metrics} ->
      {category, compute_category_aggregates(category_metrics)}
    end)
    |> Enum.into(%{})
  end

  @spec compute_category_aggregates([metric()]) :: map()
  defp compute_category_aggregates(metrics) do
    values = Enum.map(metrics, & &1.value)
    count = length(values)

    if count > 0 do
      sorted_values = Enum.sort(values)

      %{
        count: count,
        min: Enum.min(values),
        max: Enum.max(values),
        avg: Enum.sum(values) / count,
        sum: Enum.sum(values),
        median: compute_median(sorted_values),
        p95: compute_percentile(sorted_values, 0.95),
        p99: compute_percentile(sorted_values, 0.99),
        latest: List.last(Enum.sort_by(metrics, & &1.timestamp)).value,
        first_seen: List.first(Enum.sort_by(metrics, & &1.timestamp)).timestamp,
        last_seen: List.last(Enum.sort_by(metrics, & &1.timestamp)).timestamp
      }
    else
      %{count: 0}
    end
  end

  @spec compute_median([number()]) :: float()
  defp compute_median([]), do: 0.0

  defp compute_median(sorted_values) do
    count = length(sorted_values)
    middle = div(count, 2)

    if rem(count, 2) == 0 do
      (Enum.at(sorted_values, middle - 1) + Enum.at(sorted_values, middle)) / 2
    else
      Enum.at(sorted_values, middle)
    end
  end

  @spec compute_percentile([number()], float()) :: float()
  defp compute_percentile([], _percentile), do: 0.0

  defp compute_percentile(sorted_values, percentile) do
    count = length(sorted_values)
    index = round(percentile * (count - 1))
    Enum.at(sorted_values, index) |> Kernel.||(0.0) |> Kernel.*(1.0)
  end

  @spec generate_quick_insights(map()) :: map()
  defp generate_quick_insights(aggregated_metrics) do
    insights = %{
      total_categories: map_size(aggregated_metrics),
      most_active_category: find_most_active_category(aggregated_metrics),
      performance_summary: summarize_performance(aggregated_metrics),
      trends: analyze_trends(aggregated_metrics)
    }

    insights
  end

  @spec find_most_active_category(map()) :: String.t() | nil
  defp find_most_active_category(aggregated_metrics) do
    aggregated_metrics
    |> Enum.max_by(fn {_category, metrics} -> Map.get(metrics, :count, 0) end, fn -> {nil, %{}} end)
    |> elem(0)
  end

  @spec summarize_performance(map()) :: map()
  defp summarize_performance(aggregated_metrics) do
    release_metrics = Map.get(aggregated_metrics, "release", %{})
    quality_metrics = Map.get(aggregated_metrics, "quality", %{})

    %{
      avg_release_duration: Map.get(release_metrics, :avg, 0.0),
      avg_quality_score: Map.get(quality_metrics, :avg, 0.0),
      release_count: Map.get(release_metrics, :count, 0),
      quality_checks: Map.get(quality_metrics, :count, 0)
    }
  end

  @spec analyze_trends(map()) :: map()
  defp analyze_trends(aggregated_metrics) do
    # Simplified trend analysis
    trends = Enum.map(aggregated_metrics, fn {category, metrics} ->
      trend = if Map.get(metrics, :count, 0) > 0 do
        :stable  # Simplified - would need historical comparison
      else
        :no_data
      end

      {category, trend}
    end)

    Enum.into(trends, %{})
  end

  @spec compute_aggregates([String.t()], atom(), map()) :: {:ok, [aggregated_metric()]} | {:error, term()}
  defp compute_aggregates(metric_names, period, _options) do
    time_range = get_time_range(period)

    aggregates = Enum.map(metric_names, fn metric_name ->
      metrics = collect_metrics_by_name(metric_name, time_range)
      compute_single_aggregate(metric_name, metrics, period)
    end)

    {:ok, aggregates}
  end

  @spec collect_metrics_by_name(String.t(), {DateTime.t(), DateTime.t()}) :: [metric()]
  defp collect_metrics_by_name(metric_name, {start_time, end_time}) do
    :ets.lookup(@metrics_table, metric_name)
    |> Enum.map(fn {_name, metric} -> metric end)
    |> Enum.filter(fn metric ->
      DateTime.compare(metric.timestamp, start_time) != :lt and
      DateTime.compare(metric.timestamp, end_time) != :gt
    end)
  end

  @spec compute_single_aggregate(String.t(), [metric()], atom()) :: aggregated_metric()
  defp compute_single_aggregate(metric_name, metrics, period) do
    values = Enum.map(metrics, & &1.value)
    count = length(values)

    base_aggregate = %{
      name: metric_name,
      count: count,
      period: period
    }

    if count > 0 do
      sorted_values = Enum.sort(values)

      Map.merge(base_aggregate, %{
        min: Enum.min(values),
        max: Enum.max(values),
        avg: Enum.sum(values) / count,
        sum: Enum.sum(values),
        percentiles: %{
          p50: compute_percentile(sorted_values, 0.50),
          p95: compute_percentile(sorted_values, 0.95),
          p99: compute_percentile(sorted_values, 0.99)
        }
      })
    else
      Map.merge(base_aggregate, %{
        min: 0,
        max: 0,
        avg: 0.0,
        sum: 0,
        percentiles: %{p50: 0.0, p95: 0.0, p99: 0.0}
      })
    end
  end

  @spec generate_insights(atom(), map()) :: {:ok, map()} | {:error, term()}
  defp generate_insights(period, _options) do
    time_range = get_time_range(period)
    raw_metrics = collect_raw_metrics(time_range, :all)
    events = collect_events(time_range)

    insights = %{
      period: period,
      summary: %{
        total_metrics: length(raw_metrics),
        total_events: length(events),
        time_range: time_range
      },
      performance: analyze_performance_trends(raw_metrics),
      quality: analyze_quality_trends(raw_metrics),
      reliability: analyze_reliability_patterns(events),
      recommendations: generate_recommendations(raw_metrics, events)
    }

    {:ok, insights}
  end

  @spec collect_events({DateTime.t(), DateTime.t()}) :: [map()]
  defp collect_events({start_time, end_time}) do
    :ets.tab2list(@events_table)
    |> Enum.map(fn {_event_type, event} -> event end)
    |> Enum.filter(fn event ->
      DateTime.compare(event.timestamp, start_time) != :lt and
      DateTime.compare(event.timestamp, end_time) != :gt
    end)
  end

  @spec analyze_performance_trends([metric()]) :: map()
  defp analyze_performance_trends(metrics) do
    duration_metrics = Enum.filter(metrics, fn metric ->
      String.contains?(metric.name, "duration") or String.contains?(metric.name, "time")
    end)

    if Enum.empty?(duration_metrics) do
      %{trend: :no_data, avg_duration: 0.0, recommendation: "No performance data available"}
    else
      values = Enum.map(duration_metrics, & &1.value)
      avg_duration = Enum.sum(values) / length(values)

      %{
        trend: :stable,  # Simplified
        avg_duration: avg_duration,
        count: length(duration_metrics),
        recommendation: performance_recommendation(avg_duration)
      }
    end
  end

  @spec performance_recommendation(float()) :: String.t()
  defp performance_recommendation(avg_duration) do
    cond do
      avg_duration > 300 -> "Consider optimizing release process - average duration is high"
      avg_duration > 120 -> "Release duration is acceptable but could be improved"
      true -> "Release performance is good"
    end
  end

  @spec analyze_quality_trends([metric()]) :: map()
  defp analyze_quality_trends(metrics) do
    quality_metrics = Enum.filter(metrics, fn metric ->
      String.starts_with?(metric.name, "quality")
    end)

    if Enum.empty?(quality_metrics) do
      %{trend: :no_data, avg_score: 0.0}
    else
      values = Enum.map(quality_metrics, & &1.value)
      avg_score = Enum.sum(values) / length(values)

      %{
        trend: :stable,  # Simplified
        avg_score: avg_score,
        count: length(quality_metrics),
        recommendation: quality_recommendation(avg_score)
      }
    end
  end

  @spec quality_recommendation(float()) :: String.t()
  defp quality_recommendation(avg_score) do
    cond do
      avg_score < 0.8 -> "Quality scores are below threshold - review quality gates"
      avg_score < 0.9 -> "Quality is acceptable but has room for improvement"
      true -> "Excellent quality scores - maintain current practices"
    end
  end

  @spec analyze_reliability_patterns([map()]) :: map()
  defp analyze_reliability_patterns(events) do
    failure_events = Enum.filter(events, fn event ->
      event.event_type == :release_failed or
      (Map.has_key?(event.data, :success) and not event.data.success)
    end)

    total_events = length(events)
    failure_count = length(failure_events)

    success_rate = if total_events > 0 do
      (total_events - failure_count) / total_events
    else
      1.0
    end

    %{
      success_rate: success_rate,
      total_attempts: total_events,
      failures: failure_count,
      reliability_trend: reliability_trend(success_rate)
    }
  end

  @spec reliability_trend(float()) :: atom()
  defp reliability_trend(success_rate) do
    cond do
      success_rate >= 0.95 -> :excellent
      success_rate >= 0.90 -> :good
      success_rate >= 0.80 -> :acceptable
      true -> :needs_attention
    end
  end

  @spec generate_recommendations([metric()], [map()]) :: [String.t()]
  defp generate_recommendations(metrics, events) do
    recommendations = []

    # Performance recommendations
    duration_metrics = Enum.filter(metrics, & String.contains?(&1.name, "duration"))
    recommendations = if not Enum.empty?(duration_metrics) do
      avg_duration = duration_metrics |> Enum.map(& &1.value) |> Enum.sum() |> Kernel./(length(duration_metrics))
      if avg_duration > 180 do
        ["Consider parallelizing quality gates to reduce release time" | recommendations]
      else
        recommendations
      end
    else
      recommendations
    end

    # Quality recommendations
    quality_metrics = Enum.filter(metrics, & String.starts_with?(&1.name, "quality"))
    recommendations = if not Enum.empty?(quality_metrics) do
      avg_quality = quality_metrics |> Enum.map(& &1.value) |> Enum.sum() |> Kernel./(length(quality_metrics))
      if avg_quality < 0.85 do
        ["Review failing quality gates and improve code quality" | recommendations]
      else
        recommendations
      end
    else
      recommendations
    end

    # Reliability recommendations
    failure_events = Enum.filter(events, fn event ->
      event.event_type == :release_failed or
      (Map.has_key?(event.data, :success) and not event.data.success)
    end)

    recommendations = if length(failure_events) > length(events) * 0.1 do
      ["High failure rate detected - investigate common failure patterns" | recommendations]
    else
      recommendations
    end

    if Enum.empty?(recommendations) do
      ["Release process is performing well - continue current practices"]
    else
      recommendations
    end
  end

  @spec perform_metric_aggregation() :: :ok
  defp perform_metric_aggregation do
    # Compute hourly and daily aggregates for commonly used metrics
    common_metrics = ["release.duration", "quality.score", "git.commit_count"]

    Enum.each(common_metrics, fn metric_name ->
      compute_and_store_aggregates(metric_name, :hour)
      compute_and_store_aggregates(metric_name, :day)
    end)

    :ok
  end

  @spec compute_and_store_aggregates(String.t(), atom()) :: :ok
  defp compute_and_store_aggregates(metric_name, period) do
    time_range = get_time_range(period)
    metrics = collect_metrics_by_name(metric_name, time_range)
    aggregate = compute_single_aggregate(metric_name, metrics, period)

    # Store in aggregates table
    :ets.insert(@aggregates_table, {{metric_name, period}, aggregate})

    :ok
  end

  @spec schedule_aggregation() :: reference()
  defp schedule_aggregation do
    # Run aggregation every hour
    Process.send_after(self(), :aggregate_metrics, 60 * 60 * 1000)
  end

  @spec schedule_persistence() :: reference()
  defp schedule_persistence do
    # Persist metrics every 15 minutes
    Process.send_after(self(), :persist_metrics, 15 * 60 * 1000)
  end

  @spec persist_metrics_to_disk() :: :ok | {:error, term()}
  defp persist_metrics_to_disk do
    # Ensure directory exists
    File.mkdir_p!(Path.dirname(@metrics_file))

    # Collect all metrics from ETS
    metrics = :ets.tab2list(@metrics_table)
    events = :ets.tab2list(@events_table)
    aggregates = :ets.tab2list(@aggregates_table)

    data = %{
      metrics: metrics,
      events: events,
      aggregates: aggregates,
      persisted_at: DateTime.utc_now()
    }

    case Jason.encode(data) do
      {:ok, json} ->
        File.write(@metrics_file, json)

      {:error, reason} ->
        Logger.error("Failed to encode metrics for persistence: #{inspect(reason)}")
        {:error, {:encode_failed, reason}}
    end
  end

  @spec load_metrics_from_disk() :: :ok
  defp load_metrics_from_disk do
    case File.read(@metrics_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} ->
            restore_metrics_from_data(data)
            Logger.info("Loaded metrics from disk")
            :ok

          {:error, reason} ->
            Logger.warning("Failed to decode metrics file: #{inspect(reason)}")
            :ok
        end

      {:error, :enoent} ->
        Logger.info("No existing metrics file found")
        :ok

      {:error, reason} ->
        Logger.warning("Failed to read metrics file: #{inspect(reason)}")
        :ok
    end
  end

  @spec restore_metrics_from_data(map()) :: :ok
  defp restore_metrics_from_data(data) do
    # Restore metrics
    if Map.has_key?(data, "metrics") do
      Enum.each(data["metrics"], fn {name, metric} ->
        :ets.insert(@metrics_table, {name, atomize_metric_keys(metric)})
      end)
    end

    # Restore events
    if Map.has_key?(data, "events") do
      Enum.each(data["events"], fn {event_type, event} ->
        :ets.insert(@events_table, {event_type, atomize_event_keys(event)})
      end)
    end

    # Restore aggregates
    if Map.has_key?(data, "aggregates") do
      Enum.each(data["aggregates"], fn {key, aggregate} ->
        :ets.insert(@aggregates_table, {key, atomize_aggregate_keys(aggregate)})
      end)
    end

    :ok
  end

  @spec atomize_metric_keys(map()) :: metric()
  defp atomize_metric_keys(metric) when is_map(metric) do
    %{
      name: Map.get(metric, "name", ""),
      value: Map.get(metric, "value", 0),
      timestamp: parse_datetime(Map.get(metric, "timestamp")),
      tags: Map.get(metric, "tags", %{}),
      metadata: Map.get(metric, "metadata", %{})
    }
  end

  @spec atomize_event_keys(map()) :: map()
  defp atomize_event_keys(event) when is_map(event) do
    %{
      event_type: String.to_existing_atom(Map.get(event, "event_type", "unknown")),
      data: Map.get(event, "data", %{}),
      metadata: Map.get(event, "metadata", %{}),
      timestamp: parse_datetime(Map.get(event, "timestamp"))
    }
  rescue
    ArgumentError ->
      %{
        event_type: :unknown,
        data: Map.get(event, "data", %{}),
        metadata: Map.get(event, "metadata", %{}),
        timestamp: DateTime.utc_now()
      }
  end

  @spec atomize_aggregate_keys(map()) :: map()
  defp atomize_aggregate_keys(aggregate) when is_map(aggregate) do
    # Convert string keys to atoms where appropriate
    Map.new(aggregate, fn
      {"name", v} -> {:name, v}
      {"count", v} -> {:count, v}
      {"period", v} when is_binary(v) -> {:period, String.to_existing_atom(v)}
      {"period", v} -> {:period, v}
      {k, v} -> {String.to_existing_atom(k), v}
    end)
  rescue
    ArgumentError -> aggregate
  end

  @spec parse_datetime(String.t() | nil) :: DateTime.t()
  defp parse_datetime(nil), do: DateTime.utc_now()

  defp parse_datetime(datetime_string) when is_binary(datetime_string) do
    case DateTime.from_iso8601(datetime_string) do
      {:ok, datetime, _offset} -> datetime
      _ -> DateTime.utc_now()
    end
  end

  defp parse_datetime(_), do: DateTime.utc_now()
end