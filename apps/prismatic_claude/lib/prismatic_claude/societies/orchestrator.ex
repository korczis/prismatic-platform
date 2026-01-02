defmodule PrismaticClaude.Societies.Orchestrator do
  @moduledoc """
  E2E orchestrator for society-wide A/B testing with parallel execution,
  progress monitoring, and integrated audit trails.

  Responsibilities:
  - Coordinate parallel A/B runs across multiple agents in a society
  - Respect backpressure limits and stopping rules
  - Emit real-time progress events via PubSub
  - Maintain audit trail for all operations
  - Integrate with DIFF merging, IRC summaries, and MCP evidence pulls
  - Support both dry-run and real execution modes

  Storage Layout:
  evolution/societies/<society>/<agent>/<run_id>/
  ├── plan.yaml          # Original plan configuration
  ├── progress.json      # Real-time progress tracking
  ├── results.json       # Final run results
  ├── eval_report.json   # Evaluation metrics
  └── audit.json         # Action audit trail
  """

  use GenServer
  require Logger

  alias PrismaticClaude.Storage
  alias PrismaticClaude.Launcher
  alias PrismaticClaude.Replay.Aggregator
  alias PrismaticClaude.Societies.Audit
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  @storage_base "evolution/societies"
  @max_concurrent_runs_default 2
  @default_sample_size 20

  # Client API

  @doc """
  Start a new society orchestration with the given plan.

  ## Plan Structure
  ```elixir
  %{
    society_id: "lamas",
    agents: [%{id: "agent1", name: "Agent 1"}, ...],
    plan_config: %{
      sample_size: 20,
      max_concurrent_runs: 2,
      primary_metric: "trust_recovery",
      stopping_rule: "sequential_prob_test"
    },
    irc_enabled: true,
    mcp_enabled: false,
    launch_mode: "dry"  # or "real"
  }
  ```
  """
  @spec launch_society(map()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes launch society.

    iex> PrismaticClaude.Societies.Orchestrator.launch_society(arg_1)
    result

    iex> PrismaticClaude.Societies.Orchestrator.launch_society(arg_2)
    result

    iex> PrismaticClaude.Societies.Orchestrator.launch_society(arg_3)
    result
  """
  def launch_society(plan) do
    with :ok <- validate_plan(plan),
         {:ok, session_id} <- start_orchestration_session(plan) do
      # Emit mycelial event
      emit_session_enqueued(session_id, plan)

      # Emit telemetry
      :telemetry.execute([:society, :launch, :started], %{}, %{
        society: plan.society_id,
        agents_count: length(plan.agents),
        plan_ref: session_id,
        mode: plan.launch_mode
      })

      {:ok, session_id}
    end
  end

  @doc """
  Get current status of a society orchestration session.
  """
  @spec get_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  @doc """
  Gets status given session id.

    iex> PrismaticClaude.Societies.Orchestrator.get_status("id_1")
    {:ok, result}

    iex> PrismaticClaude.Societies.Orchestrator.get_status("id_2")
    {:ok, result}

    iex> PrismaticClaude.Societies.Orchestrator.get_status("id_3")
    {:ok, result}
  """
  def get_status(session_id) do
    case Storage.get(@storage_base, "#{session_id}/status.json") do
      {:ok, status_json} -> {:ok, Jason.decode!(status_json)}
      {:error, :not_found} -> {:error, :not_found}
    end
  end

  @doc """
  Cancel an active society orchestration session.
  """
  @spec cancel_session(String.t()) :: :ok | {:error, term()}
  @doc """
  Executes cancel session.

    iex> PrismaticClaude.Societies.Orchestrator.cancel_session("id_1")
    result

    iex> PrismaticClaude.Societies.Orchestrator.cancel_session("id_2")
    result

    iex> PrismaticClaude.Societies.Orchestrator.cancel_session("id_3")
    result
  """
  def cancel_session(session_id) do
    GenServer.call(__MODULE__, {:cancel_session, session_id}, 30_000)
  end

  @doc """
  List all active society orchestration sessions.
  """
  @spec list_active_sessions() :: [map()]
  def list_active_sessions do
    GenServer.call(__MODULE__, :list_active_sessions, 30_000)
  end

  # GenServer Implementation

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticClaude.Societies.Orchestrator.start_link(arg_1)
    result

    iex> PrismaticClaude.Societies.Orchestrator.start_link(arg_2)
    result

    iex> PrismaticClaude.Societies.Orchestrator.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticClaude.Societies.Orchestrator.init([])
    result

    iex> PrismaticClaude.Societies.Orchestrator.init([])
    result

    iex> PrismaticClaude.Societies.Orchestrator.init([])
    result
  """
  def init(_opts) do
    # Subscribe to launcher events for progress tracking
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "launcher:progress")

    state = %{
      active_sessions: %{},
      session_counters: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:cancel_session, session_id}, _from, state) do
    case Map.get(state.active_sessions, session_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      session ->
        # Cancel all active runs in this session
        Enum.each(session.active_runs, fn run ->
          Launcher.cancel_run(run.run_id)
        end)

        # Update session status
        updated_session = %{session | status: "cancelled", cancelled_at: DateTime.utc_now() |> DateTime.truncate(:second)}
        persist_session_status(session_id, updated_session)

        # Emit mycelial session_failed event (cancellation is a type of failure)
        emit_session_failed(session_id, session, "cancelled_by_user")

        # Remove from active sessions
        new_active_sessions = Map.delete(state.active_sessions, session_id)

        # Emit audit event
        Audit.record_event(session_id, "society.session.cancelled", %{
          session_id: session_id,
          cancelled_runs: length(session.active_runs)
        })

        {:reply, :ok, %{state | active_sessions: new_active_sessions}}
    end
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.Societies.Orchestrator.handle_call(arg_1, arg_1, %{})
    result

    iex> PrismaticClaude.Societies.Orchestrator.handle_call(arg_2, arg_2, %{})
    result

    iex> PrismaticClaude.Societies.Orchestrator.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:list_active_sessions, _from, state) do
    sessions = state.active_sessions |> Map.values() |> Enum.map(&session_summary/1)
    {:reply, sessions, state}
  end

  @impl true
  def handle_call({:start_session, plan}, _from, state) do
    session_id = generate_session_id(plan.society_id)

    session = %{
      id: session_id,
      society_id: plan.society_id,
      agents: plan.agents,
      plan_config: plan.plan_config,
      launch_mode: plan.launch_mode,
      irc_enabled: plan.irc_enabled,
      mcp_enabled: plan.mcp_enabled,
      status: "initializing",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      active_runs: [],
      completed_runs: [],
      total_planned_runs: calculate_total_runs(plan)
    }

    # Persist initial session
    persist_session_status(session_id, session)

    # Start orchestration process
    Process.send_after(self(), {:orchestrate_society, session_id}, 100)

    new_active_sessions = Map.put(state.active_sessions, session_id, session)

    {:reply, {:ok, session_id}, %{state | active_sessions: new_active_sessions}}
  end

  @impl true
  def handle_info({:orchestrate_society, session_id}, state) do
    case Map.get(state.active_sessions, session_id) do
      nil ->
        {:noreply, state}

      session ->
        # Emit session started event
        emit_session_started(session_id, session)

        # Begin orchestration
        updated_session = start_agent_runs(session)
        new_active_sessions = Map.put(state.active_sessions, session_id, updated_session)

        {:noreply, %{state | active_sessions: new_active_sessions}}
    end
  end

  @impl true
  def handle_info({:launcher_progress, run_id, progress}, state) do
    # Find which session this run belongs to and update progress
    updated_sessions =
      Enum.reduce(state.active_sessions, state.active_sessions, fn {session_id, session}, acc ->
        if run_belongs_to_session?(run_id, session) do
          updated_session = update_run_progress(session, run_id, progress)
          persist_session_status(session_id, updated_session)

          # Emit society progress event
          emit_society_progress(session_id, updated_session)

          Map.put(acc, session_id, updated_session)
        else
          acc
        end
      end)

    {:noreply, %{state | active_sessions: updated_sessions}}
  end

  @impl true
  def handle_info({:launcher_completed, run_id, results}, state) do
    # Handle completed run
    updated_sessions =
      Enum.reduce(state.active_sessions, state.active_sessions, fn {session_id, session}, acc ->
        if run_belongs_to_session?(run_id, session) do
          updated_session = complete_run(session, run_id, results)
          persist_session_status(session_id, updated_session)

          # Check if session is complete
          final_session =
            if session_complete?(updated_session) do
              finalize_session(updated_session)
            else
              # Start next runs if backpressure allows
              start_next_runs(updated_session)
            end

          Map.put(acc, session_id, final_session)
        else
          acc
        end
      end)

    {:noreply, %{state | active_sessions: updated_sessions}}
  end

  # Private Implementation

  defp validate_plan(plan) do
    required_fields = [:society_id, :agents, :plan_config]

    missing_fields = Enum.filter(required_fields, fn field ->
      not Map.has_key?(plan, field) or is_nil(Map.get(plan, field))
    end)

    case missing_fields do
      [] -> :ok
      fields -> {:error, {:missing_fields, fields}}
    end
  end

  defp start_orchestration_session(plan) do
    GenServer.call(__MODULE__, {:start_session, plan}, 30_000)
  end

  defp generate_session_id(society_id) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "#{society_id}_#{timestamp}_#{random}"
  end

  defp calculate_total_runs(plan) do
    agents_count = length(plan.agents)
    sample_size = Map.get(plan.plan_config, :sample_size) || @default_sample_size

    # Each agent runs A/B cohorts with sample_size each
    agents_count * 2 * sample_size
  end

  defp start_agent_runs(session) do
    max_concurrent = Map.get(session.plan_config, :max_concurrent_runs) || @max_concurrent_runs_default

    # Create full queue and split into batch to start vs remaining
    full_queue = create_run_queue(session)
    runs_to_start_count = min(max_concurrent, length(session.agents) * 2)  # A and B cohorts

    {batch_to_start, remaining_queue} = Enum.split(full_queue, runs_to_start_count)

    # Start initial batch and separate successful from failed
    start_results = Enum.map(batch_to_start, &start_single_run(&1, session))
    {successful_starts, _failed_starts} = Enum.split_with(start_results, fn
      {:ok, _run} -> true
      {:error, _reason} -> false
    end)

    started_runs = Enum.map(successful_starts, fn {:ok, run} -> run end)

    %{session |
      status: "running",
      active_runs: started_runs,
      run_queue: remaining_queue
    }
  end

  defp create_run_queue(session) do
    sample_size = Map.get(session.plan_config, :sample_size) || @default_sample_size

    for agent <- session.agents,
        cohort <- ["A", "B"] do
      %{
        agent_id: Map.get(agent, :id) || agent["id"],
        agent_name: Map.get(agent, :name) || agent["name"],
        cohort: cohort,
        sample_size: sample_size,
        status: "queued"
      }
    end
  end

  defp start_single_run(run_spec, session) do
    run_id = generate_run_id(session.id, run_spec.agent_id, run_spec.cohort)

    launcher_params = %{
      run_id: run_id,
      agent_id: run_spec.agent_id,
      cohort: run_spec.cohort,
      sample_size: run_spec.sample_size,
      mode: session.launch_mode,
      storage_path: "#{@storage_base}/#{session.society_id}/#{run_spec.agent_id}/#{run_id}"
    }

    # Start the run via Launcher - handles agent execution with Task.Supervisor
    case Launcher.start_run(launcher_params) do
      {:ok, run_id} ->
        run_record = %{
          run_id: run_id,
          agent_id: run_spec.agent_id,
          cohort: run_spec.cohort,
          status: :running,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          completed: 0,
          total: run_spec.sample_size
        }

        Logger.info("Started run #{run_id} for #{run_spec.agent_id}:#{run_spec.cohort}")
        {:ok, run_record}

      {:error, reason} ->
        Logger.error("Failed to start run for #{run_spec.agent_id}:#{run_spec.cohort}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp generate_run_id(session_id, agent_id, cohort) do
    "#{session_id}_#{agent_id}_#{cohort}_#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp persist_session_status(session_id, session) do
    status_json = Jason.encode!(session)
    Storage.put(@storage_base, "#{session_id}/status.json", status_json)
  end

  defp run_belongs_to_session?(run_id, session) do
    Enum.any?(session.active_runs, fn run -> run.run_id == run_id end)
  end

  defp update_run_progress(session, run_id, progress) do
    active_runs = Enum.map(session.active_runs, fn run ->
      if run.run_id == run_id do
        %{run |
          completed: progress.completed,
          total: progress.total,
          status: progress.status
        }
      else
        run
      end
    end)

    %{session | active_runs: active_runs}
  end

  defp complete_run(session, run_id, results) do
    {completed_run, remaining_runs} = Enum.split_with(session.active_runs, fn run ->
      run.run_id == run_id
    end)

    case completed_run do
      [run] ->
        completed_run_with_results = %{run |
          status: "completed",
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
          results: results
        }

        # Record audit event
        Audit.record_event(session.id, "society.run.completed", %{
          run_id: run_id,
          agent_id: run.agent_id,
          cohort: run.cohort,
          duration_ms: DateTime.diff(completed_run_with_results.completed_at, run.started_at, :millisecond)
        })

        %{session |
          active_runs: remaining_runs,
          completed_runs: [completed_run_with_results | session.completed_runs]
        }

      [] ->
        session
    end
  end

  defp session_complete?(session) do
    total_completed = length(session.completed_runs)
    total_planned = session.total_planned_runs
    total_completed >= total_planned and Enum.empty?(session.active_runs)
  end

  defp finalize_session(session) do
    # Generate final evaluation report
    eval_report = Aggregator.generate_society_report(session)

    # Persist final report
    Storage.put(@storage_base, "#{session.id}/eval_report.json", Jason.encode!(eval_report))

    # Calculate duration
    duration_ms = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), session.started_at, :millisecond)

    # Emit mycelial session_completed event
    emit_session_completed(session.id, session, duration_ms)

    # Record completion audit
    Audit.record_event(session.id, "society.session.completed", %{
      session_id: session.id,
      total_runs: length(session.completed_runs),
      duration_ms: duration_ms
    })

    # Emit telemetry
    :telemetry.execute([:society, :launch, :completed], %{
      runs_total: length(session.completed_runs),
      duration_ms: duration_ms
    }, %{
      society: session.society_id
    })

    %{session |
      status: "completed",
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      eval_report: eval_report
    }
  end

  defp start_next_runs(session) do
    # Production-grade run queue management with intelligent backpressure handling
    max_concurrent = Map.get(session.plan_config, :max_concurrent_runs) || @max_concurrent_runs_default
    current_active = length(session.active_runs)
    available_slots = max(max_concurrent - current_active, 0)

    # Check if we have queue and available slots
    run_queue = Map.get(session, :run_queue, [])

    if available_slots > 0 && run_queue != [] do
      # Start next batch of runs
      {runs_to_start, remaining_queue} = Enum.split(run_queue, available_slots)

      newly_started = runs_to_start
        |> Enum.map(&start_single_run(&1, session))
        |> Enum.filter(fn {status, _} -> status == :ok end)
        |> Enum.map(fn {:ok, run} -> run end)

      # Emit backpressure metrics
      emit_backpressure_metrics(session, length(newly_started), length(remaining_queue))

      %{session |
        active_runs: session.active_runs ++ newly_started,
        run_queue: remaining_queue
      }
    else
      # No available slots or empty queue - keep session unchanged
      session
    end
  end

  defp emit_backpressure_metrics(session, started_count, remaining_count) do
    :telemetry.execute([:society, :backpressure, :adjusted], %{
      started_runs: started_count,
      remaining_queue: remaining_count,
      active_runs: length(session.active_runs)
    }, %{
      society: session.society_id,
      session_id: session.id
    })
  end

  defp emit_society_progress(session_id, session) do
    total_completed = Enum.sum(Enum.map(session.active_runs, & &1.completed))
    total_planned = session.total_planned_runs

    progress = %{
      session_id: session_id,
      completed: total_completed,
      total: total_planned,
      status: session.status,
      active_runs_count: length(session.active_runs)
    }

    Phoenix.PubSub.broadcast(Prismatic.PubSub, "societies", {:society_progress, progress})

    # Emit telemetry
    :telemetry.execute([:society, :run, :progress], %{
      completed: total_completed,
      total: total_planned
    }, %{
      society: session.society_id,
      run_id: session_id
    })
  end

  defp session_summary(session) do
    %{
      id: session.id,
      society_id: session.society_id,
      status: session.status,
      started_at: session.started_at,
      active_runs_count: length(session.active_runs),
      completed_runs_count: length(session.completed_runs),
      total_planned_runs: session.total_planned_runs,
      progress_percent: calculate_progress_percent(session)
    }
  end

  defp calculate_progress_percent(session) do
    if session.total_planned_runs > 0 do
      completed = length(session.completed_runs)
      trunc(completed / session.total_planned_runs * 100)
    else
      0
    end
  end

  ## Private Functions - Mycelial Event Emissions

  defp emit_session_enqueued(session_id, plan) do
    RuntimeAdapter.step_enqueued(
      session_id,
      session_id,
      %{
        society_id: plan.society_id,
        agents_count: length(plan.agents),
        sample_size: Map.get(plan.plan_config, :sample_size) || @default_sample_size,
        max_concurrent_runs: Map.get(plan.plan_config, :max_concurrent_runs) || @max_concurrent_runs_default,
        launch_mode: plan.launch_mode,
        irc_enabled: plan.irc_enabled,
        mcp_enabled: plan.mcp_enabled
      },
      :societies_orchestrator,
      plan.society_id
    )

    :ok
  end

  defp emit_session_started(session_id, session) do
    RuntimeAdapter.step_started(
      session_id,
      session_id,
      %{
        society_id: session.society_id,
        agents_count: length(session.agents),
        total_planned_runs: session.total_planned_runs,
        launch_mode: session.launch_mode,
        phase: :agent_runs_orchestration
      },
      :societies_orchestrator,
      session.society_id
    )

    :ok
  end

  defp emit_session_completed(session_id, session, duration_ms) do
    RuntimeAdapter.step_finished(
      session_id,
      session_id,
      :success,
      %{
        society_id: session.society_id,
        total_runs: length(session.completed_runs),
        agents_count: length(session.agents),
        progress_percent: 100
      },
      duration_ms,
      :societies_orchestrator,
      session.society_id
    )

    :ok
  end

  defp emit_session_failed(session_id, session, reason) do
    RuntimeAdapter.step_failed(
      session_id,
      session_id,
      reason,
      %{
        society_id: session.society_id,
        completed_runs: length(session.completed_runs),
        cancelled_runs: length(session.active_runs),
        reason: reason
      },
      :societies_orchestrator,
      session.society_id
    )

    :ok
  end
end
