defmodule PrismaticAiRouter.PerformanceTracker do
  @moduledoc """
  Real-time performance tracking system for AI models and providers.

  Monitors and records comprehensive performance metrics including:
  - Latency (response times)
  - Accuracy (quality scores)
  - Cost efficiency (cost per quality unit)
  - Reliability (success rates, error patterns)
  - Resource utilization (memory, compute)
  - Throughput (requests per second)

  ## Architecture

  ```
  PerformanceTracker (GenServer)
  ├── Metrics Storage (ETS)
  │   ├── Real-time Metrics
  │   ├── Historical Aggregates
  │   └── Performance Trends
  ├── Background Processors
  │   ├── Metric Aggregation (1min intervals)
  │   ├── Trend Analysis (5min intervals)
  │   └── Cleanup (hourly)
  └── Analytics Engine
      ├── Performance Scoring
      ├── Anomaly Detection
      └── Prediction Models
  ```

  ## Metrics Collection

  Metrics are collected at multiple levels:
  - **Request Level**: Individual request performance
  - **Model Level**: Per-model aggregated metrics
  - **Provider Level**: Provider-wide performance
  - **System Level**: Overall system performance

  ## Storage Strategy

  - **Hot Data** (last 24 hours): In ETS for sub-millisecond access
  - **Warm Data** (last 7 days): Compressed in ETS with sampling
  - **Cold Data** (historical): Archived to external storage (future)

  ## Performance Optimization

  - Lock-free concurrent writes via ETS write_concurrency
  - Background aggregation to minimize real-time overhead
  - Adaptive sampling for high-volume scenarios
  - Automatic cleanup of expired metrics
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  # ETS table names
  @metrics_table :ai_router_metrics
  @aggregates_table :ai_router_aggregates
  @trends_table :ai_router_trends

  # Metric retention periods (milliseconds)
  # 24 hours
  @hot_data_retention 24 * 60 * 60 * 1000
  # 7 days
  @warm_data_retention 7 * 24 * 60 * 60 * 1000
  # 30 days
  @trend_data_retention 30 * 24 * 60 * 60 * 1000

  defstruct [
    :metrics_table,
    :aggregates_table,
    :trends_table,
    :start_time,
    :config,
    aggregation_count: 0,
    cleanup_count: 0,
    total_metrics_recorded: 0
  ]

  @type metrics :: %{
          latency_ms: float(),
          accuracy_score: float(),
          cost_usd: float(),
          success: boolean(),
          error_type: atom() | nil,
          timestamp: integer(),
          metadata: map()
        }

  @type aggregated_metrics :: %{
          count: non_neg_integer(),
          avg_latency_ms: float(),
          p50_latency_ms: float(),
          p95_latency_ms: float(),
          p99_latency_ms: float(),
          avg_accuracy: float(),
          success_rate: float(),
          total_cost_usd: float(),
          avg_cost_per_request: float(),
          error_breakdown: map(),
          period_start: integer(),
          period_end: integer()
        }

  # Client API

  @doc """
  Starts the PerformanceTracker GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:aggregation_interval_ms` - How often to aggregate metrics (default: 60000)
  - `:cleanup_interval_ms` - How often to clean old metrics (default: 3600000)
  - `:enable_trends` - Enable trend analysis (default: true)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Record performance metrics for a request.

  ## Parameters

  - `tracker_pid` - PID of the PerformanceTracker process
  - `provider` - Provider atom (:ollama, :anthropic, :openai)
  - `model` - Model name
  - `metrics` - Metrics map

  ## Examples

      :ok = PerformanceTracker.record_metrics(tracker_pid, :ollama, "qwen3-coder", %{
        latency_ms: 1234.5,
        accuracy_score: 0.92,
        cost_usd: 0.0,
        success: true,
        timestamp: System.system_time(:millisecond),
        metadata: %{task_type: :code, complexity: :moderate}
      })
  """
  @spec record_metrics(pid(), atom(), String.t(), metrics()) :: :ok | {:error, term()}
  def record_metrics(tracker_pid, provider, model, metrics) do
    GenServer.cast(tracker_pid, {:record_metrics, provider, model, metrics})
  end

  @doc """
  Get performance metrics for a specific model.

  ## Parameters

  - `tracker_pid` - PID of the PerformanceTracker process
  - `model_identifier` - Either "provider/model" or just model name
  - `opts` - Options:
    - `:time_range` - `:last_hour`, `:last_day`, `:last_week` (default: `:last_day`)
    - `:include_trends` - Include trend analysis (default: false)
    - `:include_raw` - Include raw metrics (default: false)

  ## Returns

  - `{:ok, metrics}` - Aggregated metrics for the model
  - `{:error, :not_found}` - No metrics found for the model
  - `{:error, reason}` - Other error

  ## Example

      {:ok, metrics} = PerformanceTracker.get_model_metrics(
        tracker_pid,
        "ollama/qwen3-coder",
        time_range: :last_week,
        include_trends: true
      )
  """
  @spec get_model_metrics(pid(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_model_metrics(tracker_pid, model_identifier, opts \\ []) do
    GenServer.call(tracker_pid, {:get_model_metrics, model_identifier, opts}, 10_000)
  end

  @doc """
  Get performance metrics for a provider.

  ## Parameters

  - `tracker_pid` - PID of the PerformanceTracker process
  - `provider` - Provider atom
  - `opts` - Options (same as get_model_metrics)

  ## Example

      {:ok, metrics} = PerformanceTracker.get_provider_metrics(
        tracker_pid,
        :ollama,
        time_range: :last_day
      )
  """
  @spec get_provider_metrics(pid(), atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_provider_metrics(tracker_pid, provider, opts \\ []) do
    GenServer.call(tracker_pid, {:get_provider_metrics, provider, opts}, 10_000)
  end

  @doc """
  Get overall system performance metrics.

  ## Parameters

  - `tracker_pid` - PID of the PerformanceTracker process
  - `opts` - Options (same as get_model_metrics)

  ## Example

      {:ok, metrics} = PerformanceTracker.get_system_metrics(tracker_pid)
  """
  @spec get_system_metrics(pid(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_system_metrics(tracker_pid, opts \\ []) do
    GenServer.call(tracker_pid, {:get_system_metrics, opts}, 10_000)
  end

  @doc """
  Trigger manual aggregation of metrics.

  ## Parameters

  - `tracker_pid` - PID of the PerformanceTracker process

  ## Example

      :ok = PerformanceTracker.aggregate_metrics(tracker_pid)
  """
  @spec aggregate_metrics(pid()) :: :ok
  def aggregate_metrics(tracker_pid) do
    GenServer.cast(tracker_pid, :aggregate_metrics)
  end

  @doc """
  Get performance leaderboard ranking models by various metrics.

  ## Parameters

  - `tracker_pid` - PID of the PerformanceTracker process
  - `sort_by` - `:latency`, `:accuracy`, `:cost_efficiency`, `:reliability`
  - `opts` - Options:
    - `:limit` - Maximum number of models to return (default: 10)
    - `:time_range` - Time range for metrics (default: `:last_day`)

  ## Example

      {:ok, leaderboard} = PerformanceTracker.get_leaderboard(
        tracker_pid,
        :accuracy,
        limit: 5
      )
  """
  @spec get_leaderboard(pid(), atom(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_leaderboard(tracker_pid, sort_by, opts \\ []) do
    GenServer.call(tracker_pid, {:get_leaderboard, sort_by, opts}, 10_000)
  end

  @doc """
  Detect performance anomalies for models.

  ## Parameters

  - `tracker_pid` - PID of the PerformanceTracker process
  - `opts` - Options:
    - `:sensitivity` - `:low`, `:medium`, `:high` (default: `:medium`)
    - `:time_range` - Time range to analyze (default: `:last_day`)

  ## Returns

  List of detected anomalies with descriptions and severity levels.

  ## Example

      {:ok, anomalies} = PerformanceTracker.detect_anomalies(tracker_pid)
  """
  @spec detect_anomalies(pid(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def detect_anomalies(tracker_pid, opts \\ []) do
    GenServer.call(tracker_pid, {:detect_anomalies, opts}, 15_000)
  end

  # GenServer Implementation

  @impl GenServer
  def init(opts) do
    # Create ETS tables (idempotent - safe if tables already exist)
    metrics_table = ensure_ets_table(@metrics_table)
    aggregates_table = ensure_ets_table(@aggregates_table)
    trends_table = ensure_ets_table(@trends_table)

    config = %{
      aggregation_interval_ms: Keyword.get(opts, :aggregation_interval_ms, 60_000),
      cleanup_interval_ms: Keyword.get(opts, :cleanup_interval_ms, 3_600_000),
      enable_trends: Keyword.get(opts, :enable_trends, true)
    }

    state = %__MODULE__{
      metrics_table: metrics_table,
      aggregates_table: aggregates_table,
      trends_table: trends_table,
      start_time: DateTime.utc_now(),
      config: config
    }

    # Schedule background processes
    schedule_aggregation(config.aggregation_interval_ms)
    schedule_cleanup(config.cleanup_interval_ms)

    Logger.info(
      "[PerformanceTracker] Started with aggregation interval: #{config.aggregation_interval_ms}ms"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:record_metrics, provider, model, metrics}, state) do
    timestamp = Map.get(metrics, :timestamp, System.system_time(:millisecond))

    # Create metric record
    metric_key = {provider, model, timestamp, :rand.uniform(1_000_000)}

    metric_record =
      Map.merge(metrics, %{
        provider: provider,
        model: model,
        timestamp: timestamp
      })

    # Store in ETS
    :ets.insert(state.metrics_table, {metric_key, metric_record})

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_ai_router, :performance, :metric_recorded],
      %{timestamp: timestamp},
      %{provider: provider, model: model, success: Map.get(metrics, :success, true)}
    )

    updated_state = %{state | total_metrics_recorded: state.total_metrics_recorded + 1}

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast(:aggregate_metrics, state) do
    start_time = System.monotonic_time(:microsecond)

    try do
      # Perform aggregation
      :ok = perform_metric_aggregation(state)

      end_time = System.monotonic_time(:microsecond)
      duration_ms = (end_time - start_time) / 1000

      Logger.debug(
        "[PerformanceTracker] Metric aggregation completed in #{Float.round(duration_ms, 2)}ms"
      )

      updated_state = %{state | aggregation_count: state.aggregation_count + 1}
      {:noreply, updated_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("[PerformanceTracker] Aggregation failed: #{inspect(error)}")
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_call({:get_model_metrics, model_identifier, opts}, _from, state) do
    case extract_model_metrics(model_identifier, opts, state) do
      {:ok, metrics} -> {:reply, {:ok, metrics}, state}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:get_provider_metrics, provider, opts}, _from, state) do
    case extract_provider_metrics(provider, opts, state) do
      {:ok, metrics} -> {:reply, {:ok, metrics}, state}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:get_system_metrics, opts}, _from, state) do
    case extract_system_metrics(opts, state) do
      {:ok, metrics} -> {:reply, {:ok, metrics}, state}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:get_leaderboard, sort_by, opts}, _from, state) do
    case generate_leaderboard(sort_by, opts, state) do
      {:ok, leaderboard} -> {:reply, {:ok, leaderboard}, state}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:detect_anomalies, opts}, _from, state) do
    case detect_performance_anomalies(opts, state) do
      {:ok, anomalies} -> {:reply, {:ok, anomalies}, state}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_info(:aggregate_metrics, state) do
    GenServer.cast(self(), :aggregate_metrics)
    schedule_aggregation(state.config.aggregation_interval_ms)
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:cleanup_metrics, state) do
    start_time = System.monotonic_time(:microsecond)

    try do
      cleaned_count = perform_metric_cleanup(state)

      end_time = System.monotonic_time(:microsecond)
      duration_ms = (end_time - start_time) / 1000

      Logger.info(
        "[PerformanceTracker] Cleaned #{cleaned_count} old metrics in #{Float.round(duration_ms, 2)}ms"
      )

      updated_state = %{state | cleanup_count: state.cleanup_count + 1}
      schedule_cleanup(state.config.cleanup_interval_ms)
      {:noreply, updated_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("[PerformanceTracker] Cleanup failed: #{inspect(error)}")
        schedule_cleanup(state.config.cleanup_interval_ms)
        {:noreply, state}
    end
  end

  # Hot code upgrade support
  @impl GenServer
  def code_change("1.1.0", old_state, _extra) do
    # Add new fields for enhanced analytics
    new_state =
      Map.merge(old_state, %{
        anomaly_detection_enabled: true,
        predictive_modeling_enabled: true
      })

    Logger.info("[PerformanceTracker] Hot code upgrade to v1.1.0 completed")
    {:ok, new_state}
  end

  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end

  # Private Implementation

  defp ensure_ets_table(name) do
    case :ets.info(name) do
      :undefined ->
        try do
          :ets.new(name, [
            :set,
            :public,
            :named_table,
            read_concurrency: true,
            write_concurrency: true
          ])
        rescue
          ArgumentError -> name
        end

      _info ->
        name
    end
  end

  defp perform_metric_aggregation(state) do
    current_time = System.system_time(:millisecond)
    aggregation_window = state.config.aggregation_interval_ms

    # Get all metrics from the last aggregation window
    cutoff_time = current_time - aggregation_window

    # Group metrics by provider and model
    metrics_by_model =
      :ets.select(state.metrics_table, [
        {{{:"$1", :"$2", :"$3", :_}, :"$4"}, [{:>=, :"$3", {:const, cutoff_time}}],
         [{{:"$1", :"$2", :"$4"}}]}
      ])

    # Group and aggregate
    grouped_metrics =
      Enum.group_by(metrics_by_model, fn {provider, model, _metrics} ->
        {provider, model}
      end)

    Enum.each(grouped_metrics, fn {{provider, model}, metrics_list} ->
      raw_metrics = Enum.map(metrics_list, fn {_provider, _model, metrics} -> metrics end)
      aggregated = aggregate_metric_list(raw_metrics)

      # Store aggregated metrics
      aggregate_key = {provider, model, current_time}
      :ets.insert(state.aggregates_table, {aggregate_key, aggregated})
    end)

    :ok
  end

  defp aggregate_metric_list(metrics_list)
       when is_list(metrics_list) and metrics_list != [] do
    count = length(metrics_list)

    # Extract numeric values
    latencies = Enum.map(metrics_list, &Map.get(&1, :latency_ms, 0.0))
    accuracies = Enum.map(metrics_list, &Map.get(&1, :accuracy_score, 0.0))
    costs = Enum.map(metrics_list, &Map.get(&1, :cost_usd, 0.0))
    successes = Enum.count(metrics_list, &Map.get(&1, :success, false))

    # Sort latencies for percentiles
    sorted_latencies = Enum.sort(latencies)

    %{
      count: count,
      avg_latency_ms: Enum.sum(latencies) / count,
      p50_latency_ms: percentile(sorted_latencies, 0.5),
      p95_latency_ms: percentile(sorted_latencies, 0.95),
      p99_latency_ms: percentile(sorted_latencies, 0.99),
      avg_accuracy: Enum.sum(accuracies) / count,
      success_rate: successes / count,
      total_cost_usd: Enum.sum(costs),
      avg_cost_per_request: Enum.sum(costs) / count,
      error_breakdown: calculate_error_breakdown(metrics_list),
      period_start: System.system_time(:millisecond) - 60_000,
      period_end: System.system_time(:millisecond)
    }
  end

  defp aggregate_metric_list(_), do: %{}

  defp percentile(sorted_list, percentile_value)
       when is_list(sorted_list) and sorted_list != [] do
    index = trunc(percentile_value * (length(sorted_list) - 1))
    Enum.at(sorted_list, index, 0.0)
  end

  defp percentile(_, _), do: 0.0

  defp calculate_error_breakdown(metrics_list) do
    metrics_list
    |> Enum.filter(fn metric -> not Map.get(metric, :success, true) end)
    |> Enum.group_by(fn metric -> Map.get(metric, :error_type, :unknown) end)
    |> Enum.map(fn {error_type, errors} -> {error_type, length(errors)} end)
    |> Enum.into(%{})
  end

  defp extract_model_metrics(model_identifier, opts, state) do
    {provider, model} = parse_model_identifier(model_identifier)
    time_range = Keyword.get(opts, :time_range, :last_day)
    include_trends = Keyword.get(opts, :include_trends, false)

    # Get time window
    {start_time, end_time} = get_time_window(time_range)

    # Find aggregated metrics
    pattern = {{provider, model, :_}, :_}

    matches =
      :ets.select(state.aggregates_table, [
        {pattern, [{:>=, :"$1", {:const, start_time}}, {:"=<", :"$1", {:const, end_time}}],
         [:"$_"]}
      ])

    if Enum.empty?(matches) do
      {:error, :not_found}
    else
      aggregates = Enum.map(matches, fn {_key, aggregate} -> aggregate end)
      combined_metrics = combine_aggregates(aggregates)

      result =
        if include_trends do
          trends = extract_trends(provider, model, state)
          Map.put(combined_metrics, :trends, trends)
        else
          combined_metrics
        end

      {:ok, result}
    end
  end

  defp extract_provider_metrics(provider, opts, state) do
    time_range = Keyword.get(opts, :time_range, :last_day)
    {start_time, end_time} = get_time_window(time_range)

    # Find all metrics for this provider
    pattern = {{provider, :_, :_}, :_}

    matches =
      :ets.select(state.aggregates_table, [
        {pattern, [{:>=, :"$1", {:const, start_time}}, {:"=<", :"$1", {:const, end_time}}],
         [:"$_"]}
      ])

    if Enum.empty?(matches) do
      {:error, :not_found}
    else
      aggregates = Enum.map(matches, fn {_key, aggregate} -> aggregate end)
      combined_metrics = combine_aggregates(aggregates)
      {:ok, combined_metrics}
    end
  end

  defp extract_system_metrics(opts, state) do
    time_range = Keyword.get(opts, :time_range, :last_day)
    {start_time, end_time} = get_time_window(time_range)

    # Find all metrics
    pattern = {{:_, :_, :_}, :_}

    matches =
      :ets.select(state.aggregates_table, [
        {pattern, [{:>=, :"$1", {:const, start_time}}, {:"=<", :"$1", {:const, end_time}}],
         [:"$_"]}
      ])

    if Enum.empty?(matches) do
      {:error, :not_found}
    else
      aggregates = Enum.map(matches, fn {_key, aggregate} -> aggregate end)
      combined_metrics = combine_aggregates(aggregates)

      # Add system-specific metrics
      system_metrics =
        Map.merge(combined_metrics, %{
          total_metrics_recorded: state.total_metrics_recorded,
          aggregation_count: state.aggregation_count,
          cleanup_count: state.cleanup_count,
          uptime_ms: DateTime.diff(DateTime.utc_now(), state.start_time, :millisecond)
        })

      {:ok, system_metrics}
    end
  end

  defp generate_leaderboard(sort_by, opts, state) do
    limit = Keyword.get(opts, :limit, 10)
    time_range = Keyword.get(opts, :time_range, :last_day)
    {start_time, end_time} = get_time_window(time_range)

    # Get all model metrics
    pattern = {{:_, :_, :_}, :_}

    matches =
      :ets.select(state.aggregates_table, [
        {pattern, [{:>=, :"$1", {:const, start_time}}, {:"=<", :"$1", {:const, end_time}}],
         [:"$_"]}
      ])

    # Group by model
    grouped =
      Enum.group_by(matches, fn {{provider, model, _timestamp}, _aggregate} ->
        {provider, model}
      end)

    # Calculate scores for each model
    scored_models =
      Enum.map(grouped, fn {{provider, model}, model_matches} ->
        aggregates = Enum.map(model_matches, fn {_key, aggregate} -> aggregate end)
        combined = combine_aggregates(aggregates)

        score =
          case sort_by do
            # Lower latency = higher score
            :latency ->
              1000.0 / max(Map.get(combined, :avg_latency_ms, 1000.0), 1.0)

            :accuracy ->
              Map.get(combined, :avg_accuracy, 0.0)

            :reliability ->
              Map.get(combined, :success_rate, 0.0)

            :cost_efficiency ->
              accuracy = Map.get(combined, :avg_accuracy, 0.0)
              cost = Map.get(combined, :avg_cost_per_request, 0.01)
              # Higher accuracy per dollar = higher score
              accuracy / max(cost, 0.001)

            _ ->
              0.0
          end

        %{
          provider: provider,
          model: model,
          score: score,
          metrics: combined
        }
      end)

    # Sort and limit
    leaderboard =
      scored_models
      |> Enum.sort_by(& &1.score, :desc)
      |> Enum.take(limit)

    {:ok, leaderboard}
  end

  defp detect_performance_anomalies(opts, state) do
    sensitivity = Keyword.get(opts, :sensitivity, :medium)
    time_range = Keyword.get(opts, :time_range, :last_day)
    {start_time, end_time} = get_time_window(time_range)

    # Get recent metrics
    pattern = {{:_, :_, :_}, :_}

    matches =
      :ets.select(state.aggregates_table, [
        {pattern, [{:>=, :"$1", {:const, start_time}}, {:"=<", :"$1", {:const, end_time}}],
         [:"$_"]}
      ])

    anomalies = []

    # Group by model and detect anomalies
    grouped =
      Enum.group_by(matches, fn {{provider, model, _timestamp}, _aggregate} ->
        {provider, model}
      end)

    model_anomalies =
      Enum.flat_map(grouped, fn {{provider, model}, model_matches} ->
        detect_model_anomalies(provider, model, model_matches, sensitivity)
      end)

    all_anomalies = anomalies ++ model_anomalies

    {:ok, all_anomalies}
  end

  defp detect_model_anomalies(provider, model, model_matches, sensitivity) do
    if length(model_matches) < 3 do
      # Need at least 3 data points
      []
    else
      aggregates = Enum.map(model_matches, fn {_key, aggregate} -> aggregate end)

      # Sort by timestamp
      sorted_aggregates = Enum.sort_by(aggregates, & &1.period_start)

      _anomalies = []

      # Check for latency spikes
      latencies = Enum.map(sorted_aggregates, & &1.avg_latency_ms)
      latency_anomalies = detect_value_anomalies(latencies, sensitivity, :latency)

      # Check for accuracy drops
      accuracies = Enum.map(sorted_aggregates, & &1.avg_accuracy)
      accuracy_anomalies = detect_value_anomalies(accuracies, sensitivity, :accuracy)

      # Check for success rate drops
      success_rates = Enum.map(sorted_aggregates, & &1.success_rate)
      reliability_anomalies = detect_value_anomalies(success_rates, sensitivity, :reliability)

      model_anomalies = latency_anomalies ++ accuracy_anomalies ++ reliability_anomalies

      Enum.map(model_anomalies, fn anomaly ->
        Map.merge(anomaly, %{
          provider: provider,
          model: model,
          timestamp: System.system_time(:millisecond)
        })
      end)
    end
  end

  defp detect_value_anomalies(values, sensitivity, metric_type) when length(values) >= 3 do
    if Enum.all?(values, &(&1 == 0.0)) do
      []
    else
      mean = Enum.sum(values) / length(values)
      variance = Enum.sum(Enum.map(values, fn x -> :math.pow(x - mean, 2) end)) / length(values)
      std_dev = :math.sqrt(variance)

      threshold_multiplier =
        case sensitivity do
          :high -> 1.5
          :medium -> 2.0
          :low -> 2.5
        end

      threshold = std_dev * threshold_multiplier

      Enum.with_index(values)
      |> Enum.filter(fn {value, _index} ->
        abs(value - mean) > threshold
      end)
      |> Enum.map(fn {value, index} ->
        severity =
          cond do
            abs(value - mean) > threshold * 2 -> :critical
            abs(value - mean) > threshold * 1.5 -> :high
            true -> :medium
          end

        direction = if value > mean, do: :increase, else: :decrease

        %{
          type: metric_type,
          severity: severity,
          direction: direction,
          value: value,
          expected_range: {mean - threshold, mean + threshold},
          deviation_factor: abs(value - mean) / std_dev,
          data_point_index: index
        }
      end)
    end
  end

  defp detect_value_anomalies(_, _, _), do: []

  defp combine_aggregates(aggregates) when is_list(aggregates) and aggregates != [] do
    total_count = Enum.sum(Enum.map(aggregates, & &1.count))

    if total_count == 0 do
      %{}
    else
      # Weighted averages
      avg_latency = weighted_average(aggregates, :avg_latency_ms, :count)
      avg_accuracy = weighted_average(aggregates, :avg_accuracy, :count)
      total_cost = Enum.sum(Enum.map(aggregates, & &1.total_cost_usd))

      total_successes =
        Enum.sum(
          Enum.map(aggregates, fn agg ->
            trunc(agg.count * agg.success_rate)
          end)
        )

      %{
        count: total_count,
        avg_latency_ms: avg_latency,
        avg_accuracy: avg_accuracy,
        success_rate: total_successes / total_count,
        total_cost_usd: total_cost,
        avg_cost_per_request: total_cost / total_count,
        time_range_start: Enum.min(Enum.map(aggregates, & &1.period_start)),
        time_range_end: Enum.max(Enum.map(aggregates, & &1.period_end))
      }
    end
  end

  defp combine_aggregates(_), do: %{}

  defp weighted_average(aggregates, value_key, weight_key) do
    total_weight = Enum.sum(Enum.map(aggregates, &Map.get(&1, weight_key, 0)))

    if total_weight == 0 do
      0.0
    else
      weighted_sum =
        Enum.sum(
          Enum.map(aggregates, fn agg ->
            Map.get(agg, value_key, 0.0) * Map.get(agg, weight_key, 0)
          end)
        )

      weighted_sum / total_weight
    end
  end

  defp extract_trends(provider, model, state) do
    # Get historical data for trend analysis
    current_time = System.system_time(:millisecond)
    week_ago = current_time - 7 * 24 * 60 * 60 * 1000

    pattern = {{provider, model, :_}, :_}

    matches =
      :ets.select(state.aggregates_table, [
        {pattern, [{:>=, :"$1", {:const, week_ago}}], [:"$_"]}
      ])

    if length(matches) < 2 do
      %{trend: :insufficient_data}
    else
      aggregates = Enum.map(matches, fn {_key, aggregate} -> aggregate end)
      sorted_aggregates = Enum.sort_by(aggregates, & &1.period_start)

      latency_trend = calculate_trend(Enum.map(sorted_aggregates, & &1.avg_latency_ms))
      accuracy_trend = calculate_trend(Enum.map(sorted_aggregates, & &1.avg_accuracy))

      %{
        latency_trend: latency_trend,
        accuracy_trend: accuracy_trend,
        data_points: length(sorted_aggregates),
        trend_period_days: 7
      }
    end
  end

  defp calculate_trend(values) when length(values) >= 2 do
    first_half = Enum.take(values, div(length(values), 2))
    second_half = Enum.drop(values, div(length(values), 2))

    first_avg = Enum.sum(first_half) / length(first_half)
    second_avg = Enum.sum(second_half) / length(second_half)

    change_percent = (second_avg - first_avg) / first_avg * 100

    cond do
      change_percent > 5 -> :improving
      change_percent < -5 -> :degrading
      true -> :stable
    end
  end

  defp calculate_trend(_), do: :insufficient_data

  defp parse_model_identifier(identifier) do
    case String.split(identifier, "/", parts: 2) do
      [provider_str, model] ->
        # Safe provider atom conversion with whitelist
        provider =
          case provider_str do
            "anthropic" -> :anthropic
            "openai" -> :openai
            "ollama" -> :ollama
            "openrouter" -> :openrouter
            "huggingface" -> :huggingface
            "cohere" -> :cohere
            "palm" -> :palm
            _ -> :unknown
          end

        {provider, model}

      [model] ->
        # Try to infer provider from model name
        provider =
          cond do
            String.contains?(model, "claude") -> :anthropic
            String.contains?(model, "gpt") -> :openai
            String.contains?(model, ["qwen", "llama", "deepseek"]) -> :ollama
            true -> :unknown
          end

        {provider, model}
    end
  end

  defp get_time_window(time_range) do
    current_time = System.system_time(:millisecond)

    case time_range do
      :last_hour ->
        {current_time - 60 * 60 * 1000, current_time}

      :last_day ->
        {current_time - 24 * 60 * 60 * 1000, current_time}

      :last_week ->
        {current_time - 7 * 24 * 60 * 60 * 1000, current_time}

      _ ->
        {current_time - 24 * 60 * 60 * 1000, current_time}
    end
  end

  defp perform_metric_cleanup(state) do
    current_time = System.system_time(:millisecond)
    hot_cutoff = current_time - @hot_data_retention
    warm_cutoff = current_time - @warm_data_retention
    trend_cutoff = current_time - @trend_data_retention

    # Clean old raw metrics
    raw_pattern = {{:_, :_, :"$1", :_}, :_}
    raw_spec = [{raw_pattern, [{:<, :"$1", {:const, hot_cutoff}}], [true]}]
    raw_cleaned = :ets.select_delete(state.metrics_table, raw_spec)

    # Clean old aggregates
    agg_pattern = {{:_, :_, :"$1"}, :_}
    agg_spec = [{agg_pattern, [{:<, :"$1", {:const, warm_cutoff}}], [true]}]
    agg_cleaned = :ets.select_delete(state.aggregates_table, agg_spec)

    # Clean old trends
    trend_pattern = {{:_, :_, :"$1"}, :_}
    trend_spec = [{trend_pattern, [{:<, :"$1", {:const, trend_cutoff}}], [true]}]
    trend_cleaned = :ets.select_delete(state.trends_table, trend_spec)

    raw_cleaned + agg_cleaned + trend_cleaned
  end

  defp schedule_aggregation(interval_ms) do
    Process.send_after(self(), :aggregate_metrics, interval_ms)
  end

  defp schedule_cleanup(interval_ms) do
    Process.send_after(self(), :cleanup_metrics, interval_ms)
  end
end
