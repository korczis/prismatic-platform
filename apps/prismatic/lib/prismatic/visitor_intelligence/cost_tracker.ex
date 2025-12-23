defmodule PrismaticVisitorIntelligence.CostTracker do
  @moduledoc """
  Simplified cost tracking system for API usage in HAWKEYE.

  Tracks API costs, usage patterns, and budget thresholds.
  """

  use GenServer
  require Logger

  # Default budget configuration
  @default_budgets %{
    ip_api: %{
      daily_limit_usd: 10.00,
      monthly_limit_usd: 200.00,
      alert_thresholds: [0.50, 0.75, 0.90]
    }
  }

  # State structure
  defstruct [
    :call_history_table,
    :usage_stats_table,
    :budget_configs,
    :alert_handlers
  ]

  ## Public API

  @doc """
  Starts the cost tracker GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records an API call with cost and metadata.
  """
  def record_api_call(provider, metadata) do
    GenServer.cast(__MODULE__, {:record_call, provider, metadata})
  end

  @doc """
  Gets current usage statistics for a provider.
  """
  def get_current_usage(provider) do
    GenServer.call(__MODULE__, {:get_usage, provider})
  end

  @doc """
  Gets overall budget status.
  """
  def get_budget_status do
    GenServer.call(__MODULE__, :get_budget_status)
  end

  @doc """
  Gets cost analytics with filtering.
  """
  def get_analytics(filters \\ %{}) do
    GenServer.call(__MODULE__, {:get_analytics, filters})
  end

  @doc """
  Registers an alert handler function.
  """
  def register_alert_handler(handler_fun) when is_function(handler_fun, 2) do
    GenServer.call(__MODULE__, {:register_alert_handler, handler_fun})
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    # Create ETS tables
    call_history_table = :ets.new(:cost_tracker_calls, [
      :ordered_set, :public, :named_table,
      read_concurrency: true
    ])

    usage_stats_table = :ets.new(:cost_tracker_stats, [
      :set, :public, :named_table,
      read_concurrency: true
    ])

    # Load budget configurations
    budget_configs = Keyword.get(opts, :budget_configs, @default_budgets)

    state = %__MODULE__{
      call_history_table: call_history_table,
      usage_stats_table: usage_stats_table,
      budget_configs: budget_configs,
      alert_handlers: []
    }

    Logger.info("CostTrackerSimple started with #{map_size(budget_configs)} provider budgets")

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:record_call, provider, metadata}, state) do
    timestamp = DateTime.utc_now()
    call_id = "#{provider}_#{DateTime.to_unix(timestamp, :millisecond)}_#{:rand.uniform(99999)}"

    enhanced_metadata = Map.merge(metadata, %{
      timestamp: timestamp,
      call_id: call_id
    })

    # Store call record
    :ets.insert(state.call_history_table, {call_id, provider, enhanced_metadata})

    # Update usage statistics
    update_usage_stats(state, provider, Map.get(metadata, :cost_usd, 0.0))

    {:noreply, state}
  end

  @impl GenServer
  def handle_call({:get_usage, provider}, _from, state) do
    case :ets.lookup(state.usage_stats_table, provider) do
      [{^provider, usage_stats}] ->
        {:reply, {:ok, usage_stats}, state}
      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_budget_status, _from, state) do
    budget_status = calculate_budget_status(state)
    {:reply, {:ok, budget_status}, state}
  end

  @impl GenServer
  def handle_call({:get_analytics, filters}, _from, state) do
    analytics = calculate_analytics(state, filters)
    {:reply, {:ok, analytics}, state}
  end

  @impl GenServer
  def handle_call({:register_alert_handler, handler_fun}, _from, state) do
    new_handlers = [handler_fun | state.alert_handlers]
    new_state = %{state | alert_handlers: new_handlers}
    {:reply, :ok, new_state}
  end

  ## Private Functions

  defp update_usage_stats(state, provider, cost_usd) do
    timestamp = DateTime.utc_now()

    current_stats = case :ets.lookup(state.usage_stats_table, provider) do
      [{^provider, stats}] -> stats
      [] -> %{
        total_calls: 0,
        total_cost_usd: 0.0,
        last_updated: timestamp
      }
    end

    updated_stats = %{
      total_calls: current_stats.total_calls + 1,
      total_cost_usd: current_stats.total_cost_usd + cost_usd,
      last_updated: timestamp
    }

    :ets.insert(state.usage_stats_table, {provider, updated_stats})
  end

  defp calculate_budget_status(state) do
    # Simple budget status calculation
    total_daily_cost = calculate_daily_cost(state)

    budget = Map.get(state.budget_configs, :ip_api, %{daily_limit_usd: 10.00})
    daily_limit = Map.get(budget, :daily_limit_usd, 10.00)

    daily_usage_pct = if daily_limit > 0, do: total_daily_cost / daily_limit, else: 0.0

    %{
      daily_usage_pct: daily_usage_pct,
      monthly_usage_pct: 0.0,  # Simplified
      alerts_triggered: if(daily_usage_pct > 0.75, do: [:high_usage], else: []),
      remaining_budget_usd: max(0.0, daily_limit - total_daily_cost)
    }
  end

  defp calculate_daily_cost(state) do
    today = Date.utc_today()
    start_of_day = DateTime.new!(today, ~T[00:00:00])

    :ets.foldl(fn {_call_id, _provider, metadata}, acc ->
      if DateTime.compare(metadata.timestamp, start_of_day) in [:gt, :eq] do
        acc + Map.get(metadata, :cost_usd, 0.0)
      else
        acc
      end
    end, 0.0, state.call_history_table)
  end

  defp calculate_analytics(state, _filters) do
    # Simple analytics calculation
    total_cost = :ets.foldl(fn {_call_id, _provider, metadata}, acc ->
      acc + Map.get(metadata, :cost_usd, 0.0)
    end, 0.0, state.call_history_table)

    total_calls = :ets.info(state.call_history_table, :size)

    %{
      total_calls: total_calls,
      total_cost_usd: total_cost,
      cost_per_call_avg: if(total_calls > 0, do: total_cost / total_calls, else: 0.0)
    }
  end
end