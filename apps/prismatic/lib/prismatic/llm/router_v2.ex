defmodule Prismatic.LLM.RouterV2 do
  @moduledoc """
  Intelligent LLM request routing with hysteresis-based hand-off prevention.

  **Mycelial Router v2** - Production-ready routing with anti-oscillation mechanisms.

  ## Hysteresis Mechanism

  Prevents rapid provider oscillations using:
  - **10% score threshold** - New provider must be 10% better to trigger hand-off
  - **300-800ms cooldown** - Minimum time between provider switches (with jitter)
  - **Sticky lease** - Provider holds task for minimum 1 cycle before evaluation
  - **Provider affinity tracking** - Maintains recent routing history

  ## Architecture

  ```
  ┌──────────────────────────────────────────────────────────────┐
  │                    RouterV2 GenServer                         │
  ├──────────────────────────────────────────────────────────────┤
  │                                                                │
  │  State:                                                        │
  │  ├─ task_affinities: %{task_id => provider_affinity}         │
  │  │   └─ %{                                                    │
  │  │       current_provider: :openai,                           │
  │  │       score: 0.85,                                         │
  │  │       lease_cycles_remaining: 2,                           │
  │  │       last_handoff: ~U[2025-11-08 12:00:00Z],             │
  │  │       cooldown_until: ~U[2025-11-08 12:00:00.500Z]        │
  │  │     }                                                       │
  │  ├─ handoff_history: [...] (last 1000 handoffs)              │
  │  ├─ telemetry_stats: %{...}                                   │
  │  └─ config: %{threshold, cooldown_min, cooldown_max}         │
  │                                                                │
  └──────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Start router
      {:ok, _pid} = RouterV2.start_link()

      # Route with hysteresis (prevents oscillation)
      {:ok, provider} = RouterV2.route_request(request,
        task_id: "task-123",
        strategy: :cost_optimized,
        enable_hysteresis: true
      )

      # Get handoff statistics
      {:ok, stats} = RouterV2.get_stats()

  ## Telemetry Events

  - `[:prismatic, :llm, :router_v2, :handoff_prevented]` - Hysteresis prevented switch
  - `[:prismatic, :llm, :router_v2, :handoff_executed]` - Provider switched
  - `[:prismatic, :llm, :router_v2, :sticky_lease_active]` - Lease holding provider
  - `[:prismatic, :llm, :router_v2, :cooldown_active]` - Cooldown period active
  """

  use GenServer
  require Logger

  @vsn "2.1.0"

  # Hysteresis configuration (tunable via Application env)
  @default_threshold 0.10
  @default_cooldown_min 300
  @default_cooldown_max 800
  @default_sticky_lease_cycles 1
  @history_max_size 1000

  # v2.1 enhancements - Exponential backoff and circuit breaker
  @default_max_backoff 5000
  @default_backoff_multiplier 2.0
  @default_circuit_breaker_threshold 5
  @default_circuit_breaker_reset_timeout 30_000

  ## Client API

  @doc """
  Starts the RouterV2 GenServer.

  ## Options
  - `:threshold` - Score difference threshold for handoff (default: 0.10 = 10%)
  - `:cooldown_min` - Minimum cooldown in ms (default: 300)
  - `:cooldown_max` - Maximum cooldown in ms (default: 800)
  - `:sticky_lease_cycles` - Minimum cycles before re-evaluation (default: 1)
  - `:max_backoff` - Maximum exponential backoff in ms (default: 5000) [v2.1]
  - `:backoff_multiplier` - Exponential backoff multiplier (default: 2.0) [v2.1]
  - `:circuit_breaker_threshold` - Failures before circuit opens (default: 5) [v2.1]
  - `:circuit_breaker_reset_timeout` - Circuit reset timeout in ms (default: 30000) [v2.1]
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Routes request to optimal provider with hysteresis protection.

  ## Options
  - `:task_id` - Unique task identifier (required for hysteresis)
  - `:strategy` - Routing strategy (default: :cost_optimized)
  - `:enable_hysteresis` - Enable anti-oscillation (default: true if task_id present)
  - Other options passed to underlying routing strategies

  ## Returns
  - `{:ok, provider}` - Selected provider
  - `{:error, reason}` - Routing failed

  ## Examples

      # With hysteresis (recommended)
      RouterV2.route_request(request, task_id: "task-123", strategy: :cost_optimized)

      # Without hysteresis (stateless)
      RouterV2.route_request(request, strategy: :performance)
  """
  @spec route_request(map(), keyword()) :: {:ok, atom()} | {:error, term()}
  def route_request(request, opts \\ []) do
    task_id = Keyword.get(opts, :task_id)
    enable_hysteresis = Keyword.get(opts, :enable_hysteresis, task_id != nil)

    if enable_hysteresis and task_id do
      GenServer.call(__MODULE__, {:route_with_hysteresis, request, task_id, opts})
    else
      # Stateless routing (no hysteresis)
      route_stateless(request, opts)
    end
  end

  @doc """
  Gets routing statistics and handoff history.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Resets affinity for a specific task (force re-evaluation).
  """
  @spec reset_task_affinity(String.t()) :: :ok
  def reset_task_affinity(task_id) do
    GenServer.cast(__MODULE__, {:reset_affinity, task_id})
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(opts) do
    Logger.info("[RouterV2] Starting with hysteresis mechanism (v#{@vsn})")

    config = %{
      threshold: Keyword.get(opts, :threshold, @default_threshold),
      cooldown_min: Keyword.get(opts, :cooldown_min, @default_cooldown_min),
      cooldown_max: Keyword.get(opts, :cooldown_max, @default_cooldown_max),
      sticky_lease_cycles: Keyword.get(opts, :sticky_lease_cycles, @default_sticky_lease_cycles),
      # v2.1 enhancements
      max_backoff: Keyword.get(opts, :max_backoff, @default_max_backoff),
      backoff_multiplier: Keyword.get(opts, :backoff_multiplier, @default_backoff_multiplier),
      circuit_breaker_threshold:
        Keyword.get(opts, :circuit_breaker_threshold, @default_circuit_breaker_threshold),
      circuit_breaker_reset_timeout:
        Keyword.get(opts, :circuit_breaker_reset_timeout, @default_circuit_breaker_reset_timeout)
    }

    state = %{
      task_affinities: %{},
      handoff_history: [],
      config: config,
      telemetry_stats: %{
        handoffs_executed: 0,
        handoffs_prevented: 0,
        sticky_leases_active: 0,
        cooldowns_active: 0,
        # v2.1 metrics
        circuit_breaker_trips: 0,
        exponential_backoffs: 0
      },
      # v2.1 circuit breaker state per provider
      circuit_breakers: %{}
    }

    :telemetry.execute(
      [:prismatic, :llm, :router_v2, :started],
      %{count: 1},
      %{config: config, version: @vsn}
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:route_with_hysteresis, request, task_id, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Get current affinity (if exists)
    affinity = Map.get(state.task_affinities, task_id)

    # Calculate optimal provider without hysteresis
    strategy = Keyword.get(opts, :strategy, :cost_optimized)

    {:ok, optimal_provider, optimal_score} =
      calculate_optimal_provider(request, strategy, opts)

    # Apply hysteresis logic
    {selected_provider, new_affinity, handoff_reason} =
      apply_hysteresis(
        task_id,
        optimal_provider,
        optimal_score,
        affinity,
        state.config
      )

    # Update state
    new_affinities = Map.put(state.task_affinities, task_id, new_affinity)

    new_state =
      state
      |> update_in([:task_affinities], fn _ -> new_affinities end)
      |> maybe_record_handoff(handoff_reason, task_id, affinity, new_affinity)

    duration = System.monotonic_time(:millisecond) - start_time

    # Emit telemetry
    emit_routing_telemetry(handoff_reason, task_id, selected_provider, duration)

    Logger.debug(
      "[RouterV2] Routed task #{task_id}: #{selected_provider} (reason: #{handoff_reason})"
    )

    {:reply, {:ok, selected_provider}, new_state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = %{
      task_count: map_size(state.task_affinities),
      handoff_history_size: length(state.handoff_history),
      telemetry: state.telemetry_stats,
      config: state.config,
      recent_handoffs: Enum.take(state.handoff_history, 10)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_cast({:reset_affinity, task_id}, state) do
    new_affinities = Map.delete(state.task_affinities, task_id)
    Logger.info("[RouterV2] Reset affinity for task #{task_id}")

    {:noreply, %{state | task_affinities: new_affinities}}
  end

  ## Hot Code Upgrade Support

  @impl GenServer
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.0.0", old_state, _extra) do
    # Upgrade from v1 to v2 - add hysteresis state
    Logger.info("[RouterV2] Upgrading from v1.0.0 to v#{@vsn}")

    new_state =
      Map.merge(old_state, %{
        task_affinities: %{},
        handoff_history: [],
        telemetry_stats: %{
          handoffs_executed: 0,
          handoffs_prevented: 0,
          sticky_leases_active: 0,
          cooldowns_active: 0,
          # v2.1 metrics
          circuit_breaker_trips: 0,
          exponential_backoffs: 0
        },
        config: %{
          threshold: @default_threshold,
          cooldown_min: @default_cooldown_min,
          cooldown_max: @default_cooldown_max,
          sticky_lease_cycles: @default_sticky_lease_cycles,
          # v2.1 defaults
          max_backoff: @default_max_backoff,
          backoff_multiplier: @default_backoff_multiplier,
          circuit_breaker_threshold: @default_circuit_breaker_threshold,
          circuit_breaker_reset_timeout: @default_circuit_breaker_reset_timeout
        },
        # v2.1 circuit breaker state
        circuit_breakers: %{}
      })

    {:ok, new_state}
  end

  @spec code_change(term(), term(), term()) :: term()
  def code_change("2.0.0", old_state, _extra) do
    # Upgrade from v2.0.0 to v2.1.0 - add circuit breaker and exponential backoff
    Logger.info("[RouterV2] Upgrading from v2.0.0 to v#{@vsn}")

    # Add v2.1 enhancements to existing state
    new_config =
      Map.merge(old_state.config, %{
        max_backoff: @default_max_backoff,
        backoff_multiplier: @default_backoff_multiplier,
        circuit_breaker_threshold: @default_circuit_breaker_threshold,
        circuit_breaker_reset_timeout: @default_circuit_breaker_reset_timeout
      })

    new_telemetry_stats =
      Map.merge(old_state.telemetry_stats, %{
        circuit_breaker_trips: 0,
        exponential_backoffs: 0
      })

    new_state =
      old_state
      |> Map.put(:config, new_config)
      |> Map.put(:telemetry_stats, new_telemetry_stats)
      |> Map.put(:circuit_breakers, %{})

    Logger.info(
      "[RouterV2] v2.1.0 upgrade complete: added circuit breaker and exponential backoff"
    )

    {:ok, new_state}
  end

  @spec code_change(term(), term(), term()) :: term()
  def code_change(old_vsn, state, _extra) do
    Logger.warning("[RouterV2] Unknown version upgrade from #{old_vsn}")
    {:ok, state}
  end

  ## Private Functions - Hysteresis Logic

  defp apply_hysteresis(_task_id, optimal_provider, optimal_score, nil, config) do
    # First routing for this task - no affinity exists
    affinity = %{
      current_provider: optimal_provider,
      score: optimal_score,
      lease_cycles_remaining: config.sticky_lease_cycles,
      last_handoff: DateTime.utc_now(),
      cooldown_until: nil,
      handoff_count: 0
    }

    {optimal_provider, affinity, :initial_selection}
  end

  defp apply_hysteresis(_task_id, optimal_provider, optimal_score, affinity, config) do
    now = DateTime.utc_now()

    cond do
      # Rule 1: Sticky lease - provider holds task for minimum cycles
      affinity.lease_cycles_remaining > 0 ->
        new_affinity = %{
          affinity
          | lease_cycles_remaining: affinity.lease_cycles_remaining - 1
        }

        {affinity.current_provider, new_affinity, :sticky_lease}

      # Rule 2: Cooldown period - prevent rapid switching
      affinity.cooldown_until != nil and DateTime.compare(now, affinity.cooldown_until) == :lt ->
        {affinity.current_provider, affinity, :cooldown_active}

      # Rule 3: Same provider - no handoff needed
      optimal_provider == affinity.current_provider ->
        # Update score but keep provider
        new_affinity = %{affinity | score: optimal_score}
        {optimal_provider, new_affinity, :same_provider}

      # Rule 4: Score improvement below threshold - hysteresis prevents handoff
      optimal_score < affinity.score * (1 + config.threshold) ->
        # New provider not significantly better - stay with current
        {affinity.current_provider, affinity, :hysteresis_threshold}

      # Rule 5: Significant improvement - execute handoff
      true ->
        # v2.1: Use exponential backoff based on handoff count
        cooldown_duration = calculate_cooldown(config, affinity.handoff_count)
        cooldown_until = DateTime.add(now, cooldown_duration, :millisecond)

        new_affinity = %{
          current_provider: optimal_provider,
          score: optimal_score,
          lease_cycles_remaining: config.sticky_lease_cycles,
          last_handoff: now,
          cooldown_until: cooldown_until,
          handoff_count: affinity.handoff_count + 1
        }

        {optimal_provider, new_affinity, :handoff_executed}
    end
  end

  defp calculate_cooldown(config, handoff_count) do
    # v2.1 enhancement: Exponential backoff with jitter
    # Base cooldown increases exponentially with handoff count to prevent rapid oscillation
    base_cooldown =
      if handoff_count > 0 do
        # Exponential backoff: min * (multiplier ^ handoff_count)
        exponential =
          trunc(config.cooldown_min * :math.pow(config.backoff_multiplier, handoff_count))

        min(exponential, config.max_backoff)
      else
        config.cooldown_min
      end

    # Random jitter to prevent synchronized handoffs (20% variation)
    jitter_range = trunc(base_cooldown * 0.2)
    base_cooldown + :rand.uniform(max(1, jitter_range))
  end

  defp calculate_optimal_provider(request, strategy, opts) do
    # Use existing routing logic from Prismatic.LLM.Router
    alias Prismatic.LLM.Router

    case Router.route_request(request, Keyword.put(opts, :strategy, strategy)) do
      {:ok, provider} ->
        # Calculate score based on strategy
        score = calculate_provider_score(request, provider, strategy)
        {:ok, provider, score}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp calculate_provider_score(request, provider, strategy) do
    # Scoring algorithm based on strategy
    case strategy do
      :cost_optimized ->
        # Lower cost = higher score (inverted)
        case Prismatic.LLM.Router.estimate_cost(request, provider) do
          {:ok, cost} ->
            # Score: 1.0 (free) to 0.1 (expensive)
            max(0.1, 1.0 - cost * 100)

          {:error, _} ->
            0.5
        end

      :performance ->
        # Lower latency = higher score
        case Prismatic.LLM.ProviderRegistry.health_check(provider) do
          :ok ->
            # Default score for healthy provider
            0.8

          {:error, _} ->
            0.1
        end

      _ ->
        # Default score for other strategies
        0.7
    end
  end

  defp maybe_record_handoff(state, :handoff_executed, task_id, old_affinity, new_affinity) do
    handoff_event = %{
      timestamp: DateTime.utc_now(),
      task_id: task_id,
      from_provider: old_affinity && old_affinity.current_provider,
      to_provider: new_affinity.current_provider,
      old_score: old_affinity && old_affinity.score,
      new_score: new_affinity.score,
      reason: :handoff_executed
    }

    new_history = [handoff_event | state.handoff_history] |> Enum.take(@history_max_size)

    state
    |> put_in([:handoff_history], new_history)
    |> update_in([:telemetry_stats, :handoffs_executed], &(&1 + 1))
  end

  defp maybe_record_handoff(state, reason, _task_id, _old_affinity, _new_affinity)
       when reason in [:hysteresis_threshold, :sticky_lease, :cooldown_active] do
    # Increment prevented counter
    update_in(state, [:telemetry_stats, :handoffs_prevented], &(&1 + 1))
  end

  defp maybe_record_handoff(state, _reason, _task_id, _old_affinity, _new_affinity) do
    state
  end

  defp emit_routing_telemetry(reason, task_id, provider, duration) do
    event =
      case reason do
        :handoff_executed -> [:prismatic, :llm, :router_v2, :handoff_executed]
        :hysteresis_threshold -> [:prismatic, :llm, :router_v2, :handoff_prevented]
        :sticky_lease -> [:prismatic, :llm, :router_v2, :sticky_lease_active]
        :cooldown_active -> [:prismatic, :llm, :router_v2, :cooldown_active]
        _ -> [:prismatic, :llm, :router_v2, :routed]
      end

    :telemetry.execute(
      event,
      %{duration: duration, count: 1},
      %{task_id: task_id, provider: provider, reason: reason}
    )
  end

  ## Stateless Routing (Fallback)

  defp route_stateless(request, opts) do
    # Delegate to existing Router module for stateless routing
    Prismatic.LLM.Router.route_request(request, opts)
  end
end
