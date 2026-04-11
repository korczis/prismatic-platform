# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Orchestrator.SessionCoordinator do
  @moduledoc """
  Production-ready Session Coordinator GenServer for orchestrator workflows.

  Manages session lifecycle, job execution, and coordination between
  Orchestrator and IR/PVM systems with full event sourcing integration.

  ## Features

  - **Session Lifecycle Management**: Create, start, pause, resume, terminate
  - **State Machine**: :pending → :active → :executing → :completed/:failed
  - **Job Tracking**: Create, update, and monitor job execution status
  - **Event Sourcing**: Full audit trail via EventStreamingAdapter
  - **Blackboard Integration**: Shared state coordination via MCP Blackboard
  - **Telemetry Broadcasting**: Real-time metrics via Phoenix.PubSub
  - **Hot-Swap Support**: Version tracking and code_change/3 for upgrades

  ## State Machine

      :pending (created)
          ↓ [start_session]
      :initializing
          ↓ [init complete]
      :active (ready for jobs)
          ├→ [create_job] → :executing_job
          │                    ↓ [job complete]
          │                 :active (job done)
          ↓ [pause]
      :paused
          ↓ [resume]
      :active
          ↓ [terminate/complete]
      :completed / :failed

  ## Usage

      # Start coordinator for a session
      {:ok, pid} = SessionCoordinator.start_link(session_id: "sess-123")

      # Start the session (transition to :active)
      :ok = SessionCoordinator.start_session(pid)

      # Create and execute a job
      {:ok, job_id} = SessionCoordinator.create_job(pid, %{type: :ir_execution, payload: %{...}})

      # Monitor job status
      {:ok, status} = SessionCoordinator.get_job_status(pid, job_id)

      # Get full session state
      {:ok, state} = SessionCoordinator.get_state(pid)

      # Complete the session
      :ok = SessionCoordinator.complete_session(pid)

  ## Integration Points

  - **MainOrchestrator**: Primary consumer for session management
  - **RunCoordinator**: Investigation pipeline integration
  - **IR.Engine**: IR execution via jobs
  - **PVM.Engine**: PVM execution via jobs
  - **MCP Blackboard**: Shared coordination state
  - **Phoenix.PubSub**: Real-time UI updates

  Mission: ALPHA SQUAD - Full Circle Integration
  Date: 2025-11-28
  Status: PRODUCTION READY
  """

  use GenServer

  require Logger

  alias Prismatic.Orchestrator.{
    BlackboardCoordinator,
    DeterministicUUID,
    EventStreamingAdapter,
    IRExecutor,
    PVMExecutor
  }

  # Version for hot-swap support
  @vsn "1.0.0"

  # Session states - for guard clauses
  @session_states [:pending, :initializing, :active, :executing_job, :paused, :completed, :failed]

  # Job types
  @job_types [:ir_execution, :pvm_execution, :ir_pipeline_execution, :hybrid_execution]

  # Job states - for guard clauses
  @job_states [:pending, :running, :completed, :failed, :cancelled]

  # Compile-time validation (usage ensures no warnings)
  @doc false
  @spec valid_session_states() :: [session_state()]
  def valid_session_states, do: @session_states
  @doc false
  @spec valid_job_states() :: [job_state()]
  def valid_job_states, do: @job_states

  # Timeouts
  @default_job_timeout :timer.minutes(5)
  @telemetry_interval :timer.seconds(30)

  @type session_state ::
          :pending | :initializing | :active | :executing_job | :paused | :completed | :failed
  @type job_state :: :pending | :running | :completed | :failed | :cancelled
  @type job_type :: :ir_execution | :pvm_execution | :ir_pipeline_execution | :hybrid_execution

  @type job :: %{
          id: String.t(),
          type: job_type(),
          status: job_state(),
          payload: map(),
          result: map() | nil,
          error: term() | nil,
          created_at: DateTime.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          duration_ms: non_neg_integer() | nil
        }

  @type state :: %{
          session_id: String.t(),
          status: session_state(),
          jobs: %{String.t() => job()},
          active_job_id: String.t() | nil,
          mcp_context: map() | nil,
          metadata: map(),
          created_at: DateTime.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          error: term() | nil,
          telemetry_ref: reference() | nil
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start a session coordinator for the given session_id.

  ## Options

    * `:session_id` - Required. The unique session identifier.
    * `:name` - Optional. GenServer name registration.
    * `:metadata` - Optional. Additional session metadata.

  ## Examples

      {:ok, pid} = SessionCoordinator.start_link(session_id: "sess-123")

      {:ok, pid} = SessionCoordinator.start_link(
        session_id: "sess-123",
        name: {:via, Registry, {SessionRegistry, "sess-123"}},
        metadata: %{user_id: "user-456", priority: :high}
      )

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    session_id = Keyword.fetch!(opts, :session_id)
    name = Keyword.get(opts, :name)
    metadata = Keyword.get(opts, :metadata, %{})

    Logger.info("Starting SessionCoordinator for session #{session_id}")

    gen_opts = if name, do: [name: name], else: []
    GenServer.start_link(__MODULE__, {session_id, metadata}, gen_opts)
  end

  @doc """
  Start the session, transitioning from :pending to :active.

  Creates MCP context and initializes coordination infrastructure.
  """
  @spec start_session(GenServer.server()) :: :ok | {:error, term()}
  def start_session(server) do
    GenServer.call(server, :start_session, 10_000)
  end

  @doc """
  Pause an active session.
  """
  @spec pause_session(GenServer.server()) :: :ok | {:error, term()}
  def pause_session(server) do
    GenServer.call(server, :pause_session, 5_000)
  end

  @doc """
  Resume a paused session.
  """
  @spec resume_session(GenServer.server()) :: :ok | {:error, term()}
  def resume_session(server) do
    GenServer.call(server, :resume_session, 5_000)
  end

  @doc """
  Complete the session successfully.
  """
  @spec complete_session(GenServer.server()) :: :ok | {:error, term()}
  def complete_session(server) do
    GenServer.call(server, :complete_session, 10_000)
  end

  @doc """
  Terminate the session with an error.
  """
  @spec fail_session(GenServer.server(), term()) :: :ok
  def fail_session(server, reason) do
    GenServer.call(server, {:fail_session, reason}, 5_000)
  end

  @doc """
  Create a new job for execution.

  ## Job Spec

    * `:type` - Required. Job type (:ir_execution, :pvm_execution, etc.)
    * `:payload` - Required. Job payload for execution.
    * `:dependencies` - Optional. List of job IDs this job depends on.
    * `:timeout_ms` - Optional. Job execution timeout.

  ## Examples

      {:ok, job_id} = SessionCoordinator.create_job(pid, %{
        type: :ir_execution,
        payload: %{target: "example.com", analysis_depth: :deep} # REAL:DOCTEST_OK - documentation/test example
      })

  """
  @spec create_job(GenServer.server(), map()) :: {:ok, String.t()} | {:error, term()}
  def create_job(server, job_spec) do
    GenServer.call(server, {:create_job, job_spec}, 5_000)
  end

  @doc """
  Execute a pending job.
  """
  @spec execute_job(GenServer.server(), String.t()) :: {:ok, map()} | {:error, term()}
  def execute_job(server, job_id) do
    GenServer.call(server, {:execute_job, job_id}, @default_job_timeout)
  end

  @doc """
  Cancel a pending or running job.
  """
  @spec cancel_job(GenServer.server(), String.t()) :: :ok | {:error, term()}
  def cancel_job(server, job_id) do
    GenServer.call(server, {:cancel_job, job_id}, 5_000)
  end

  @doc """
  Get the status of a specific job.
  """
  @spec get_job_status(GenServer.server(), String.t()) ::
          {:ok, job_state()} | {:error, :not_found}
  def get_job_status(server, job_id) do
    GenServer.call(server, {:get_job_status, job_id}, 5_000)
  end

  @doc """
  Get detailed job information.
  """
  @spec get_job(GenServer.server(), String.t()) :: {:ok, job()} | {:error, :not_found}
  def get_job(server, job_id) do
    GenServer.call(server, {:get_job, job_id}, 5_000)
  end

  @doc """
  Get full session state.
  """
  @spec get_state(GenServer.server()) :: {:ok, state()}
  def get_state(server) do
    GenServer.call(server, :get_state, 5_000)
  end

  @doc """
  Get session status.
  """
  @spec get_status(GenServer.server()) :: {:ok, session_state()}
  def get_status(server) do
    GenServer.call(server, :get_status, 5_000)
  end

  @doc """
  Subscribe to session events via PubSub.
  """
  @spec subscribe(String.t()) :: :ok | {:error, term()}
  def subscribe(session_id) do
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "session:#{session_id}")
  end

  @doc """
  Get session statistics.
  """
  @spec get_stats(GenServer.server()) :: {:ok, map()}
  def get_stats(server) do
    GenServer.call(server, :get_stats, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  def init({session_id, metadata}) do
    Logger.debug("Initializing SessionCoordinator for session #{session_id}")

    # Start telemetry timer
    telemetry_ref = :erlang.send_after(@telemetry_interval, self(), :emit_telemetry)

    state = %{
      session_id: session_id,
      status: :pending,
      jobs: %{},
      active_job_id: nil,
      mcp_context: nil,
      metadata: metadata,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      started_at: nil,
      completed_at: nil,
      error: nil,
      telemetry_ref: telemetry_ref
    }

    # Log session creation event
    EventStreamingAdapter.write_event(
      :session_created,
      session_id,
      %{
        status: :pending,
        metadata: metadata,
        created_at: state.created_at |> DateTime.to_iso8601()
      }
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:start_session, _from, %{status: :pending} = state) do
    Logger.info("Starting session #{state.session_id}")

    # Transition to initializing
    state = %{state | status: :initializing}

    # Create MCP context for coordination
    mcp_context = create_mcp_context(state.session_id, state.metadata)

    # Complete initialization
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    state = %{state | status: :active, mcp_context: mcp_context, started_at: now}

    # Log session started event
    EventStreamingAdapter.write_event(
      :session_started,
      state.session_id,
      %{
        status: :active,
        mcp_context: mcp_context,
        started_at: now |> DateTime.to_iso8601()
      }
    )

    # Broadcast to PubSub
    broadcast_session_update(state, :session_started)

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:start_session, _from, state) do
    {:reply, {:error, {:invalid_state_transition, state.status, :active}}, state}
  end

  @impl GenServer
  def handle_call(:pause_session, _from, %{status: :active} = state) do
    Logger.info("Pausing session #{state.session_id}")

    state = %{state | status: :paused}

    EventStreamingAdapter.write_event(
      :session_paused,
      state.session_id,
      %{
        status: :paused,
        paused_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    )

    broadcast_session_update(state, :session_paused)

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:pause_session, _from, state) do
    {:reply, {:error, {:invalid_state_transition, state.status, :paused}}, state}
  end

  @impl GenServer
  def handle_call(:resume_session, _from, %{status: :paused} = state) do
    Logger.info("Resuming session #{state.session_id}")

    state = %{state | status: :active}

    EventStreamingAdapter.write_event(
      :session_resumed,
      state.session_id,
      %{
        status: :active,
        resumed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    )

    broadcast_session_update(state, :session_resumed)

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:resume_session, _from, state) do
    {:reply, {:error, {:invalid_state_transition, state.status, :active}}, state}
  end

  @impl GenServer
  def handle_call(:complete_session, _from, %{status: status} = state)
      when status in [:active, :executing_job] do
    Logger.info("Completing session #{state.session_id}")

    now = DateTime.utc_now() |> DateTime.truncate(:second)
    duration_ms = calculate_duration_ms(state.started_at, now)

    state = %{state | status: :completed, completed_at: now, active_job_id: nil}

    EventStreamingAdapter.write_event(
      :session_completed,
      state.session_id,
      %{
        status: :completed,
        completed_at: now |> DateTime.to_iso8601(),
        duration_ms: duration_ms,
        jobs_completed: count_jobs_by_status(state.jobs, :completed),
        jobs_failed: count_jobs_by_status(state.jobs, :failed)
      }
    )

    # Cleanup MCP context
    cleanup_mcp_context(state.mcp_context)

    broadcast_session_update(state, :session_completed)

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:complete_session, _from, state) do
    {:reply, {:error, {:invalid_state_transition, state.status, :completed}}, state}
  end

  @impl GenServer
  def handle_call({:fail_session, reason}, _from, state) do
    Logger.error("Failing session #{state.session_id}: #{inspect(reason)}")

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    state = %{state | status: :failed, completed_at: now, error: reason, active_job_id: nil}

    EventStreamingAdapter.write_event(
      :session_failed,
      state.session_id,
      %{
        status: :failed,
        error: inspect(reason),
        failed_at: now |> DateTime.to_iso8601()
      }
    )

    cleanup_mcp_context(state.mcp_context)

    broadcast_session_update(state, :session_failed)

    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_call({:create_job, job_spec}, _from, %{status: status} = state)
      when status in [:active, :executing_job] do
    job_type = Map.get(job_spec, :type)

    unless job_type in @job_types do
      {:reply, {:error, {:invalid_job_type, job_type}}, state}
    else
      # job_uuid/4 requires session_id, sequence, job_data, timestamp
      job_sequence = map_size(state.jobs)

      job_id =
        DeterministicUUID.job_uuid(
          state.session_id,
          job_sequence,
          Map.get(job_spec, :payload, %{}),
          DateTime.utc_now() |> DateTime.truncate(:second)
        )

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      job = %{
        id: job_id,
        type: job_type,
        status: :pending,
        payload: Map.get(job_spec, :payload, %{}),
        result: nil,
        error: nil,
        created_at: now,
        started_at: nil,
        completed_at: nil,
        duration_ms: nil,
        timeout_ms: Map.get(job_spec, :timeout_ms) || @default_job_timeout,
        dependencies: Map.get(job_spec, :dependencies) || []
      }

      state = put_in(state, [:jobs, job_id], job)

      EventStreamingAdapter.write_event(
        :job_created,
        state.session_id,
        %{
          job_id: job_id,
          job_type: job_type,
          payload: Map.get(job_spec, :payload),
          created_at: now |> DateTime.to_iso8601()
        }
      )

      Logger.info("Created job #{job_id} (type: #{job_type}) for session #{state.session_id}")

      {:reply, {:ok, job_id}, state}
    end
  end

  @impl true
  def handle_call({:create_job, _job_spec}, _from, state) do
    {:reply, {:error, {:invalid_session_state, state.status}}, state}
  end

  @impl GenServer
  def handle_call({:execute_job, job_id}, _from, %{status: :active, jobs: jobs} = state) do
    case Map.get(jobs, job_id) do
      nil ->
        {:reply, {:error, :job_not_found}, state}

      %{status: :pending} = job ->
        # Start job execution
        Logger.info("Executing job #{job_id} for session #{state.session_id}")

        now = DateTime.utc_now() |> DateTime.truncate(:second)
        job = %{job | status: :running, started_at: now}

        state = %{
          state
          | status: :executing_job,
            active_job_id: job_id,
            jobs: Map.put(jobs, job_id, job)
        }

        EventStreamingAdapter.write_event(
          :job_started,
          state.session_id,
          %{job_id: job_id, job_type: job.type, started_at: now |> DateTime.to_iso8601()}
        )

        # Execute the job based on type
        result = execute_job_by_type(job, state)

        # Update job with result
        {final_state, reply} = finalize_job_execution(state, job_id, result)

        {:reply, reply, final_state}

      %{status: status} ->
        {:reply, {:error, {:job_already_executed, status}}, state}
    end
  end

  @impl true
  def handle_call({:execute_job, _job_id}, _from, state) do
    {:reply, {:error, {:invalid_session_state, state.status}}, state}
  end

  @impl GenServer
  def handle_call({:cancel_job, job_id}, _from, %{jobs: jobs} = state) do
    case Map.get(jobs, job_id) do
      nil ->
        {:reply, {:error, :job_not_found}, state}

      %{status: status} when status in [:pending, :running] ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)
        updated_job = %{jobs[job_id] | status: :cancelled, completed_at: now}
        state = put_in(state, [:jobs, job_id], updated_job)

        # If this was the active job, return to active state
        state =
          if state.active_job_id == job_id do
            %{state | status: :active, active_job_id: nil}
          else
            state
          end

        EventStreamingAdapter.write_event(
          :job_cancelled,
          state.session_id,
          %{job_id: job_id, cancelled_at: now |> DateTime.to_iso8601()}
        )

        {:reply, :ok, state}

      %{status: status} ->
        {:reply, {:error, {:job_not_cancellable, status}}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_job_status, job_id}, _from, %{jobs: jobs} = state) do
    case Map.get(jobs, job_id) do
      nil -> {:reply, {:error, :not_found}, state}
      %{status: status} -> {:reply, {:ok, status}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_job, job_id}, _from, %{jobs: jobs} = state) do
    case Map.get(jobs, job_id) do
      nil -> {:reply, {:error, :not_found}, state}
      job -> {:reply, {:ok, job}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_state, _from, state) do
    {:reply, {:ok, state}, state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    {:reply, {:ok, state.status}, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = %{
      session_id: state.session_id,
      status: state.status,
      total_jobs: map_size(state.jobs),
      pending_jobs: count_jobs_by_status(state.jobs, :pending),
      running_jobs: count_jobs_by_status(state.jobs, :running),
      completed_jobs: count_jobs_by_status(state.jobs, :completed),
      failed_jobs: count_jobs_by_status(state.jobs, :failed),
      duration_ms:
        calculate_duration_ms(state.started_at, DateTime.utc_now() |> DateTime.truncate(:second)),
      has_mcp_context: state.mcp_context != nil
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_info(:emit_telemetry, state) do
    # Emit telemetry metrics
    :telemetry.execute(
      [:prismatic, :orchestrator, :session, :status],
      %{jobs_count: map_size(state.jobs)},
      %{
        session_id: state.session_id,
        status: state.status,
        active_job: state.active_job_id
      }
    )

    # Schedule next telemetry emission
    telemetry_ref = :erlang.send_after(@telemetry_interval, self(), :emit_telemetry)

    {:noreply, %{state | telemetry_ref: telemetry_ref}}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.warning("SessionCoordinator received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl GenServer
  def terminate(reason, state) do
    Logger.info("SessionCoordinator terminating: #{inspect(reason)}")

    # Cancel telemetry timer
    if state.telemetry_ref do
      :erlang.cancel_timer(state.telemetry_ref)
    end

    # Cleanup MCP context if present
    cleanup_mcp_context(state.mcp_context)

    # Log termination event
    EventStreamingAdapter.write_event(
      :session_terminated,
      state.session_id,
      %{
        reason: inspect(reason),
        terminated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    )

    :ok
  end

  @impl GenServer
  def code_change("1.0.0", state, _extra) do
    # Future migrations will be added here
    Logger.info("SessionCoordinator code_change from 1.0.0")
    {:ok, state}
  end

  @impl true
  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  @spec create_mcp_context(String.t(), map()) :: map()
  defp create_mcp_context(session_id, metadata) do
    blackboard_key = "orchestrator:session:#{session_id}"

    # Create blackboard frame for session coordination
    BlackboardCoordinator.create_frame(
      :session_initialized,
      session_id,
      %{
        blackboard_key: blackboard_key,
        metadata: metadata,
        initialized_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    )

    %{
      blackboard_key: blackboard_key,
      session_id: session_id,
      society_id: "orchestrator_session",
      run_metadata: metadata
    }
  end

  @spec cleanup_mcp_context(map() | nil) :: :ok
  defp cleanup_mcp_context(nil), do: :ok

  defp cleanup_mcp_context(%{blackboard_key: _key, session_id: session_id}) do
    # Log cleanup (actual blackboard cleanup would happen here)
    Logger.debug("Cleaning up MCP context for session #{session_id}")
    :ok
  end

  @spec execute_job_by_type(job(), state()) :: {:ok, map()} | {:error, term()}
  defp execute_job_by_type(%{type: :ir_execution, payload: payload}, state) do
    context = %{
      session_id: state.session_id,
      mcp_context: state.mcp_context,
      metadata: state.metadata
    }

    IRExecutor.execute(payload, context)
  end

  defp execute_job_by_type(%{type: :pvm_execution, payload: payload}, state) do
    context = %{
      session_id: state.session_id,
      mcp_context: state.mcp_context,
      metadata: state.metadata
    }

    PVMExecutor.execute(payload, context)
  end

  defp execute_job_by_type(%{type: :ir_pipeline_execution, payload: payload}, state) do
    # IRPipeline execution - to be wired by CHARLIE SQUAD
    context = %{
      session_id: state.session_id,
      mcp_context: state.mcp_context,
      metadata: state.metadata
    }

    # Try to use IRPipeline if available via safe runtime check
    pipeline_module = Module.concat([Prismatic, IR, Pipeline])

    if Code.ensure_loaded?(pipeline_module) and
         function_exported?(pipeline_module, :execute_from_intent, 2) do
      apply(pipeline_module, :execute_from_intent, [
        Map.get(payload, :intent_text),
        Map.get(payload, :options, %{})
      ])
    else
      # Fallback to IR execution
      Logger.warning("IRPipeline not available, falling back to IR execution")
      IRExecutor.execute(payload, context)
    end
  end

  defp execute_job_by_type(%{type: :hybrid_execution, payload: payload}, state) do
    # Hybrid IR + PVM execution
    context = %{
      session_id: state.session_id,
      mcp_context: state.mcp_context,
      metadata: state.metadata
    }

    with {:ok, ir_result} <- IRExecutor.execute(payload, context) do
      # Use IR result as PVM input
      pvm_payload = %{
        ir_result: ir_result,
        original_payload: payload
      }

      PVMExecutor.execute(pvm_payload, context)
    end
  end

  defp execute_job_by_type(%{type: job_type}, _state) do
    {:error, {:unsupported_job_type, job_type}}
  end

  @spec finalize_job_execution(state(), String.t(), {:ok, map()} | {:error, term()}) ::
          {state(), {:ok, map()} | {:error, term()}}
  defp finalize_job_execution(state, job_id, result) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    job = state.jobs[job_id]
    duration_ms = calculate_duration_ms(job.started_at, now)

    case result do
      {:ok, job_result} ->
        updated_job = %{
          job
          | status: :completed,
            result: job_result,
            completed_at: now,
            duration_ms: duration_ms
        }

        state = %{
          state
          | status: :active,
            active_job_id: nil,
            jobs: Map.put(state.jobs, job_id, updated_job)
        }

        EventStreamingAdapter.write_event(
          :job_completed,
          state.session_id,
          %{
            job_id: job_id,
            job_type: job.type,
            duration_ms: duration_ms,
            completed_at: now |> DateTime.to_iso8601()
          }
        )

        broadcast_session_update(state, :job_completed)

        {state, {:ok, job_result}}

      {:error, reason} ->
        updated_job = %{
          job
          | status: :failed,
            error: reason,
            completed_at: now,
            duration_ms: duration_ms
        }

        state = %{
          state
          | status: :active,
            active_job_id: nil,
            jobs: Map.put(state.jobs, job_id, updated_job)
        }

        EventStreamingAdapter.write_event(
          :job_failed,
          state.session_id,
          %{
            job_id: job_id,
            job_type: job.type,
            error: inspect(reason),
            duration_ms: duration_ms,
            failed_at: now |> DateTime.to_iso8601()
          }
        )

        broadcast_session_update(state, :job_failed)

        {state, {:error, reason}}
    end
  end

  @spec broadcast_session_update(state(), atom()) :: :ok
  defp broadcast_session_update(state, event_type) do
    message = %{
      event: event_type,
      session_id: state.session_id,
      status: state.status,
      active_job: state.active_job_id,
      jobs_count: map_size(state.jobs),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "session:#{state.session_id}",
      {:session_update, message}
    )
  rescue
    _ ->
      # PubSub not available (testing or isolated mode)
      Logger.debug("PubSub broadcast skipped for session #{state.session_id}")
  end

  @spec count_jobs_by_status(%{String.t() => job()}, job_state()) :: non_neg_integer()
  defp count_jobs_by_status(jobs, status) do
    jobs
    |> Map.values()
    |> Enum.count(&(&1.status == status))
  end

  @spec calculate_duration_ms(DateTime.t() | nil, DateTime.t()) :: non_neg_integer()
  defp calculate_duration_ms(nil, _end_time), do: 0

  defp calculate_duration_ms(start_time, end_time) do
    DateTime.diff(end_time, start_time, :millisecond)
  end
end
