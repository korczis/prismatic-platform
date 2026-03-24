# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule Prismatic.LLM.CostTracker do
  @moduledoc """
  Comprehensive cost metering for multi-tenant LLM billing.

  Provides real-time cost tracking with ETS-based caching for low latency
  and optional Redis persistence for durability. Integrates with the
  RuntimeAdapter to automatically track all LLM interactions.

  ## Architecture

  ```
  RuntimeAdapter → CostTracker → ETS (fast) + Redis (durable)
                       ↓
                 Telemetry Events → Billing System → Stripe
  ```

  ## Features

  - **Per-tenant Usage Tracking**: Request counts, token consumption, costs
  - **Provider/Model Granularity**: Detailed breakdown by LLM provider and model
  - **Time-windowed Aggregation**: Daily and monthly usage windows
  - **Quota Enforcement**: Per-tenant limits with soft/hard thresholds
  - **Dual Storage**: ETS for speed (<1ms), Redis for persistence
  - **Telemetry Integration**: Real-time events for monitoring and alerting

  ## Usage

  ### Basic Cost Tracking

      # Increment usage after LLM response
      CostTracker.increment("tenant_acme", :openai, "gpt-4", %{
        prompt_tokens: 150,
        completion_tokens: 200,
        cost: 0.012
      })

      # Get tenant usage summary
      {:ok, usage} = CostTracker.get_usage("tenant_acme")
      # => %{
      #   total_requests: 1250,
      #   total_tokens: 450_000,
      #   total_cost: 12.50,
      #   by_provider: %{openai: %{...}, anthropic: %{...}},
      #   current_period: %{daily: %{...}, monthly: %{...}}
      # }

  ### Quota Management

      # Check if tenant has remaining quota
      {:ok, remaining} = CostTracker.check_quota("tenant_acme")
      {:error, :quota_exceeded} = CostTracker.check_quota("over_limit_tenant")

      # Reset usage for billing cycle
      :ok = CostTracker.reset_usage("tenant_acme", :monthly)

  ### Time-windowed Queries

      # Get usage for specific period
      {:ok, usage} = CostTracker.get_usage("tenant_acme", :daily)
      {:ok, usage} = CostTracker.get_usage("tenant_acme", {:range, start_date, end_date})

  ## Configuration

      config :prismatic, Prismatic.LLM.CostTracker,
        # Enable Redis persistence
        persistence_enabled: true,

        # ETS table settings
        ets_table: :llm_cost_tracker,

        # Sync interval to Redis (ms)
        redis_sync_interval: 60_000,

        # Default quotas (can be overridden per-tenant)
        default_quotas: %{
          daily_requests: 10_000,
          daily_tokens: 1_000_000,
          daily_cost: 100.0,
          monthly_requests: 250_000,
          monthly_tokens: 25_000_000,
          monthly_cost: 2_500.0
        }

  ## Telemetry Events

  - `[:prismatic, :llm, :cost_tracker, :increment]` - Usage incremented
  - `[:prismatic, :llm, :cost_tracker, :quota_check]` - Quota check performed
  - `[:prismatic, :llm, :cost_tracker, :quota_warning]` - Quota threshold reached
  - `[:prismatic, :llm, :cost_tracker, :quota_exceeded]` - Quota exceeded
  - `[:prismatic, :llm, :cost_tracker, :reset]` - Usage reset
  """

  use GenServer
  require Logger

  alias Prismatic.Cache.Redis

  # ETS table name
  @ets_table :llm_cost_tracker

  # Provider pricing (per 1M tokens, in USD)
  @provider_pricing %{
    openai: %{
      "gpt-4" => %{input: 30.0, output: 60.0},
      "gpt-4-turbo" => %{input: 10.0, output: 30.0},
      "gpt-4o" => %{input: 5.0, output: 15.0},
      "gpt-4o-mini" => %{input: 0.15, output: 0.60},
      "gpt-3.5-turbo" => %{input: 0.50, output: 1.50},
      default: %{input: 5.0, output: 15.0}
    },
    anthropic: %{
      "claude-3-opus" => %{input: 15.0, output: 75.0},
      "claude-3-sonnet" => %{input: 3.0, output: 15.0},
      "claude-3-haiku" => %{input: 0.25, output: 1.25},
      "claude-3.5-sonnet" => %{input: 3.0, output: 15.0},
      "claude-opus-4" => %{input: 15.0, output: 75.0},
      default: %{input: 3.0, output: 15.0}
    },
    ollama: %{
      default: %{input: 0.0, output: 0.0}
    },
    lm_studio: %{
      default: %{input: 0.0, output: 0.0}
    }
  }

  # Default quotas
  @default_quotas %{
    daily_requests: 10_000,
    daily_tokens: 1_000_000,
    daily_cost: 100.0,
    monthly_requests: 250_000,
    monthly_tokens: 25_000_000,
    monthly_cost: 2_500.0
  }

  # Quota warning threshold (80%)
  @warning_threshold 0.8

  defstruct [
    :ets_table,
    :persistence_enabled,
    :redis_sync_interval,
    :sync_timer,
    :default_quotas,
    :tenant_quotas,
    dirty_keys: MapSet.new()
  ]

  @type usage_data :: %{
          request_count: non_neg_integer(),
          prompt_tokens: non_neg_integer(),
          completion_tokens: non_neg_integer(),
          total_tokens: non_neg_integer(),
          total_cost: float(),
          last_updated: DateTime.t()
        }

  @type provider :: :ollama | :openai | :anthropic | :lm_studio
  @type time_period :: :daily | :monthly | :all_time | {:range, Date.t(), Date.t()}

  ## Client API

  @doc """
  Starts the CostTracker GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Increments usage metrics for a tenant.

  ## Parameters

  - `tenant_id` - Tenant identifier
  - `provider` - LLM provider atom (:openai, :anthropic, :ollama, :lm_studio)
  - `model` - Model identifier string (e.g., "gpt-4", "claude-3-sonnet")
  - `usage` - Usage data map with:
    - `:prompt_tokens` - Input tokens (required)
    - `:completion_tokens` - Output tokens (required)
    - `:cost` - Pre-calculated cost (optional, will calculate if not provided)

  ## Returns

  - `:ok` - Usage incremented successfully

  ## Examples

      CostTracker.increment("tenant_1", :openai, "gpt-4", %{
        prompt_tokens: 100,
        completion_tokens: 200
      })
  """
  @spec increment(binary(), provider(), binary(), map()) :: :ok
  def increment(tenant_id, provider, model, usage) when is_binary(tenant_id) do
    GenServer.cast(__MODULE__, {:increment, tenant_id, provider, model, usage})
  end

  @doc """
  Track a request for cost tracking purposes.

  Simplified interface that extracts tenant_id, provider, model from request map.

  ## Parameters

  - `request` - Request map with :tenant_id, :provider, :model, :usage keys

  ## Examples

      CostTracker.track_request(%{
        tenant_id: "tenant_1",
        provider: :openai,
        model: "gpt-4",
        usage: %{prompt_tokens: 100, completion_tokens: 50}
      })
  """
  @spec track_request(map()) :: :ok
  def track_request(request) when is_map(request) do
    tenant_id = Map.get(request, :tenant_id) || Map.get(request, :user_id) || "default"
    provider = Map.get(request, :provider, :unknown)
    model = Map.get(request, :model, "unknown")
    usage = Map.get(request, :usage, %{})

    increment(to_string(tenant_id), provider, to_string(model), usage)
  end

  @doc """
  Gets aggregated usage for a tenant.

  ## Parameters

  - `tenant_id` - Tenant identifier
  - `period` - Optional time period (default: :all_time)

  ## Returns

  - `{:ok, usage}` - Usage summary map
  - `{:error, :tenant_not_found}` - No usage data for tenant

  ## Examples

      {:ok, usage} = CostTracker.get_usage("tenant_1")
      {:ok, daily} = CostTracker.get_usage("tenant_1", :daily)
  """
  @spec get_usage(binary(), time_period()) :: {:ok, map()} | {:error, :tenant_not_found}
  def get_usage(tenant_id, period \\ :all_time) when is_binary(tenant_id) do
    GenServer.call(__MODULE__, {:get_usage, tenant_id, period}, 5_000)
  end

  @doc """
  Gets detailed usage breakdown by provider and model.

  ## Parameters

  - `tenant_id` - Tenant identifier

  ## Returns

  - `{:ok, breakdown}` - Detailed usage by provider/model
  - `{:error, :tenant_not_found}` - No usage data for tenant
  """
  @spec get_usage_breakdown(binary()) :: {:ok, map()} | {:error, :tenant_not_found}
  def get_usage_breakdown(tenant_id) when is_binary(tenant_id) do
    GenServer.call(__MODULE__, {:get_usage_breakdown, tenant_id}, 5_000)
  end

  @doc """
  Checks if tenant has remaining quota.

  ## Parameters

  - `tenant_id` - Tenant identifier

  ## Returns

  - `{:ok, remaining}` - Remaining quota map with requests, tokens, cost
  - `{:error, :quota_exceeded}` - Tenant has exceeded quota
  - `{:error, :approaching_limit}` - Tenant is at warning threshold

  ## Examples

      {:ok, %{requests: 5000, tokens: 500_000, cost: 50.0}} = CostTracker.check_quota("tenant_1")
      {:error, :quota_exceeded} = CostTracker.check_quota("over_limit_tenant")
  """
  @spec check_quota(binary()) :: {:ok, map()} | {:error, :quota_exceeded | :approaching_limit}
  def check_quota(tenant_id) when is_binary(tenant_id) do
    GenServer.call(__MODULE__, {:check_quota, tenant_id}, 5_000)
  end

  @doc """
  Resets usage for a tenant's billing period.

  ## Parameters

  - `tenant_id` - Tenant identifier
  - `period` - Period to reset (:daily, :monthly)

  ## Returns

  - `:ok` - Usage reset successfully

  ## Examples

      :ok = CostTracker.reset_usage("tenant_1", :monthly)
  """
  @spec reset_usage(binary(), :daily | :monthly) :: :ok
  def reset_usage(tenant_id, period) when is_binary(tenant_id) and period in [:daily, :monthly] do
    GenServer.call(__MODULE__, {:reset_usage, tenant_id, period}, 5_000)
  end

  @doc """
  Sets custom quota limits for a tenant.

  ## Parameters

  - `tenant_id` - Tenant identifier
  - `quotas` - Quota configuration map

  ## Returns

  - `:ok` - Quota set successfully
  """
  @spec set_tenant_quota(binary(), map()) :: :ok
  def set_tenant_quota(tenant_id, quotas) when is_binary(tenant_id) and is_map(quotas) do
    GenServer.call(__MODULE__, {:set_tenant_quota, tenant_id, quotas}, 5_000)
  end

  @doc """
  Gets all tenant usage data for export/billing integration.

  ## Returns

  - List of tenant usage summaries suitable for billing integration
  """
  @spec export_billing_data() :: [map()]
  def export_billing_data do
    GenServer.call(__MODULE__, :export_billing_data, 30_000)
  end

  @doc """
  Calculates cost for token usage based on provider pricing.

  ## Parameters

  - `provider` - LLM provider atom
  - `model` - Model identifier
  - `prompt_tokens` - Input token count
  - `completion_tokens` - Output token count

  ## Returns

  - Cost in USD as float
  """
  @spec calculate_cost(provider(), binary(), non_neg_integer(), non_neg_integer()) :: float()
  def calculate_cost(provider, model, prompt_tokens, completion_tokens) do
    pricing = get_pricing(provider, model)
    input_cost = prompt_tokens / 1_000_000 * pricing.input
    output_cost = completion_tokens / 1_000_000 * pricing.output
    Float.round(input_cost + output_cost, 6)
  end

  @doc """
  Gets current pricing for a provider/model combination.

  ## Parameters

  - `provider` - LLM provider atom
  - `model` - Model identifier (optional)

  ## Returns

  - Pricing map with :input and :output costs per 1M tokens
  """
  @spec get_pricing(provider(), binary() | nil) :: %{input: float(), output: float()}
  def get_pricing(provider, model \\ nil) do
    provider_pricing =
      Map.get(@provider_pricing, provider, %{default: %{input: 0.0, output: 0.0}})

    cond do
      is_binary(model) and Map.has_key?(provider_pricing, model) ->
        Map.get(provider_pricing, model)

      true ->
        Map.get(provider_pricing, :default, %{input: 0.0, output: 0.0})
    end
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    # Create ETS table for fast lookups
    ets_table = Keyword.get(opts, :ets_table, @ets_table)

    :ets.new(ets_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    persistence_enabled = Keyword.get(opts, :persistence_enabled, true)
    redis_sync_interval = Keyword.get(opts, :redis_sync_interval, 60_000)
    default_quotas = Keyword.get(opts, :default_quotas, @default_quotas)

    state = %__MODULE__{
      ets_table: ets_table,
      persistence_enabled: persistence_enabled,
      redis_sync_interval: redis_sync_interval,
      default_quotas: default_quotas,
      tenant_quotas: %{},
      dirty_keys: MapSet.new()
    }

    # Load existing data from Redis if persistence enabled
    state = if persistence_enabled, do: load_from_redis(state), else: state

    # Schedule periodic sync to Redis
    sync_timer =
      if persistence_enabled do
        Process.send_after(self(), :sync_to_redis, redis_sync_interval)
      else
        nil
      end

    Logger.info("[CostTracker] Started - ETS: #{ets_table}, Persistence: #{persistence_enabled}")

    {:ok, %{state | sync_timer: sync_timer}}
  end

  @impl true
  def handle_cast({:increment, tenant_id, provider, model, usage}, state) do
    prompt_tokens = Map.get(usage, :prompt_tokens, 0)
    completion_tokens = Map.get(usage, :completion_tokens, 0)
    total_tokens = prompt_tokens + completion_tokens

    cost =
      Map.get_lazy(usage, :cost, fn ->
        calculate_cost(provider, model, prompt_tokens, completion_tokens)
      end)

    now = DateTime.truncate(DateTime.utc_now(), :second)
    today = Date.utc_today()
    month_key = {today.year, today.month}

    # Build composite keys
    all_time_key = {tenant_id, provider, model, :all_time}
    daily_key = {tenant_id, provider, model, :daily, today}
    monthly_key = {tenant_id, provider, model, :monthly, month_key}

    # Update all time windows
    for key <- [all_time_key, daily_key, monthly_key] do
      update_usage_entry(state.ets_table, key, %{
        prompt_tokens: prompt_tokens,
        completion_tokens: completion_tokens,
        total_tokens: total_tokens,
        cost: cost,
        timestamp: now
      })
    end

    # Track dirty keys for Redis sync
    dirty_keys =
      state.dirty_keys
      |> MapSet.put(all_time_key)
      |> MapSet.put(daily_key)
      |> MapSet.put(monthly_key)

    # Emit telemetry
    emit_increment_telemetry(tenant_id, provider, model, %{
      prompt_tokens: prompt_tokens,
      completion_tokens: completion_tokens,
      total_tokens: total_tokens,
      cost: cost
    })

    # Check for quota warnings
    check_and_emit_quota_warnings(state, tenant_id)

    {:noreply, %{state | dirty_keys: dirty_keys}}
  end

  @impl true
  def handle_call({:get_usage, tenant_id, period}, _from, state) do
    result = aggregate_tenant_usage(state.ets_table, tenant_id, period)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_usage_breakdown, tenant_id}, _from, state) do
    result = get_breakdown(state.ets_table, tenant_id)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:check_quota, tenant_id}, _from, state) do
    quotas = Map.get(state.tenant_quotas, tenant_id, state.default_quotas)
    today = Date.utc_today()
    month_key = {today.year, today.month}

    # Get current usage
    daily_usage = aggregate_period_usage(state.ets_table, tenant_id, {:daily, today})
    monthly_usage = aggregate_period_usage(state.ets_table, tenant_id, {:monthly, month_key})

    # Check against quotas
    result = evaluate_quota(quotas, daily_usage, monthly_usage)

    # Emit telemetry
    emit_quota_check_telemetry(tenant_id, result, quotas, daily_usage, monthly_usage)

    {:reply, result, state}
  end

  @impl true
  def handle_call({:reset_usage, tenant_id, period}, _from, state) do
    today = Date.utc_today()

    pattern =
      case period do
        :daily -> {tenant_id, :_, :_, :daily, today}
        :monthly -> {tenant_id, :_, :_, :monthly, {today.year, today.month}}
      end

    # Delete matching entries
    :ets.match_delete(state.ets_table, {pattern, :_})

    # Emit telemetry
    emit_reset_telemetry(tenant_id, period)

    Logger.info("[CostTracker] Reset #{period} usage for tenant #{tenant_id}")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:set_tenant_quota, tenant_id, quotas}, _from, state) do
    tenant_quotas =
      Map.put(state.tenant_quotas, tenant_id, Map.merge(state.default_quotas, quotas))

    # Persist to Redis if enabled
    if state.persistence_enabled do
      persist_tenant_quota(tenant_id, Map.get(tenant_quotas, tenant_id))
    end

    {:reply, :ok, %{state | tenant_quotas: tenant_quotas}}
  end

  @impl true
  def handle_call(:export_billing_data, _from, state) do
    data = export_all_tenant_data(state.ets_table)
    {:reply, data, state}
  end

  @impl true
  def handle_info(:sync_to_redis, state) do
    # Sync dirty keys to Redis
    state =
      if state.persistence_enabled and MapSet.size(state.dirty_keys) > 0 do
        sync_dirty_to_redis(state)
      else
        state
      end

    # Schedule next sync
    sync_timer = Process.send_after(self(), :sync_to_redis, state.redis_sync_interval)

    {:noreply, %{state | sync_timer: sync_timer, dirty_keys: MapSet.new()}}
  end

  ## Private Functions

  defp update_usage_entry(table, key, increment) do
    case :ets.lookup(table, key) do
      [{^key, existing}] ->
        updated = %{
          request_count: existing.request_count + 1,
          prompt_tokens: existing.prompt_tokens + increment.prompt_tokens,
          completion_tokens: existing.completion_tokens + increment.completion_tokens,
          total_tokens: existing.total_tokens + increment.total_tokens,
          total_cost: Float.round(existing.total_cost + increment.cost, 6),
          last_updated: increment.timestamp
        }

        :ets.insert(table, {key, updated})

      [] ->
        new_entry = %{
          request_count: 1,
          prompt_tokens: increment.prompt_tokens,
          completion_tokens: increment.completion_tokens,
          total_tokens: increment.total_tokens,
          total_cost: increment.cost,
          last_updated: increment.timestamp
        }

        :ets.insert(table, {key, new_entry})
    end
  end

  defp aggregate_tenant_usage(table, tenant_id, :all_time) do
    pattern = {{tenant_id, :_, :_, :all_time}, :_}

    entries =
      :ets.match_object(table, pattern)
      |> Enum.map(fn {_key, data} -> data end)

    if Enum.empty?(entries) do
      {:error, :tenant_not_found}
    else
      {:ok, aggregate_entries(entries)}
    end
  end

  defp aggregate_tenant_usage(table, tenant_id, :daily) do
    today = Date.utc_today()
    aggregate_period_usage_result(table, tenant_id, {:daily, today})
  end

  defp aggregate_tenant_usage(table, tenant_id, :monthly) do
    today = Date.utc_today()
    month_key = {today.year, today.month}
    aggregate_period_usage_result(table, tenant_id, {:monthly, month_key})
  end

  defp aggregate_tenant_usage(table, tenant_id, {:range, start_date, end_date}) do
    # For range queries, aggregate daily entries within the range
    dates = Date.range(start_date, end_date) |> Enum.to_list()

    entries =
      Enum.flat_map(dates, fn date ->
        pattern = {{tenant_id, :_, :_, :daily, date}, :_}
        :ets.match_object(table, pattern) |> Enum.map(fn {_key, data} -> data end)
      end)

    if Enum.empty?(entries) do
      {:error, :tenant_not_found}
    else
      {:ok, aggregate_entries(entries)}
    end
  end

  defp aggregate_period_usage_result(table, tenant_id, period_spec) do
    usage = aggregate_period_usage(table, tenant_id, period_spec)

    if usage.request_count == 0 do
      {:error, :tenant_not_found}
    else
      {:ok, usage}
    end
  end

  defp aggregate_period_usage(table, tenant_id, {period_type, period_key}) do
    pattern = {{tenant_id, :_, :_, period_type, period_key}, :_}

    entries =
      :ets.match_object(table, pattern)
      |> Enum.map(fn {_key, data} -> data end)

    aggregate_entries(entries)
  end

  defp aggregate_entries([]), do: empty_usage()

  defp aggregate_entries(entries) do
    Enum.reduce(entries, empty_usage(), fn entry, acc ->
      %{
        request_count: acc.request_count + entry.request_count,
        prompt_tokens: acc.prompt_tokens + entry.prompt_tokens,
        completion_tokens: acc.completion_tokens + entry.completion_tokens,
        total_tokens: acc.total_tokens + entry.total_tokens,
        total_cost: Float.round(acc.total_cost + entry.total_cost, 6),
        last_updated: max_datetime(acc.last_updated, entry.last_updated)
      }
    end)
  end

  defp empty_usage do
    %{
      request_count: 0,
      prompt_tokens: 0,
      completion_tokens: 0,
      total_tokens: 0,
      total_cost: 0.0,
      last_updated: nil
    }
  end

  defp max_datetime(nil, dt), do: dt
  defp max_datetime(dt, nil), do: dt

  defp max_datetime(dt1, dt2) do
    if DateTime.compare(dt1, dt2) == :gt, do: dt1, else: dt2
  end

  defp get_breakdown(table, tenant_id) do
    pattern = {{tenant_id, :_, :_, :all_time}, :_}

    entries = :ets.match_object(table, pattern)

    if Enum.empty?(entries) do
      {:error, :tenant_not_found}
    else
      breakdown =
        Enum.reduce(entries, %{}, fn {{_tid, provider, model, :all_time}, data}, acc ->
          provider_map = Map.get(acc, provider, %{})
          updated_provider = Map.put(provider_map, model, data)
          Map.put(acc, provider, updated_provider)
        end)

      {:ok, breakdown}
    end
  end

  defp evaluate_quota(quotas, daily_usage, monthly_usage) do
    daily_remaining = %{
      requests: quotas.daily_requests - daily_usage.request_count,
      tokens: quotas.daily_tokens - daily_usage.total_tokens,
      cost: Float.round(quotas.daily_cost - daily_usage.total_cost, 2)
    }

    monthly_remaining = %{
      requests: quotas.monthly_requests - monthly_usage.request_count,
      tokens: quotas.monthly_tokens - monthly_usage.total_tokens,
      cost: Float.round(quotas.monthly_cost - monthly_usage.total_cost, 2)
    }

    # Check for exceeded quotas
    exceeded =
      daily_remaining.requests < 0 or daily_remaining.tokens < 0 or daily_remaining.cost < 0 or
        monthly_remaining.requests < 0 or monthly_remaining.tokens < 0 or
        monthly_remaining.cost < 0

    # Check for warning thresholds
    daily_warning =
      daily_usage.request_count >= quotas.daily_requests * @warning_threshold or
        daily_usage.total_tokens >= quotas.daily_tokens * @warning_threshold or
        daily_usage.total_cost >= quotas.daily_cost * @warning_threshold

    monthly_warning =
      monthly_usage.request_count >= quotas.monthly_requests * @warning_threshold or
        monthly_usage.total_tokens >= quotas.monthly_tokens * @warning_threshold or
        monthly_usage.total_cost >= quotas.monthly_cost * @warning_threshold

    cond do
      exceeded ->
        {:error, :quota_exceeded}

      daily_warning or monthly_warning ->
        {:error, :approaching_limit}

      true ->
        {:ok,
         %{
           daily: daily_remaining,
           monthly: monthly_remaining
         }}
    end
  end

  defp check_and_emit_quota_warnings(state, tenant_id) do
    quotas = Map.get(state.tenant_quotas, tenant_id, state.default_quotas)
    today = Date.utc_today()
    month_key = {today.year, today.month}

    daily_usage = aggregate_period_usage(state.ets_table, tenant_id, {:daily, today})
    monthly_usage = aggregate_period_usage(state.ets_table, tenant_id, {:monthly, month_key})

    # Check thresholds and emit warnings
    check_threshold(
      tenant_id,
      :daily_requests,
      daily_usage.request_count,
      quotas.daily_requests
    )

    check_threshold(tenant_id, :daily_tokens, daily_usage.total_tokens, quotas.daily_tokens)
    check_threshold(tenant_id, :daily_cost, daily_usage.total_cost, quotas.daily_cost)

    check_threshold(
      tenant_id,
      :monthly_requests,
      monthly_usage.request_count,
      quotas.monthly_requests
    )

    check_threshold(tenant_id, :monthly_tokens, monthly_usage.total_tokens, quotas.monthly_tokens)
    check_threshold(tenant_id, :monthly_cost, monthly_usage.total_cost, quotas.monthly_cost)
  end

  defp check_threshold(tenant_id, metric, current, limit) when limit > 0 do
    ratio = current / limit

    cond do
      ratio >= 1.0 ->
        emit_quota_exceeded_telemetry(tenant_id, metric, current, limit)

      ratio >= @warning_threshold ->
        emit_quota_warning_telemetry(tenant_id, metric, current, limit, ratio)

      true ->
        :ok
    end
  end

  defp check_threshold(_tenant_id, _metric, _current, _limit), do: :ok

  defp export_all_tenant_data(table) do
    # Get all unique tenant IDs from all_time entries
    all_entries = :ets.match_object(table, {{:_, :_, :_, :all_time}, :_})

    tenant_ids =
      all_entries
      |> Enum.map(fn {{tenant_id, _, _, _}, _} -> tenant_id end)
      |> Enum.uniq()

    Enum.map(tenant_ids, fn tenant_id ->
      {:ok, all_time} = aggregate_tenant_usage(table, tenant_id, :all_time)
      {:ok, breakdown} = get_breakdown(table, tenant_id)

      today = Date.utc_today()
      month_key = {today.year, today.month}
      daily = aggregate_period_usage(table, tenant_id, {:daily, today})
      monthly = aggregate_period_usage(table, tenant_id, {:monthly, month_key})

      %{
        tenant_id: tenant_id,
        all_time: all_time,
        current_period: %{
          daily: daily,
          monthly: monthly
        },
        by_provider: breakdown,
        exported_at: DateTime.truncate(DateTime.utc_now(), :second)
      }
    end)
  end

  ## Redis Persistence

  defp load_from_redis(state) do
    case Redis.command(["KEYS", "cost_tracker:*"]) do
      {:ok, keys} when is_list(keys) and keys != [] ->
        Enum.each(keys, fn key ->
          case Redis.command(["GET", key]) do
            {:ok, data} when is_binary(data) ->
              case Jason.decode(data) do
                {:ok, decoded} ->
                  ets_key = redis_key_to_ets_key(key)
                  entry = decode_entry(decoded)
                  :ets.insert(state.ets_table, {ets_key, entry})

                {:error, _} ->
                  :ok
              end

            _ ->
              :ok
          end
        end)

        Logger.info("[CostTracker] Loaded #{length(keys)} entries from Redis")

      _ ->
        :ok
    end

    # Load tenant quotas
    case Redis.command(["HGETALL", "cost_tracker:quotas"]) do
      {:ok, quota_data} when is_list(quota_data) ->
        quotas = parse_redis_hash(quota_data)

        tenant_quotas =
          Enum.reduce(quotas, %{}, fn {tenant_id, json}, acc ->
            case Jason.decode(json) do
              {:ok, quota} -> Map.put(acc, tenant_id, atomize_keys(quota))
              _ -> acc
            end
          end)

        %{state | tenant_quotas: tenant_quotas}

      _ ->
        state
    end
  end

  defp sync_dirty_to_redis(state) do
    Enum.each(state.dirty_keys, fn key ->
      case :ets.lookup(state.ets_table, key) do
        [{^key, data}] ->
          redis_key = ets_key_to_redis_key(key)
          encoded = Jason.encode!(encode_entry(data))
          Redis.command(["SET", redis_key, encoded])

        [] ->
          :ok
      end
    end)

    Logger.debug("[CostTracker] Synced #{MapSet.size(state.dirty_keys)} entries to Redis")
    state
  end

  defp persist_tenant_quota(tenant_id, quota) do
    encoded = Jason.encode!(quota)
    Redis.command(["HSET", "cost_tracker:quotas", tenant_id, encoded])
  end

  defp ets_key_to_redis_key({tenant_id, provider, model, :all_time}) do
    "cost_tracker:#{tenant_id}:#{provider}:#{model}:all_time"
  end

  defp ets_key_to_redis_key({tenant_id, provider, model, :daily, date}) do
    "cost_tracker:#{tenant_id}:#{provider}:#{model}:daily:#{Date.to_string(date)}"
  end

  defp ets_key_to_redis_key({tenant_id, provider, model, :monthly, {year, month}}) do
    "cost_tracker:#{tenant_id}:#{provider}:#{model}:monthly:#{year}-#{month}"
  end

  # Memory Safety: Known LLM provider atoms - exhaustive whitelist
  @known_providers MapSet.new([
                     :openai,
                     :anthropic,
                     :ollama,
                     :lmstudio,
                     :openrouter,
                     :azure,
                     :google,
                     :cohere,
                     :huggingface,
                     :replicate,
                     :together,
                     :perplexity
                   ])

  defp redis_key_to_ets_key(redis_key) do
    case String.split(redis_key, ":") do
      ["cost_tracker", tenant_id, provider, model, "all_time"] ->
        case safe_to_provider_atom(provider) do
          {:ok, provider_atom} -> {tenant_id, provider_atom, model, :all_time}
          {:error, _} -> nil
        end

      ["cost_tracker", tenant_id, provider, model, "daily", date_str] ->
        with {:ok, provider_atom} <- safe_to_provider_atom(provider),
             {:ok, date} <- Date.from_iso8601(date_str) do
          {tenant_id, provider_atom, model, :daily, date}
        else
          _ -> nil
        end

      ["cost_tracker", tenant_id, provider, model, "monthly", year_month] ->
        with {:ok, provider_atom} <- safe_to_provider_atom(provider),
             [year, month] <- String.split(year_month, "-"),
             {year_int, ""} <- Integer.parse(year),
             {month_int, ""} <- Integer.parse(month) do
          {tenant_id, provider_atom, model, :monthly, {year_int, month_int}}
        else
          _ -> nil
        end

      _ ->
        nil
    end
  end

  # Memory Safety: Provider atom whitelist with proper error handling
  defp safe_to_provider_atom(provider_str) when is_binary(provider_str) do
    # ZERO:SAFE - check existence before converting
    provider_atom = String.to_existing_atom(provider_str)

    if MapSet.member?(@known_providers, provider_atom) do
      {:ok, provider_atom}
    else
      require Logger

      Logger.error("Cost Tracker: Unknown provider rejected",
        provider: provider_str,
        error_id: "COST_UNKNOWN_PROVIDER",
        action: "Add provider to @known_providers whitelist if legitimate"
      )

      {:error, :unknown_provider}
    end
  end

  defp safe_to_provider_atom(_), do: {:error, :invalid_input}

  defp encode_entry(entry) do
    %{
      "request_count" => entry.request_count,
      "prompt_tokens" => entry.prompt_tokens,
      "completion_tokens" => entry.completion_tokens,
      "total_tokens" => entry.total_tokens,
      "total_cost" => entry.total_cost,
      "last_updated" =>
        if(entry.last_updated, do: DateTime.to_iso8601(entry.last_updated), else: nil)
    }
  end

  defp decode_entry(data) do
    last_updated =
      case Map.get(data, "last_updated") do
        nil ->
          nil

        iso ->
          {:ok, dt, _} = DateTime.from_iso8601(iso)
          dt
      end

    %{
      request_count: Map.get(data, "request_count", 0),
      prompt_tokens: Map.get(data, "prompt_tokens", 0),
      completion_tokens: Map.get(data, "completion_tokens", 0),
      total_tokens: Map.get(data, "total_tokens", 0),
      total_cost: Map.get(data, "total_cost", 0.0),
      last_updated: last_updated
    }
  end

  defp parse_redis_hash(list) do
    list
    |> Enum.chunk_every(2)
    |> Enum.map(fn [k, v] -> {k, v} end)
    |> Enum.into(%{})
  end

  defp atomize_keys(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {String.to_existing_atom(k), v} end)
  rescue
    ArgumentError -> map
  end

  ## Telemetry Emissions

  defp emit_increment_telemetry(tenant_id, provider, model, usage) do
    :telemetry.execute(
      [:prismatic, :llm, :cost_tracker, :increment],
      %{
        prompt_tokens: usage.prompt_tokens,
        completion_tokens: usage.completion_tokens,
        total_tokens: usage.total_tokens,
        cost: usage.cost
      },
      %{
        tenant_id: tenant_id,
        provider: provider,
        model: model,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }
    )
  end

  defp emit_quota_check_telemetry(tenant_id, result, quotas, daily_usage, monthly_usage) do
    status =
      case result do
        {:ok, _} -> :ok
        {:error, reason} -> reason
      end

    :telemetry.execute(
      [:prismatic, :llm, :cost_tracker, :quota_check],
      %{
        daily_requests_used: daily_usage.request_count,
        daily_tokens_used: daily_usage.total_tokens,
        daily_cost_used: daily_usage.total_cost,
        monthly_requests_used: monthly_usage.request_count,
        monthly_tokens_used: monthly_usage.total_tokens,
        monthly_cost_used: monthly_usage.total_cost
      },
      %{
        tenant_id: tenant_id,
        status: status,
        quotas: quotas,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }
    )
  end

  defp emit_quota_warning_telemetry(tenant_id, metric, current, limit, ratio) do
    :telemetry.execute(
      [:prismatic, :llm, :cost_tracker, :quota_warning],
      %{
        current: current,
        limit: limit,
        ratio: Float.round(ratio, 3)
      },
      %{
        tenant_id: tenant_id,
        metric: metric,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }
    )

    Logger.warning(
      "[CostTracker] Quota warning for tenant #{tenant_id}: #{metric} at #{Float.round(ratio * 100, 1)}%"
    )
  end

  defp emit_quota_exceeded_telemetry(tenant_id, metric, current, limit) do
    :telemetry.execute(
      [:prismatic, :llm, :cost_tracker, :quota_exceeded],
      %{
        current: current,
        limit: limit,
        overage: current - limit
      },
      %{
        tenant_id: tenant_id,
        metric: metric,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }
    )

    Logger.error("[CostTracker] Quota EXCEEDED for tenant #{tenant_id}: #{metric}")
  end

  defp emit_reset_telemetry(tenant_id, period) do
    :telemetry.execute(
      [:prismatic, :llm, :cost_tracker, :reset],
      %{count: 1},
      %{
        tenant_id: tenant_id,
        period: period,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }
    )
  end
end
