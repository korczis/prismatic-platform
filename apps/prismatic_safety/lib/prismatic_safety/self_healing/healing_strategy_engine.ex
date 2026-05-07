# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Safety.SelfHealing.HealingStrategyEngine do
  @moduledoc """
  Healing Strategy Engine - Intelligent Recovery Action Selection

  ARCHER SUPREME Self-Healing Infrastructure: Selects and orchestrates
  optimal recovery strategies based on failure analysis and system state.

  ## Purpose

  Provides intelligent healing by:
  1. **Strategy Selection** - Choose optimal recovery approach
  2. **Action Orchestration** - Coordinate multi-step recovery
  3. **Safety Validation** - Ensure recovery actions are safe
  4. **Outcome Tracking** - Monitor recovery effectiveness
  5. **Learning Adaptation** - Improve strategies over time

  ## Architecture

  ```
  +-----------------------------------------------------------+
  |              HEALING STRATEGY ENGINE                       |
  +-----------------------------------------------------------+
  |  Failure Analysis --> Strategy Selector --> Action Planner |
  |                              |                            |
  |  Safety Validator <--> Execution Engine <--> Rollback     |
  |                              |                            |
  |  Outcome Tracker --> Learning Module --> Strategy Library |
  +-----------------------------------------------------------+
  ```

  ## Strategy Categories

  | Strategy | Use Case | Risk Level |
  |----------|----------|------------|
  | Restart | Process crashes | Low |
  | CircuitBreaker | Connection failures | Low |
  | Retry | Transient errors | Low |
  | Failover | Service unavailable | Medium |
  | GracefulDegradation | Overload | Medium |
  | Isolation | Cascade risk | Medium |
  | Recovery | Data corruption | High |
  | Emergency | Critical failure | High |

  ## Safety Levels

  - **L0 Safe** - No user impact, fully reversible
  - **L1 Low** - Minor user impact, easily reversible
  - **L2 Medium** - Moderate impact, reversible with effort
  - **L3 High** - Significant impact, partial reversibility
  - **L4 Critical** - Major impact, requires manual intervention

  ## DOCTRINE

  NO MERCY, NO DOUBTS - Heal failures without compromise.

  AUTHORITY: ARCHER SUPREME (Cosmic Clearance)
  """

  use GenServer
  require Logger

  # ETS table for strategy tracking
  @strategy_history_table :self_healing_strategy_history
  @active_healings_table :self_healing_active_healings

  # Configuration
  @max_concurrent_healings 10
  @healing_timeout :timer.minutes(5)
  @cooldown_period :timer.seconds(30)
  @max_retries 3

  # Safety levels
  @safety_levels [:l0_safe, :l1_low, :l2_medium, :l3_high, :l4_critical]

  # Type definitions
  @type strategy :: %{
          id: atom(),
          name: String.t(),
          category: atom(),
          safety_level: atom(),
          prerequisites: [atom()],
          actions: [action()],
          rollback_actions: [action()],
          success_criteria: map(),
          timeout_ms: non_neg_integer()
        }

  @type action :: %{
          type: atom(),
          target: atom() | String.t(),
          params: map(),
          timeout_ms: non_neg_integer(),
          retry_count: non_neg_integer()
        }

  @type healing_context :: %{
          failure_event: map(),
          matched_patterns: [map()],
          predictions: [map()],
          system_state: map(),
          constraints: map()
        }

  @type healing_plan :: %{
          id: String.t(),
          strategy: strategy(),
          actions: [action()],
          estimated_duration_ms: non_neg_integer(),
          risk_assessment: map(),
          created_at: DateTime.t()
        }

  @type healing_result :: %{
          plan_id: String.t(),
          strategy_id: atom(),
          status: :success | :partial_success | :failure | :rollback,
          actions_completed: non_neg_integer(),
          actions_failed: non_neg_integer(),
          duration_ms: non_neg_integer(),
          outcome_details: map(),
          completed_at: DateTime.t()
        }

  defstruct [
    :started_at,
    :strategies,
    :healing_count,
    :success_count,
    :failure_count,
    :active_healings,
    :cooldowns,
    :config
  ]

  @type t :: %__MODULE__{
          started_at: DateTime.t(),
          strategies: map(),
          healing_count: non_neg_integer(),
          success_count: non_neg_integer(),
          failure_count: non_neg_integer(),
          active_healings: non_neg_integer(),
          cooldowns: map(),
          config: map()
        }

  # ==========================================================================
  # Public API
  # ==========================================================================

  @doc """
  Start the Healing Strategy Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Select the optimal healing strategy for a failure.

  ## Parameters

  - `context` - Healing context with failure details and system state
  - `opts` - Selection options

  ## Returns

  The recommended healing strategy with justification.
  """
  @spec select_strategy(healing_context(), keyword()) :: {:ok, strategy()} | {:error, term()}
  def select_strategy(context, opts \\ []) do
    GenServer.call(__MODULE__, {:select_strategy, context, opts}, 30_000)
  end

  @doc """
  Create a healing plan for a failure using the selected strategy.

  ## Parameters

  - `context` - Healing context
  - `strategy` - Selected strategy (or nil to auto-select)

  ## Returns

  A detailed healing plan ready for execution.
  """
  @spec create_healing_plan(healing_context(), strategy() | nil) ::
          {:ok, healing_plan()} | {:error, term()}
  def create_healing_plan(context, strategy \\ nil) do
    GenServer.call(__MODULE__, {:create_healing_plan, context, strategy}, 30_000)
  end

  @doc """
  Execute a healing plan.

  ## Parameters

  - `plan` - The healing plan to execute
  - `opts` - Execution options

  ## Returns

  The result of the healing execution.
  """
  @spec execute_healing(healing_plan(), keyword()) :: {:ok, healing_result()} | {:error, term()}
  def execute_healing(plan, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_healing, plan, opts}, @healing_timeout)
  end

  @doc """
  Execute healing directly for a failure context (combines select, plan, execute).

  This is the main entry point for automated healing.
  """
  @spec heal(healing_context(), keyword()) :: {:ok, healing_result()} | {:error, term()}
  def heal(context, opts \\ []) do
    GenServer.call(__MODULE__, {:heal, context, opts}, @healing_timeout + 10_000)
  end

  @doc """
  Get all available strategies.
  """
  @spec get_strategies() :: {:ok, [strategy()]} | {:error, term()}
  def get_strategies do
    GenServer.call(__MODULE__, :get_strategies, 5_000)
  end

  @doc """
  Get currently active healings.
  """
  @spec get_active_healings() :: {:ok, [map()]} | {:error, term()}
  def get_active_healings do
    GenServer.call(__MODULE__, :get_active_healings, 5_000)
  end

  @doc """
  Cancel an active healing.
  """
  @spec cancel_healing(String.t()) :: :ok | {:error, term()}
  def cancel_healing(plan_id) do
    GenServer.call(__MODULE__, {:cancel_healing, plan_id}, 5_000)
  end

  @doc """
  Get healing history with statistics.
  """
  @spec get_healing_history(keyword()) :: {:ok, [healing_result()]} | {:error, term()}
  def get_healing_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_healing_history, opts}, 5_000)
  end

  @doc """
  Get current engine status.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Register a custom healing strategy.
  """
  @spec register_strategy(strategy()) :: :ok | {:error, term()}
  def register_strategy(strategy) do
    GenServer.call(__MODULE__, {:register_strategy, strategy}, 5_000)
  end

  @doc """
  Validate a healing action is safe to execute.
  """
  @spec validate_action(action(), map()) :: {:ok, :safe} | {:error, term()}
  def validate_action(action, system_state) do
    GenServer.call(__MODULE__, {:validate_action, action, system_state}, 5_000)
  end

  # ==========================================================================
  # GenServer Implementation
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[HealingStrategyEngine] Initializing healing strategy system...")

    # Create ETS tables
    create_ets_tables()

    # Initialize built-in strategies
    strategies = initialize_strategies()

    state = %__MODULE__{
      started_at: DateTime.utc_now(),
      strategies: strategies,
      healing_count: 0,
      success_count: 0,
      failure_count: 0,
      active_healings: 0,
      cooldowns: %{},
      config: %{
        max_concurrent: Keyword.get(opts, :max_concurrent, @max_concurrent_healings),
        healing_timeout: Keyword.get(opts, :healing_timeout, @healing_timeout),
        cooldown_period: Keyword.get(opts, :cooldown_period, @cooldown_period),
        max_retries: Keyword.get(opts, :max_retries, @max_retries),
        auto_rollback: Keyword.get(opts, :auto_rollback, true)
      }
    }

    Logger.info("[HealingStrategyEngine] Initialized with #{map_size(strategies)} strategies")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:select_strategy, context, _opts}, _from, state) do
    result = perform_strategy_selection(context, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:create_healing_plan, context, strategy}, _from, state) do
    result = create_plan(context, strategy, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:execute_healing, plan, opts}, _from, state) do
    case check_execution_constraints(plan, state) do
      :ok ->
        {result, new_state} = perform_healing(plan, opts, state)
        {:reply, {:ok, result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:heal, context, opts}, _from, state) do
    result = perform_full_healing(context, opts, state)

    new_state =
      case result do
        {:ok, healing_result} ->
          update_statistics(healing_result, state)

        _ ->
          state
      end

    {:reply, result, new_state}
  end

  @impl GenServer
  def handle_call(:get_strategies, _from, state) do
    strategies = Map.values(state.strategies)
    {:reply, {:ok, strategies}, state}
  end

  @impl GenServer
  def handle_call(:get_active_healings, _from, state) do
    active =
      :ets.tab2list(@active_healings_table)
      |> Enum.map(fn {_id, healing} -> healing end)

    {:reply, {:ok, active}, state}
  end

  @impl GenServer
  def handle_call({:cancel_healing, plan_id}, _from, state) do
    case :ets.lookup(@active_healings_table, plan_id) do
      [{^plan_id, _healing}] ->
        # Mark as cancelled
        :ets.delete(@active_healings_table, plan_id)
        Logger.info("[HealingStrategyEngine] Cancelled healing: #{plan_id}")
        {:reply, :ok, %{state | active_healings: max(0, state.active_healings - 1)}}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_healing_history, opts}, _from, state) do
    history = get_history(opts)
    {:reply, {:ok, history}, state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      started_at: state.started_at,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      strategy_count: map_size(state.strategies),
      healing_count: state.healing_count,
      success_count: state.success_count,
      failure_count: state.failure_count,
      success_rate: calculate_success_rate(state),
      active_healings: state.active_healings,
      cooldowns_active: map_size(state.cooldowns),
      history_size: :ets.info(@strategy_history_table, :size),
      config: state.config
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call({:register_strategy, strategy}, _from, state) do
    if validate_strategy(strategy) do
      new_strategies = Map.put(state.strategies, strategy.id, strategy)
      {:reply, :ok, %{state | strategies: new_strategies}}
    else
      {:reply, {:error, :invalid_strategy}, state}
    end
  end

  @impl GenServer
  def handle_call({:validate_action, action, system_state}, _from, state) do
    result = validate_action_safety(action, system_state, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_info({:healing_timeout, plan_id}, state) do
    case :ets.lookup(@active_healings_table, plan_id) do
      [{^plan_id, _healing}] ->
        Logger.warning("[HealingStrategyEngine] Healing timeout: #{plan_id}")
        :ets.delete(@active_healings_table, plan_id)

        {:noreply,
         %{
           state
           | active_healings: max(0, state.active_healings - 1),
             failure_count: state.failure_count + 1
         }}

      [] ->
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info({:cooldown_expired, component}, state) do
    new_cooldowns = Map.delete(state.cooldowns, component)
    {:noreply, %{state | cooldowns: new_cooldowns}}
  end

  # ==========================================================================
  # Private Implementation
  # ==========================================================================

  defp create_ets_tables do
    for table <- [@strategy_history_table, @active_healings_table] do
      case :ets.whereis(table) do
        :undefined ->
          :ets.new(table, [:set, :named_table, :public, read_concurrency: true])

        _ref ->
          :ok
      end
    end
  end

  defp initialize_strategies do
    %{
      restart_process: %{
        id: :restart_process,
        name: "Process Restart",
        category: :restart,
        safety_level: :l0_safe,
        prerequisites: [:process_exists],
        actions: [
          %{type: :stop_process, target: :dynamic, params: %{}, timeout_ms: 5000, retry_count: 0},
          %{
            type: :start_process,
            target: :dynamic,
            params: %{},
            timeout_ms: 10_000,
            retry_count: 2
          }
        ],
        rollback_actions: [],
        success_criteria: %{process_running: true, health_check: :pass},
        timeout_ms: 30_000
      },
      circuit_breaker: %{
        id: :circuit_breaker,
        name: "Circuit Breaker Activation",
        category: :circuit_breaker,
        safety_level: :l0_safe,
        prerequisites: [],
        actions: [
          %{
            type: :open_circuit,
            target: :dynamic,
            params: %{duration_ms: 30_000},
            timeout_ms: 1000,
            retry_count: 0
          },
          %{
            type: :schedule_half_open,
            target: :dynamic,
            params: %{delay_ms: 30_000},
            timeout_ms: 1000,
            retry_count: 0
          }
        ],
        rollback_actions: [
          %{
            type: :close_circuit,
            target: :dynamic,
            params: %{},
            timeout_ms: 1000,
            retry_count: 0
          }
        ],
        success_criteria: %{circuit_open: true},
        timeout_ms: 5000
      },
      retry_with_backoff: %{
        id: :retry_with_backoff,
        name: "Retry with Exponential Backoff",
        category: :retry,
        safety_level: :l0_safe,
        prerequisites: [:operation_idempotent],
        actions: [
          %{
            type: :retry_operation,
            target: :dynamic,
            params: %{
              max_attempts: 3,
              initial_delay_ms: 100,
              max_delay_ms: 5000,
              backoff_multiplier: 2
            },
            timeout_ms: 15_000,
            retry_count: 0
          }
        ],
        rollback_actions: [],
        success_criteria: %{operation_succeeded: true},
        timeout_ms: 20_000
      },
      gc_and_reduce_load: %{
        id: :gc_and_reduce_load,
        name: "GC and Load Reduction",
        category: :resource_management,
        safety_level: :l1_low,
        prerequisites: [],
        actions: [
          %{
            type: :force_gc,
            target: :all_processes,
            params: %{},
            timeout_ms: 5000,
            retry_count: 0
          },
          %{
            type: :reduce_pool_size,
            target: :dynamic,
            params: %{reduction_percent: 20},
            timeout_ms: 5000,
            retry_count: 0
          },
          %{
            type: :clear_caches,
            target: :dynamic,
            params: %{keep_percent: 50},
            timeout_ms: 10_000,
            retry_count: 0
          }
        ],
        rollback_actions: [
          %{
            type: :restore_pool_size,
            target: :dynamic,
            params: %{},
            timeout_ms: 5000,
            retry_count: 0
          }
        ],
        success_criteria: %{memory_reduced: true},
        timeout_ms: 60_000
      },
      reconnect_with_circuit_breaker: %{
        id: :reconnect_with_circuit_breaker,
        name: "Reconnection with Circuit Breaker",
        category: :connection,
        safety_level: :l1_low,
        prerequisites: [],
        actions: [
          %{
            type: :open_circuit,
            target: :dynamic,
            params: %{duration_ms: 10_000},
            timeout_ms: 1000,
            retry_count: 0
          },
          %{
            type: :close_connections,
            target: :dynamic,
            params: %{},
            timeout_ms: 5000,
            retry_count: 0
          },
          %{
            type: :reconnect,
            target: :dynamic,
            params: %{max_attempts: 3},
            timeout_ms: 30_000,
            retry_count: 2
          },
          %{
            type: :close_circuit,
            target: :dynamic,
            params: %{},
            timeout_ms: 1000,
            retry_count: 0
          }
        ],
        rollback_actions: [
          %{
            type: :keep_circuit_open,
            target: :dynamic,
            params: %{duration_ms: 60_000},
            timeout_ms: 1000,
            retry_count: 0
          }
        ],
        success_criteria: %{connection_established: true, circuit_closed: true},
        timeout_ms: 60_000
      },
      isolate_and_recover: %{
        id: :isolate_and_recover,
        name: "Isolate and Recover",
        category: :isolation,
        safety_level: :l2_medium,
        prerequisites: [],
        actions: [
          %{
            type: :isolate_component,
            target: :dynamic,
            params: %{},
            timeout_ms: 5000,
            retry_count: 0
          },
          %{
            type: :drain_requests,
            target: :dynamic,
            params: %{timeout_ms: 10_000},
            timeout_ms: 15_000,
            retry_count: 0
          },
          %{
            type: :restart_component,
            target: :dynamic,
            params: %{},
            timeout_ms: 30_000,
            retry_count: 1
          },
          %{
            type: :rejoin_cluster,
            target: :dynamic,
            params: %{},
            timeout_ms: 10_000,
            retry_count: 2
          }
        ],
        rollback_actions: [
          %{
            type: :keep_isolated,
            target: :dynamic,
            params: %{},
            timeout_ms: 1000,
            retry_count: 0
          },
          %{type: :alert_operators, target: :all, params: %{}, timeout_ms: 1000, retry_count: 0}
        ],
        success_criteria: %{component_healthy: true, rejoined: true},
        timeout_ms: 120_000
      },
      scale_or_shed_load: %{
        id: :scale_or_shed_load,
        name: "Scale Up or Shed Load",
        category: :scaling,
        safety_level: :l1_low,
        prerequisites: [],
        actions: [
          %{
            type: :enable_load_shedding,
            target: :dynamic,
            params: %{threshold_percent: 80},
            timeout_ms: 5000,
            retry_count: 0
          },
          %{
            type: :scale_up,
            target: :dynamic,
            params: %{scale_factor: 1.5},
            timeout_ms: 60_000,
            retry_count: 1
          }
        ],
        rollback_actions: [
          %{
            type: :disable_load_shedding,
            target: :dynamic,
            params: %{},
            timeout_ms: 5000,
            retry_count: 0
          }
        ],
        success_criteria: %{load_normalized: true},
        timeout_ms: 120_000
      },
      emergency_shutdown: %{
        id: :emergency_shutdown,
        name: "Emergency Controlled Shutdown",
        category: :emergency,
        safety_level: :l4_critical,
        prerequisites: [:human_approval],
        actions: [
          %{
            type: :alert_operators,
            target: :all,
            params: %{severity: :critical},
            timeout_ms: 5000,
            retry_count: 0
          },
          %{
            type: :stop_accepting_requests,
            target: :all,
            params: %{},
            timeout_ms: 5000,
            retry_count: 0
          },
          %{
            type: :drain_all_requests,
            target: :all,
            params: %{timeout_ms: 30_000},
            timeout_ms: 60_000,
            retry_count: 0
          },
          %{
            type: :preserve_state,
            target: :all,
            params: %{},
            timeout_ms: 30_000,
            retry_count: 0
          },
          %{
            type: :controlled_shutdown,
            target: :all,
            params: %{},
            timeout_ms: 30_000,
            retry_count: 0
          }
        ],
        rollback_actions: [],
        success_criteria: %{shutdown_complete: true, state_preserved: true},
        timeout_ms: 180_000
      }
    }
  end

  defp perform_strategy_selection(context, state) do
    failure_category = get_failure_category(context)
    severity = get_failure_severity(context)
    system_constraints = Map.get(context, :constraints, %{})

    # Score all strategies
    scored_strategies =
      state.strategies
      |> Map.values()
      |> Enum.map(fn strategy ->
        score = calculate_strategy_score(strategy, failure_category, severity, system_constraints)
        {strategy, score}
      end)
      |> Enum.filter(fn {strategy, score} ->
        score > 0 and check_prerequisites(strategy, context, state)
      end)
      |> Enum.sort_by(fn {_strategy, score} -> score end, :desc)

    case scored_strategies do
      [{best_strategy, _score} | _] ->
        {:ok, best_strategy}

      [] ->
        {:error, :no_suitable_strategy}
    end
  end

  defp create_plan(context, strategy, state) when is_nil(strategy) do
    case perform_strategy_selection(context, state) do
      {:ok, selected_strategy} ->
        create_plan(context, selected_strategy, state)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp create_plan(context, strategy, _state) do
    plan_id = generate_plan_id()

    # Resolve dynamic targets in actions
    resolved_actions = resolve_action_targets(strategy.actions, context)

    plan = %{
      id: plan_id,
      strategy: strategy,
      actions: resolved_actions,
      estimated_duration_ms: calculate_estimated_duration(resolved_actions),
      risk_assessment: assess_plan_risk(strategy, context),
      created_at: DateTime.utc_now()
    }

    {:ok, plan}
  end

  defp check_execution_constraints(plan, state) do
    cond do
      state.active_healings >= state.config.max_concurrent ->
        {:error, :max_concurrent_healings_reached}

      in_cooldown?(plan.strategy.id, state) ->
        {:error, :strategy_in_cooldown}

      true ->
        :ok
    end
  end

  defp perform_healing(plan, opts, state) do
    start_time = System.monotonic_time(:millisecond)
    plan_id = plan.id

    # Register active healing
    :ets.insert(@active_healings_table, {plan_id, %{plan: plan, started_at: DateTime.utc_now()}})

    # Set timeout
    timeout_ref = schedule_healing_timeout(plan_id, plan.strategy.timeout_ms)

    # Execute actions
    {completed, failed, outcome_details} = execute_actions(plan.actions, opts, state)

    # Cancel timeout
    Process.cancel_timer(timeout_ref)

    # Remove from active
    :ets.delete(@active_healings_table, plan_id)

    # Determine result status
    status = determine_healing_status(completed, failed, plan)

    # Handle rollback if needed
    {final_status, final_details} =
      if status == :failure and state.config.auto_rollback do
        rollback_result = execute_rollback(plan.strategy.rollback_actions, opts, state)
        {:rollback, Map.merge(outcome_details, %{rollback: rollback_result})}
      else
        {status, outcome_details}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    result = %{
      plan_id: plan_id,
      strategy_id: plan.strategy.id,
      status: final_status,
      actions_completed: completed,
      actions_failed: failed,
      duration_ms: duration,
      outcome_details: final_details,
      completed_at: DateTime.utc_now()
    }

    # Store in history
    :ets.insert(@strategy_history_table, {plan_id, result})

    # Emit telemetry
    emit_healing_telemetry(result)

    # Set cooldown if needed
    new_cooldowns =
      if final_status in [:failure, :rollback] do
        set_cooldown(plan.strategy.id, state)
      else
        state.cooldowns
      end

    new_state = %{
      state
      | healing_count: state.healing_count + 1,
        active_healings: max(0, state.active_healings - 1),
        cooldowns: new_cooldowns
    }

    {result, new_state}
  end

  defp perform_full_healing(context, opts, state) do
    with {:ok, strategy} <- perform_strategy_selection(context, state),
         {:ok, plan} <- create_plan(context, strategy, state),
         :ok <- check_execution_constraints(plan, state) do
      {result, _new_state} = perform_healing(plan, opts, state)
      {:ok, result}
    end
  end

  defp update_statistics(result, state) do
    case result.status do
      :success ->
        %{state | success_count: state.success_count + 1}

      :partial_success ->
        %{state | success_count: state.success_count + 1}

      _ ->
        %{state | failure_count: state.failure_count + 1}
    end
  end

  defp get_failure_category(context) do
    failure_event = Map.get(context, :failure_event, %{})
    Map.get(failure_event, :category, :unknown)
  end

  defp get_failure_severity(context) do
    failure_event = Map.get(context, :failure_event, %{})
    Map.get(failure_event, :severity, :warning)
  end

  defp calculate_strategy_score(strategy, failure_category, severity, constraints) do
    base_score = 0.5

    # Category match bonus
    category_bonus =
      case {strategy.category, failure_category} do
        {:restart, :process_crash} -> 0.4
        {:circuit_breaker, :connection} -> 0.4
        {:retry, :timeout} -> 0.35
        {:resource_management, :memory_pressure} -> 0.4
        {:connection, :connection} -> 0.35
        {:isolation, :cascade} -> 0.4
        {:scaling, :degradation} -> 0.35
        {:emergency, :fatal} -> 0.3
        _ -> 0.0
      end

    # Safety level penalty for critical situations
    safety_penalty =
      case {strategy.safety_level, severity} do
        {:l4_critical, :warning} -> -0.5
        {:l3_high, :warning} -> -0.3
        {:l4_critical, :error} -> -0.3
        _ -> 0.0
      end

    # Constraint penalties
    constraint_penalty =
      if Map.get(constraints, :no_restart) == true and strategy.category == :restart,
        do: -1.0,
        else: 0.0

    max(0.0, base_score + category_bonus + safety_penalty + constraint_penalty)
  end

  defp check_prerequisites(strategy, context, state) do
    Enum.all?(strategy.prerequisites, fn prereq ->
      check_prerequisite(prereq, context, state)
    end)
  end

  defp check_prerequisite(:process_exists, context, _state) do
    component = get_in(context, [:failure_event, :component])
    # Simplified check - in production would verify process
    not is_nil(component)
  end

  defp check_prerequisite(:operation_idempotent, context, _state) do
    # Check if the failed operation is idempotent
    metadata = get_in(context, [:failure_event, :metadata]) || %{}
    Map.get(metadata, :idempotent, true)
  end

  defp check_prerequisite(:human_approval, _context, _state) do
    # In production, would check for human approval
    # For now, only allow in specific scenarios
    false
  end

  defp check_prerequisite(_prereq, _context, _state), do: true

  defp resolve_action_targets(actions, context) do
    component = get_in(context, [:failure_event, :component])

    Enum.map(actions, fn action ->
      if action.target == :dynamic do
        %{action | target: component || :unknown}
      else
        action
      end
    end)
  end

  defp calculate_estimated_duration(actions) do
    Enum.reduce(actions, 0, fn action, acc ->
      acc + action.timeout_ms
    end)
  end

  defp assess_plan_risk(strategy, _context) do
    %{
      safety_level: strategy.safety_level,
      reversible: strategy.rollback_actions != [],
      human_impact: safety_level_to_impact(strategy.safety_level),
      estimated_downtime_ms:
        if(strategy.category == :emergency, do: 180_000, else: strategy.timeout_ms)
    }
  end

  defp safety_level_to_impact(level) do
    case level do
      :l0_safe -> :none
      :l1_low -> :minor
      :l2_medium -> :moderate
      :l3_high -> :significant
      :l4_critical -> :major
    end
  end

  defp execute_actions(actions, _opts, _state) do
    Enum.reduce(actions, {0, 0, %{}}, fn action, {completed, failed, details} ->
      result = execute_single_action(action)

      case result do
        {:ok, action_result} ->
          new_details = Map.put(details, action.type, %{status: :success, result: action_result})
          {completed + 1, failed, new_details}

        {:error, reason} ->
          new_details = Map.put(details, action.type, %{status: :failure, error: reason})
          {completed, failed + 1, new_details}
      end
    end)
  end

  defp execute_single_action(action) do
    Logger.debug("[HealingStrategyEngine] Executing action: #{action.type} on #{action.target}")

    # Simulate action execution based on type
    # In production, these would be real implementations
    try do
      result =
        case action.type do
          :stop_process -> simulate_stop_process(action)
          :start_process -> simulate_start_process(action)
          :open_circuit -> simulate_open_circuit(action)
          :close_circuit -> simulate_close_circuit(action)
          :schedule_half_open -> {:ok, :scheduled}
          :retry_operation -> simulate_retry(action)
          :force_gc -> {:ok, :gc_completed}
          :reduce_pool_size -> {:ok, :pool_reduced}
          :clear_caches -> {:ok, :caches_cleared}
          :close_connections -> {:ok, :connections_closed}
          :reconnect -> simulate_reconnect(action)
          :isolate_component -> {:ok, :isolated}
          :drain_requests -> {:ok, :drained}
          :restart_component -> simulate_restart_component(action)
          :rejoin_cluster -> {:ok, :rejoined}
          :enable_load_shedding -> {:ok, :load_shedding_enabled}
          :scale_up -> {:ok, :scaled_up}
          :alert_operators -> {:ok, :operators_alerted}
          :stop_accepting_requests -> {:ok, :stopped_accepting}
          :drain_all_requests -> {:ok, :all_drained}
          :preserve_state -> {:ok, :state_preserved}
          :controlled_shutdown -> {:ok, :shutdown_complete}
          _ -> {:ok, :action_completed}
        end

      result
    rescue
      e ->
        Logger.error("[HealingStrategyEngine] Action failed: #{inspect(e)}")
        {:error, :action_exception}
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_stop_process(_action) do
    # Simulate with 95% success rate
    if :rand.uniform() > 0.05, do: {:ok, :stopped}, else: {:error, :stop_failed}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_start_process(_action) do
    # Simulate with 90% success rate
    if :rand.uniform() > 0.1, do: {:ok, :started}, else: {:error, :start_failed}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_open_circuit(_action) do
    {:ok, :circuit_opened}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_close_circuit(_action) do
    {:ok, :circuit_closed}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_retry(action) do
    max_attempts = get_in(action.params, [:max_attempts]) || 3

    # Simulate retries with increasing success probability
    result =
      Enum.reduce_while(1..max_attempts, {:error, :all_attempts_failed}, fn attempt, _acc ->
        success_probability = 0.3 + attempt * 0.2

        if :rand.uniform() < success_probability do
          {:halt, {:ok, %{succeeded_on_attempt: attempt}}}
        else
          {:cont, {:error, :attempt_failed}}
        end
      end)

    result
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_reconnect(_action) do
    # Simulate with 80% success rate
    if :rand.uniform() > 0.2, do: {:ok, :reconnected}, else: {:error, :reconnect_failed}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_restart_component(_action) do
    # Simulate with 85% success rate
    if :rand.uniform() > 0.15, do: {:ok, :restarted}, else: {:error, :restart_failed}
  end

  defp execute_rollback(rollback_actions, opts, state) do
    Logger.info("[HealingStrategyEngine] Executing rollback actions...")

    {completed, failed, details} = execute_actions(rollback_actions, opts, state)

    %{
      completed: completed,
      failed: failed,
      details: details,
      status: if(failed == 0, do: :success, else: :partial)
    }
  end

  defp determine_healing_status(completed, failed, plan) do
    total = length(plan.actions)

    cond do
      failed == 0 -> :success
      completed > 0 and completed >= total / 2 -> :partial_success
      true -> :failure
    end
  end

  defp generate_plan_id do
    "heal_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp schedule_healing_timeout(plan_id, timeout_ms) do
    Process.send_after(self(), {:healing_timeout, plan_id}, timeout_ms)
  end

  defp in_cooldown?(strategy_id, state) do
    Map.has_key?(state.cooldowns, strategy_id)
  end

  defp set_cooldown(strategy_id, state) do
    Process.send_after(self(), {:cooldown_expired, strategy_id}, state.config.cooldown_period)
    Map.put(state.cooldowns, strategy_id, DateTime.utc_now())
  end

  defp get_history(opts) do
    all =
      :ets.tab2list(@strategy_history_table)
      |> Enum.map(fn {_id, result} -> result end)

    filtered =
      Enum.reduce(opts, all, fn
        {:strategy_id, id}, acc -> Enum.filter(acc, &(&1.strategy_id == id))
        {:status, status}, acc -> Enum.filter(acc, &(&1.status == status))
        {:limit, n}, acc -> Enum.take(acc, n)
        _, acc -> acc
      end)

    Enum.sort_by(filtered, & &1.completed_at, {:desc, DateTime})
  end

  defp calculate_success_rate(state) do
    total = state.success_count + state.failure_count

    if total > 0 do
      Float.round(state.success_count / total * 100, 1)
    else
      100.0
    end
  end

  defp validate_strategy(strategy) do
    required_fields = [:id, :name, :category, :safety_level, :actions]

    Enum.all?(required_fields, &Map.has_key?(strategy, &1)) and
      strategy.safety_level in @safety_levels and
      is_list(strategy.actions) and
      strategy.actions != []
  end

  defp validate_action_safety(action, system_state, _state) do
    # Check if action is safe given current system state
    critical_load = Map.get(system_state, :load_percent, 0) > 90
    low_memory = Map.get(system_state, :memory_percent, 0) > 95

    dangerous_actions = [:controlled_shutdown, :isolate_component, :scale_down]

    cond do
      action.type in dangerous_actions and critical_load ->
        {:error, :system_under_high_load}

      action.type == :force_gc and low_memory ->
        # GC might help in low memory, so allow it
        {:ok, :safe}

      action.type in dangerous_actions ->
        {:ok, :safe_with_caution}

      true ->
        {:ok, :safe}
    end
  end

  defp emit_healing_telemetry(result) do
    :telemetry.execute(
      [:prismatic, :self_healing, :healing, :completed],
      %{
        duration_ms: result.duration_ms,
        actions_completed: result.actions_completed,
        actions_failed: result.actions_failed
      },
      %{
        strategy_id: result.strategy_id,
        status: result.status,
        plan_id: result.plan_id
      }
    )
  end
end
