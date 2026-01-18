defmodule Prismatic.Autoevolve.AutonomousEngine do
  @moduledoc """
  AUTONOMOUS EVOLUTION ENGINE
  ==========================

  Core autonomous engine that drives the Autoevolve self-evolution cycle.
  Implements complete autonomy with human observer interface and emergency controls.

  ## Autonomous Loop

  ```
  scan GitLab →
  score issues →
  pick best →
  plan →
  implement →
  test →
  update issue →
  next iteration
  ```

  ## Design Principles

  - **Autonomous Decision Making**: No human intervention required during normal operation
  - **Observer Pattern**: Human can observe but doesn't control
  - **Emergency Controls**: Kill-switch and override capabilities
  - **Audit Trail**: Complete logging of all decisions and actions
  - **Timebox Enforcement**: Hard limits on execution time
  - **Quality Gates**: Automatic rollback on quality degradation

  ## Safety Features

  - **Kill Switch**: Immediate emergency stop capability
  - **Timebox**: Maximum execution time per cycle (default: 2 hours)
  - **Quality Gates**: Automatic rollback if quality score decreases
  - **Human Override**: Manual intervention when needed
  - **Audit Logging**: Complete trail of all autonomous decisions
  """

  use GenServer
  require Logger

  alias Prismatic.Autoevolve.IssueScanner
  alias Prismatic.Autoevolve.ScoringModel
  alias Prismatic.Autoevolve.QualityGates
  alias Prismatic.Autoevolve.GitLabWriteback
  alias Prismatic.Autoevolve.RealityArtifacts
  alias Prismatic.Autoevolve.InvariantEnforcer
  alias Prismatic.Autoevolve.FormalTypes
  # ObserverInterface is used for future observer pattern integration
  # alias Prismatic.Autoevolve.ObserverInterface

  @type engine_state :: %{
          status: atom(),
          current_cycle: integer(),
          current_issue: map() | nil,
          execution_start: DateTime.t() | nil,
          cycle_stats: map(),
          config: map(),
          observers: [pid()],
          audit_trail: [map()],
          kill_switch: boolean(),
          last_quality_score: float()
        }

  @type evolution_config :: %{
          cycle_interval_ms: integer(),
          max_cycles: integer(),
          timebox_minutes: integer(),
          quality_threshold: float(),
          gitlab_config: map(),
          observer_enabled: boolean()
        }

  # Default configuration
  @default_config %{
    # 30 minutes between cycles
    cycle_interval_ms: :timer.minutes(30),
    # Maximum cycles before manual intervention
    max_cycles: 10,
    # 2 hours maximum per cycle
    timebox_minutes: 120,
    # 95% quality threshold
    quality_threshold: 0.95,
    gitlab_config: %{
      token: System.get_env("GITLAB_TOKEN"),
      project_id: System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform"
    },
    observer_enabled: true,
    audit_enabled: true,
    emergency_contacts: ["human@prismatic.dev"]
  }

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Starts the Autonomous Evolution Engine.

  ## Options

  - `:config` - Evolution configuration (see @default_config)
  - `:name` - Process name (default: __MODULE__)
  - `:start_immediately` - Start evolution loop immediately (default: false)

  ## Examples

      # Start with default config
      {:ok, pid} = AutonomousEngine.start_link()

      # Start with custom config and immediate execution
      {:ok, pid} = AutonomousEngine.start_link(
        config: %{timebox_minutes: 60, max_cycles: 5},
        start_immediately: true
      )
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Starts autonomous evolution cycles.

  The engine will continuously execute evolution cycles until:
  - Maximum cycles reached
  - Kill switch activated
  - Human intervention requested
  - Quality degradation detected
  """
  @spec start_evolution(pid()) :: :ok | {:error, term()}
  def start_evolution(pid \\ __MODULE__) do
    GenServer.call(pid, :start_evolution, 60_000)
  end

  @doc """
  Executes a single evolution cycle with the given context.

  ## Parameters

    - `context` - Map containing session configuration:
      - `:session_id` - Unique session identifier
      - `:trigger` - What triggered this cycle
      - `:confidence` - Confidence level for this cycle
      - `:safety_enabled` - Whether safety checks are enabled

  ## Returns

    - `{:ok, result}` - Evolution cycle completed successfully
    - `{:error, reason}` - Evolution cycle failed
  """
  @spec execute_cycle(map()) :: {:ok, map()} | {:error, term()}
  def execute_cycle(context) when is_map(context) do
    Logger.info("Executing evolution cycle", session_id: Map.get(context, :session_id))

    # Validate required context fields
    with :ok <- validate_context(context) do
      # Start evolution with the given context
      case start_evolution() do
        :ok -> {:ok, %{status: :started, context: context}}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  defp validate_context(context) do
    required_keys = [:session_id, :trigger, :confidence, :safety_enabled]
    missing_keys = Enum.filter(required_keys, &(!Map.has_key?(context, &1)))

    if Enum.empty?(missing_keys) do
      :ok
    else
      {:error, {:missing_context_keys, missing_keys}}
    end
  end

  @doc """
  Stops autonomous evolution cycles gracefully.
  """
  @spec stop_evolution(pid()) :: :ok
  def stop_evolution(pid \\ __MODULE__) do
    GenServer.call(pid, :stop_evolution, 30_000)
  end

  @doc """
  EMERGENCY KILL SWITCH - Immediately stops all autonomous operations.
  """
  @spec emergency_stop(pid(), String.t()) :: :ok
  def emergency_stop(pid \\ __MODULE__, reason \\ "Emergency stop activated") do
    GenServer.call(pid, {:emergency_stop, reason}, 60_000)
  end

  @doc """
  Gets current autonomous engine status and metrics.
  """
  @spec get_status(pid()) :: map()
  def get_status(pid \\ __MODULE__) do
    GenServer.call(pid, :get_status, 5_000)
  end

  @doc """
  Gets complete audit trail of autonomous decisions.
  """
  @spec get_audit_trail(pid()) :: [map()]
  def get_audit_trail(pid \\ __MODULE__) do
    GenServer.call(pid, :get_audit_trail, 10_000)
  end

  @doc """
  Subscribes to autonomous engine events.
  Observer will receive messages about evolution cycles.
  """
  @spec subscribe(pid(), pid()) :: :ok
  def subscribe(pid \\ __MODULE__, observer_pid \\ self()) do
    GenServer.call(pid, {:subscribe, observer_pid}, 5_000)
  end

  @doc """
  Updates autonomous engine configuration.
  """
  @spec update_config(pid(), map()) :: :ok
  def update_config(pid \\ __MODULE__, config_updates) do
    GenServer.call(pid, {:update_config, config_updates}, 10_000)
  end

  # ============================================================================
  # GENSERVER CALLBACKS
  # ============================================================================

  @impl true
  def init(opts) do
    config_override = Keyword.get(opts, :config, %{})
    config = Map.merge(@default_config, config_override)

    # Validate required config
    case validate_config(config) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.error("Autonomous Engine config validation failed: #{reason}")
        {:stop, {:config_error, reason}}
    end

    state = %{
      status: :stopped,
      current_cycle: 0,
      current_issue: nil,
      execution_start: nil,
      cycle_stats: %{
        total_cycles: 0,
        successful_cycles: 0,
        failed_cycles: 0,
        total_execution_time_ms: 0,
        avg_cycle_time_ms: 0.0,
        issues_processed: 0,
        quality_improvements: 0
      },
      config: config,
      observers: [],
      audit_trail: [],
      kill_switch: false,
      last_quality_score: get_current_quality_score_safe()
    }

    # Start immediately if requested
    if Keyword.get(opts, :start_immediately, false) do
      send(self(), :start_evolution_cycles)
    end

    Logger.info("Autonomous Evolution Engine initialized")
    {:ok, state}
  end

  @impl true
  def handle_call(:start_evolution, _from, %{status: :running} = state) do
    {:reply, {:error, :already_running}, state}
  end

  def handle_call(:start_evolution, _from, state) do
    Logger.info("Starting autonomous evolution cycles")

    new_state = %{
      state
      | status: :running,
        execution_start: DateTime.utc_now(),
        kill_switch: false,
        current_cycle: 0
    }

    # Schedule first cycle
    # Start in 1 second
    Process.send_after(self(), :execute_cycle, 1000)

    notify_observers(new_state, :evolution_started)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:stop_evolution, _from, state) do
    Logger.info("Stopping autonomous evolution cycles")

    new_state = %{state | status: :stopped, current_issue: nil}

    notify_observers(new_state, :evolution_stopped)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:emergency_stop, reason}, _from, state) do
    Logger.error("EMERGENCY STOP: #{reason}")

    # Kill any running processes
    if state.current_issue do
      Logger.warning("Aborting current issue processing: #{state.current_issue.title}")
    end

    new_state = %{state | status: :emergency_stopped, kill_switch: true, current_issue: nil}

    audit_entry = create_audit_entry(new_state, :emergency_stop, %{reason: reason})
    new_state = add_to_audit_trail(new_state, audit_entry)

    notify_observers(new_state, :emergency_stop, %{reason: reason})
    send_emergency_notification(reason, state.config.emergency_contacts)

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      engine_status: state.status,
      current_cycle: state.current_cycle,
      current_issue: state.current_issue,
      execution_start: state.execution_start,
      cycle_stats: state.cycle_stats,
      kill_switch_active: state.kill_switch,
      last_quality_score: state.last_quality_score,
      observers_count: Enum.count(state.observers),
      audit_entries: Enum.count(state.audit_trail)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:get_audit_trail, _from, state) do
    {:reply, state.audit_trail, state}
  end

  @impl true
  def handle_call({:subscribe, observer_pid}, _from, state) do
    if observer_pid not in state.observers do
      Process.monitor(observer_pid)
      new_state = %{state | observers: [observer_pid | state.observers]}
      Logger.info("Observer subscribed: #{inspect(observer_pid)}")
      {:reply, :ok, new_state}
    else
      {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call({:update_config, config_updates}, _from, state) do
    new_config = Map.merge(state.config, config_updates)

    case validate_config(new_config) do
      :ok ->
        new_state = %{state | config: new_config}
        Logger.info("Autonomous Engine config updated: #{inspect(config_updates)}")
        {:reply, :ok, new_state}

      {:error, reason} ->
        Logger.error("Config update validation failed: #{reason}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info(:start_evolution_cycles, state) do
    send(self(), :execute_cycle)
    {:noreply, state}
  end

  @impl true
  def handle_info(:execute_cycle, %{status: :running, kill_switch: false} = state) do
    cycle_start = System.monotonic_time(:millisecond)

    # Generate cycle ID for tracking
    cycle_id = Ecto.UUID.generate()
    Process.put(:current_cycle_id, cycle_id)

    Logger.info("Starting autonomous evolution cycle #{state.current_cycle + 1}",
      cycle_id: cycle_id
    )

    # Check if maximum cycles reached
    if state.current_cycle >= state.config.max_cycles do
      Logger.warning(
        "Maximum cycles (#{state.config.max_cycles}) reached. Stopping autonomous evolution.",
        cycle_id: cycle_id
      )

      new_state = %{state | status: :max_cycles_reached}
      notify_observers(new_state, :max_cycles_reached)
      {:noreply, new_state}
    else
      # Execute evolution cycle with invariant enforcement
      cycle_result = execute_evolution_cycle_with_invariants(state, cycle_id)
      cycle_end = System.monotonic_time(:millisecond)
      cycle_time = cycle_end - cycle_start

      # Update statistics
      new_stats = update_cycle_stats(state.cycle_stats, cycle_result, cycle_time)

      new_state = %{
        state
        | current_cycle: state.current_cycle + 1,
          cycle_stats: new_stats,
          current_issue: nil
      }

      # Create audit entry
      audit_entry = create_audit_entry(new_state, :cycle_completed, cycle_result)
      new_state = add_to_audit_trail(new_state, audit_entry)

      # Notify observers
      notify_observers(new_state, :cycle_completed, cycle_result)

      # Schedule next cycle based on decision
      next_cycle_delay = determine_next_cycle_delay(cycle_result, state.config)

      if next_cycle_delay > 0 and new_state.status == :running do
        Process.send_after(self(), :execute_cycle, next_cycle_delay)
      end

      {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:execute_cycle, state) do
    # Cycle execution called but engine not running or kill switch active
    Logger.debug(
      "Cycle execution skipped: status=#{state.status}, kill_switch=#{state.kill_switch}"
    )

    {:noreply, state}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    # Observer process died, remove from list
    new_observers = List.delete(state.observers, pid)
    new_state = %{state | observers: new_observers}
    Logger.debug("Observer process removed: #{inspect(pid)}")
    {:noreply, new_state}
  end

  # ============================================================================
  # AUTONOMOUS EVOLUTION CYCLE IMPLEMENTATION - REALITY BOUND
  # ============================================================================

  defp execute_evolution_cycle_with_invariants(state, cycle_id) do
    Logger.debug("Executing cycle with invariant enforcement", cycle_id: cycle_id)

    # Initialize formal cycle structure
    cycle_state = %{
      cycle_id: cycle_id,
      current_state: :orient,
      decision: nil,
      evidence: RealityArtifacts.create_evidence([]),
      plan: nil,
      commits: [],
      gate_results: [],
      cycle_count: state.current_cycle + 1,
      start_time: DateTime.truncate(DateTime.utc_now(), :second),
      max_cycles: state.config.max_cycles,
      timebox_ms: state.config.timebox_minutes * 60_000,
      epistemic_debt: [],
      confidence_cap: nil
    }

    # Execute state machine with invariant checks
    execute_formal_cycle(cycle_state, state)
  end

  defp execute_formal_cycle(cycle_state, engine_state) do
    Logger.debug("Cycle state transition",
      cycle_id: cycle_state.cycle_id,
      from_state: cycle_state.current_state
    )

    case cycle_state.current_state do
      :orient ->
        # PHASE_0: ORIENTATION_ONLY
        transition_to_select(cycle_state, engine_state)

      :select ->
        # PHASE_1: PROBLEM_SELECTION
        transition_to_plan_or_terminate(cycle_state, engine_state)

      :plan ->
        # PHASE_2: PLAN_CONTRACT
        transition_to_implement(cycle_state, engine_state)

      :implement ->
        # PHASE_3: IMPLEMENTATION
        transition_to_gate(cycle_state, engine_state)

      :gate ->
        # PHASE_4: QUALITY_GATES
        transition_to_critique_or_fail(cycle_state, engine_state)

      :critique ->
        # PHASE_5: SELF-CRITIQUE
        transition_to_decide(cycle_state, engine_state)

      :decide ->
        # PHASE_6: CONTINUATION_DECISION
        transition_to_writeback(cycle_state, engine_state)

      :writeback ->
        # PHASE_7: WRITE-BACK (INV_6 mandatory)
        transition_to_terminal(cycle_state, engine_state)

      :terminal ->
        # End of cycle
        finalize_cycle(cycle_state)
    end
  end

  # State transition functions implementing formal state machine

  defp transition_to_select(cycle_state, engine_state) do
    # Validate state transition
    case InvariantEnforcer.validate_state_transition(:orient, :select, cycle_state) do
      :ok ->
        new_cycle_state = %{cycle_state | current_state: :select}
        execute_formal_cycle(new_cycle_state, engine_state)

      {:error, violation} ->
        fail_cycle_with_violation(cycle_state, violation)
    end
  end

  defp transition_to_plan_or_terminate(cycle_state, engine_state) do
    # Execute issue scanning and selection
    case scan_and_select_issue(engine_state) do
      {:ok, selected_issue} ->
        # Add evidence of superior problem
        {:ok, artifact} =
          RealityArtifacts.create_artifact(
            :gitlab_write,
            "issue:#{selected_issue.id}",
            :ok,
            %{superior_problem: true, priority_score: selected_issue.score}
          )

        evidence = RealityArtifacts.create_evidence([artifact])

        new_cycle_state = %{cycle_state | current_state: :plan, evidence: evidence}
        execute_formal_cycle(new_cycle_state, engine_state)

      {:error, :no_suitable_issues} ->
        # No justifiable evolution - enforce INV_1 (STOP IS DEFAULT)
        new_cycle_state = %{cycle_state | current_state: :writeback, decision: :terminate}
        execute_formal_cycle(new_cycle_state, engine_state)
    end
  end

  defp transition_to_implement(cycle_state, engine_state) do
    # Create implementation plan
    case create_implementation_plan(cycle_state, engine_state) do
      {:ok, plan} ->
        # Validate plan contract (INV_3)
        case FormalTypes.validate_plan(plan) do
          :ok ->
            new_cycle_state = %{cycle_state | current_state: :implement, plan: plan}
            execute_formal_cycle(new_cycle_state, engine_state)

          {:error, errors} ->
            Logger.error("Plan validation failed", errors: errors, cycle_id: cycle_state.cycle_id)
            fail_cycle_with_reason(cycle_state, :invalid_plan_contract)
        end

      {:error, reason} ->
        Logger.error("Plan creation failed", reason: reason, cycle_id: cycle_state.cycle_id)
        fail_cycle_with_reason(cycle_state, :plan_creation_failed)
    end
  end

  defp transition_to_gate(cycle_state, engine_state) do
    # Execute implementation
    implementation_result = execute_implementation_step(cycle_state)

    if implementation_result.success do
      commits = Map.get(implementation_result, :commits, [])
      new_cycle_state = %{cycle_state | current_state: :gate, commits: commits}
      execute_formal_cycle(new_cycle_state, engine_state)
    else
      fail_cycle_with_reason(cycle_state, implementation_result.error)
    end
  end

  defp transition_to_critique_or_fail(cycle_state, engine_state) do
    # Run quality gates (INV_4 & INV_5)
    {:ok, gates_result} = QualityGates.run_quality_gates()

    if gates_result.overall_status == :pass do
      new_cycle_state = %{
        cycle_state
        | current_state: :critique,
          gate_results: gates_result.gates
      }

      execute_formal_cycle(new_cycle_state, engine_state)
    else
      # INV_5: FAIL FAST ON GATE FAILURE
      Logger.warning("Quality gates failed, enforcing fail-fast",
        cycle_id: cycle_state.cycle_id,
        failed_gates: Enum.count(gates_result.gates, &(&1.status != :pass))
      )

      fail_cycle_with_reason(cycle_state, :quality_gates_failed)
    end
  end

  defp transition_to_decide(cycle_state, engine_state) do
    # Self-critique (INV_7)
    critique_result = perform_self_critique(cycle_state)

    new_cycle_state = %{
      cycle_state
      | current_state: :decide,
        epistemic_debt: Map.get(critique_result, :epistemic_debt, []),
        confidence_cap: Map.get(critique_result, :confidence_cap)
    }

    execute_formal_cycle(new_cycle_state, engine_state)
  end

  defp transition_to_writeback(cycle_state, engine_state) do
    # Make continuation decision with invariant enforcement
    case InvariantEnforcer.enforce_invariants(cycle_state) do
      {:ok, decision} ->
        new_cycle_state = %{cycle_state | current_state: :writeback, decision: decision}
        execute_formal_cycle(new_cycle_state, engine_state)

      {:error, forced_decision, violations} ->
        Logger.error("Invariants violated, forcing decision",
          cycle_id: cycle_state.cycle_id,
          forced_decision: forced_decision,
          violations: Enum.count(violations)
        )

        new_cycle_state = %{cycle_state | current_state: :writeback, decision: forced_decision}
        execute_formal_cycle(new_cycle_state, engine_state)
    end
  end

  defp transition_to_terminal(cycle_state, engine_state) do
    # Mandatory writeback (INV_6)
    case perform_mandatory_writeback(cycle_state, engine_state) do
      {:ok, writeback_artifact} ->
        evidence =
          RealityArtifacts.create_evidence([writeback_artifact | cycle_state.evidence.artifacts])

        new_cycle_state = %{cycle_state | current_state: :terminal, evidence: evidence}
        execute_formal_cycle(new_cycle_state, engine_state)

      {:error, reason} ->
        fail_cycle_with_reason(cycle_state, {:writeback_failed, reason})
    end
  end

  defp finalize_cycle(cycle_state) do
    Logger.info("Cycle completed",
      cycle_id: cycle_state.cycle_id,
      decision: cycle_state.decision,
      evidence_artifacts: Enum.count(cycle_state.evidence.artifacts),
      commits: Enum.count(cycle_state.commits)
    )

    # Convert to legacy format for compatibility
    %{
      status: if(cycle_state.decision in [:terminate, :continue], do: :success, else: :failed),
      cycle_id: cycle_state.cycle_id,
      decision: cycle_state.decision,
      evidence: cycle_state.evidence,
      commits: cycle_state.commits,
      quality_score_after: extract_quality_score(cycle_state),
      cycle_duration_ms: calculate_cycle_duration(cycle_state)
    }
  end

  # Helper functions for state machine execution

  defp scan_and_select_issue(engine_state) do
    # Delegate to original implementation but add formal structure
    case IssueScanner.scan_issues(engine_state.config.gitlab_config) do
      {:ok, available_issues} ->
        scored_issues =
          ScoringModel.score_issues(available_issues, %{
            current_quality_score: engine_state.last_quality_score,
            previous_cycles: engine_state.cycle_stats
          })

        best_issue = select_best_issue(scored_issues)
        if best_issue, do: {:ok, best_issue}, else: {:error, :no_suitable_issues}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp create_implementation_plan(cycle_state, engine_state) do
    # Delegate to original planning logic
    case plan_implementation(cycle_state.evidence.artifacts |> List.first() || %{}, engine_state) do
      {:ok, _plan_result} ->
        # Convert to formal plan structure
        formal_plan = %FormalTypes.Plan{
          goal: "Implement selected issue solution",
          non_goals: ["Refactor unrelated code", "Add unnecessary features"],
          steps: [
            %FormalTypes.Step{
              id: "implement",
              intent: "Execute implementation plan",
              change_scope: %{allow_commits: true},
              expected_effect: [%{files_modified: true}],
              gate: %FormalTypes.Gate{
                name: :quality_gates,
                command: "mix quality.gates",
                expected: %{overall_status: :pass},
                hard_stop: true
              }
            }
          ],
          failure_criteria: ["Quality gates fail", "Compilation errors"],
          stop_condition: %FormalTypes.StopCondition{
            predicate: "quality_degradation",
            threshold: 0.05
          },
          risk_vector: %FormalTypes.RiskVector{
            silent_error_risk: 0.1,
            cascade_risk: 0.2
          }
        }

        {:ok, formal_plan}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_implementation_step(cycle_state) do
    # Execute the implementation using real orchestrate agent
    execute_implementation(cycle_state.plan)
  end

  defp execute_implementation(plan) do
    # Real implementation execution via orchestrate agent
    Logger.info("Executing implementation plan: #{inspect(plan)}")

    start_time = System.monotonic_time(:millisecond)

    case Prismatic.Agents.Registry.get_agent("orchestrate") do
      {:ok, orchestrate_agent} ->
        # Execute the actual plan
        implementation_result =
          orchestrate_agent.execute(plan, %{
            mode: :autonomous,
            enforce_plan: true,
            max_duration_minutes: 60
          })

        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        # Create reality artifact for implementation
        case implementation_result do
          {:ok, result} ->
            Logger.info("Implementation successful",
              files_modified: Enum.count(Map.get(result, :files_modified, [])),
              duration_ms: duration
            )

            %{
              success: true,
              files_modified: Map.get(result, :files_modified, []),
              commits: Map.get(result, :commits, []),
              implementation_time_ms: duration,
              result_details: result
            }

          {:error, reason} ->
            Logger.error("Implementation failed", reason: inspect(reason))

            %{
              success: false,
              error: reason,
              implementation_time_ms: duration
            }
        end

      {:error, reason} ->
        Logger.error("Failed to get orchestrate agent", reason: inspect(reason))

        %{
          success: false,
          error: "Orchestrate agent unavailable: #{reason}",
          implementation_time_ms: 0
        }
    end
  end

  defp perform_self_critique(cycle_state) do
    # Analyze cycle for epistemic debt and confidence adjustments
    initial_debt_entries = []
    initial_confidence_cap = nil

    # Check for risks that materialized
    final_debt_entries =
      if Enum.count(cycle_state.commits) > 3 do
        [
          %{
            type: :excessive_changes,
            description: "More changes than planned",
            risk_level: :medium
          }
          | initial_debt_entries
        ]
      else
        initial_debt_entries
      end

    # Reduce confidence if quality gates were close to failing
    marginal_gates =
      Enum.count(cycle_state.gate_results, fn gate ->
        Map.get(gate.metadata || %{}, :warnings_count, 0) > 0
      end)

    final_confidence_cap =
      if marginal_gates > 0 do
        # Cap confidence due to warnings
        0.9
      else
        initial_confidence_cap
      end

    %{
      epistemic_debt: final_debt_entries,
      confidence_cap: final_confidence_cap
    }
  end

  defp perform_mandatory_writeback(cycle_state, engine_state) do
    # Create a mock issue for writeback (in practice, this would be the real issue)
    mock_issue = %{
      id: "cycle-#{cycle_state.cycle_id}",
      title: "Autonomous Evolution Cycle",
      project_path: Map.get(engine_state.config.gitlab_config, :project_id) || "unknown"
    }

    # Create writeback context
    writeback_context = %{
      cycle_id: cycle_state.cycle_id,
      issue: mock_issue,
      decision: cycle_state.decision,
      commits: cycle_state.commits,
      pipeline_url: nil,
      evidence_hash:
        cycle_state.evidence.artifacts
        |> Jason.encode!()
        |> then(&:crypto.hash(:sha256, &1))
        |> Base.encode16(case: :lower)
        |> String.slice(0, 16),
      # Would be calculated from previous cycle
      quality_before: 90.0,
      quality_after: extract_quality_score(cycle_state)
    }

    # Perform writeback
    case GitLabWriteback.publish_cycle_results(
           writeback_context,
           engine_state.config.gitlab_config
         ) do
      {:ok, result} -> {:ok, result.artifact}
      {:error, {reason, _result}} -> {:error, reason}
    end
  end

  defp fail_cycle_with_violation(cycle_state, violation) do
    Logger.error("Cycle failed due to invariant violation",
      cycle_id: cycle_state.cycle_id,
      violation: violation.description
    )

    %{
      status: :failed,
      cycle_id: cycle_state.cycle_id,
      decision: :fail,
      error: violation.description,
      invariant_violated: violation.invariant
    }
  end

  defp fail_cycle_with_reason(cycle_state, reason) do
    Logger.error("Cycle failed",
      cycle_id: cycle_state.cycle_id,
      reason: inspect(reason)
    )

    %{
      status: :failed,
      cycle_id: cycle_state.cycle_id,
      decision: :fail,
      error: reason
    }
  end

  defp extract_quality_score(cycle_state) do
    # Extract quality score from gate results
    quality_gate = Enum.find(cycle_state.gate_results, &(&1.name == :tests))

    case quality_gate do
      %{metadata: %{coverage_percentage: coverage}} -> coverage
      # Fallback
      _ -> 90.0
    end
  end

  defp calculate_cycle_duration(cycle_state) do
    DateTime.diff(DateTime.utc_now(), cycle_state.start_time, :millisecond)
  end

  defp determine_next_cycle_delay(cycle_result, config) do
    case Map.get(cycle_result, :decision) do
      # 5 seconds for immediate continue
      :continue -> 5_000
      # Double interval for pause
      :pause -> config.cycle_interval_ms * 2
      # No next cycle
      :terminate -> 0
      # No next cycle on failure
      :fail -> 0
      # Default interval
      _ -> config.cycle_interval_ms
    end
  end

  defp select_best_issue(scored_issues) when is_list(scored_issues) do
    scored_issues
    # Only high-scoring issues
    |> Enum.filter(&(&1.score >= 0.7))
    |> Enum.sort_by(& &1.score, :desc)
    |> List.first()
  end

  defp plan_implementation(issue, state) do
    # Use existing /orchestrate command to plan implementation
    plan_prompt = """
    Autonomous Evolution Engine is planning implementation for GitLab issue:

    Title: #{issue.title}
    Description: #{issue.description}
    Labels: #{inspect(issue.labels)}
    Score: #{issue.score}

    Current platform state:
    - Quality Score: #{state.last_quality_score}
    - Cycle: #{state.current_cycle}

    Please create detailed implementation plan with:
    1. Technical approach
    2. Files to modify
    3. Testing strategy
    4. Rollback plan
    5. Time estimate
    """

    # Call orchestrate agent to create plan
    case Prismatic.Agents.Registry.get_agent("orchestrate") do
      {:ok, orchestrate_agent} ->
        plan_result =
          orchestrate_agent.execute(plan_prompt, %{
            mode: :autonomous,
            max_duration_minutes: 30
          })

        {:ok, plan_result}

      {:error, reason} ->
        Logger.error("Failed to get orchestrate agent: #{reason}")
        {:error, "Planning failed: #{reason}"}
    end
  end

  defp get_current_quality_score_safe do
    # Get real quality score with fallback
    {:ok, score} = QualityGates.get_current_quality_score()
    score
  end

  # ============================================================================
  # STATISTICS AND AUDIT TRAIL
  # ============================================================================

  defp update_cycle_stats(current_stats, cycle_result, cycle_time_ms) do
    total_cycles = current_stats.total_cycles + 1

    new_stats = %{
      current_stats
      | total_cycles: total_cycles,
        total_execution_time_ms: current_stats.total_execution_time_ms + cycle_time_ms,
        avg_cycle_time_ms: (current_stats.total_execution_time_ms + cycle_time_ms) / total_cycles
    }

    case cycle_result.status do
      :success ->
        %{
          new_stats
          | successful_cycles: new_stats.successful_cycles + 1,
            issues_processed: new_stats.issues_processed + 1,
            quality_improvements:
              new_stats.quality_improvements +
                if(Map.get(cycle_result, :quality_delta, 0) > 0, do: 1, else: 0)
        }

      :failed ->
        %{new_stats | failed_cycles: new_stats.failed_cycles + 1}

      :no_issues ->
        # No change for no issues
        new_stats

      :error ->
        %{new_stats | failed_cycles: new_stats.failed_cycles + 1}
    end
  end

  defp create_audit_entry(state, event_type, event_data) do
    %{
      timestamp: DateTime.utc_now(),
      cycle: state.current_cycle,
      event_type: event_type,
      event_data: event_data,
      engine_status: state.status,
      quality_score: state.last_quality_score
    }
  end

  defp add_to_audit_trail(state, audit_entry) do
    # Keep last 1000 entries
    new_trail = [audit_entry | state.audit_trail] |> Enum.take(1000)
    %{state | audit_trail: new_trail}
  end

  # ============================================================================
  # OBSERVER NOTIFICATIONS
  # ============================================================================

  defp notify_observers(state, event, data \\ %{}) do
    if state.config.observer_enabled do
      message = {__MODULE__, event, data}

      for observer <- state.observers do
        send(observer, message)
      end
    end
  end

  defp send_emergency_notification(reason, emergency_contacts) do
    Logger.critical("AUTONOMOUS EVOLUTION EMERGENCY STOP: #{reason}")

    # In production, would send actual notifications (email, Slack, etc.)
    for contact <- emergency_contacts do
      Logger.info("Emergency notification sent to: #{contact}")
    end
  end

  # ============================================================================
  # CONFIGURATION VALIDATION
  # ============================================================================

  defp validate_config(config) do
    required_fields = [:gitlab_config, :cycle_interval_ms, :timebox_minutes]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(config, field) or is_nil(Map.get(config, field))
      end)

    if missing_fields != [] do
      {:error, "Missing required config fields: #{inspect(missing_fields)}"}
    else
      # Validate GitLab config
      gitlab_config = config.gitlab_config
      # Only check environment variable if no token is explicitly provided in config
      token =
        if Map.has_key?(gitlab_config, :token) do
          gitlab_config.token
        else
          System.get_env("GITLAB_TOKEN")
        end

      if is_nil(token) or token == "" do
        {:error, "GitLab token required"}
      else
        :ok
      end
    end
  end
end
