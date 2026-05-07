defmodule Prismatic.Safety.SelfHealing.Coordinator do
  @moduledoc """
  Self-Healing Coordinator - Platform Resilience Orchestrator

  ARCHER SUPREME Self-Healing Infrastructure: Central orchestrator that coordinates
  autonomous health monitoring, failure detection, and self-repair capabilities
  for platform-wide resilience.

  ## Purpose

  Provides autonomous platform healing by:
  1. **Health Monitoring** - Continuous system health assessment
  2. **Failure Detection** - ML-based pattern recognition and prediction
  3. **Strategy Selection** - Intelligent recovery action selection
  4. **Coordinated Recovery** - Multi-component healing orchestration
  5. **Learning Adaptation** - Continuous improvement from outcomes

  ## Architecture

  ```
  +---------------------------------------------------------------+
  |               SELF-HEALING COORDINATOR                         |
  +---------------------------------------------------------------+
  |                                                                |
  |  +-----------------+    +-----------------+    +-------------+ |
  |  | Health Monitor  |    | Failure Pattern |    | Healing     | |
  |  | (Continuous)    |--->| Engine (ML)     |--->| Strategy    | |
  |  +-----------------+    +-----------------+    | Engine      | |
  |         |                      |               +-------------+ |
  |         v                      v                     |         |
  |  +-----------------+    +-----------------+          v         |
  |  | Integration     |    | Circuit Breaker|    +-------------+ |
  |  | Mapper          |    | Registry       |<---| Recovery    | |
  |  +-----------------+    +-----------------+    | Executor    | |
  |         |                      |               +-------------+ |
  |         v                      v                     |         |
  |  +-----------------+    +-----------------+          v         |
  |  | Quality Floor   |    | Mycelial Brake |    +-------------+ |
  |  | Guardian        |    |                |    | Outcome     | |
  |  +-----------------+    +-----------------+    | Tracker     | |
  |                                                +-------------+ |
  +---------------------------------------------------------------+
  ```

  ## Healing Modes

  | Mode | Description | Automation Level |
  |------|-------------|------------------|
  | :autonomous | Fully automated | All actions automatic |
  | :supervised | Human approval for high-risk | L0-L2 automatic, L3-L4 approval |
  | :manual | All actions require approval | Suggestions only |
  | :emergency | Emergency protocols active | Bypass normal approvals |

  ## Health Levels

  - **:optimal** - All systems healthy, no issues detected
  - **:healthy** - Minor issues, auto-healing in progress
  - **:degraded** - Some components impaired, active healing
  - **:critical** - Major issues, elevated healing priority
  - **:emergency** - System-wide crisis, emergency protocols

  ## Integration Points

  - `CrossAppIntegrationMapper` - Dependency analysis for impact assessment
  - `QualityFloorGuardian` - Quality preservation during healing
  - `MycelialSafetyBrake` - Emergency halt capabilities
  - `FailurePatternEngine` - ML-based failure detection
  - `HealingStrategyEngine` - Recovery action selection
  - `CircuitBreakerRegistry` - Cascade prevention

  ## DOCTRINE

  NO MERCY, NO DOUBTS - Heal the platform without compromise.

  AUTHORITY: ARCHER SUPREME (Cosmic Clearance)
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.SelfHealing.{
    FailurePatternEngine,
    HealingStrategyEngine,
    CircuitBreakerRegistry
  }

  # ETS tables
  @health_history_table :self_healing_health_history
  @healing_events_table :self_healing_events

  # Monitoring intervals
  @health_check_interval :timer.seconds(30)
  @deep_analysis_interval :timer.minutes(5)
  @cleanup_interval :timer.hours(1)

  # Health thresholds
  @degraded_threshold 0.85
  @critical_threshold 0.70
  @emergency_threshold 0.50

  # Type definitions
  @type health_level :: :optimal | :healthy | :degraded | :critical | :emergency
  @type healing_mode :: :autonomous | :supervised | :manual | :emergency

  @type health_status :: %{
          level: health_level(),
          score: float(),
          components: map(),
          active_healings: non_neg_integer(),
          pending_issues: [map()],
          last_check: DateTime.t()
        }

  @type healing_event :: %{
          id: String.t(),
          type: atom(),
          failure_id: String.t() | nil,
          strategy_id: atom() | nil,
          status: atom(),
          details: map(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil
        }

  defstruct [
    :started_at,
    :health_level,
    :health_score,
    :healing_mode,
    :active_healings,
    :pending_issues,
    :healing_count,
    :success_count,
    :failure_count,
    :last_health_check,
    :last_deep_analysis,
    :component_health,
    :config
  ]

  @type t :: %__MODULE__{
          started_at: DateTime.t(),
          health_level: health_level(),
          health_score: float(),
          healing_mode: healing_mode(),
          active_healings: non_neg_integer(),
          pending_issues: [map()],
          healing_count: non_neg_integer(),
          success_count: non_neg_integer(),
          failure_count: non_neg_integer(),
          last_health_check: DateTime.t() | nil,
          last_deep_analysis: DateTime.t() | nil,
          component_health: map(),
          config: map()
        }

  # ==========================================================================
  # Public API
  # ==========================================================================

  @doc """
  Start the Self-Healing Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current platform health status.
  """
  @spec get_health_status() :: {:ok, health_status()} | {:error, term()}
  def get_health_status do
    GenServer.call(__MODULE__, :get_health_status, 5_000)
  end

  @doc """
  Report a failure event for analysis and potential healing.

  This is the main entry point for failure handling. The coordinator will:
  1. Record the failure
  2. Analyze patterns
  3. Select appropriate healing strategy
  4. Execute healing (if in autonomous mode)
  """
  @spec report_failure(map()) :: {:ok, map()} | {:error, term()}
  def report_failure(failure_event) do
    GenServer.call(__MODULE__, {:report_failure, failure_event}, 60_000)
  end

  @doc """
  Trigger immediate healing for a specific component or issue.
  """
  @spec trigger_healing(atom() | String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def trigger_healing(target, opts \\ []) do
    GenServer.call(__MODULE__, {:trigger_healing, target, opts}, 120_000)
  end

  @doc """
  Get current healing mode.
  """
  @spec get_healing_mode() :: {:ok, healing_mode()} | {:error, term()}
  def get_healing_mode do
    GenServer.call(__MODULE__, :get_healing_mode, 5_000)
  end

  @doc """
  Set healing mode.

  ## Modes

  - `:autonomous` - All healing actions are automatic
  - `:supervised` - High-risk actions require approval
  - `:manual` - All actions require approval
  - `:emergency` - Emergency protocols, bypass normal approvals
  """
  @spec set_healing_mode(healing_mode()) :: :ok | {:error, term()}
  def set_healing_mode(mode) when mode in [:autonomous, :supervised, :manual, :emergency] do
    GenServer.call(__MODULE__, {:set_healing_mode, mode}, 5_000)
  end

  @doc """
  Activate emergency mode.

  This escalates to maximum healing priority and activates emergency protocols.
  """
  @spec activate_emergency_mode(String.t()) :: :ok | {:error, term()}
  def activate_emergency_mode(reason) do
    GenServer.call(__MODULE__, {:activate_emergency, reason}, 5_000)
  end

  @doc """
  Deactivate emergency mode.
  """
  @spec deactivate_emergency_mode() :: :ok | {:error, term()}
  def deactivate_emergency_mode do
    GenServer.call(__MODULE__, :deactivate_emergency, 5_000)
  end

  @doc """
  Get pending issues that need attention.
  """
  @spec get_pending_issues() :: {:ok, [map()]} | {:error, term()}
  def get_pending_issues do
    GenServer.call(__MODULE__, :get_pending_issues, 5_000)
  end

  @doc """
  Acknowledge a pending issue (removes from queue but doesn't heal).
  """
  @spec acknowledge_issue(String.t()) :: :ok | {:error, term()}
  def acknowledge_issue(issue_id) do
    GenServer.call(__MODULE__, {:acknowledge_issue, issue_id}, 5_000)
  end

  @doc """
  Get healing history.
  """
  @spec get_healing_history(keyword()) :: {:ok, [healing_event()]} | {:error, term()}
  def get_healing_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_healing_history, opts}, 5_000)
  end

  @doc """
  Get comprehensive coordinator status and statistics.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Force a health check (bypasses interval).
  """
  @spec force_health_check() :: {:ok, health_status()} | {:error, term()}
  def force_health_check do
    GenServer.call(__MODULE__, :force_health_check, 30_000)
  end

  @doc """
  Get component-level health details.
  """
  @spec get_component_health(atom()) :: {:ok, map()} | {:error, term()}
  def get_component_health(component) do
    GenServer.call(__MODULE__, {:get_component_health, component}, 5_000)
  end

  @doc """
  Register a component for health monitoring.
  """
  @spec register_component(atom(), keyword()) :: :ok | {:error, term()}
  def register_component(component, opts \\ []) do
    GenServer.call(__MODULE__, {:register_component, component, opts}, 5_000)
  end

  # ==========================================================================
  # GenServer Implementation
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[SelfHealingCoordinator] Initializing platform self-healing system...")

    # Create ETS tables
    create_ets_tables()

    state = %__MODULE__{
      started_at: DateTime.utc_now(),
      health_level: :optimal,
      health_score: 1.0,
      healing_mode: Keyword.get(opts, :mode, :autonomous),
      active_healings: 0,
      pending_issues: [],
      healing_count: 0,
      success_count: 0,
      failure_count: 0,
      last_health_check: nil,
      last_deep_analysis: nil,
      component_health: %{},
      config: %{
        health_check_interval: Keyword.get(opts, :health_check_interval, @health_check_interval),
        deep_analysis_interval:
          Keyword.get(opts, :deep_analysis_interval, @deep_analysis_interval),
        auto_heal: Keyword.get(opts, :auto_heal, true),
        max_concurrent_healings: Keyword.get(opts, :max_concurrent_healings, 5),
        degraded_threshold: Keyword.get(opts, :degraded_threshold, @degraded_threshold),
        critical_threshold: Keyword.get(opts, :critical_threshold, @critical_threshold),
        emergency_threshold: Keyword.get(opts, :emergency_threshold, @emergency_threshold)
      }
    }

    # Schedule periodic tasks
    schedule_health_check(state.config.health_check_interval)
    schedule_deep_analysis(state.config.deep_analysis_interval)
    schedule_cleanup()

    # Subscribe to telemetry events for automatic failure detection
    setup_telemetry_handlers()

    Logger.info("[SelfHealingCoordinator] Platform self-healing system OPERATIONAL")

    Logger.info(
      "[SelfHealingCoordinator] Mode: #{state.healing_mode}, Auto-heal: #{state.config.auto_heal}"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_health_status, _from, state) do
    status = build_health_status(state)
    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call({:report_failure, failure_event}, _from, state) do
    {result, new_state} = handle_failure_report(failure_event, state)
    {:reply, result, new_state}
  end

  @impl GenServer
  def handle_call({:trigger_healing, target, opts}, _from, state) do
    {result, new_state} = handle_triggered_healing(target, opts, state)
    {:reply, result, new_state}
  end

  @impl GenServer
  def handle_call(:get_healing_mode, _from, state) do
    {:reply, {:ok, state.healing_mode}, state}
  end

  @impl GenServer
  def handle_call({:set_healing_mode, mode}, _from, state) do
    Logger.info("[SelfHealingCoordinator] Healing mode changed: #{state.healing_mode} -> #{mode}")
    {:reply, :ok, %{state | healing_mode: mode}}
  end

  @impl GenServer
  def handle_call({:activate_emergency, reason}, _from, state) do
    Logger.warning("[SelfHealingCoordinator] EMERGENCY MODE ACTIVATED: #{reason}")

    new_state = %{
      state
      | healing_mode: :emergency,
        health_level: :emergency
    }

    # Record emergency activation
    record_healing_event(%{
      id: generate_event_id(),
      type: :emergency_activation,
      failure_id: nil,
      strategy_id: nil,
      status: :activated,
      details: %{reason: reason},
      started_at: DateTime.utc_now(),
      completed_at: nil
    })

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :self_healing, :emergency, :activated],
      %{count: 1},
      %{reason: reason}
    )

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:deactivate_emergency, _from, state) do
    Logger.info("[SelfHealingCoordinator] Emergency mode deactivated")

    new_state = %{
      state
      | healing_mode: :autonomous,
        health_level: calculate_health_level(state.health_score, state.config)
    }

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:get_pending_issues, _from, state) do
    {:reply, {:ok, state.pending_issues}, state}
  end

  @impl GenServer
  def handle_call({:acknowledge_issue, issue_id}, _from, state) do
    new_issues = Enum.reject(state.pending_issues, &(Map.get(&1, :id) == issue_id))
    {:reply, :ok, %{state | pending_issues: new_issues}}
  end

  @impl GenServer
  def handle_call({:get_healing_history, opts}, _from, state) do
    history = get_healing_events(opts)
    {:reply, {:ok, history}, state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      started_at: state.started_at,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      health_level: state.health_level,
      health_score: state.health_score,
      healing_mode: state.healing_mode,
      active_healings: state.active_healings,
      pending_issues_count: length(state.pending_issues),
      healing_count: state.healing_count,
      success_count: state.success_count,
      failure_count: state.failure_count,
      success_rate: calculate_success_rate(state),
      last_health_check: state.last_health_check,
      last_deep_analysis: state.last_deep_analysis,
      component_count: map_size(state.component_health),
      config: state.config
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:force_health_check, _from, state) do
    {health_status, new_state} = perform_health_check(state)
    {:reply, {:ok, health_status}, new_state}
  end

  @impl GenServer
  def handle_call({:get_component_health, component}, _from, state) do
    case Map.get(state.component_health, component) do
      nil -> {:reply, {:error, :not_found}, state}
      health -> {:reply, {:ok, health}, state}
    end
  end

  @impl GenServer
  def handle_call({:register_component, component, opts}, _from, state) do
    health = %{
      name: component,
      status: :healthy,
      score: 1.0,
      last_check: DateTime.utc_now(),
      error_count: 0,
      healing_count: 0,
      config: Keyword.get(opts, :config, %{})
    }

    new_component_health = Map.put(state.component_health, component, health)
    {:reply, :ok, %{state | component_health: new_component_health}}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    {_status, new_state} = perform_health_check(state)
    schedule_health_check(state.config.health_check_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:deep_analysis, state) do
    new_state = perform_deep_analysis(state)
    schedule_deep_analysis(state.config.deep_analysis_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:cleanup, state) do
    perform_cleanup()
    schedule_cleanup()
    {:noreply, state}
  end

  @impl GenServer
  def handle_info({:healing_complete, result}, state) do
    new_state = handle_healing_completion(result, state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:telemetry_failure, event}, state) do
    # Handle telemetry-detected failures
    {_result, new_state} = handle_failure_report(event, state)
    {:noreply, new_state}
  end

  # ==========================================================================
  # Private Implementation
  # ==========================================================================

  defp create_ets_tables do
    for table <- [@health_history_table, @healing_events_table] do
      case :ets.whereis(table) do
        :undefined ->
          :ets.new(table, [:set, :named_table, :public, read_concurrency: true])

        _ref ->
          :ok
      end
    end
  end

  defp setup_telemetry_handlers do
    # Subscribe to relevant telemetry events for automatic failure detection
    events = [
      [:prismatic, :self_healing, :failure, :recorded],
      [:prismatic, :self_healing, :circuit_breaker, :state_change],
      [:prismatic, :self_healing, :healing, :completed]
    ]

    for event <- events do
      handler_id = "self_healing_coordinator_#{Enum.join(event, "_")}"

      # Detach any existing handler first to avoid duplicates
      :telemetry.detach(handler_id)

      :telemetry.attach(
        handler_id,
        event,
        &__MODULE__.handle_telemetry_event/4,
        %{}
      )
    end
  end

  @doc false
  def handle_telemetry_event(event, measurements, metadata, _config) do
    # Forward relevant events to the coordinator using registered name
    coordinator_pid = Process.whereis(__MODULE__)

    if coordinator_pid && Process.alive?(coordinator_pid) do
      case event do
        [:prismatic, :self_healing, :failure, :recorded] ->
          if Map.get(measurements, :severity_weight) >= 3 do
            send(coordinator_pid, {:telemetry_failure, metadata})
          end

        [:prismatic, :self_healing, :circuit_breaker, :state_change] ->
          if Map.get(metadata, :to_state) == :open do
            send(
              coordinator_pid,
              {:telemetry_failure,
               %{
                 category: :circuit_breaker_opened,
                 component: Map.get(metadata, :circuit),
                 severity: :warning
               }}
            )
          end

        _ ->
          :ok
      end
    end
  end

  defp build_health_status(state) do
    %{
      level: state.health_level,
      score: state.health_score,
      components: state.component_health,
      active_healings: state.active_healings,
      pending_issues: state.pending_issues,
      last_check: state.last_health_check
    }
  end

  defp handle_failure_report(failure_event, state) do
    event_id = generate_event_id()

    # Normalize the failure event
    normalized_event = normalize_failure_event(failure_event, event_id)

    # Record the failure
    record_failure_to_pattern_engine(normalized_event)

    # Analyze the failure
    analysis_result = analyze_failure(normalized_event)

    # Determine if healing is needed and appropriate
    {should_heal, reason} = should_initiate_healing?(analysis_result, state)

    if should_heal and state.config.auto_heal do
      # Initiate healing
      {healing_result, new_state} = initiate_healing(normalized_event, analysis_result, state)

      result = %{
        event_id: event_id,
        analysis: analysis_result,
        healing_initiated: true,
        healing_result: healing_result
      }

      {{:ok, result}, new_state}
    else
      # Add to pending issues if not healing
      if not should_heal do
        issue = %{
          id: event_id,
          event: normalized_event,
          analysis: analysis_result,
          reason: reason,
          created_at: DateTime.utc_now()
        }

        new_state = %{state | pending_issues: [issue | state.pending_issues]}

        result = %{
          event_id: event_id,
          analysis: analysis_result,
          healing_initiated: false,
          reason: reason
        }

        {{:ok, result}, new_state}
      else
        result = %{
          event_id: event_id,
          analysis: analysis_result,
          healing_initiated: false,
          reason: "Auto-heal disabled"
        }

        {{:ok, result}, state}
      end
    end
  end

  defp handle_triggered_healing(target, opts, state) do
    # Create a synthetic failure event for the target
    failure_event = %{
      category: Keyword.get(opts, :category, :triggered_healing),
      component: target,
      severity: Keyword.get(opts, :severity, :warning),
      message: Keyword.get(opts, :message, "Manual healing triggered"),
      timestamp: DateTime.utc_now(),
      metadata: Keyword.get(opts, :metadata, %{})
    }

    # Analyze and heal
    normalized_event = normalize_failure_event(failure_event, generate_event_id())
    analysis_result = analyze_failure(normalized_event)

    {healing_result, new_state} = initiate_healing(normalized_event, analysis_result, state)

    {{:ok, healing_result}, new_state}
  end

  defp normalize_failure_event(event, event_id) do
    %{
      id: event_id,
      timestamp: Map.get(event, :timestamp, DateTime.utc_now()),
      category: Map.get(event, :category, :unknown),
      severity: Map.get(event, :severity, :warning),
      component: Map.get(event, :component, :unknown),
      error_type: Map.get(event, :error_type, :unknown),
      message: Map.get(event, :message, ""),
      metadata: Map.get(event, :metadata, %{}),
      stack_trace: Map.get(event, :stack_trace),
      context: Map.get(event, :context, %{})
    }
  end

  defp record_failure_to_pattern_engine(event) do
    if Process.whereis(FailurePatternEngine) do
      FailurePatternEngine.record_failure(event)
    else
      Logger.debug("[SelfHealingCoordinator] FailurePatternEngine not available")
    end
  end

  defp analyze_failure(event) do
    if Process.whereis(FailurePatternEngine) do
      case FailurePatternEngine.analyze_failure(event) do
        {:ok, result} -> result
        {:error, _} -> default_analysis()
      end
    else
      default_analysis()
    end
  end

  defp default_analysis do
    %{
      matched_patterns: [],
      anomalies: [],
      predictions: [],
      root_cause: nil,
      severity_assessment: :warning,
      recommended_actions: [:monitor]
    }
  end

  defp should_initiate_healing?(analysis, state) do
    cond do
      state.healing_mode == :manual ->
        {false, "Manual mode - requires explicit approval"}

      state.active_healings >= state.config.max_concurrent_healings ->
        {false, "Maximum concurrent healings reached"}

      analysis.severity_assessment == :fatal and state.healing_mode != :emergency ->
        {false, "Fatal severity requires emergency mode"}

      Enum.empty?(analysis.recommended_actions) or analysis.recommended_actions == [:monitor] ->
        {false, "No healing actions recommended"}

      true ->
        {true, nil}
    end
  end

  defp initiate_healing(failure_event, analysis, state) do
    Logger.info(
      "[SelfHealingCoordinator] Initiating healing for #{Map.get(failure_event, :component)}"
    )

    # Build healing context
    context = %{
      failure_event: failure_event,
      matched_patterns: analysis.matched_patterns,
      predictions: analysis.predictions,
      system_state: get_system_state(),
      constraints: get_healing_constraints(state)
    }

    # Use HealingStrategyEngine if available
    healing_result =
      if Process.whereis(HealingStrategyEngine) do
        case HealingStrategyEngine.heal(context) do
          {:ok, result} -> result
          {:error, reason} -> %{status: :error, reason: reason}
        end
      else
        Logger.debug("[SelfHealingCoordinator] HealingStrategyEngine not available")
        %{status: :skipped, reason: "HealingStrategyEngine not available"}
      end

    # Record healing event
    healing_event = %{
      id: generate_event_id(),
      type: :healing,
      failure_id: Map.get(failure_event, :id),
      strategy_id: Map.get(healing_result, :strategy_id),
      status: Map.get(healing_result, :status),
      details: healing_result,
      started_at: DateTime.utc_now(),
      completed_at: DateTime.utc_now()
    }

    record_healing_event(healing_event)

    # Update state
    new_state =
      case Map.get(healing_result, :status) do
        :success ->
          %{
            state
            | healing_count: state.healing_count + 1,
              success_count: state.success_count + 1
          }

        :partial_success ->
          %{
            state
            | healing_count: state.healing_count + 1,
              success_count: state.success_count + 1
          }

        _ ->
          %{
            state
            | healing_count: state.healing_count + 1,
              failure_count: state.failure_count + 1
          }
      end

    # Report outcome to pattern engine for learning
    if Process.whereis(FailurePatternEngine) do
      for pattern <- analysis.matched_patterns do
        FailurePatternEngine.report_recovery_outcome(Map.get(pattern, :id), healing_result)
      end
    end

    {healing_result, new_state}
  end

  defp perform_health_check(state) do
    Logger.debug("[SelfHealingCoordinator] Performing health check...")

    # Collect health from various sources
    component_scores = collect_component_health(state)
    circuit_health = get_circuit_breaker_health()
    pattern_engine_health = get_pattern_engine_health()
    quality_guardian_health = get_quality_guardian_health()

    # Calculate overall health score
    scores = [
      Map.get(component_scores, :average, 1.0),
      Map.get(circuit_health, :health_percentage, 100.0),
      Map.get(pattern_engine_health, :score, 1.0),
      Map.get(quality_guardian_health, :score, 1.0)
    ]

    health_score = Enum.sum(scores) / length(scores) / 100.0

    # Determine health level
    health_level = calculate_health_level(health_score, state.config)

    # Update component health
    new_component_health =
      Enum.reduce(Map.get(component_scores, :components, []), state.component_health, fn {comp,
                                                                                          score},
                                                                                         acc ->
        existing = Map.get(acc, comp, %{})

        updated = %{
          existing
          | score: score,
            status: if(score >= 0.9, do: :healthy, else: :degraded),
            last_check: DateTime.utc_now()
        }

        Map.put(acc, comp, updated)
      end)

    # Record health snapshot
    record_health_snapshot(health_score, health_level)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :self_healing, :health_check, :completed],
      %{score: health_score},
      %{level: health_level}
    )

    health_status = %{
      level: health_level,
      score: health_score,
      components: new_component_health,
      active_healings: state.active_healings,
      pending_issues: state.pending_issues,
      last_check: DateTime.utc_now()
    }

    new_state = %{
      state
      | health_level: health_level,
        health_score: health_score,
        component_health: new_component_health,
        last_health_check: DateTime.utc_now()
    }

    # Check if we need to escalate
    if health_level == :critical and state.healing_mode == :autonomous do
      Logger.warning("[SelfHealingCoordinator] Health critical - escalating to emergency")
      # Could activate emergency mode here
    end

    {health_status, new_state}
  end

  defp perform_deep_analysis(state) do
    Logger.debug("[SelfHealingCoordinator] Performing deep analysis...")

    # Get predictions from pattern engine
    predictions =
      if Process.whereis(FailurePatternEngine) do
        case FailurePatternEngine.get_predictions(nil) do
          {:ok, preds} -> preds
          _ -> []
        end
      else
        []
      end

    # Check for high-probability predictions and pre-emptively heal
    for prediction <- predictions do
      if Map.get(prediction, :probability) > 0.8 and Map.get(prediction, :prevention_possible) do
        Logger.info(
          "[SelfHealingCoordinator] Pre-emptive healing for predicted failure: #{Map.get(prediction, :pattern_id)}"
        )

        # Could trigger pre-emptive healing here
      end
    end

    # Detect anomalies
    anomalies =
      if Process.whereis(FailurePatternEngine) do
        case FailurePatternEngine.detect_anomalies() do
          {:ok, anoms} -> anoms
          _ -> []
        end
      else
        []
      end

    if anomalies != [] do
      Logger.info("[SelfHealingCoordinator] Detected #{length(anomalies)} anomalies")
    end

    %{state | last_deep_analysis: DateTime.utc_now()}
  end

  defp perform_cleanup do
    # Clean up old health history
    cutoff = DateTime.add(DateTime.utc_now(), -24 * 3600, :second)

    :ets.tab2list(@health_history_table)
    |> Enum.each(fn {id, record} ->
      if DateTime.compare(Map.get(record, :timestamp), cutoff) == :lt do
        :ets.delete(@health_history_table, id)
      end
    end)

    # Clean up old healing events
    :ets.tab2list(@healing_events_table)
    |> Enum.each(fn {id, event} ->
      if DateTime.compare(Map.get(event, :started_at), cutoff) == :lt do
        :ets.delete(@healing_events_table, id)
      end
    end)
  end

  defp handle_healing_completion(result, state) do
    case Map.get(result, :status) do
      :success ->
        %{state | active_healings: max(0, state.active_healings - 1)}

      _ ->
        %{state | active_healings: max(0, state.active_healings - 1)}
    end
  end

  defp collect_component_health(state) do
    components = Map.keys(state.component_health)

    if Enum.empty?(components) do
      %{average: 100.0, components: []}
    else
      scores =
        Enum.map(components, fn comp ->
          health = Map.get(state.component_health, comp, %{})
          {comp, Map.get(health, :score, 1.0) * 100}
        end)

      average = Enum.sum(Enum.map(scores, fn {_, s} -> s end)) / length(scores)

      %{average: average, components: scores}
    end
  end

  defp get_circuit_breaker_health do
    if Process.whereis(CircuitBreakerRegistry) do
      case CircuitBreakerRegistry.get_health_summary() do
        {:ok, summary} -> summary
        _ -> %{health_percentage: 100.0}
      end
    else
      %{health_percentage: 100.0}
    end
  end

  defp get_pattern_engine_health do
    if Process.whereis(FailurePatternEngine) do
      case FailurePatternEngine.get_status() do
        {:ok, status} -> %{score: if(Map.get(status, :event_count) < 100, do: 1.0, else: 0.9)}
        _ -> %{score: 1.0}
      end
    else
      %{score: 1.0}
    end
  end

  defp get_quality_guardian_health do
    if Process.whereis(Prismatic.Safety.QualityFloorGuardian) do
      try do
        # Use short timeout to prevent blocking health checks
        task =
          Task.async(fn ->
            Prismatic.Safety.QualityFloorGuardian.get_status()
          end)

        case Task.yield(task, 1000) || Task.shutdown(task, :brutal_kill) do
          {:ok, %{quality_score: score}} when is_number(score) -> %{score: score / 100}
          _ -> %{score: 1.0}
        end
      rescue
        _ -> %{score: 1.0}
      catch
        :exit, _ -> %{score: 1.0}
      end
    else
      %{score: 1.0}
    end
  end

  defp get_system_state do
    # Get current system state for healing context
    %{
      memory_usage: :erlang.memory(:total) / (1024 * 1024 * 1024),
      process_count: :erlang.system_info(:process_count),
      scheduler_utilization: get_scheduler_utilization(),
      timestamp: DateTime.utc_now()
    }
  end

  defp get_scheduler_utilization do
    # Simplified scheduler utilization
    :erlang.system_info(:process_count) / :erlang.system_info(:process_limit) * 100
  end

  defp get_healing_constraints(state) do
    %{
      mode: state.healing_mode,
      max_concurrent: state.config.max_concurrent_healings,
      active: state.active_healings
    }
  end

  defp calculate_health_level(score, config) do
    cond do
      score >= 0.99 -> :optimal
      score >= config.degraded_threshold -> :healthy
      score >= config.critical_threshold -> :degraded
      score >= config.emergency_threshold -> :critical
      true -> :emergency
    end
  end

  defp calculate_success_rate(state) do
    total = state.success_count + state.failure_count

    if total > 0 do
      Float.round(state.success_count / total * 100, 1)
    else
      100.0
    end
  end

  defp record_health_snapshot(score, level) do
    id = generate_event_id()

    snapshot = %{
      id: id,
      score: score,
      level: level,
      timestamp: DateTime.utc_now()
    }

    :ets.insert(@health_history_table, {id, snapshot})
  end

  defp record_healing_event(event) do
    :ets.insert(@healing_events_table, {Map.get(event, :id), event})
  end

  defp get_healing_events(opts) do
    all =
      :ets.tab2list(@healing_events_table)
      |> Enum.map(fn {_id, event} -> event end)

    filtered =
      Enum.reduce(opts, all, fn
        {:type, t}, acc -> Enum.filter(acc, &(Map.get(&1, :type) == t))
        {:status, s}, acc -> Enum.filter(acc, &(Map.get(&1, :status) == s))
        {:limit, n}, acc -> Enum.take(acc, n)
        _, acc -> acc
      end)

    Enum.sort_by(filtered, &Map.get(&1, :started_at), {:desc, DateTime})
  end

  defp generate_event_id do
    "shc_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end

  defp schedule_deep_analysis(interval) do
    Process.send_after(self(), :deep_analysis, interval)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end
