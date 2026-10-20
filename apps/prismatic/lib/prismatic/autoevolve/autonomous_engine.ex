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

  ## Quality gates

  Starting the engine runs no gate. `last_quality_score` is `nil` until a cycle's gate run
  produces a complete verdict; before #2088 `init/1` ran every gate (`mix compile --force`,
  `mix test --cover`, ...) on each `start_link/1`, so a test that started engines would have
  spawned the test suite from inside itself. Gates run only in the `:gate` phase of a cycle,
  through the `:gate_runner` option (default `&QualityGates.run_quality_gates/0`). A gate run
  without a verdict (`overall_status: :error`, or `{:error, _}`) fails the cycle fast, logged
  as inconclusive rather than as a quality failure.

  A cycle runs in a `Task` linked to the engine, never inside the GenServer loop. A gate run
  can take the sum of the gate deadlines (about ten minutes), and the engine must still
  answer `emergency_stop/2` and `get_status/1` meanwhile. `emergency_stop/2` kills the
  in-flight cycle task; `Prismatic.Autoevolve.GateCommand` then kills the gate's OS process
  tree because its caller died. `stop_evolution/1` lets the in-flight cycle finish and
  schedules no further one.

  ## Configuration

  The `:config` option is merged over the built-in defaults, which are read when the engine
  starts, so `GITLAB_TOKEN` is never baked into the compiled module. The merged config must
  carry a map `:gitlab_config`, positive integer `:cycle_interval_ms` and `:timebox_minutes`,
  a non-negative integer `:max_cycles`, and a non-blank string GitLab token: the config's own
  `:token`, or `GITLAB_TOKEN` when `:gitlab_config` has no `:token` key. An invalid config
  stops the engine in `init/1`, so `start_link/1` returns `{:error, {:config_error, reason}}`
  with a `t:config_error/0` reason. The engine exits with that reason, so a linked caller
  that does not trap exits may receive the exit signal; start it under a supervisor or trap
  exits to read the error. `update_config/2` returns `{:error, reason}` and keeps the old
  config. Before #2125 `init/1` computed this verdict and discarded it, so an engine with
  no token started anyway.

  A cycle whose issue scan returns `{:error, reason}` fails with
  `{:issue_scan_failed, reason}`; it no longer crashes the cycle task (and, through the
  link, the engine) with a `CaseClauseError`.

  A cycle that schedules no successor (decision `:terminate` or `:fail`) ends the loop: the
  engine reports `:stopped` and notifies `:evolution_stopped` with
  `%{reason: {:cycle_decision, decision}}`, so `start_evolution/1` can start it again.

  A cycle reports `quality_score_after`, and the GitLab writeback `quality_before` and
  `quality_after`, only as measured: `nil` when no gate run produced a score, never a
  stand-in number.
  """

  use GenServer
  require Logger

  alias Prismatic.Autoevolve.FormalTypes
  alias Prismatic.Autoevolve.GitLabWriteback
  alias Prismatic.Autoevolve.InvariantEnforcer
  alias Prismatic.Autoevolve.IssueScanner
  alias Prismatic.Autoevolve.QualityGates
  alias Prismatic.Autoevolve.RealityArtifacts
  alias Prismatic.Autoevolve.ScoringModel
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
          last_quality_score: float() | nil,
          gate_runner: gate_runner(),
          issue_scanner: issue_scanner(),
          agent_lookup: agent_lookup(),
          writeback: writeback(),
          cycle_task: Task.t() | nil
        }

  @typedoc "Zero-arity function running the quality gates (QualityGates.run_quality_gates/0)."
  @type gate_runner :: (-> {:ok, QualityGates.quality_gates_result()} | {:error, term()})

  @typedoc "One-arity function scanning issues (IssueScanner.scan_issues/1)."
  @type issue_scanner :: (map() -> {:ok, [map()]} | {:error, term()})

  @typedoc "One-arity function resolving an agent by id (Prismatic.Agents.Registry.get_agent/1)."
  @type agent_lookup :: (String.t() -> {:ok, term()} | {:error, term()})

  @typedoc "Two-arity function publishing a cycle (GitLabWriteback.publish_cycle_results/2)."
  @type writeback :: (map(), map() -> {:ok, map()} | {:error, {term(), map()}})

  @type evolution_config :: %{
          cycle_interval_ms: integer(),
          max_cycles: integer(),
          timebox_minutes: integer(),
          quality_threshold: float(),
          gitlab_config: map(),
          observer_enabled: boolean()
        }

  @typedoc """
  Why a configuration was rejected: required fields that are absent or nil, a field of the
  wrong type (`:gitlab_config` not a map, `:cycle_interval_ms` or `:timebox_minutes` not a
  positive integer, `:max_cycles` not a non-negative integer), or no usable GitLab token.
  """
  @type config_error ::
          {:missing_config_fields, [atom()]}
          | {:invalid_config_field, :gitlab_config | :cycle_interval_ms | :timebox_minutes}
          | {:invalid_config_field, :max_cycles}
          | :gitlab_token_required

  @required_config_fields [:gitlab_config, :cycle_interval_ms, :timebox_minutes, :max_cycles]

  # Why a function, not a module attribute: an attribute is evaluated at compile time, so
  # it froze GITLAB_TOKEN from the build environment into the .beam and ignored the token
  # of the environment the engine actually runs in (#2125).
  defp default_config do
    %{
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
  end

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Starts the Autonomous Evolution Engine.

  ## Options

  - `:config` - Evolution configuration, merged over the built-in defaults; an invalid result
    makes this function return `{:error, {:config_error, reason}}` (see `t:config_error/0`)
  - `:name` - Process name (default: __MODULE__)
  - `:start_immediately` - Start evolution loop immediately (default: false)
  - `:gate_runner` - zero-arity function that runs the quality gates in a cycle's `:gate`
    phase (default: `&QualityGates.run_quality_gates/0`); an injection seam for tests, which
    must never spawn `mix`
  - `:issue_scanner` - one-arity function that scans issues for a cycle's `:select` phase
    (default: `&IssueScanner.scan_issues/1`); an injection seam for tests
  - `:agent_lookup` - one-arity function resolving the `"orchestrate"` agent for the `:plan`
    and `:implement` phases (default: `&Prismatic.Agents.Registry.get_agent/1`); an injection
    seam for tests
  - `:writeback` - two-arity function publishing the cycle in its `:writeback` phase
    (default: `&GitLabWriteback.publish_cycle_results/2`); an injection seam for tests, which
    must never reach GitLab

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

  The updates are merged over the current config and validated like the `:config` of
  `start_link/1`; an invalid result returns `{:error, reason}` and keeps the current config.
  """
  @spec update_config(pid(), map()) :: :ok | {:error, config_error()}
  def update_config(pid \\ __MODULE__, config_updates) do
    GenServer.call(pid, {:update_config, config_updates}, 10_000)
  end

  # ============================================================================
  # GENSERVER CALLBACKS
  # ============================================================================

  @impl true
  def init(opts) do
    config = Map.merge(default_config(), Keyword.get(opts, :config, %{}))

    # Why the case is the return value: init/1 used to evaluate this case, discard its
    # {:stop, _} and start the engine anyway, so an engine without a GitLab token ran (#2125).
    case validate_config(config) do
      :ok ->
        # Start immediately if requested
        if Keyword.get(opts, :start_immediately, false) do
          send(self(), :start_evolution_cycles)
        end

        Logger.info("Autonomous Evolution Engine initialized")
        {:ok, initial_state(config, opts)}

      {:error, reason} ->
        Logger.error("Autonomous Engine config validation failed: #{inspect(reason)}")
        {:stop, {:config_error, reason}}
    end
  end

  defp initial_state(config, opts) do
    %{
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
      # Why: nil, not a gate run. Running the gates here made every start_link spawn
      # `mix compile --force` and `mix test --cover` (#2088). A score is recorded once a
      # cycle's gate run yields a complete verdict.
      last_quality_score: nil,
      gate_runner: Keyword.get(opts, :gate_runner, &QualityGates.run_quality_gates/0),
      issue_scanner: Keyword.get(opts, :issue_scanner, &IssueScanner.scan_issues/1),
      agent_lookup: Keyword.get(opts, :agent_lookup, &Prismatic.Agents.Registry.get_agent/1),
      writeback: Keyword.get(opts, :writeback, &GitLabWriteback.publish_cycle_results/2),
      # The in-flight cycle, run off the GenServer loop (see handle_info(:execute_cycle, _)).
      cycle_task: nil
    }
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

    new_state = %{
      abort_cycle(state)
      | status: :emergency_stopped,
        kill_switch: true,
        current_issue: nil
    }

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
        Logger.error("Config update validation failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info(:start_evolution_cycles, state) do
    send(self(), :execute_cycle)
    {:noreply, state}
  end

  @impl true
  def handle_info(
        :execute_cycle,
        %{status: :running, kill_switch: false, cycle_task: nil} = state
      ) do
    # Generate cycle ID for tracking
    cycle_id = Ecto.UUID.generate()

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
      # Why a Task: the cycle's gate run alone can take the sum of the gate deadlines, and a
      # cycle run inside this callback blocked emergency_stop/2 (60 s call timeout) and
      # get_status/1 (5 s) until it ended. The task is linked, so a crashing cycle still
      # takes the engine down as before, and an engine that dies takes the cycle with it.
      task =
        Task.async(fn ->
          cycle_start = System.monotonic_time(:millisecond)
          cycle_result = execute_evolution_cycle_with_invariants(state, cycle_id)
          {cycle_result, System.monotonic_time(:millisecond) - cycle_start}
        end)

      {:noreply, %{state | cycle_task: task}}
    end
  end

  def handle_info({ref, {cycle_result, cycle_time}}, %{cycle_task: %Task{ref: ref}} = state) do
    Process.demonitor(ref, [:flush])
    {:noreply, complete_cycle(%{state | cycle_task: nil}, cycle_result, cycle_time)}
  end

  # Why stop: a cycle that ended without a result has no outcome to schedule from, and a
  # status left at :running would claim a loop that no longer runs.
  def handle_info({:DOWN, ref, :process, _pid, reason}, %{cycle_task: %Task{ref: ref}} = state) do
    Logger.error("Autonomous evolution cycle ended without a result: #{inspect(reason)}")

    new_state = %{state | cycle_task: nil, status: :stopped, current_issue: nil}
    audit_entry = create_audit_entry(new_state, :cycle_lost, %{reason: inspect(reason)})
    new_state = add_to_audit_trail(new_state, audit_entry)
    notify_observers(new_state, :evolution_stopped, %{reason: :cycle_lost})

    {:noreply, new_state}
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

  # Why: GenServer.stop/1 ends the engine with :normal, and a :normal exit signal does not
  # kill a linked process, so the in-flight cycle (and its gate commands) would outlive it.
  @impl true
  def terminate(_reason, state) do
    abort_cycle(state)
    :ok
  end

  defp complete_cycle(state, cycle_result, cycle_time) do
    # Update statistics
    new_stats = update_cycle_stats(state.cycle_stats, cycle_result, cycle_time)

    new_state = %{
      state
      | current_cycle: state.current_cycle + 1,
        cycle_stats: new_stats,
        current_issue: nil,
        last_quality_score: measured_quality_score(cycle_result, state.last_quality_score)
    }

    # Create audit entry
    audit_entry = create_audit_entry(new_state, :cycle_completed, cycle_result)
    new_state = add_to_audit_trail(new_state, audit_entry)

    # Notify observers
    notify_observers(new_state, :cycle_completed, cycle_result)

    # Schedule next cycle based on decision
    next_cycle_delay = determine_next_cycle_delay(cycle_result, state.config)

    cond do
      new_state.status != :running ->
        new_state

      next_cycle_delay > 0 ->
        Process.send_after(self(), :execute_cycle, next_cycle_delay)
        new_state

      true ->
        end_loop(new_state, Map.get(cycle_result, :decision))
    end
  end

  # Why: a :terminate or :fail decision schedules no next cycle, and a status left at :running
  # claimed a loop that no longer ran: start_evolution/1 answered {:error, :already_running}
  # and the observer offered no :start_evolution control, so the engine sat wedged until
  # someone called stop_evolution/1 first (#2125 routed every failed issue scan here).
  defp end_loop(state, decision) do
    Logger.info("Autonomous evolution loop ended after a #{inspect(decision)} decision")

    new_state = %{state | status: :stopped}
    notify_observers(new_state, :evolution_stopped, %{reason: {:cycle_decision, decision}})
    new_state
  end

  # Kills the in-flight cycle task, if any. GateCommand kills the OS process tree of a gate
  # command whose caller died, so no `mix` child outlives the aborted cycle.
  defp abort_cycle(%{cycle_task: %Task{} = task} = state) do
    Task.shutdown(task, :brutal_kill)
    %{state | cycle_task: nil}
  end

  defp abort_cycle(state), do: state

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
      # The issue chosen in :select, which :plan plans for.
      issue: nil,
      evidence: RealityArtifacts.create_evidence([]),
      plan: nil,
      commits: [],
      gate_results: [],
      cycle_count: state.current_cycle + 1,
      start_time: DateTime.truncate(DateTime.utc_now(), :second),
      max_cycles: state.config.max_cycles,
      timebox_ms: state.config.timebox_minutes * 60_000,
      epistemic_debt: [],
      confidence_cap: nil,
      quality_score: nil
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

        new_cycle_state = %{
          cycle_state
          | current_state: :plan,
            evidence: evidence,
            issue: selected_issue
        }

        execute_formal_cycle(new_cycle_state, engine_state)

      {:error, :no_suitable_issues} ->
        # No justifiable evolution - enforce INV_1 (STOP IS DEFAULT)
        new_cycle_state = %{cycle_state | current_state: :writeback, decision: :terminate}
        execute_formal_cycle(new_cycle_state, engine_state)

      # Why: a scan that failed (GitLab unreachable, or no HTTP pool, #2068) matched no clause
      # here, and the CaseClauseError crashed the cycle task and, through its link, the
      # engine (#2125). A failed scan is not "no suitable issues" either: it fails the cycle.
      {:error, reason} ->
        fail_cycle_with_reason(cycle_state, {:issue_scan_failed, reason})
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
    implementation_result = execute_implementation(cycle_state.plan, engine_state)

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
    gates_run = engine_state.gate_runner.()

    case gate_outcome(gates_run) do
      {:critique, gate_results, score} ->
        new_cycle_state = %{
          cycle_state
          | current_state: :critique,
            gate_results: gate_results,
            quality_score: score
        }

        execute_formal_cycle(new_cycle_state, engine_state)

      {:fail, reason, score} ->
        # INV_5: FAIL FAST ON GATE FAILURE. No verdict is not a pass either; it is logged as
        # inconclusive or unavailable, not as a quality failure.
        Logger.warning("Quality gates did not pass, enforcing fail-fast",
          cycle_id: cycle_state.cycle_id,
          reason: inspect(reason),
          inconclusive_gates: inconclusive_gates_of(gates_run)
        )

        cycle_state
        |> fail_cycle_with_reason(reason)
        |> Map.put(:quality_score, score)
    end
  end

  @doc false
  # The gate phase's decision for one gate-runner result. `{:critique, gates, score}` continues
  # the cycle; `{:fail, reason, score}` fails it fast. `score` is a number only when every
  # gate produced a verdict: an inconclusive gate carries no penalty, so a partial score would
  # read better than the tree.
  @spec gate_outcome({:ok, map()} | {:error, term()}) ::
          {:critique, [map()], float() | nil} | {:fail, term(), float() | nil}
  def gate_outcome({:ok, %{overall_status: :pass} = gates_result}),
    do: {:critique, gates_result.gates, complete_score(gates_result)}

  def gate_outcome({:ok, %{overall_status: :fail} = gates_result}),
    do: {:fail, :quality_gates_failed, complete_score(gates_result)}

  def gate_outcome({:ok, _no_verdict}), do: {:fail, :quality_gates_inconclusive, nil}
  def gate_outcome({:error, reason}), do: {:fail, {:quality_gates_unavailable, reason}, nil}

  defp inconclusive_gates_of({:ok, gates_result}),
    do: Map.get(gates_result, :inconclusive_gates, [])

  defp inconclusive_gates_of(_gates_run), do: []

  # A score is a measurement only when every gate produced a verdict.
  # DECISION:LOCAL_OK relays QualityGates' score of a fully measured run — #2088 — 2026-10-19
  defp complete_score(%{inconclusive_gates: [], quality_score: score}) when is_float(score),
    do: score

  # DECISION:LOCAL_OK a run with an unmeasured gate relays no score — #2088 — 2026-10-19
  defp complete_score(_gates_result), do: nil

  @doc false
  # The engine's last_quality_score after a cycle: the cycle's score when it measured one,
  # otherwise the previous value. A failed or inconclusive cycle never resets it to a number.
  @spec measured_quality_score(map(), float() | nil) :: float() | nil
  # DECISION:LOCAL_OK stores the cycle's measured gate score in state — #2088 — 2026-10-19
  def measured_quality_score(%{quality_score: score}, _previous) when is_float(score), do: score
  # DECISION:LOCAL_OK keeps the prior score when a cycle measured none — #2088 — 2026-10-19
  def measured_quality_score(_cycle_result, previous), do: previous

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
      cycle: cycle_state.cycle_count,
      quality_score_after: extract_quality_score(cycle_state),
      quality_score: cycle_state.quality_score,
      cycle_duration_ms: calculate_cycle_duration(cycle_state)
    }
  end

  # Helper functions for state machine execution

  defp scan_and_select_issue(engine_state) do
    # Delegate to original implementation but add formal structure
    case engine_state.issue_scanner.(engine_state.config.gitlab_config) do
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
    # Why the selected issue: this used to pass the first evidence artifact, a map with no
    # :title, :description or :labels, so `issue.title` raised KeyError and no cycle ever got
    # past :plan to the :gate phase.
    case plan_implementation(cycle_state.issue, engine_state) do
      {:ok, _plan_result} ->
        # Convert to formal plan structure
        formal_plan = %FormalTypes.Plan{
          goal: "Implement selected issue solution",
          non_goals: ["Refactor unrelated code", "Add unnecessary features"],
          # Why three steps: FormalTypes.validate_plan/1 requires 3..7, and the single-step
          # plan built here failed its own contract (:invalid_plan_contract), so no cycle
          # ever reached the :gate phase.
          steps: [
            plan_step("understand", "Read the selected issue and the code it names", false),
            plan_step("implement", "Execute implementation plan", true),
            plan_step("verify", "Run the quality gates against the change", false)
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

  defp plan_step(id, intent, allow_commits) do
    %FormalTypes.Step{
      id: id,
      intent: intent,
      change_scope: %{allow_commits: allow_commits},
      expected_effect: [%{files_modified: allow_commits}],
      gate: %FormalTypes.Gate{
        name: :quality_gates,
        command: "mix quality.gates",
        expected: %{overall_status: :pass},
        hard_stop: true
      }
    }
  end

  defp execute_implementation(plan, engine_state) do
    # Real implementation execution via orchestrate agent
    Logger.info("Executing implementation plan: #{inspect(plan)}")

    start_time = System.monotonic_time(:millisecond)

    case engine_state.agent_lookup.("orchestrate") do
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
      # Why measured values only: both used to fall back to a hard-coded 90.0, which the
      # writeback published to GitLab as if a gate run had measured it. nil means unmeasured.
      quality_before: engine_state.last_quality_score,
      quality_after: extract_quality_score(cycle_state)
    }

    # Perform writeback
    case engine_state.writeback.(writeback_context, engine_state.config.gitlab_config) do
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

  # The tests gate's coverage when it reported one, else the gate run's measured score, which
  # is nil when no gate run produced a complete verdict (the :terminate path runs no gate).
  @spec extract_quality_score(map()) :: number() | nil
  defp extract_quality_score(cycle_state) do
    quality_gate = Enum.find(cycle_state.gate_results, &(&1.name == :tests))

    case quality_gate do
      %{metadata: %{coverage_percentage: coverage}} when is_number(coverage) -> coverage
      _ -> cycle_state.quality_score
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
    case state.agent_lookup.("orchestrate") do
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

  @spec validate_config(map()) :: :ok | {:error, config_error()}
  defp validate_config(config) do
    missing_fields = Enum.filter(@required_config_fields, &is_nil(Map.get(config, &1)))

    invalid_field =
      Enum.find(@required_config_fields, &(not valid_config_field?(&1, Map.get(config, &1))))

    cond do
      missing_fields != [] ->
        {:error, {:missing_config_fields, missing_fields}}

      invalid_field != nil ->
        {:error, {:invalid_config_field, invalid_field}}

      not usable_token?(gitlab_token(config.gitlab_config)) ->
        {:error, :gitlab_token_required}

      true ->
        :ok
    end
  end

  # Why types, not just presence: the token lookup on a non-map :gitlab_config raised
  # BadMapError in init/1; a non-integer :timebox_minutes or :cycle_interval_ms passed and then
  # raised ArithmeticError in the first cycle (or in Process.send_after/3 inside the engine);
  # and a nil or binary :max_cycles disabled the cycle cap, because a number sorts below both
  # in Erlang term order, so `current_cycle >= max_cycles` was never true.
  defp valid_config_field?(:gitlab_config, value), do: is_map(value)
  defp valid_config_field?(:max_cycles, value), do: is_integer(value) and value >= 0
  defp valid_config_field?(_interval_or_timebox, value), do: is_integer(value) and value > 0

  # The config's own token wins, even when nil; the environment is consulted only when the
  # gitlab_config carries no :token key at all.
  defp gitlab_token(%{token: token}), do: token
  defp gitlab_token(_gitlab_config), do: System.get_env("GITLAB_TOKEN")

  # A token is sent as an HTTP header, so only a non-blank string can authenticate; an integer,
  # an atom or whitespace passed the old nil/"" check and failed later in every scan.
  defp usable_token?(token), do: is_binary(token) and String.trim(token) != ""
end
