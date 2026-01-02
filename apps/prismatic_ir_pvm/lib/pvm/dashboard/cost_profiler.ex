defmodule PVM.Dashboard.CostProfiler do
  @moduledoc """
  Comprehensive cost profiling dashboard for PVM 3.0 Cognitive Transformation - Phase 6.2.

  Integrates with ExecutionAnalyzer, PatternClassifier, and TimelineVisualizer to provide
  real-time cost analysis, optimization recommendations, and financial insights.

  ## Features

  - Real-time cost tracking and analysis
  - Budget monitoring and alerts
  - Cost optimization recommendation engine
  - Historical cost trends and forecasting
  - Resource utilization cost analysis
  - Integration with PVM 3.0 components

  ## Architecture

  ```
  CostProfiler
  ├── Cost Aggregator
  │   ├── Real-time cost tracking
  │   ├── Session cost accumulation
  │   └── Budget monitoring
  ├── Analysis Engine
  │   ├── Cost breakdown analysis
  │   ├── Trend detection
  │   └── Anomaly identification
  ├── Optimization Engine
  │   ├── Cost reduction recommendations
  │   ├── Resource optimization suggestions
  │   └── Budget allocation advice
  └── Reporting System
      ├── Dashboard data aggregation
      ├── Cost reports generation
      └── Forecasting models
  ```

  ## Example

      # Start cost profiler
      {:ok, profiler} = CostProfiler.start_link()

      # Record execution cost
      :ok = CostProfiler.record_cost(profiler, execution_data)

      # Get cost summary
      {:ok, summary} = CostProfiler.get_cost_summary(profiler)

      # Get optimization recommendations
      {:ok, recommendations} = CostProfiler.get_optimization_recommendations(profiler)

      # Get dashboard data
      {:ok, dashboard} = CostProfiler.get_dashboard_data(profiler)
  """

  use GenServer
  require Logger

  alias PVM.Learning.{ExecutionAnalyzer, PatternClassifier}
  alias PVM.Visualization.TimelineVisualizer

  # ============================================================================
  # Types and Constants
  # ============================================================================

  @type cost_record :: %{
    id: String.t(),
    session_id: String.t(),
    instruction_id: String.t(),
    instruction_op: atom(),
    started_at: DateTime.t(),
    ended_at: DateTime.t(),
    duration_ms: non_neg_integer(),
    estimated_cost: cost_breakdown(),
    actual_cost: cost_breakdown(),
    variance: cost_variance(),
    metadata: map()
  }

  @type cost_breakdown :: %{
    financial_usd: float(),
    compute_units: non_neg_integer(),
    llm_tokens: %{input: non_neg_integer(), output: non_neg_integer()},
    api_calls: non_neg_integer(),
    memory_bytes: non_neg_integer(),
    network_bytes: non_neg_integer()
  }

  @type cost_variance :: %{
    absolute_usd: float(),
    percentage: float(),
    within_budget: boolean()
  }

  @type budget_config :: %{
    total_budget_usd: float(),
    daily_limit_usd: float(),
    session_limit_usd: float(),
    alert_threshold_percentage: float()
  }

  @type cost_summary :: %{
    total_cost_usd: float(),
    total_executions: non_neg_integer(),
    avg_cost_per_execution: float(),
    cost_by_session: map(),
    cost_by_instruction: map(),
    cost_by_time_period: [map()],
    budget_status: map()
  }

  @type optimization_recommendation :: %{
    id: String.t(),
    type: :cost_reduction | :resource_optimization | :budget_reallocation | :efficiency_improvement,
    priority: :low | :medium | :high | :critical,
    title: String.t(),
    description: String.t(),
    estimated_savings_usd: float(),
    estimated_savings_percentage: float(),
    implementation_effort: :trivial | :low | :medium | :high,
    confidence: float(),
    affected_sessions: [String.t()],
    affected_instructions: [atom()],
    supporting_data: map()
  }

  @type dashboard_data :: %{
    summary: cost_summary(),
    trends: map(),
    alerts: [map()],
    top_cost_drivers: [map()],
    optimization_opportunities: [optimization_recommendation()],
    forecasts: map(),
    health_score: float()
  }

  @type profiler_config :: %{
    budget: budget_config(),
    analysis_window_hours: pos_integer(),
    update_interval_ms: pos_integer(),
    enable_forecasting: boolean(),
    enable_alerts: boolean(),
    max_records: pos_integer()
  }

  @default_budget %{
    total_budget_usd: 1000.0,
    daily_limit_usd: 100.0,
    session_limit_usd: 10.0,
    alert_threshold_percentage: 80.0
  }

  @default_config %{
    budget: @default_budget,
    analysis_window_hours: 24,
    update_interval_ms: 30_000,
    enable_forecasting: true,
    enable_alerts: true,
    max_records: 50_000
  }

  # Cost optimization thresholds
  @high_cost_threshold_usd 0.10
  @high_variance_threshold 0.25
  @inefficiency_threshold 0.70

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Starts the cost profiler GenServer.

  ## Options

  - `:name` - GenServer name (default: __MODULE__)
  - `:budget` - Budget configuration map
  - `:analysis_window_hours` - Analysis window in hours (default: 24)
  - `:enable_forecasting` - Enable cost forecasting (default: true)
  - `:enable_alerts` - Enable budget alerts (default: true)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PVM.Dashboard.CostProfiler.start_link(arg_1)
    result

    iex> PVM.Dashboard.CostProfiler.start_link(arg_2)
    result

    iex> PVM.Dashboard.CostProfiler.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    config = build_config(opts)
    GenServer.start_link(__MODULE__, config, name: name)
  end

  @doc """
  Records a cost entry for an execution.
  """
  @spec record_cost(GenServer.server(), map()) :: :ok
  @doc """
  Executes record cost.

    iex> PVM.Dashboard.CostProfiler.record_cost(arg_1, arg_1)
    result

    iex> PVM.Dashboard.CostProfiler.record_cost(arg_2, arg_2)
    result

    iex> PVM.Dashboard.CostProfiler.record_cost(arg_3, arg_3)
    result
  """
  def record_cost(server, cost_data) do
    GenServer.cast(server, {:record_cost, cost_data})
  end

  @doc """
  Records multiple cost entries in batch.
  """
  @spec record_costs(GenServer.server(), [map()]) :: :ok
  @doc """
  Executes record costs.

    iex> PVM.Dashboard.CostProfiler.record_costs(arg_1, [1])
    result

    iex> PVM.Dashboard.CostProfiler.record_costs(arg_2, [2])
    result

    iex> PVM.Dashboard.CostProfiler.record_costs(arg_3, [3])
    result
  """
  def record_costs(server, cost_data_list) when is_list(cost_data_list) do
    GenServer.cast(server, {:record_costs, cost_data_list})
  end

  @doc """
  Gets the current cost summary.
  """
  @spec get_cost_summary(GenServer.server(), keyword()) :: {:ok, cost_summary()}
  @doc """
  Gets cost summary given server.

    iex> PVM.Dashboard.CostProfiler.get_cost_summary(arg_1, arg_1)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_cost_summary(arg_2, arg_2)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_cost_summary(arg_3, arg_3)
    {:ok, result}
  """
  def get_cost_summary(server, opts \\ []) do
    GenServer.call(server, {:get_cost_summary, opts}, 10_000)
  end

  @doc """
  Gets cost breakdown by various dimensions.
  """
  @spec get_cost_breakdown(GenServer.server(), atom(), keyword()) :: {:ok, map()}
  @doc """
  Gets cost breakdown given server and given dimension.

    iex> PVM.Dashboard.CostProfiler.get_cost_breakdown(arg_1, arg_1, arg_1)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_cost_breakdown(arg_2, arg_2, arg_2)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_cost_breakdown(arg_3, arg_3, arg_3)
    {:ok, result}
  """
  def get_cost_breakdown(server, dimension, opts \\ []) do
    GenServer.call(server, {:get_cost_breakdown, dimension, opts}, 5_000)
  end

  @doc """
  Gets optimization recommendations based on cost analysis.
  """
  @spec get_optimization_recommendations(GenServer.server(), keyword()) :: {:ok, [optimization_recommendation()]}
  @doc """
  Gets optimization recommendations given server.

    iex> PVM.Dashboard.CostProfiler.get_optimization_recommendations(arg_1, arg_1)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_optimization_recommendations(arg_2, arg_2)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_optimization_recommendations(arg_3, arg_3)
    {:ok, result}
  """
  def get_optimization_recommendations(server, opts \\ []) do
    GenServer.call(server, {:get_optimization_recommendations, opts}, 10_000)
  end

  @doc """
  Gets comprehensive dashboard data.
  """
  @spec get_dashboard_data(GenServer.server(), keyword()) :: {:ok, dashboard_data()}
  @doc """
  Gets dashboard data given server.

    iex> PVM.Dashboard.CostProfiler.get_dashboard_data(arg_1, arg_1)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_dashboard_data(arg_2, arg_2)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_dashboard_data(arg_3, arg_3)
    {:ok, result}
  """
  def get_dashboard_data(server, opts \\ []) do
    GenServer.call(server, {:get_dashboard_data, opts}, 15_000)
  end

  @doc """
  Gets budget status and alerts.
  """
  @spec get_budget_status(GenServer.server()) :: {:ok, map()}
  @doc """
  Gets budget status given server.

    iex> PVM.Dashboard.CostProfiler.get_budget_status(arg_1)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_budget_status(arg_2)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_budget_status(arg_3)
    {:ok, result}
  """
  def get_budget_status(server) do
    GenServer.call(server, :get_budget_status, 5_000)
  end

  @doc """
  Updates budget configuration.
  """
  @spec update_budget(GenServer.server(), map()) :: :ok
  @doc """
  Updates budget given server and given budget updates.

    iex> PVM.Dashboard.CostProfiler.update_budget(arg_1, ~D[2024-01-01])
    {:ok, updated}

    iex> PVM.Dashboard.CostProfiler.update_budget(arg_2, ~D[2024-01-02])
    {:ok, updated}

    iex> PVM.Dashboard.CostProfiler.update_budget(arg_3, ~D[2024-01-03])
    {:ok, updated}
  """
  def update_budget(server, budget_updates) do
    GenServer.cast(server, {:update_budget, budget_updates})
  end

  @doc """
  Gets cost forecasts.
  """
  @spec get_cost_forecast(GenServer.server(), keyword()) :: {:ok, map()}
  @doc """
  Gets cost forecast given server.

    iex> PVM.Dashboard.CostProfiler.get_cost_forecast(arg_1, arg_1)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_cost_forecast(arg_2, arg_2)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_cost_forecast(arg_3, arg_3)
    {:ok, result}
  """
  def get_cost_forecast(server, opts \\ []) do
    GenServer.call(server, {:get_cost_forecast, opts}, 10_000)
  end

  @doc """
  Gets profiler statistics.
  """
  @spec get_stats(GenServer.server()) :: {:ok, map()}
  @doc """
  Gets stats given server.

    iex> PVM.Dashboard.CostProfiler.get_stats(arg_1)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_stats(arg_2)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(server) do
    GenServer.call(server, :get_stats, 30_000)
  end

  @doc """
  Clears all cost data.
  """
  @spec clear_data(GenServer.server()) :: :ok
  @doc """
  Executes clear data.

    iex> PVM.Dashboard.CostProfiler.clear_data(arg_1)
    result

    iex> PVM.Dashboard.CostProfiler.clear_data(arg_2)
    result

    iex> PVM.Dashboard.CostProfiler.clear_data(arg_3)
    result
  """
  def clear_data(server) do
    GenServer.call(server, :clear_data, 30_000)
  end

  @doc """
  Exports cost data for persistence or reporting.
  """
  @spec export_data(GenServer.server(), :json | :csv) :: {:ok, binary()} | {:error, term()}
  @doc """
  Executes export data.

    iex> PVM.Dashboard.CostProfiler.export_data(arg_1, arg_1)
    result

    iex> PVM.Dashboard.CostProfiler.export_data(arg_2, arg_2)
    result

    iex> PVM.Dashboard.CostProfiler.export_data(arg_3, arg_3)
    result
  """
  def export_data(server, format \\ :json) do
    GenServer.call(server, {:export_data, format}, 15_000)
  end

  @doc """
  Gets real-time cost metrics.
  """
  @spec get_realtime_metrics(GenServer.server()) :: {:ok, map()}
  @doc """
  Gets realtime metrics given server.

    iex> PVM.Dashboard.CostProfiler.get_realtime_metrics(arg_1)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_realtime_metrics(arg_2)
    {:ok, result}

    iex> PVM.Dashboard.CostProfiler.get_realtime_metrics(arg_3)
    {:ok, result}
  """
  def get_realtime_metrics(server) do
    GenServer.call(server, :get_realtime_metrics, 30_000)
  end

  @doc """
  Triggers integration sync with other PVM components.
  """
  @spec sync_integrations(GenServer.server()) :: :ok
  @doc """
  Executes sync integrations.

    iex> PVM.Dashboard.CostProfiler.sync_integrations(arg_1)
    result

    iex> PVM.Dashboard.CostProfiler.sync_integrations(arg_2)
    result

    iex> PVM.Dashboard.CostProfiler.sync_integrations(arg_3)
    result
  """
  def sync_integrations(server) do
    GenServer.cast(server, :sync_integrations)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl GenServer
  @spec init(keyword() | map()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given config.

    iex> PVM.Dashboard.CostProfiler.init(%{})
    result

    iex> PVM.Dashboard.CostProfiler.init(%{})
    result

    iex> PVM.Dashboard.CostProfiler.init(%{})
    result
  """
  def init(config) do
    # Create ETS tables for cost data storage
    cost_table = :ets.new(:cost_records, [:ordered_set, :public, {:read_concurrency, true}])
    session_table = :ets.new(:session_costs, [:set, :public, {:read_concurrency, true}])
    instruction_table = :ets.new(:instruction_costs, [:set, :public, {:read_concurrency, true}])
    alerts_table = :ets.new(:cost_alerts, [:set, :public, {:read_concurrency, true}])

    state = %{
      config: config,
      cost_table: cost_table,
      session_table: session_table,
      instruction_table: instruction_table,
      alerts_table: alerts_table,
      record_count: 0,
      total_cost_usd: 0.0,
      daily_cost_usd: 0.0,
      daily_reset_at: get_day_start(),
      stats: %{
        total_records: 0,
        total_cost_usd: 0.0,
        optimization_recommendations_generated: 0,
        alerts_triggered: 0,
        last_analysis: nil
      },
      integrations: %{
        execution_analyzer: start_execution_analyzer(),
        pattern_classifier: start_pattern_classifier(),
        timeline_visualizer: start_timeline_visualizer()
      }
    }

    # Schedule periodic updates
    if config.update_interval_ms > 0 do
      schedule_update(config.update_interval_ms)
    end

    Logger.info("[CostProfiler] Started with budget: $#{config.budget.total_budget_usd} USD")
    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:record_cost, cost_data}, state) do
    try do
      record = convert_to_cost_record(cost_data)
      store_cost_record(record, state)

      new_state = update_cost_aggregates(state, record)
      new_state = check_budget_alerts(new_state, record)
      new_state = maybe_cleanup_records(new_state)

      # Forward to timeline visualizer for visualization integration
      forward_to_timeline_visualizer(new_state.integrations.timeline_visualizer, cost_data)

      {:noreply, new_state}
    rescue
      error ->
        Logger.error("[CostProfiler] Failed to record cost: #{inspect(error)}")
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_cast({:record_costs, cost_data_list}, state) do
    try do
      records = Enum.map(cost_data_list, &convert_to_cost_record/1)

      Enum.each(records, fn record ->
        store_cost_record(record, state)
      end)

      new_state = Enum.reduce(records, state, fn record, acc_state ->
        acc_state
        |> update_cost_aggregates(record)
        |> check_budget_alerts(record)
      end)

      new_state = maybe_cleanup_records(new_state)

      # Forward to timeline visualizer
      if new_state.integrations.timeline_visualizer do
        TimelineVisualizer.add_executions(
          new_state.integrations.timeline_visualizer,
          cost_data_list
        )
      end

      {:noreply, new_state}
    rescue
      error ->
        Logger.error("[CostProfiler] Failed to record costs batch: #{inspect(error)}")
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_cast({:update_budget, budget_updates}, state) do
    new_budget = Map.merge(state.config.budget, budget_updates)
    new_config = %{state.config | budget: new_budget}
    Logger.info("[CostProfiler] Budget updated: #{inspect(budget_updates)}")
    {:noreply, %{state | config: new_config}}
  end

  @impl GenServer
  @spec handle_cast(term(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles cast given state.

    iex> PVM.Dashboard.CostProfiler.handle_cast(arg_1, %{})
    result

    iex> PVM.Dashboard.CostProfiler.handle_cast(arg_2, %{})
    result

    iex> PVM.Dashboard.CostProfiler.handle_cast(arg_3, %{})
    result
  """
  def handle_cast(:sync_integrations, state) do
    sync_with_execution_analyzer(state)
    sync_with_pattern_classifier(state)
    {:noreply, state}
  end

  @impl GenServer
  def handle_call({:get_cost_summary, opts}, _from, state) do
    try do
      summary = calculate_cost_summary(state, opts)
      {:reply, {:ok, summary}, state}
    rescue
      error ->
        Logger.error("[CostProfiler] Failed to get cost summary: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_cost_breakdown, dimension, opts}, _from, state) do
    try do
      breakdown = calculate_cost_breakdown(dimension, state, opts)
      {:reply, {:ok, breakdown}, state}
    rescue
      error ->
        Logger.error("[CostProfiler] Failed to get cost breakdown: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_optimization_recommendations, opts}, _from, state) do
    try do
      recommendations = generate_optimization_recommendations(state, opts)
      new_stats = %{state.stats |
        optimization_recommendations_generated: state.stats.optimization_recommendations_generated + length(recommendations)
      }
      {:reply, {:ok, recommendations}, %{state | stats: new_stats}}
    rescue
      error ->
        Logger.error("[CostProfiler] Failed to get recommendations: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_dashboard_data, opts}, _from, state) do
    try do
      dashboard = build_dashboard_data(state, opts)
      new_stats = %{state.stats | last_analysis: DateTime.utc_now()}
      {:reply, {:ok, dashboard}, %{state | stats: new_stats}}
    rescue
      error ->
        Logger.error("[CostProfiler] Failed to get dashboard data: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PVM.Dashboard.CostProfiler.handle_call(arg_1, arg_1, %{})
    result

    iex> PVM.Dashboard.CostProfiler.handle_call(arg_2, arg_2, %{})
    result

    iex> PVM.Dashboard.CostProfiler.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_budget_status, _from, state) do
    try do
      status = calculate_budget_status(state)
      {:reply, {:ok, status}, state}
    rescue
      error ->
        Logger.error("[CostProfiler] Failed to get budget status: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_cost_forecast, opts}, _from, state) do
    try do
      forecast = generate_cost_forecast(state, opts)
      {:reply, {:ok, forecast}, state}
    rescue
      error ->
        Logger.error("[CostProfiler] Failed to get forecast: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = Map.merge(state.stats, %{
      cost_records_count: :ets.info(state.cost_table, :size),
      session_count: :ets.info(state.session_table, :size),
      instruction_types_count: :ets.info(state.instruction_table, :size),
      active_alerts: :ets.info(state.alerts_table, :size),
      total_cost_usd: state.total_cost_usd,
      daily_cost_usd: state.daily_cost_usd,
      budget_remaining_usd: state.config.budget.total_budget_usd - state.total_cost_usd
    })
    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_call(:clear_data, _from, state) do
    :ets.delete_all_objects(state.cost_table)
    :ets.delete_all_objects(state.session_table)
    :ets.delete_all_objects(state.instruction_table)
    :ets.delete_all_objects(state.alerts_table)

    reset_stats = %{
      total_records: 0,
      total_cost_usd: 0.0,
      optimization_recommendations_generated: 0,
      alerts_triggered: 0,
      last_analysis: nil
    }

    new_state = %{state |
      record_count: 0,
      total_cost_usd: 0.0,
      daily_cost_usd: 0.0,
      stats: reset_stats
    }

    Logger.info("[CostProfiler] All cost data cleared")
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:export_data, format}, _from, state) do
    try do
      export_result = case format do
        :json -> export_to_json(state)
        :csv -> export_to_csv(state)
        _ -> {:error, :unsupported_format}
      end
      {:reply, export_result, state}
    rescue
      error ->
        Logger.error("[CostProfiler] Export failed: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_realtime_metrics, _from, state) do
    metrics = %{
      current_cost_usd: state.total_cost_usd,
      daily_cost_usd: state.daily_cost_usd,
      budget_utilization_percentage: (state.total_cost_usd / state.config.budget.total_budget_usd) * 100,
      daily_utilization_percentage: (state.daily_cost_usd / state.config.budget.daily_limit_usd) * 100,
      records_count: state.record_count,
      active_alerts: :ets.info(state.alerts_table, :size),
      cost_rate_per_hour: calculate_cost_rate(state),
      projected_daily_cost: project_daily_cost(state),
      timestamp: DateTime.utc_now()
    }
    {:reply, {:ok, metrics}, state}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PVM.Dashboard.CostProfiler.handle_info(:value, %{})
    result

    iex> PVM.Dashboard.CostProfiler.handle_info(:value, %{})
    result

    iex> PVM.Dashboard.CostProfiler.handle_info(:value, %{})
    result
  """
  def handle_info(:periodic_update, state) do
    # Reset daily cost if day changed
    new_state = maybe_reset_daily_cost(state)

    # Run periodic analysis
    run_periodic_analysis(new_state)

    # Schedule next update
    schedule_update(state.config.update_interval_ms)

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[CostProfiler] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Configuration
  # ============================================================================

  defp build_config(opts) do
    budget = Keyword.get(opts, :budget, %{})
    merged_budget = Map.merge(@default_budget, budget)

    %{
      budget: merged_budget,
      analysis_window_hours: Keyword.get(opts, :analysis_window_hours, @default_config.analysis_window_hours),
      update_interval_ms: Keyword.get(opts, :update_interval_ms, @default_config.update_interval_ms),
      enable_forecasting: Keyword.get(opts, :enable_forecasting, @default_config.enable_forecasting),
      enable_alerts: Keyword.get(opts, :enable_alerts, @default_config.enable_alerts),
      max_records: Keyword.get(opts, :max_records, @default_config.max_records)
    }
  end

  defp schedule_update(interval_ms) do
    Process.send_after(self(), :periodic_update, interval_ms)
  end

  # ============================================================================
  # Private Functions - Integration Helpers
  # ============================================================================

  defp start_execution_analyzer do
    case ExecutionAnalyzer.start_link(name: :cost_profiler_execution_analyzer) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
      _ -> nil
    end
  end

  defp start_pattern_classifier do
    case PatternClassifier.start_link(name: :cost_profiler_pattern_classifier) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
      _ -> nil
    end
  end

  defp start_timeline_visualizer do
    case TimelineVisualizer.start_link(name: :cost_profiler_timeline_visualizer, enable_costs: true) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
      _ -> nil
    end
  end

  defp forward_to_timeline_visualizer(nil, _data), do: :ok
  defp forward_to_timeline_visualizer(visualizer, cost_data) do
    TimelineVisualizer.add_execution(visualizer, cost_data)
  end

  defp sync_with_execution_analyzer(%{integrations: %{execution_analyzer: nil}}), do: :ok
  defp sync_with_execution_analyzer(%{integrations: %{execution_analyzer: analyzer}, cost_table: cost_table}) do
    # Get recent cost records and forward to analyzer
    records = get_recent_cost_records(cost_table, 100)

    Enum.each(records, fn record ->
      execution_data = convert_cost_to_execution_data(record)
      ExecutionAnalyzer.record_execution(analyzer, execution_data)
    end)
  end

  defp sync_with_pattern_classifier(%{integrations: %{pattern_classifier: nil}}), do: :ok
  defp sync_with_pattern_classifier(%{integrations: %{pattern_classifier: classifier}, cost_table: cost_table}) do
    # Get recent records for pattern classification
    records = get_recent_cost_records(cost_table, 50)

    if length(records) >= 3 do
      executions = Enum.map(records, &convert_cost_to_execution_data/1)
      PatternClassifier.classify_patterns(classifier, executions)
    end
  end

  # ============================================================================
  # Private Functions - Cost Record Management
  # ============================================================================

  defp convert_to_cost_record(cost_data) do
    started_at = Map.get(cost_data, :started_at, DateTime.utc_now())
    duration_ms = Map.get(cost_data, :duration_ms, 0)
    ended_at = DateTime.add(started_at, duration_ms, :millisecond)

    estimated = extract_cost_breakdown(Map.get(cost_data, :estimated_cost, %{}))
    actual = extract_cost_breakdown(Map.get(cost_data, :actual_cost, Map.get(cost_data, :cost, %{})))

    %{
      id: Map.get(cost_data, :id, generate_record_id()),
      session_id: Map.get(cost_data, :session_id, "unknown"),
      instruction_id: Map.get(cost_data, :instruction_id, "unknown"),
      instruction_op: Map.get(cost_data, :instruction_op, :unknown),
      started_at: started_at,
      ended_at: ended_at,
      duration_ms: duration_ms,
      estimated_cost: estimated,
      actual_cost: actual,
      variance: calculate_cost_variance(estimated, actual),
      metadata: Map.get(cost_data, :metadata, %{})
    }
  end

  defp extract_cost_breakdown(cost_map) do
    %{
      financial_usd: Map.get(cost_map, :financial_usd, 0.0),
      compute_units: Map.get(cost_map, :compute_units, 0),
      llm_tokens: Map.get(cost_map, :llm_tokens, %{input: 0, output: 0}),
      api_calls: Map.get(cost_map, :api_calls, 0),
      memory_bytes: Map.get(cost_map, :memory_bytes, 0),
      network_bytes: Map.get(cost_map, :network_bytes, 0)
    }
  end

  defp calculate_cost_variance(estimated, actual) do
    estimated_usd = estimated.financial_usd
    actual_usd = actual.financial_usd

    absolute = actual_usd - estimated_usd
    percentage = if estimated_usd > 0 do
      ((actual_usd - estimated_usd) / estimated_usd) * 100
    else
      0.0
    end

    %{
      absolute_usd: absolute,
      percentage: percentage,
      within_budget: absolute <= estimated_usd * 0.1
    }
  end

  defp generate_record_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp store_cost_record(record, state) do
    timestamp = DateTime.to_unix(record.started_at, :microsecond)
    key = {timestamp, record.id}

    :ets.insert(state.cost_table, {key, record})

    # Update session costs
    update_session_costs(state.session_table, record)

    # Update instruction costs
    update_instruction_costs(state.instruction_table, record)
  end

  defp update_session_costs(session_table, record) do
    session_id = record.session_id
    cost_usd = record.actual_cost.financial_usd

    case :ets.lookup(session_table, session_id) do
      [{^session_id, existing}] ->
        updated = %{existing |
          total_cost_usd: existing.total_cost_usd + cost_usd,
          execution_count: existing.execution_count + 1,
          last_execution: record.ended_at
        }
        :ets.insert(session_table, {session_id, updated})

      [] ->
        new_session = %{
          session_id: session_id,
          total_cost_usd: cost_usd,
          execution_count: 1,
          first_execution: record.started_at,
          last_execution: record.ended_at
        }
        :ets.insert(session_table, {session_id, new_session})
    end
  end

  defp update_instruction_costs(instruction_table, record) do
    op = record.instruction_op
    cost_usd = record.actual_cost.financial_usd
    duration_ms = record.duration_ms

    case :ets.lookup(instruction_table, op) do
      [{^op, existing}] ->
        n = existing.execution_count + 1
        new_avg_cost = running_avg(existing.avg_cost_usd, cost_usd, n)
        new_avg_duration = running_avg(existing.avg_duration_ms, duration_ms, n)

        updated = %{existing |
          total_cost_usd: existing.total_cost_usd + cost_usd,
          execution_count: n,
          avg_cost_usd: new_avg_cost,
          avg_duration_ms: new_avg_duration,
          max_cost_usd: max(existing.max_cost_usd, cost_usd),
          min_cost_usd: min(existing.min_cost_usd, cost_usd)
        }
        :ets.insert(instruction_table, {op, updated})

      [] ->
        new_instruction = %{
          instruction_op: op,
          total_cost_usd: cost_usd,
          execution_count: 1,
          avg_cost_usd: cost_usd,
          avg_duration_ms: duration_ms * 1.0,
          max_cost_usd: cost_usd,
          min_cost_usd: cost_usd
        }
        :ets.insert(instruction_table, {op, new_instruction})
    end
  end

  defp running_avg(current_avg, new_value, n) do
    current_avg + (new_value - current_avg) / n
  end

  defp update_cost_aggregates(state, record) do
    cost_usd = record.actual_cost.financial_usd

    %{state |
      record_count: state.record_count + 1,
      total_cost_usd: state.total_cost_usd + cost_usd,
      daily_cost_usd: state.daily_cost_usd + cost_usd,
      stats: %{state.stats |
        total_records: state.stats.total_records + 1,
        total_cost_usd: state.stats.total_cost_usd + cost_usd
      }
    }
  end

  defp check_budget_alerts(state, record) do
    if state.config.enable_alerts do
      alerts = []

      # Check session budget
      session_cost = get_session_total_cost(state.session_table, record.session_id)
      alerts = if session_cost > state.config.budget.session_limit_usd do
        [create_alert(:session_budget_exceeded, record.session_id, session_cost, state.config.budget.session_limit_usd) | alerts]
      else
        alerts
      end

      # Check daily budget threshold
      daily_percentage = (state.daily_cost_usd / state.config.budget.daily_limit_usd) * 100
      alerts = if daily_percentage >= state.config.budget.alert_threshold_percentage do
        [create_alert(:daily_budget_threshold, "daily", state.daily_cost_usd, state.config.budget.daily_limit_usd) | alerts]
      else
        alerts
      end

      # Check total budget threshold
      total_percentage = (state.total_cost_usd / state.config.budget.total_budget_usd) * 100
      alerts = if total_percentage >= state.config.budget.alert_threshold_percentage do
        [create_alert(:total_budget_threshold, "total", state.total_cost_usd, state.config.budget.total_budget_usd) | alerts]
      else
        alerts
      end

      # Store alerts
      Enum.each(alerts, fn alert ->
        :ets.insert(state.alerts_table, {alert.id, alert})
      end)

      %{state | stats: %{state.stats | alerts_triggered: state.stats.alerts_triggered + length(alerts)}}
    else
      state
    end
  end

  defp get_session_total_cost(session_table, session_id) do
    case :ets.lookup(session_table, session_id) do
      [{^session_id, session}] -> session.total_cost_usd
      [] -> 0.0
    end
  end

  defp create_alert(type, scope, current_value, limit_value) do
    %{
      id: generate_record_id(),
      type: type,
      scope: scope,
      current_value: current_value,
      limit_value: limit_value,
      percentage: (current_value / limit_value) * 100,
      created_at: DateTime.utc_now(),
      acknowledged: false
    }
  end

  defp maybe_cleanup_records(%{record_count: count, config: %{max_records: max}} = state) when count > max do
    excess = count - max
    oldest_keys = :ets.tab2list(state.cost_table)
      |> Enum.sort_by(fn {{timestamp, _id}, _record} -> timestamp end)
      |> Enum.take(excess)
      |> Enum.map(fn {key, _record} -> key end)

    Enum.each(oldest_keys, &:ets.delete(state.cost_table, &1))

    %{state | record_count: max}
  end

  defp maybe_cleanup_records(state), do: state

  # ============================================================================
  # Private Functions - Cost Analysis
  # ============================================================================

  defp calculate_cost_summary(state, opts) do
    window_hours = Keyword.get(opts, :window_hours, state.config.analysis_window_hours)
    window_start = DateTime.add(DateTime.utc_now(), -window_hours, :hour)

    records = get_records_in_window(state.cost_table, window_start, DateTime.utc_now())

    if records == [] do
      empty_summary(state)
    else
      total_cost = Enum.sum(Enum.map(records, & &1.actual_cost.financial_usd))
      total_executions = length(records)

      %{
        total_cost_usd: total_cost,
        total_executions: total_executions,
        avg_cost_per_execution: safe_divide(total_cost, total_executions),
        cost_by_session: calculate_session_costs(records),
        cost_by_instruction: calculate_instruction_costs(records),
        cost_by_time_period: calculate_time_period_costs(records, window_hours),
        budget_status: calculate_budget_status(state)
      }
    end
  end

  defp empty_summary(state) do
    %{
      total_cost_usd: 0.0,
      total_executions: 0,
      avg_cost_per_execution: 0.0,
      cost_by_session: %{},
      cost_by_instruction: %{},
      cost_by_time_period: [],
      budget_status: calculate_budget_status(state)
    }
  end

  defp calculate_session_costs(records) do
    records
    |> Enum.group_by(& &1.session_id)
    |> Enum.map(fn {session_id, session_records} ->
      total = Enum.sum(Enum.map(session_records, & &1.actual_cost.financial_usd))
      {session_id, %{
        total_cost_usd: total,
        execution_count: length(session_records),
        avg_cost_usd: total / length(session_records)
      }}
    end)
    |> Enum.into(%{})
  end

  defp calculate_instruction_costs(records) do
    records
    |> Enum.group_by(& &1.instruction_op)
    |> Enum.map(fn {op, op_records} ->
      total = Enum.sum(Enum.map(op_records, & &1.actual_cost.financial_usd))
      {op, %{
        total_cost_usd: total,
        execution_count: length(op_records),
        avg_cost_usd: total / length(op_records)
      }}
    end)
    |> Enum.into(%{})
  end

  defp calculate_time_period_costs(records, window_hours) do
    # Divide window into periods (hourly for <= 24 hours, daily for more)
    period_size = if window_hours <= 24, do: :hour, else: :day
    periods_count = if window_hours <= 24, do: window_hours, else: div(window_hours, 24)

    records
    |> Enum.group_by(fn record ->
      truncate_to_period(record.started_at, period_size)
    end)
    |> Enum.map(fn {period, period_records} ->
      total = Enum.sum(Enum.map(period_records, & &1.actual_cost.financial_usd))
      %{
        period: period,
        total_cost_usd: total,
        execution_count: length(period_records)
      }
    end)
    |> Enum.sort_by(& &1.period)
    |> Enum.take(-periods_count)
  end

  defp truncate_to_period(datetime, :hour) do
    DateTime.truncate(datetime, :second)
    |> Map.put(:minute, 0)
    |> Map.put(:second, 0)
  end

  defp truncate_to_period(datetime, :day) do
    DateTime.to_date(datetime)
  end

  defp calculate_cost_breakdown(dimension, state, opts) do
    window_hours = Keyword.get(opts, :window_hours, state.config.analysis_window_hours)
    window_start = DateTime.add(DateTime.utc_now(), -window_hours, :hour)
    records = get_records_in_window(state.cost_table, window_start, DateTime.utc_now())

    case dimension do
      :session -> calculate_session_costs(records)
      :instruction -> calculate_instruction_costs(records)
      :time -> calculate_time_period_costs(records, window_hours)
      :resource -> calculate_resource_breakdown(records)
      _ -> %{}
    end
  end

  defp calculate_resource_breakdown(records) do
    total_llm_tokens = Enum.sum(Enum.map(records, fn r ->
      r.actual_cost.llm_tokens.input + r.actual_cost.llm_tokens.output
    end))
    total_api_calls = Enum.sum(Enum.map(records, & &1.actual_cost.api_calls))
    total_memory = Enum.sum(Enum.map(records, & &1.actual_cost.memory_bytes))
    total_network = Enum.sum(Enum.map(records, & &1.actual_cost.network_bytes))
    total_compute = Enum.sum(Enum.map(records, & &1.actual_cost.compute_units))

    %{
      llm_tokens: %{
        total: total_llm_tokens,
        avg_per_execution: safe_divide(total_llm_tokens, length(records))
      },
      api_calls: %{
        total: total_api_calls,
        avg_per_execution: safe_divide(total_api_calls, length(records))
      },
      memory_bytes: %{
        total: total_memory,
        avg_per_execution: safe_divide(total_memory, length(records))
      },
      network_bytes: %{
        total: total_network,
        avg_per_execution: safe_divide(total_network, length(records))
      },
      compute_units: %{
        total: total_compute,
        avg_per_execution: safe_divide(total_compute, length(records))
      }
    }
  end

  defp calculate_budget_status(state) do
    %{
      total_budget_usd: state.config.budget.total_budget_usd,
      total_spent_usd: state.total_cost_usd,
      total_remaining_usd: state.config.budget.total_budget_usd - state.total_cost_usd,
      total_utilization_percentage: (state.total_cost_usd / state.config.budget.total_budget_usd) * 100,
      daily_limit_usd: state.config.budget.daily_limit_usd,
      daily_spent_usd: state.daily_cost_usd,
      daily_remaining_usd: state.config.budget.daily_limit_usd - state.daily_cost_usd,
      daily_utilization_percentage: (state.daily_cost_usd / state.config.budget.daily_limit_usd) * 100,
      session_limit_usd: state.config.budget.session_limit_usd,
      alert_threshold_percentage: state.config.budget.alert_threshold_percentage,
      status: determine_budget_health(state)
    }
  end

  defp determine_budget_health(state) do
    total_pct = (state.total_cost_usd / state.config.budget.total_budget_usd) * 100
    daily_pct = (state.daily_cost_usd / state.config.budget.daily_limit_usd) * 100

    cond do
      total_pct >= 100 or daily_pct >= 100 -> :exceeded
      total_pct >= 90 or daily_pct >= 90 -> :critical
      total_pct >= 80 or daily_pct >= 80 -> :warning
      total_pct >= 50 or daily_pct >= 50 -> :moderate
      true -> :healthy
    end
  end

  # ============================================================================
  # Private Functions - Optimization Recommendations
  # ============================================================================

  defp generate_optimization_recommendations(state, opts) do
    window_hours = Keyword.get(opts, :window_hours, state.config.analysis_window_hours)
    window_start = DateTime.add(DateTime.utc_now(), -window_hours, :hour)
    records = get_records_in_window(state.cost_table, window_start, DateTime.utc_now())

    recommendations = []
    recommendations = recommendations ++ identify_high_cost_instructions(records)
    recommendations = recommendations ++ identify_cost_variance_issues(records)
    recommendations = recommendations ++ identify_efficiency_improvements(records, state)
    recommendations = recommendations ++ identify_budget_optimizations(state)

    # Get pattern-based recommendations from PatternClassifier
    pattern_recommendations = get_pattern_based_recommendations(state, records)
    recommendations = recommendations ++ pattern_recommendations

    # Sort by priority and estimated savings
    recommendations
    |> Enum.uniq_by(& &1.id)
    |> Enum.sort_by(fn r ->
      priority_weight = case r.priority do
        :critical -> 4
        :high -> 3
        :medium -> 2
        :low -> 1
      end
      {-priority_weight, -r.estimated_savings_usd}
    end)
    |> Enum.take(10)
  end

  defp identify_high_cost_instructions(records) do
    records
    |> Enum.group_by(& &1.instruction_op)
    |> Enum.filter(fn {_op, op_records} ->
      avg_cost = Enum.sum(Enum.map(op_records, & &1.actual_cost.financial_usd)) / length(op_records)
      avg_cost > @high_cost_threshold_usd
    end)
    |> Enum.map(fn {op, op_records} ->
      total_cost = Enum.sum(Enum.map(op_records, & &1.actual_cost.financial_usd))
      avg_cost = total_cost / length(op_records)
      potential_savings = total_cost * 0.3 # Assume 30% potential reduction

      %{
        id: "high_cost_#{op}",
        type: :cost_reduction,
        priority: if(avg_cost > @high_cost_threshold_usd * 2, do: :high, else: :medium),
        title: "High cost instruction: #{op}",
        description: "Instruction #{op} has an average cost of $#{Float.round(avg_cost, 4)} per execution, which is above the threshold. Consider optimization or caching.",
        estimated_savings_usd: potential_savings,
        estimated_savings_percentage: 30.0,
        implementation_effort: :medium,
        confidence: 0.8,
        affected_sessions: op_records |> Enum.map(& &1.session_id) |> Enum.uniq(),
        affected_instructions: [op],
        supporting_data: %{
          total_cost_usd: total_cost,
          avg_cost_usd: avg_cost,
          execution_count: length(op_records)
        }
      }
    end)
  end

  defp identify_cost_variance_issues(records) do
    records
    |> Enum.filter(fn record ->
      abs(record.variance.percentage) > @high_variance_threshold * 100
    end)
    |> Enum.group_by(& &1.instruction_op)
    |> Enum.filter(fn {_op, op_records} -> length(op_records) >= 3 end)
    |> Enum.map(fn {op, op_records} ->
      avg_variance = Enum.sum(Enum.map(op_records, & abs(&1.variance.percentage))) / length(op_records)

      %{
        id: "variance_#{op}",
        type: :efficiency_improvement,
        priority: if(avg_variance > 50, do: :high, else: :medium),
        title: "High cost variance for #{op}",
        description: "Instruction #{op} shows #{Float.round(avg_variance, 1)}% average cost variance. Consider investigating and stabilizing execution costs.",
        estimated_savings_usd: calculate_variance_savings(op_records),
        estimated_savings_percentage: avg_variance * 0.5,
        implementation_effort: :low,
        confidence: 0.7,
        affected_sessions: op_records |> Enum.map(& &1.session_id) |> Enum.uniq(),
        affected_instructions: [op],
        supporting_data: %{
          avg_variance_percentage: avg_variance,
          sample_count: length(op_records)
        }
      }
    end)
  end

  defp calculate_variance_savings(records) do
    total_overrun = records
      |> Enum.filter(& &1.variance.absolute_usd > 0)
      |> Enum.map(& &1.variance.absolute_usd)
      |> Enum.sum()

    total_overrun * 0.5 # Assume we can recover 50% of overruns
  end

  defp identify_efficiency_improvements(records, _state) do
    # Group by session and identify inefficient sessions
    records
    |> Enum.group_by(& &1.session_id)
    |> Enum.filter(fn {_session, session_records} ->
      avg_efficiency = calculate_session_efficiency(session_records)
      avg_efficiency < @inefficiency_threshold
    end)
    |> Enum.map(fn {session_id, session_records} ->
      avg_efficiency = calculate_session_efficiency(session_records)
      total_cost = Enum.sum(Enum.map(session_records, & &1.actual_cost.financial_usd))
      potential_savings = total_cost * (1 - avg_efficiency)

      %{
        id: "efficiency_#{session_id}",
        type: :efficiency_improvement,
        priority: if(avg_efficiency < 0.5, do: :high, else: :medium),
        title: "Low efficiency session: #{session_id}",
        description: "Session #{session_id} has #{Float.round(avg_efficiency * 100, 1)}% cost efficiency. Review execution patterns for optimization.",
        estimated_savings_usd: potential_savings,
        estimated_savings_percentage: (1 - avg_efficiency) * 100,
        implementation_effort: :medium,
        confidence: 0.75,
        affected_sessions: [session_id],
        affected_instructions: session_records |> Enum.map(& &1.instruction_op) |> Enum.uniq(),
        supporting_data: %{
          efficiency_score: avg_efficiency,
          total_cost_usd: total_cost,
          execution_count: length(session_records)
        }
      }
    end)
  end

  defp calculate_session_efficiency(records) do
    # Efficiency = estimated_cost / actual_cost (higher is better, capped at 1.0)
    total_estimated = Enum.sum(Enum.map(records, & &1.estimated_cost.financial_usd))
    total_actual = Enum.sum(Enum.map(records, & &1.actual_cost.financial_usd))

    if total_actual > 0 do
      min(total_estimated / total_actual, 1.0)
    else
      1.0
    end
  end

  defp identify_budget_optimizations(state) do
    recommendations = []

    # Check if approaching budget limits
    total_pct = (state.total_cost_usd / state.config.budget.total_budget_usd) * 100
    daily_pct = (state.daily_cost_usd / state.config.budget.daily_limit_usd) * 100

    recommendations = if total_pct >= 70 do
      [%{
        id: "budget_total_warning",
        type: :budget_reallocation,
        priority: if(total_pct >= 90, do: :critical, else: :high),
        title: "Total budget approaching limit",
        description: "#{Float.round(total_pct, 1)}% of total budget consumed. Consider budget reallocation or cost reduction measures.",
        estimated_savings_usd: 0.0,
        estimated_savings_percentage: 0.0,
        implementation_effort: :low,
        confidence: 0.95,
        affected_sessions: [],
        affected_instructions: [],
        supporting_data: %{
          current_spend: state.total_cost_usd,
          budget_limit: state.config.budget.total_budget_usd,
          utilization_percentage: total_pct
        }
      } | recommendations]
    else
      recommendations
    end

    recommendations = if daily_pct >= 70 do
      [%{
        id: "budget_daily_warning",
        type: :budget_reallocation,
        priority: if(daily_pct >= 90, do: :critical, else: :high),
        title: "Daily budget approaching limit",
        description: "#{Float.round(daily_pct, 1)}% of daily budget consumed. Consider throttling or deferring non-critical operations.",
        estimated_savings_usd: 0.0,
        estimated_savings_percentage: 0.0,
        implementation_effort: :trivial,
        confidence: 0.95,
        affected_sessions: [],
        affected_instructions: [],
        supporting_data: %{
          current_spend: state.daily_cost_usd,
          budget_limit: state.config.budget.daily_limit_usd,
          utilization_percentage: daily_pct
        }
      } | recommendations]
    else
      recommendations
    end

    recommendations
  end

  defp get_pattern_based_recommendations(state, records) do
    case state.integrations.pattern_classifier do
      nil -> []
      classifier ->
        executions = Enum.map(records, &convert_cost_to_execution_data/1)

        case PatternClassifier.classify_patterns(classifier, executions) do
          {:ok, patterns} ->
            patterns
            |> Enum.filter(& &1.confidence >= 0.6)
            |> Enum.map(&pattern_to_recommendation/1)

          {:error, _} -> []
        end
    end
  end

  defp pattern_to_recommendation(pattern) do
    %{
      id: "pattern_#{pattern.pattern_type}",
      type: :efficiency_improvement,
      priority: case pattern.predicted_impact do
        :critical -> :critical
        :high -> :high
        :medium -> :medium
        :low -> :low
      end,
      title: "Pattern detected: #{pattern.pattern_type}",
      description: "#{Enum.join(pattern.recommended_actions, ". ")}",
      estimated_savings_usd: 0.0,
      estimated_savings_percentage: pattern.confidence * 20,
      implementation_effort: :medium,
      confidence: pattern.confidence,
      affected_sessions: [],
      affected_instructions: [],
      supporting_data: %{
        pattern_type: pattern.pattern_type,
        time_horizon: pattern.time_horizon,
        feature_importance: pattern.feature_importance
      }
    }
  end

  # ============================================================================
  # Private Functions - Dashboard Data
  # ============================================================================

  defp build_dashboard_data(state, opts) do
    summary = calculate_cost_summary(state, opts)
    recommendations = generate_optimization_recommendations(state, opts)

    %{
      summary: summary,
      trends: calculate_cost_trends(state, opts),
      alerts: get_active_alerts(state),
      top_cost_drivers: identify_top_cost_drivers(state, opts),
      optimization_opportunities: recommendations,
      forecasts: generate_cost_forecast(state, opts),
      health_score: calculate_cost_health_score(state, summary)
    }
  end

  defp calculate_cost_trends(state, opts) do
    window_hours = Keyword.get(opts, :window_hours, state.config.analysis_window_hours)
    window_start = DateTime.add(DateTime.utc_now(), -window_hours, :hour)
    records = get_records_in_window(state.cost_table, window_start, DateTime.utc_now())

    if length(records) < 2 do
      %{direction: :stable, change_percentage: 0.0, confidence: 0.0}
    else
      # Split into two halves and compare
      sorted_records = Enum.sort_by(records, & &1.started_at)
      mid_point = div(length(sorted_records), 2)
      {first_half, second_half} = Enum.split(sorted_records, mid_point)

      first_half_avg = safe_divide(
        Enum.sum(Enum.map(first_half, & &1.actual_cost.financial_usd)),
        length(first_half)
      )
      second_half_avg = safe_divide(
        Enum.sum(Enum.map(second_half, & &1.actual_cost.financial_usd)),
        length(second_half)
      )

      change_percentage = if first_half_avg > 0 do
        ((second_half_avg - first_half_avg) / first_half_avg) * 100
      else
        0.0
      end

      direction = cond do
        change_percentage > 5 -> :increasing
        change_percentage < -5 -> :decreasing
        true -> :stable
      end

      %{
        direction: direction,
        change_percentage: change_percentage,
        first_period_avg: first_half_avg,
        second_period_avg: second_half_avg,
        confidence: min(length(records) / 20, 1.0)
      }
    end
  end

  defp get_active_alerts(state) do
    :ets.tab2list(state.alerts_table)
    |> Enum.map(fn {_id, alert} -> alert end)
    |> Enum.filter(& not &1.acknowledged)
    |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
    |> Enum.take(10)
  end

  defp identify_top_cost_drivers(state, opts) do
    window_hours = Keyword.get(opts, :window_hours, state.config.analysis_window_hours)
    window_start = DateTime.add(DateTime.utc_now(), -window_hours, :hour)
    records = get_records_in_window(state.cost_table, window_start, DateTime.utc_now())

    total_cost = Enum.sum(Enum.map(records, & &1.actual_cost.financial_usd))

    records
    |> Enum.group_by(& &1.instruction_op)
    |> Enum.map(fn {op, op_records} ->
      op_cost = Enum.sum(Enum.map(op_records, & &1.actual_cost.financial_usd))
      %{
        instruction_op: op,
        total_cost_usd: op_cost,
        percentage_of_total: safe_divide(op_cost, total_cost) * 100,
        execution_count: length(op_records),
        avg_cost_usd: op_cost / length(op_records)
      }
    end)
    |> Enum.sort_by(& -&1.total_cost_usd)
    |> Enum.take(5)
  end

  defp generate_cost_forecast(state, opts) do
    if state.config.enable_forecasting do
      window_hours = Keyword.get(opts, :window_hours, state.config.analysis_window_hours)
      forecast_hours = Keyword.get(opts, :forecast_hours, 24)
      window_start = DateTime.add(DateTime.utc_now(), -window_hours, :hour)
      records = get_records_in_window(state.cost_table, window_start, DateTime.utc_now())

      if records == [] do
        %{
          forecast_available: false,
          reason: "Insufficient data for forecasting (need at least 10 records)"
        }
      else
        hourly_rate = calculate_cost_rate(state)
        projected_cost = hourly_rate * forecast_hours

        %{
          forecast_available: true,
          hourly_cost_rate: hourly_rate,
          forecast_hours: forecast_hours,
          projected_cost_usd: projected_cost,
          projected_daily_cost_usd: hourly_rate * 24,
          confidence: calculate_forecast_confidence(records),
          will_exceed_daily_budget: (state.daily_cost_usd + projected_cost) > state.config.budget.daily_limit_usd,
          estimated_budget_exhaustion_hours: estimate_budget_exhaustion(state, hourly_rate)
        }
      end
    else
      %{forecast_available: false, reason: "Forecasting disabled"}
    end
  end

  defp calculate_cost_rate(state) do
    # Calculate cost rate per hour based on recent activity
    window_start = DateTime.add(DateTime.utc_now(), -1, :hour)
    records = get_records_in_window(state.cost_table, window_start, DateTime.utc_now())

    if records == [] do
      0.0
    else
      Enum.sum(Enum.map(records, & &1.actual_cost.financial_usd))
    end
  end

  defp project_daily_cost(state) do
    hourly_rate = calculate_cost_rate(state)
    hours_remaining = 24 - DateTime.utc_now().hour
    state.daily_cost_usd + (hourly_rate * hours_remaining)
  end

  defp calculate_forecast_confidence(records) do
    # Higher confidence with more data and consistent patterns
    data_confidence = min(length(records) / 50, 1.0)

    # Check variance in costs
    costs = Enum.map(records, & &1.actual_cost.financial_usd)
    avg_cost = Enum.sum(costs) / length(costs)
    variance = Enum.sum(Enum.map(costs, &:math.pow(&1 - avg_cost, 2))) / length(costs)
    std_dev = :math.sqrt(variance)
    cv = if avg_cost > 0, do: std_dev / avg_cost, else: 0.0

    consistency_confidence = max(0.0, 1.0 - cv)

    (data_confidence * 0.4 + consistency_confidence * 0.6)
  end

  defp estimate_budget_exhaustion(state, hourly_rate) do
    if hourly_rate > 0 do
      remaining_budget = state.config.budget.total_budget_usd - state.total_cost_usd
      remaining_budget / hourly_rate
    else
      nil
    end
  end

  defp calculate_cost_health_score(state, summary) do
    # Score from 0-100 based on multiple factors
    score = 100.0

    # Budget utilization penalty
    budget_pct = summary.budget_status.total_utilization_percentage
    score = score - (budget_pct * 0.3) # Lose up to 30 points for budget usage

    # Variance penalty
    window_start = DateTime.add(DateTime.utc_now(), -state.config.analysis_window_hours, :hour)
    records = get_records_in_window(state.cost_table, window_start, DateTime.utc_now())

    score = if records != [] do
      avg_variance = Enum.sum(Enum.map(records, & abs(&1.variance.percentage))) / length(records)
      variance_penalty = min(avg_variance * 0.2, 20) # Lose up to 20 points for high variance

      # Efficiency score
      avg_efficiency = Enum.sum(Enum.map(records, fn r ->
        if r.actual_cost.financial_usd > 0 do
          min(r.estimated_cost.financial_usd / r.actual_cost.financial_usd, 1.0)
        else
          1.0
        end
      end)) / length(records)

      efficiency_penalty = (1 - avg_efficiency) * 30 # Lose up to 30 points for inefficiency
      score - variance_penalty - efficiency_penalty
    else
      score
    end

    # Alert penalty
    active_alerts = :ets.info(state.alerts_table, :size)
    score = score - (active_alerts * 5) # Lose 5 points per active alert

    max(0.0, min(100.0, score))
  end

  # ============================================================================
  # Private Functions - Export
  # ============================================================================

  defp export_to_json(state) do
    records = :ets.tab2list(state.cost_table) |> Enum.map(fn {_key, record} -> record end)
    session_costs = :ets.tab2list(state.session_table) |> Enum.into(%{})
    instruction_costs = :ets.tab2list(state.instruction_table) |> Enum.into(%{})

    data = %{
      records: records,
      session_costs: session_costs,
      instruction_costs: instruction_costs,
      stats: state.stats,
      config: state.config,
      exported_at: DateTime.utc_now()
    }

    {:ok, Jason.encode!(data)}
  end

  defp export_to_csv(state) do
    records = :ets.tab2list(state.cost_table) |> Enum.map(fn {_key, record} -> record end)

    headers = "id,session_id,instruction_id,instruction_op,started_at,duration_ms,estimated_cost_usd,actual_cost_usd,variance_usd,variance_percentage\n"

    rows = Enum.map(records, fn record ->
      [
        record.id,
        record.session_id,
        record.instruction_id,
        record.instruction_op,
        DateTime.to_iso8601(record.started_at),
        record.duration_ms,
        Float.round(record.estimated_cost.financial_usd, 6),
        Float.round(record.actual_cost.financial_usd, 6),
        Float.round(record.variance.absolute_usd, 6),
        Float.round(record.variance.percentage, 2)
      ]
      |> Enum.join(",")
    end)
    |> Enum.join("\n")

    {:ok, headers <> rows}
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp get_records_in_window(cost_table, start_time, end_time) do
    start_timestamp = DateTime.to_unix(start_time, :microsecond)
    end_timestamp = DateTime.to_unix(end_time, :microsecond)

    :ets.tab2list(cost_table)
    |> Enum.filter(fn {{timestamp, _id}, _record} ->
      timestamp >= start_timestamp and timestamp <= end_timestamp
    end)
    |> Enum.map(fn {_key, record} -> record end)
  end

  defp get_recent_cost_records(cost_table, limit) do
    :ets.tab2list(cost_table)
    |> Enum.sort_by(fn {{timestamp, _id}, _record} -> timestamp end, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn {_key, record} -> record end)
  end

  defp convert_cost_to_execution_data(record) do
    %{
      id: record.id,
      session_id: record.session_id,
      instruction_id: record.instruction_id,
      started_at: record.started_at,
      duration_ms: record.duration_ms,
      result: :success,
      cpu_usage: 0.5,
      memory_usage: record.actual_cost.memory_bytes,
      cost: record.actual_cost,
      metadata: record.metadata
    }
  end

  defp safe_divide(_numerator, 0), do: 0.0
  defp safe_divide(numerator, denominator), do: numerator / denominator

  defp get_day_start do
    DateTime.utc_now()
    |> DateTime.to_date()
    |> DateTime.new!(~T[00:00:00])
  end

  defp maybe_reset_daily_cost(state) do
    current_day_start = get_day_start()

    if DateTime.compare(current_day_start, state.daily_reset_at) == :gt do
      Logger.info("[CostProfiler] Daily cost reset: #{state.daily_cost_usd} -> 0.0")
      %{state | daily_cost_usd: 0.0, daily_reset_at: current_day_start}
    else
      state
    end
  end

  defp run_periodic_analysis(state) do
    # This could trigger background analysis tasks
    Logger.debug("[CostProfiler] Running periodic analysis")
    sync_with_execution_analyzer(state)
    sync_with_pattern_classifier(state)
  end
end
