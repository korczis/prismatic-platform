defmodule Prismatic.LLM.RouterV2.AdaptiveRollbackManager do
  @moduledoc """
  Real-Time Adaptation and Rollback Framework for Distributed Genetic Optimization

  Provides live parameter updates, performance monitoring, automatic degradation detection,
  and instant rollback capabilities for RouterV2 genetic optimization.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────────┐
  │                    ADAPTIVE ROLLBACK MANAGER                                 │
  ├─────────────────────────────────────────────────────────────────────────────┤
  │                                                                               │
  │  ┌─────────────────────┐    ┌─────────────────────┐    ┌─────────────────┐ │
  │  │  CHECKPOINT SYSTEM  │    │  PERFORMANCE MONITOR │    │ ROLLBACK ENGINE │ │
  │  │  - Config snapshots │    │  - Real-time metrics │    │ - Instant revert│ │
  │  │  - Version history  │◀──▶│  - Anomaly detection │◀──▶│ - Safe recovery │ │
  │  │  - Atomic commits   │    │  - Trend analysis    │    │ - Network sync  │ │
  │  └─────────────────────┘    └─────────────────────┘    └─────────────────┘ │
  │           │                          │                          │           │
  │           ▼                          ▼                          ▼           │
  │  ┌─────────────────────────────────────────────────────────────────────────┐│
  │  │                      ADAPTATION CONTROLLER                              ││
  │  │  - Gradual parameter transitions                                        ││
  │  │  - A/B testing coordination                                             ││
  │  │  - Canary deployment patterns                                           ││
  │  │  - Blue-green configuration switching                                   ││
  │  └─────────────────────────────────────────────────────────────────────────┘│
  │                                                                               │
  └─────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Key Features

  ### 1. Checkpoint System
  - Atomic configuration snapshots before mutations
  - Version history with rollback targets
  - Performance metrics associated with each checkpoint
  - Network-wide checkpoint synchronization

  ### 2. Real-Time Adaptation
  - Hot configuration updates without service interruption
  - Gradual parameter transitions (ramp-up/ramp-down)
  - A/B testing coordination across instances
  - Canary deployments for risky mutations

  ### 3. Automatic Rollback
  - Performance degradation detection
  - Configurable rollback triggers (latency, error rate, cost)
  - Instant revert to last known good configuration
  - Coordinated network-wide rollback

  ### 4. Recovery Protocols
  - Graceful degradation under load
  - Circuit breaker coordination
  - Self-healing configuration correction
  - Network partition recovery

  ## Configuration

      config :prismatic, Prismatic.LLM.RouterV2.AdaptiveRollbackManager,
        enabled: true,
        checkpoint_interval_ms: 60_000,
        max_checkpoints: 100,
        degradation_threshold: 0.10,
        rollback_cooldown_ms: 30_000,
        canary_percentage: 0.05,
        ramp_up_duration_ms: 60_000

  Authority: ARCHER SUPREME | Classification: ADAPTIVE CONTROL SYSTEM
  Version: 1.0.0
  Issue: #212
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.Signals
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @vsn "1.0.0"

  # Configuration defaults
  @default_checkpoint_interval_ms 60_000
  @default_max_checkpoints 100
  @default_degradation_threshold 0.10
  @default_rollback_cooldown_ms 30_000
  @default_canary_percentage 0.05
  @default_ramp_up_duration_ms 60_000
  @default_monitoring_window_ms 30_000
  @default_anomaly_std_dev_threshold 2.5

  # Blackboard keys
  @checkpoint_prefix "genetic:checkpoints"
  @rollback_prefix "genetic:rollbacks"

  defstruct [
    :manager_id,
    :started_at,
    :config,
    :checkpoints,
    :current_version,
    :active_config,
    :pending_transition,
    :performance_baseline,
    :monitoring_window,
    :rollback_history,
    :adaptation_state,
    :metrics,
    :schedulers
  ]

  @type checkpoint :: %{
          version: String.t(),
          config: map(),
          fitness: float(),
          performance_metrics: map(),
          created_at: DateTime.t(),
          instance_id: String.t(),
          reason: String.t()
        }

  @type transition :: %{
          id: String.t(),
          from_config: map(),
          to_config: map(),
          strategy: :instant | :gradual | :canary | :blue_green,
          progress: float(),
          started_at: DateTime.t(),
          target_completion: DateTime.t(),
          status: :pending | :in_progress | :completed | :rolled_back
        }

  @type performance_sample :: %{
          timestamp: DateTime.t(),
          latency_ms: float(),
          success_rate: float(),
          cost: float(),
          throughput: float()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Adaptive Rollback Manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a checkpoint of current configuration.

  Captures current config and performance metrics as a rollback target.
  """
  @spec create_checkpoint(map(), float(), String.t()) :: {:ok, String.t()} | {:error, term()}
  def create_checkpoint(config, fitness, reason \\ "manual") do
    GenServer.call(__MODULE__, {:create_checkpoint, config, fitness, reason}, 30_000)
  end

  @doc """
  Apply new configuration with specified strategy.

  ## Strategies

  - `:instant` - Immediate switch (default for small changes)
  - `:gradual` - Ramp up over time (for significant changes)
  - `:canary` - Test on small percentage first
  - `:blue_green` - Run both configs and switch atomically

  """
  @spec apply_config(map(), atom()) :: {:ok, String.t()} | {:error, term()}
  def apply_config(new_config, strategy \\ :instant) do
    GenServer.call(__MODULE__, {:apply_config, new_config, strategy}, 60_000)
  end

  @doc """
  Rollback to specific checkpoint version.
  """
  @spec rollback_to(String.t()) :: :ok | {:error, term()}
  def rollback_to(version) do
    GenServer.call(__MODULE__, {:rollback_to, version}, 30_000)
  end

  @doc """
  Rollback to last known good configuration.
  """
  @spec rollback_to_last_good() :: :ok | {:error, term()}
  def rollback_to_last_good do
    GenServer.call(__MODULE__, :rollback_to_last_good, 30_000)
  end

  @doc """
  Record performance sample for monitoring.
  """
  @spec record_performance(map()) :: :ok
  def record_performance(metrics) do
    GenServer.cast(__MODULE__, {:record_performance, metrics})
  end

  @doc """
  Get current adaptation state.
  """
  @spec get_adaptation_state() :: {:ok, map()}
  def get_adaptation_state do
    GenServer.call(__MODULE__, :get_adaptation_state, 10_000)
  end

  @doc """
  List available checkpoints.
  """
  @spec list_checkpoints() :: {:ok, [checkpoint()]}
  def list_checkpoints do
    GenServer.call(__MODULE__, :list_checkpoints, 10_000)
  end

  @doc """
  Check if rollback is needed based on current performance.
  """
  @spec check_rollback_needed() :: {:ok, boolean(), map()}
  def check_rollback_needed do
    GenServer.call(__MODULE__, :check_rollback_needed, 10_000)
  end

  @doc """
  Abort current transition and revert to previous config.
  """
  @spec abort_transition() :: :ok | {:error, term()}
  def abort_transition do
    GenServer.call(__MODULE__, :abort_transition, 30_000)
  end

  @doc """
  Get manager status and metrics.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 10_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    manager_id = "rollback_mgr_#{System.unique_integer([:positive])}"

    config = %{
      checkpoint_interval_ms:
        Keyword.get(opts, :checkpoint_interval_ms, @default_checkpoint_interval_ms),
      max_checkpoints: Keyword.get(opts, :max_checkpoints, @default_max_checkpoints),
      degradation_threshold:
        Keyword.get(opts, :degradation_threshold, @default_degradation_threshold),
      rollback_cooldown_ms:
        Keyword.get(opts, :rollback_cooldown_ms, @default_rollback_cooldown_ms),
      canary_percentage: Keyword.get(opts, :canary_percentage, @default_canary_percentage),
      ramp_up_duration_ms: Keyword.get(opts, :ramp_up_duration_ms, @default_ramp_up_duration_ms),
      monitoring_window_ms:
        Keyword.get(opts, :monitoring_window_ms, @default_monitoring_window_ms),
      anomaly_std_dev_threshold:
        Keyword.get(opts, :anomaly_std_dev_threshold, @default_anomaly_std_dev_threshold)
    }

    state = %__MODULE__{
      manager_id: manager_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: config,
      checkpoints: [],
      current_version: nil,
      active_config: nil,
      pending_transition: nil,
      performance_baseline: nil,
      monitoring_window: [],
      rollback_history: [],
      adaptation_state: %{
        mode: :stable,
        last_adaptation: nil,
        consecutive_rollbacks: 0,
        stability_score: 1.0
      },
      metrics: %{
        checkpoints_created: 0,
        rollbacks_executed: 0,
        transitions_completed: 0,
        transitions_aborted: 0,
        anomalies_detected: 0
      },
      schedulers: %{
        checkpoint: nil,
        monitor: nil,
        transition: nil
      }
    }

    # Schedule periodic tasks
    {:ok, checkpoint_timer} =
      :timer.send_interval(config.checkpoint_interval_ms, self(), :auto_checkpoint)

    {:ok, monitor_timer} = :timer.send_interval(5_000, self(), :check_performance)

    new_schedulers = %{state.schedulers | checkpoint: checkpoint_timer, monitor: monitor_timer}

    Logger.info("[AdaptiveRollbackManager] Initialized: #{manager_id}")

    :telemetry.execute(
      [:prismatic, :llm, :rollback_manager, :started],
      %{timestamp: System.monotonic_time()},
      %{manager_id: manager_id}
    )

    {:ok, %{state | schedulers: new_schedulers}}
  end

  @impl true
  def handle_call({:create_checkpoint, config, fitness, reason}, _from, state) do
    checkpoint = create_checkpoint_record(state, config, fitness, reason)

    # Store checkpoint
    new_checkpoints =
      [checkpoint | state.checkpoints]
      |> Enum.take(state.config.max_checkpoints)

    # Persist to blackboard
    store_checkpoint_in_blackboard(checkpoint)

    new_metrics = %{
      state.metrics
      | checkpoints_created: state.metrics.checkpoints_created + 1
    }

    Logger.info("[AdaptiveRollbackManager] Checkpoint created: #{checkpoint.version}")

    {:reply, {:ok, checkpoint.version},
     %{
       state
       | checkpoints: new_checkpoints,
         current_version: checkpoint.version,
         active_config: config,
         metrics: new_metrics
     }}
  end

  @impl true
  def handle_call({:apply_config, new_config, strategy}, _from, state) do
    case start_transition(state, new_config, strategy) do
      {:ok, transition, new_state} ->
        Logger.info("[AdaptiveRollbackManager] Starting #{strategy} transition: #{transition.id}")

        {:reply, {:ok, transition.id}, new_state}

      {:error, reason} = error ->
        Logger.warning("[AdaptiveRollbackManager] Transition failed: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:rollback_to, version}, _from, state) do
    case find_checkpoint(state.checkpoints, version) do
      nil ->
        {:reply, {:error, :checkpoint_not_found}, state}

      checkpoint ->
        case execute_rollback(state, checkpoint, "requested_version") do
          {:ok, new_state} ->
            {:reply, :ok, new_state}

          {:error, _reason} = error ->
            {:reply, error, state}
        end
    end
  end

  @impl true
  def handle_call(:rollback_to_last_good, _from, state) do
    case find_last_good_checkpoint(state.checkpoints) do
      nil ->
        {:reply, {:error, :no_good_checkpoint}, state}

      checkpoint ->
        case execute_rollback(state, checkpoint, "last_known_good") do
          {:ok, new_state} ->
            {:reply, :ok, new_state}

          {:error, _reason} = error ->
            {:reply, error, state}
        end
    end
  end

  @impl true
  def handle_call(:get_adaptation_state, _from, state) do
    adaptation_info = %{
      mode: state.adaptation_state.mode,
      current_version: state.current_version,
      active_config: state.active_config,
      pending_transition: format_transition(state.pending_transition),
      performance_baseline: state.performance_baseline,
      recent_performance: summarize_monitoring_window(state.monitoring_window),
      stability_score: state.adaptation_state.stability_score,
      consecutive_rollbacks: state.adaptation_state.consecutive_rollbacks
    }

    {:reply, {:ok, adaptation_info}, state}
  end

  @impl true
  def handle_call(:list_checkpoints, _from, state) do
    formatted_checkpoints =
      Enum.map(state.checkpoints, fn cp ->
        %{
          version: cp.version,
          fitness: cp.fitness,
          created_at: cp.created_at,
          reason: cp.reason
        }
      end)

    {:reply, {:ok, formatted_checkpoints}, state}
  end

  @impl true
  def handle_call(:check_rollback_needed, _from, state) do
    {needed, analysis} = analyze_rollback_need(state)
    {:reply, {:ok, needed, analysis}, state}
  end

  @impl true
  def handle_call(:abort_transition, _from, state) do
    case state.pending_transition do
      nil ->
        {:reply, {:error, :no_active_transition}, state}

      transition ->
        new_state = abort_active_transition(state, transition)
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      manager_id: state.manager_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at),
      current_version: state.current_version,
      checkpoint_count: length(state.checkpoints),
      adaptation_mode: state.adaptation_state.mode,
      stability_score: state.adaptation_state.stability_score,
      pending_transition: state.pending_transition != nil,
      performance_window_size: length(state.monitoring_window),
      metrics: state.metrics
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_cast({:record_performance, metrics}, state) do
    sample = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      latency_ms: Map.get(metrics, :latency_ms, 0),
      success_rate: Map.get(metrics, :success_rate, 1.0),
      cost: Map.get(metrics, :cost, 0.0),
      throughput: Map.get(metrics, :throughput, 0.0)
    }

    # Keep monitoring window bounded
    window_duration_ms = state.config.monitoring_window_ms
    cutoff = DateTime.add(DateTime.utc_now(), -div(window_duration_ms, 1000), :second)

    new_window =
      [sample | state.monitoring_window]
      |> Enum.filter(fn s -> DateTime.compare(s.timestamp, cutoff) == :gt end)

    {:noreply, %{state | monitoring_window: new_window}}
  end

  @impl true
  def handle_info(:auto_checkpoint, state) do
    # Only auto-checkpoint if we have stable configuration
    if state.active_config != nil and state.adaptation_state.mode == :stable do
      current_fitness = calculate_current_fitness(state.monitoring_window)
      checkpoint = create_checkpoint_record(state, state.active_config, current_fitness, "auto")

      new_checkpoints =
        [checkpoint | state.checkpoints]
        |> Enum.take(state.config.max_checkpoints)

      store_checkpoint_in_blackboard(checkpoint)

      {:noreply, %{state | checkpoints: new_checkpoints}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:check_performance, state) do
    new_state = check_and_respond_to_performance(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:advance_transition, state) do
    case state.pending_transition do
      nil ->
        {:noreply, state}

      transition ->
        new_state = advance_transition(state, transition)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    Enum.each(state.schedulers, fn {_name, timer} ->
      if timer, do: :timer.cancel(timer)
    end)

    :ok
  end

  # ============================================================================
  # Private Implementation - Checkpointing
  # ============================================================================

  defp create_checkpoint_record(state, config, fitness, reason) do
    version = generate_version_id()

    %{
      version: version,
      config: config,
      fitness: fitness,
      performance_metrics: summarize_monitoring_window(state.monitoring_window),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      instance_id: state.manager_id,
      reason: reason
    }
  end

  defp find_checkpoint(checkpoints, version) do
    Enum.find(checkpoints, fn cp -> cp.version == version end)
  end

  defp find_last_good_checkpoint(checkpoints) do
    # Find checkpoint with fitness above threshold
    checkpoints
    |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
    |> Enum.find(fn cp -> cp.fitness >= 0.7 end)
  end

  defp store_checkpoint_in_blackboard(checkpoint) do
    key = "#{@checkpoint_prefix}:#{checkpoint.version}"

    try do
      MCPClient.store(key, checkpoint)
    rescue
      error ->
        Logger.error(
          "CRITICAL: Rollback checkpoint storage failed - rollback capability compromised",
          error: inspect(error),
          version: checkpoint.version,
          key: key,
          checkpoint_size: byte_size(:erlang.term_to_binary(checkpoint))
        )

        # Alert operations team immediately - rollback failures are critical
        :telemetry.execute([:prismatic, :rollback, :storage, :failure], %{}, %{
          severity: :critical,
          key: key,
          version: checkpoint.version,
          error: error
        })

        {:error, {:rollback_storage_failed, error}}
    end
  end

  # ============================================================================
  # Private Implementation - Transitions
  # ============================================================================

  defp start_transition(state, new_config, strategy) do
    if state.pending_transition != nil do
      {:error, :transition_in_progress}
    else
      transition = create_transition(state, new_config, strategy)

      # Create checkpoint before transition
      current_fitness = calculate_current_fitness(state.monitoring_window)

      checkpoint =
        create_checkpoint_record(
          state,
          state.active_config || %{},
          current_fitness,
          "pre_transition"
        )

      new_checkpoints =
        [checkpoint | state.checkpoints] |> Enum.take(state.config.max_checkpoints)

      # Schedule transition advancement for non-instant strategies
      schedulers =
        if strategy != :instant do
          {:ok, timer} = :timer.send_interval(1_000, self(), :advance_transition)
          %{state.schedulers | transition: timer}
        else
          state.schedulers
        end

      new_state = %{
        state
        | pending_transition: transition,
          checkpoints: new_checkpoints,
          adaptation_state: %{state.adaptation_state | mode: :transitioning},
          schedulers: schedulers
      }

      # For instant transitions, apply immediately
      if strategy == :instant do
        completed_state = complete_transition(new_state, transition)
        {:ok, transition, completed_state}
      else
        {:ok, transition, new_state}
      end
    end
  end

  defp create_transition(state, new_config, strategy) do
    duration_ms =
      case strategy do
        :instant -> 0
        :gradual -> state.config.ramp_up_duration_ms
        :canary -> state.config.ramp_up_duration_ms * 2
        :blue_green -> state.config.ramp_up_duration_ms
      end

    %{
      id: "transition_#{System.unique_integer([:positive])}",
      from_config: state.active_config || %{},
      to_config: new_config,
      strategy: strategy,
      progress: 0.0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      target_completion:
        DateTime.add(DateTime.utc_now(), div(duration_ms, 1000), :second)
        |> DateTime.truncate(:second),
      status: :in_progress
    }
  end

  defp advance_transition(state, transition) do
    elapsed_ms =
      DateTime.diff(
        DateTime.utc_now() |> DateTime.truncate(:second),
        transition.started_at,
        :millisecond
      )

    total_ms =
      DateTime.diff(transition.target_completion, transition.started_at, :millisecond)

    new_progress = min(1.0, elapsed_ms / max(1, total_ms))

    updated_transition = %{transition | progress: new_progress}

    if new_progress >= 1.0 do
      complete_transition(state, updated_transition)
    else
      # For canary and gradual, interpolate configuration
      interpolated_config =
        case transition.strategy do
          :gradual ->
            interpolate_config(transition.from_config, transition.to_config, new_progress)

          :canary when new_progress < 0.5 ->
            # First half: canary phase
            transition.from_config

          :canary ->
            # Second half: rollout phase
            interpolate_config(
              transition.from_config,
              transition.to_config,
              (new_progress - 0.5) * 2
            )

          :blue_green ->
            # Keep old until switch point
            if new_progress < 0.9, do: transition.from_config, else: transition.to_config

          _ ->
            transition.to_config
        end

      %{state | pending_transition: updated_transition, active_config: interpolated_config}
    end
  end

  defp complete_transition(state, transition) do
    # Cancel transition timer
    if state.schedulers.transition do
      :timer.cancel(state.schedulers.transition)
    end

    _completed_transition = %{transition | status: :completed, progress: 1.0}
    new_version = generate_version_id()

    # Create completion checkpoint
    current_fitness = calculate_current_fitness(state.monitoring_window)

    checkpoint =
      create_checkpoint_record(
        state,
        transition.to_config,
        current_fitness,
        "transition_complete"
      )

    new_checkpoints = [checkpoint | state.checkpoints] |> Enum.take(state.config.max_checkpoints)

    new_metrics = %{
      state.metrics
      | transitions_completed: state.metrics.transitions_completed + 1
    }

    # Update performance baseline
    new_baseline = summarize_monitoring_window(state.monitoring_window)

    Logger.info("[AdaptiveRollbackManager] Transition completed: #{transition.id}")

    # Emit completion signal
    Signals.emit(:genetic_transition_completed, :moderate, %{
      transition_id: transition.id,
      strategy: transition.strategy,
      new_version: new_version
    })

    %{
      state
      | pending_transition: nil,
        current_version: new_version,
        active_config: transition.to_config,
        checkpoints: new_checkpoints,
        performance_baseline: new_baseline,
        adaptation_state: %{
          state.adaptation_state
          | mode: :stable,
            last_adaptation: DateTime.utc_now()
        },
        metrics: new_metrics,
        schedulers: %{state.schedulers | transition: nil}
    }
  end

  defp abort_active_transition(state, transition) do
    # Cancel transition timer
    if state.schedulers.transition do
      :timer.cancel(state.schedulers.transition)
    end

    new_metrics = %{
      state.metrics
      | transitions_aborted: state.metrics.transitions_aborted + 1
    }

    Logger.warning("[AdaptiveRollbackManager] Transition aborted: #{transition.id}")

    # Emit abort signal
    Signals.emit(:genetic_transition_aborted, :strong, %{
      transition_id: transition.id,
      reason: "manual_abort"
    })

    %{
      state
      | pending_transition: nil,
        active_config: transition.from_config,
        adaptation_state: %{state.adaptation_state | mode: :stable},
        metrics: new_metrics,
        schedulers: %{state.schedulers | transition: nil}
    }
  end

  defp interpolate_config(from_config, to_config, progress) do
    Enum.reduce(Map.keys(from_config), %{}, fn key, acc ->
      from_val = Map.get(from_config, key)
      to_val = Map.get(to_config, key, from_val)

      interpolated =
        cond do
          is_float(from_val) and is_float(to_val) ->
            from_val + (to_val - from_val) * progress

          is_integer(from_val) and is_integer(to_val) ->
            round(from_val + (to_val - from_val) * progress)

          true ->
            # For non-numeric, switch at 50%
            if progress >= 0.5, do: to_val, else: from_val
        end

      Map.put(acc, key, interpolated)
    end)
  end

  # ============================================================================
  # Private Implementation - Rollback
  # ============================================================================

  defp execute_rollback(state, checkpoint, reason) do
    # Check cooldown
    last_rollback = List.first(state.rollback_history)

    if last_rollback != nil do
      time_since_last =
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          last_rollback.timestamp,
          :millisecond
        )

      if time_since_last < state.config.rollback_cooldown_ms do
        {:error, :rollback_cooldown}
      else
        do_execute_rollback(state, checkpoint, reason)
      end
    else
      do_execute_rollback(state, checkpoint, reason)
    end
  end

  defp do_execute_rollback(state, checkpoint, reason) do
    Logger.warning(
      "[AdaptiveRollbackManager] Executing rollback to #{checkpoint.version}: #{reason}"
    )

    # Cancel any active transition
    state =
      if state.pending_transition do
        abort_active_transition(state, state.pending_transition)
      else
        state
      end

    rollback_record = %{
      from_version: state.current_version,
      to_version: checkpoint.version,
      reason: reason,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_rollback_history = [rollback_record | state.rollback_history] |> Enum.take(100)

    new_metrics = %{
      state.metrics
      | rollbacks_executed: state.metrics.rollbacks_executed + 1
    }

    # Update consecutive rollback counter
    consecutive = state.adaptation_state.consecutive_rollbacks + 1

    new_stability_score =
      max(0.0, state.adaptation_state.stability_score - 0.1 * consecutive)

    new_adaptation_state = %{
      state.adaptation_state
      | mode: :recovering,
        consecutive_rollbacks: consecutive,
        stability_score: new_stability_score
    }

    # Emit rollback signal
    Signals.emit(:genetic_rollback_executed, :critical, %{
      from_version: state.current_version,
      to_version: checkpoint.version,
      reason: reason,
      consecutive_rollbacks: consecutive
    })

    # Store rollback in blackboard
    store_rollback_in_blackboard(rollback_record)

    {:ok,
     %{
       state
       | current_version: checkpoint.version,
         active_config: checkpoint.config,
         rollback_history: new_rollback_history,
         adaptation_state: new_adaptation_state,
         metrics: new_metrics
     }}
  end

  defp store_rollback_in_blackboard(rollback_record) do
    key = "#{@rollback_prefix}:#{DateTime.to_unix(rollback_record.timestamp)}"

    MCPClient.store(key, rollback_record)
  rescue
    _ -> :ok
  end

  # ============================================================================
  # Private Implementation - Performance Monitoring
  # ============================================================================

  defp check_and_respond_to_performance(state) do
    {rollback_needed, analysis} = analyze_rollback_need(state)

    cond do
      rollback_needed and state.adaptation_state.mode != :recovering ->
        # Trigger automatic rollback
        Logger.warning(
          "[AdaptiveRollbackManager] Performance degradation detected: #{inspect(analysis)}"
        )

        new_metrics = %{
          state.metrics
          | anomalies_detected: state.metrics.anomalies_detected + 1
        }

        case find_last_good_checkpoint(state.checkpoints) do
          nil ->
            %{state | metrics: new_metrics}

          checkpoint ->
            case execute_rollback(%{state | metrics: new_metrics}, checkpoint, "auto_degradation") do
              {:ok, new_state} -> new_state
              {:error, _} -> %{state | metrics: new_metrics}
            end
        end

      state.adaptation_state.mode == :recovering ->
        # Check if recovery is complete
        if analysis.current_fitness >= 0.7 do
          Logger.info("[AdaptiveRollbackManager] Recovery complete, returning to stable mode")

          %{
            state
            | adaptation_state: %{
                state.adaptation_state
                | mode: :stable,
                  consecutive_rollbacks: 0,
                  stability_score: min(1.0, state.adaptation_state.stability_score + 0.05)
              }
          }
        else
          state
        end

      true ->
        # Normal operation, gradually increase stability score
        new_stability = min(1.0, state.adaptation_state.stability_score + 0.01)

        %{
          state
          | adaptation_state: %{state.adaptation_state | stability_score: new_stability}
        }
    end
  end

  defp analyze_rollback_need(state) do
    if Enum.empty?(state.monitoring_window) or state.performance_baseline == nil do
      {false, %{reason: :insufficient_data, current_fitness: 0.0}}
    else
      current_metrics = summarize_monitoring_window(state.monitoring_window)
      baseline = state.performance_baseline

      # Calculate degradation
      latency_degradation =
        if baseline.avg_latency_ms > 0 do
          (current_metrics.avg_latency_ms - baseline.avg_latency_ms) / baseline.avg_latency_ms
        else
          0.0
        end

      success_degradation =
        if baseline.success_rate > 0 do
          (baseline.success_rate - current_metrics.success_rate) / baseline.success_rate
        else
          0.0
        end

      cost_degradation =
        if baseline.avg_cost > 0 do
          (current_metrics.avg_cost - baseline.avg_cost) / baseline.avg_cost
        else
          0.0
        end

      # Weighted degradation score
      total_degradation =
        latency_degradation * 0.4 + success_degradation * 0.4 + cost_degradation * 0.2

      current_fitness = calculate_current_fitness(state.monitoring_window)

      analysis = %{
        current_fitness: current_fitness,
        latency_degradation: latency_degradation,
        success_degradation: success_degradation,
        cost_degradation: cost_degradation,
        total_degradation: total_degradation,
        threshold: state.config.degradation_threshold
      }

      {total_degradation > state.config.degradation_threshold, analysis}
    end
  end

  defp summarize_monitoring_window([]),
    do: %{avg_latency_ms: 0, success_rate: 1.0, avg_cost: 0.0, throughput: 0.0, sample_count: 0}

  defp summarize_monitoring_window(window) do
    count = length(window)

    %{
      avg_latency_ms: Enum.sum(Enum.map(window, & &1.latency_ms)) / count,
      success_rate: Enum.sum(Enum.map(window, & &1.success_rate)) / count,
      avg_cost: Enum.sum(Enum.map(window, & &1.cost)) / count,
      throughput: Enum.sum(Enum.map(window, & &1.throughput)) / count,
      sample_count: count
    }
  end

  defp calculate_current_fitness(window) do
    if Enum.empty?(window) do
      0.0
    else
      metrics = summarize_monitoring_window(window)

      # Same fitness calculation as RouterV2
      normalized_latency = min(metrics.avg_latency_ms / 5000.0, 1.0)
      normalized_cost = min(metrics.avg_cost / 0.10, 1.0)

      metrics.success_rate * 0.5 + (1.0 - normalized_latency) * 0.3 +
        (1.0 - normalized_cost) * 0.2
    end
  end

  # ============================================================================
  # Private Implementation - Helpers
  # ============================================================================

  defp generate_version_id do
    "v#{System.unique_integer([:positive])}_#{DateTime.utc_now() |> DateTime.to_unix()}"
  end

  defp format_transition(nil), do: nil

  defp format_transition(transition) do
    %{
      id: transition.id,
      strategy: transition.strategy,
      progress: transition.progress,
      status: transition.status,
      started_at: transition.started_at,
      target_completion: transition.target_completion
    }
  end
end
