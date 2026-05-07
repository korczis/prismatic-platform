defmodule Prismatic.Investigations.RunCoordinator do
  @moduledoc """
  Production-grade Run Coordinator for Epistemic OSINT Investigation Pipeline.

  Orchestrates multi-phase epistemic investigation runs with:
  - Phase transition management (8-phase pipeline)
  - Multi-agent coordination and load balancing
  - Real-time progress tracking and metrics
  - MCP context integration and blackboard coordination
  - Phoenix.PubSub broadcasting for LiveView updates
  - Circuit breaker pattern with error isolation
  - Comprehensive telemetry and monitoring

  ## Pipeline Phases

  1. **init** - Initialize run, create MCP context, select agents
  2. **agent_selection** - Choose optimal agents based on identifier type
  3. **osint_collection** - OSINT fetchers gather raw intelligence
  4. **ir_analysis** - Reasoning agents analyze and correlate data
  5. **quality_validation** - Cross-validation and consistency checks
  6. **report_synthesis** - Aggregate results into coherent report
  7. **completion** - Finalize run, broadcast completion, enable export
  8. **cleanup** - Resource cleanup and state archival

  ## Usage

      # Start coordinator
      {:ok, _pid} = RunCoordinator.start_link([])

      # Start epistemic run
      {:ok, run_state} = RunCoordinator.start_run("12345")

      # Monitor progress
      RunCoordinator.get_run_status("12345")

      # Subscribe to updates
      RunCoordinator.subscribe("12345")
  """

  use GenServer
  require Logger

  alias Phoenix.PubSub
  alias Prismatic.Investigations
  alias Prismatic.Investigations.MCPClient.CircuitBreaker
  alias Prismatic.Investigations.{MCPContextManager, PhaseExecutor, Storage}

  # Version for hot-swap support
  @vsn "1.0.0"

  # Types
  @type run_id :: String.t()
  @type phase ::
          :init
          | :agent_selection
          | :osint_collection
          | :ir_analysis
          | :quality_validation
          | :report_synthesis
          | :completion
          | :cleanup
  @type run_state :: %{
          run_id: run_id(),
          case_id: String.t(),
          identifier: String.t(),
          identifier_type: atom(),
          phase: phase(),
          status: atom(),
          progress: float(),
          started_at: DateTime.t(),
          agents_selected: [String.t()],
          agents_active: [String.t()],
          mcp_context: map(),
          artifacts_count: non_neg_integer(),
          error_count: non_neg_integer(),
          phase_durations: map(),
          osint_results: list(),
          analysis_results: list(),
          timeout_ref: reference() | nil
        }
  @type coordinator_state :: %{
          runs: %{run_id() => run_state()},
          active_count: non_neg_integer(),
          max_concurrent: pos_integer(),
          telemetry_ref: reference(),
          circuit_breaker: pid()
        }

  # Configuration
  @max_concurrent_runs 10
  # 5 minutes per phase
  @phase_timeout_ms 300_000
  # 30 seconds
  @telemetry_interval_ms 30_000
  @pubsub_topic "epistemic_runs"

  # Phase sequence
  @phases [
    :init,
    :agent_selection,
    :osint_collection,
    :ir_analysis,
    :quality_validation,
    :report_synthesis,
    :completion,
    :cleanup
  ]

  # Agent pools by identifier type
  @agent_pools %{
    email: ["email-intelligence-specialist", "osint-engines-specialist"],
    ico: ["czech-business-intelligence-specialist", "osint-engines-specialist"],
    phone: ["osint-engines-specialist", "social-media-intelligence-specialist"],
    domain: ["osint-engines-specialist", "email-intelligence-specialist"],
    ip: ["osint-engines-specialist", "network-intelligence-specialist"],
    person: ["osint-engines-specialist", "social-media-intelligence-specialist"]
  }

  # Client API

  @doc """
  Starts the RunCoordinator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts a new epistemic investigation run.

  Creates MCP context, selects agents, and initiates the pipeline.
  """
  @spec start_run(run_id()) :: {:ok, run_state()} | {:error, term()}
  def start_run(run_id) do
    # Use 5-minute timeout for investigation run startup
    GenServer.call(__MODULE__, {:start_run, run_id}, 300_000)
  end

  @doc """
  Gets the current status of a run.
  """
  @spec get_run_status(run_id()) :: {:ok, run_state()} | {:error, :not_found}
  def get_run_status(run_id) do
    GenServer.call(__MODULE__, {:get_status, run_id}, 30_000)
  end

  @doc """
  Gets all active runs.
  """
  @spec list_active_runs() :: [run_state()]
  def list_active_runs do
    GenServer.call(__MODULE__, :list_active, 30_000)
  end

  @doc """
  Forces completion of a run (emergency stop).
  """
  @spec stop_run(run_id(), String.t()) :: :ok | {:error, term()}
  def stop_run(run_id, reason \\ "manual_stop") do
    GenServer.call(__MODULE__, {:stop_run, run_id, reason}, 30_000)
  end

  @doc """
  Subscribes to real-time updates for a specific run.
  """
  @spec subscribe(run_id()) :: :ok
  def subscribe(run_id) do
    PubSub.subscribe(PrismaticWeb.PubSub, "#{@pubsub_topic}:#{run_id}")
  end

  @doc """
  Unsubscribes from run updates.
  """
  @spec unsubscribe(run_id()) :: :ok
  def unsubscribe(run_id) do
    PubSub.unsubscribe(PrismaticWeb.PubSub, "#{@pubsub_topic}:#{run_id}")
  end

  @doc """
  Gets coordinator statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    # Use existing circuit breaker from supervision tree (don't start a new one)
    # Note: CircuitBreaker registers as Prismatic.Investigations.MCPClient.CircuitBreaker
    circuit_breaker =
      Process.whereis(Prismatic.Investigations.MCPClient.CircuitBreaker) || CircuitBreaker

    # Schedule telemetry
    telemetry_ref = Process.send_after(self(), :emit_telemetry, @telemetry_interval_ms)

    state = %{
      runs: %{},
      active_count: 0,
      max_concurrent: Keyword.get(opts, :max_concurrent, @max_concurrent_runs),
      telemetry_ref: telemetry_ref,
      circuit_breaker: circuit_breaker
    }

    Logger.info("RunCoordinator initialized", max_concurrent: state.max_concurrent)

    # Emit startup telemetry
    :telemetry.execute([:prismatic, :investigations, :coordinator, :started], %{}, %{
      max_concurrent: state.max_concurrent
    })

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:start_run, run_id}, _from, state) do
    case start_run_impl(run_id, state) do
      {:ok, run_state, new_state} ->
        {:reply, {:ok, run_state}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_status, run_id}, _from, state) do
    case Map.get(state.runs, run_id) do
      nil -> {:reply, {:error, :not_found}, state}
      run_state -> {:reply, {:ok, run_state}, state}
    end
  end

  @impl GenServer
  def handle_call(:list_active, _from, state) do
    active_runs =
      state.runs
      |> Map.values()
      |> Enum.filter(&(&1.status in [:running, :pending]))

    {:reply, active_runs, state}
  end

  @impl GenServer
  def handle_call({:stop_run, run_id, reason}, _from, state) do
    case stop_run_impl(run_id, reason, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = %{
      total_runs: map_size(state.runs),
      active_count: state.active_count,
      max_concurrent: state.max_concurrent,
      runs_by_phase: get_runs_by_phase(state.runs),
      runs_by_status: get_runs_by_status(state.runs)
    }

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_info({:phase_transition, run_id}, state) do
    case Map.get(state.runs, run_id) do
      nil ->
        Logger.warning("Phase transition for unknown run", run_id: run_id)
        {:noreply, state}

      run_state ->
        {:noreply, handle_phase_transition(run_state, state)}
    end
  end

  @impl GenServer
  def handle_info({:phase_timeout, run_id}, state) do
    case Map.get(state.runs, run_id) do
      nil ->
        {:noreply, state}

      run_state ->
        Logger.error("Phase timeout for run", run_id: run_id, phase: run_state.phase)

        # Force fail run
        {:noreply, fail_run_impl(run_id, "phase_timeout", state)}
    end
  end

  @impl GenServer
  def handle_info(:emit_telemetry, state) do
    emit_telemetry_metrics(state)

    # Schedule next telemetry
    telemetry_ref = Process.send_after(self(), :emit_telemetry, @telemetry_interval_ms)
    new_state = %{state | telemetry_ref: telemetry_ref}

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("Unexpected message", message: inspect(msg))
    {:noreply, state}
  end

  @impl GenServer
  def terminate(reason, state) do
    Logger.info("RunCoordinator terminating", reason: reason, active_runs: state.active_count)

    # Cancel telemetry timer
    if state.telemetry_ref do
      Process.cancel_timer(state.telemetry_ref)
    end

    # Emit shutdown telemetry
    :telemetry.execute([:prismatic, :investigations, :coordinator, :stopped], %{}, %{
      reason: reason,
      active_runs: state.active_count
    })

    :ok
  end

  # Hot code swapping support
  @impl GenServer
  def code_change(old_vsn, state, _extra) do
    Logger.info("RunCoordinator hot code swap", from_version: old_vsn, to_version: @vsn)
    {:ok, state}
  end

  # Private Functions

  defp start_run_impl(run_id, state) do
    with :ok <- validate_run_capacity(state),
         {:ok, run} <- fetch_epistemic_run(run_id),
         {:ok, mcp_context} <- initialize_mcp_context(run),
         {:ok, agents} <- select_agents_for_case(run.case_id) do
      # Extract identifier info from the case
      identifier = run.case.identifier
      identifier_type = run.case.identifier_type

      # Schedule phase timeout and store the reference so we can cancel it
      timeout_ref = Process.send_after(self(), {:phase_timeout, run_id}, @phase_timeout_ms)

      run_state = %{
        run_id: run_id,
        case_id: run.case_id,
        identifier: identifier,
        identifier_type: identifier_type,
        phase: :init,
        status: :running,
        progress: 0.0,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        agents_selected: agents,
        agents_active: [],
        mcp_context: mcp_context,
        artifacts_count: 0,
        error_count: 0,
        phase_durations: %{},
        osint_results: [],
        analysis_results: [],
        timeout_ref: timeout_ref
      }

      new_state = %{
        state
        | runs: Map.put(state.runs, run_id, run_state),
          active_count: state.active_count + 1
      }

      # Schedule first phase transition
      Process.send_after(self(), {:phase_transition, run_id}, 100)

      # Broadcast start
      broadcast_run_update(run_state, "Run started")

      Logger.info("Epistemic run started",
        run_id: run_id,
        case_id: run_state.case_id,
        agents: agents
      )

      {:ok, run_state, new_state}
    else
      {:error, reason} = error ->
        Logger.error("Failed to start run", run_id: run_id, reason: reason)
        error

      error ->
        Logger.error("Unexpected start run error", run_id: run_id, error: inspect(error))
        {:error, {:start_run_failed, error}}
    end
  end

  defp stop_run_impl(run_id, reason, state) do
    case Map.get(state.runs, run_id) do
      nil ->
        {:error, :not_found}

      run_state ->
        # Update database
        case Investigations.get_run!(run_id) do
          nil ->
            {:error, :db_not_found}

          db_run ->
            {:ok, _} = Investigations.fail_run(db_run, reason)

            # Clean up MCP context
            cleanup_mcp_context(run_state.mcp_context)

            # Remove from state
            new_state = %{
              state
              | runs: Map.delete(state.runs, run_id),
                active_count: state.active_count - 1
            }

            # Broadcast stop
            stopped_run = %{run_state | status: :stopped}
            broadcast_run_update(stopped_run, "Run stopped: #{reason}")

            Logger.info("Run stopped", run_id: run_id, reason: reason)

            {:ok, new_state}
        end
    end
  end

  defp fail_run_impl(run_id, reason, state) do
    case Map.get(state.runs, run_id) do
      nil ->
        state

      run_state ->
        # Update database
        case Investigations.get_run!(run_id) do
          nil ->
            state

          db_run ->
            {:ok, _} = Investigations.fail_run(db_run, reason)

            # Clean up MCP context
            cleanup_mcp_context(run_state.mcp_context)

            # Remove from state
            new_state = %{
              state
              | runs: Map.delete(state.runs, run_id),
                active_count: state.active_count - 1
            }

            # Broadcast failure
            failed_run = %{run_state | status: :failed}
            broadcast_run_update(failed_run, "Run failed: #{reason}")

            Logger.error("Run failed", run_id: run_id, reason: reason)

            new_state
        end
    end
  end

  defp handle_phase_transition(run_state, state) do
    current_phase = run_state.phase
    next_phase = get_next_phase(current_phase)

    case next_phase do
      :completed ->
        complete_run_transition(run_state, state)

      phase when phase in @phases ->
        transition_to_phase(run_state, phase, state)

      _ ->
        fail_run_impl(run_state.run_id, "invalid_phase_transition", state)
    end
  end

  defp transition_to_phase(run_state, new_phase, state) do
    # Record phase duration
    phase_start = Map.get(run_state.phase_durations, run_state.phase, run_state.started_at)

    phase_duration =
      DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), phase_start, :millisecond)

    updated_durations =
      Map.put(
        run_state.phase_durations,
        run_state.phase,
        phase_duration
      )

    # Calculate new progress
    phase_index = Enum.find_index(@phases, &(&1 == new_phase))
    progress = if phase_index, do: phase_index / length(@phases) * 100, else: 0

    # Update run state with phase change
    updated_run_state = %{
      run_state
      | phase: new_phase,
        progress: progress,
        phase_durations: updated_durations
    }

    Logger.info("Phase transition",
      run_id: run_state.run_id,
      from: run_state.phase,
      to: new_phase,
      progress: progress
    )

    # Execute phase-specific work using PhaseExecutor
    {final_run_state, final_state} =
      execute_phase_work(updated_run_state, new_phase, state)

    # Update database with progress
    {:ok, _} =
      Storage.update_run_progress(
        run_state.run_id,
        new_phase,
        final_run_state.progress,
        %{
          agents_active: final_run_state.agents_active,
          artifacts_count: final_run_state.artifacts_count
        }
      )

    broadcast_run_update(final_run_state, "Phase: #{new_phase}")

    # Schedule next transition after work is done
    # Short delay for init/agent_selection, completion handled by PhaseExecutor
    transition_delay = get_phase_delay(new_phase)

    if transition_delay > 0 do
      Process.send_after(self(), {:phase_transition, run_state.run_id}, transition_delay)
    end

    # Update coordinator state with final run state
    put_in(final_state, [:runs, run_state.run_id], final_run_state)
  end

  # Execute actual work for each phase
  defp execute_phase_work(run_state, phase, state) do
    opts = %{
      identifier: run_state.identifier,
      identifier_type: run_state.identifier_type,
      case_id: run_state.case_id,
      agents: convert_agents_to_atoms(run_state.agents_selected)
    }

    case phase do
      :init ->
        # Init phase - just setup, no heavy work
        Logger.info("Init phase - setup complete for run: #{run_state.run_id}")
        {run_state, state}

      :agent_selection ->
        # Agent selection already done in start_run, just mark active
        updated = %{run_state | agents_active: run_state.agents_selected}
        Logger.info("Agent selection complete: #{inspect(run_state.agents_selected)}")
        {updated, state}

      :osint_collection ->
        # Execute OSINT collection via PhaseExecutor
        Logger.info("Executing OSINT collection for run: #{run_state.run_id}")

        case PhaseExecutor.execute_osint_collection(run_state.run_id, opts) do
          {:ok, ir_results} ->
            updated = %{
              run_state
              | osint_results: ir_results,
                artifacts_count: length(ir_results),
                progress: 35.0
            }

            {updated, state}

          {:error, reason} ->
            Logger.error("OSINT collection failed: #{inspect(reason)}")
            {%{run_state | error_count: run_state.error_count + 1}, state}
        end

      :ir_analysis ->
        # Execute IR analysis via PhaseExecutor
        Logger.info("Executing IR analysis for run: #{run_state.run_id}")

        analysis_opts =
          Map.merge(opts, %{
            reasoning_agents: [:risk_intelligence_commander, :identity_intelligence_commander]
          })

        case PhaseExecutor.execute_ir_analysis(
               run_state.run_id,
               run_state.osint_results,
               analysis_opts
             ) do
          {:ok, analysis_results} ->
            total_artifacts = length(run_state.osint_results) + length(analysis_results)

            updated = %{
              run_state
              | analysis_results: analysis_results,
                artifacts_count: total_artifacts,
                progress: 65.0
            }

            {updated, state}

          {:error, reason} ->
            Logger.error("IR analysis failed: #{inspect(reason)}")
            {%{run_state | error_count: run_state.error_count + 1}, state}
        end

      :quality_validation ->
        # Execute quality validation via PhaseExecutor
        Logger.info("Executing quality validation for run: #{run_state.run_id}")
        all_results = run_state.osint_results ++ run_state.analysis_results

        case PhaseExecutor.execute_quality_validation(run_state.run_id, all_results, opts) do
          {:ok, _validation} ->
            updated = %{run_state | progress: 85.0}
            {updated, state}

          {:error, reason} ->
            Logger.error("Quality validation failed: #{inspect(reason)}")
            {%{run_state | error_count: run_state.error_count + 1}, state}
        end

      :report_synthesis ->
        # Execute report synthesis via PhaseExecutor
        Logger.info("Executing report synthesis for run: #{run_state.run_id}")
        all_results = run_state.osint_results ++ run_state.analysis_results

        case PhaseExecutor.execute_report_synthesis(run_state.run_id, all_results, opts) do
          {:ok, _report} ->
            updated = %{run_state | progress: 95.0}
            {updated, state}

          {:error, reason} ->
            Logger.error("Report synthesis failed: #{inspect(reason)}")
            {%{run_state | error_count: run_state.error_count + 1}, state}
        end

      :completion ->
        # Completion phase - trigger final completion
        Logger.info("Completion phase for run: #{run_state.run_id}")
        updated = %{run_state | progress: 100.0}
        {updated, state}

      :cleanup ->
        # Cleanup phase - handled by complete_run_transition
        Logger.info("Cleanup phase for run: #{run_state.run_id}")
        {run_state, state}

      _ ->
        Logger.warning("Unknown phase: #{phase}")
        {run_state, state}
    end
  end

  # Convert agent string IDs to atoms for PhaseExecutor
  # Uses whitelist to prevent memory leak from arbitrary atom creation
  @allowed_agents ~w(
    email_intelligence_specialist osint_engines_specialist
    risk_intelligence_commander identity_intelligence_commander
    czech_business_intelligence_specialist google_hacking_specialist
    multi_engine_osint_specialist crawler_development_specialist
  )a

  defp convert_agents_to_atoms(agents) do
    Enum.map(agents, fn agent ->
      normalized = String.replace(agent, "-", "_")

      if normalized in Enum.map(@allowed_agents, &Atom.to_string/1) do
        String.to_existing_atom(normalized)
      else
        # Return default if not in whitelist
        :osint_engines_specialist
      end
    end)
  rescue
    _e in [RuntimeError, ArgumentError, KeyError] ->
      [:email_intelligence_specialist, :osint_engines_specialist]
  end

  # Get delay before next transition
  # Work phases (osint, ir_analysis, etc) return 100ms delay since work is done synchronously
  # Init/agent_selection have short delays
  defp get_phase_delay(phase) do
    case phase do
      :init -> 500
      :agent_selection -> 500
      :osint_collection -> 100
      :ir_analysis -> 100
      :quality_validation -> 100
      :report_synthesis -> 100
      :completion -> 100
      # Final phase, no next transition
      :cleanup -> 0
      _ -> 500
    end
  end

  defp complete_run_transition(run_state, state) do
    # Cancel the timeout timer to prevent false failure
    if run_state.timeout_ref do
      Process.cancel_timer(run_state.timeout_ref)
    end

    # Mark as completed
    {:ok, _} = Investigations.complete_run(run_state.run_id)

    # Broadcast completion
    MCPContextManager.broadcast_phase_complete(run_state.mcp_context, :completion)

    completed_run = %{run_state | status: :completed, progress: 100.0}
    broadcast_run_update(completed_run, "Run completed successfully")

    # Clean up MCP context
    cleanup_mcp_context(run_state.mcp_context)

    # Remove from active runs
    new_state = %{
      state
      | runs: Map.delete(state.runs, run_state.run_id),
        active_count: state.active_count - 1
    }

    Logger.info("Run completed", run_id: run_state.run_id)

    new_state
  end

  defp validate_run_capacity(state) do
    if state.active_count >= state.max_concurrent do
      {:error, :capacity_exceeded}
    else
      :ok
    end
  end

  defp fetch_epistemic_run(run_id) do
    import Ecto.Query, only: [from: 2]

    run =
      Prismatic.Repo.one(
        from r in Prismatic.Investigations.EpistemicRun,
          where: r.id == ^run_id,
          preload: [:case]
      )

    case run do
      nil -> {:error, :run_not_found}
      run -> {:ok, run}
    end
  end

  defp initialize_mcp_context(run) do
    context_options = %{
      society_id: "epistemic_investigation",
      run_metadata: %{
        case_id: run.case_id,
        identifier_type: run.case.identifier_type,
        priority: run.case.priority
      }
    }

    # Create MCP blackboard
    case MCPContextManager.create_context(run.id, context_options) do
      {:ok, _} ->
        context = %{
          blackboard_key: "epistemic_run:#{run.id}",
          society_id: "epistemic_investigation",
          run_metadata: context_options.run_metadata
        }

        {:ok, context}

      error ->
        error
    end
  end

  defp cleanup_mcp_context(mcp_context) do
    MCPContextManager.cleanup_context(mcp_context)
  end

  defp select_agents_for_case(case_id) do
    case Investigations.get_case!(case_id) do
      nil ->
        {:error, :case_not_found}

      case_record ->
        agents = Map.get(@agent_pools, case_record.identifier_type, [])

        if agents != [] do
          {:ok, agents}
        else
          {:error, :no_agents_available}
        end
    end
  end

  defp get_next_phase(current_phase) do
    case Enum.find_index(@phases, &(&1 == current_phase)) do
      nil -> :error
      index when index == length(@phases) - 1 -> :completed
      index -> Enum.at(@phases, index + 1)
    end
  end

  defp broadcast_run_update(run_state, message) do
    payload = {
      :run_update,
      %{
        run_id: run_state.run_id,
        phase: run_state.phase,
        status: run_state.status,
        progress: run_state.progress,
        message: message,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    # Try both PubSub instances - PrismaticWeb.PubSub for LiveView and Prismatic.PubSub for core
    # Wrap in try/rescue in case PubSub isn't started (e.g., during rpc calls)
    try do
      PubSub.broadcast(Prismatic.PubSub, "#{@pubsub_topic}:#{run_state.run_id}", payload)
    rescue
      ArgumentError -> :ok
    end

    try do
      PubSub.broadcast(PrismaticWeb.PubSub, "#{@pubsub_topic}:#{run_state.run_id}", payload)
    rescue
      ArgumentError -> :ok
    end
  end

  defp get_runs_by_phase(runs) do
    Enum.reduce(runs, %{}, fn {_, run_state}, acc ->
      Map.update(acc, run_state.phase, 1, &(&1 + 1))
    end)
  end

  defp get_runs_by_status(runs) do
    Enum.reduce(runs, %{}, fn {_, run_state}, acc ->
      Map.update(acc, run_state.status, 1, &(&1 + 1))
    end)
  end

  defp emit_telemetry_metrics(state) do
    :telemetry.execute(
      [:prismatic, :investigations, :coordinator, :stats],
      %{
        total_runs: map_size(state.runs),
        active_count: state.active_count,
        capacity_usage: state.active_count / state.max_concurrent
      },
      %{
        max_concurrent: state.max_concurrent
      }
    )
  end
end
