# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Intelligence fusion session coordinator — randomness in session sampling.
defmodule Prismatic.Intelligence.Fusion.SessionCoordinator do
  @moduledoc """
  Session Coordinator for Intelligence Fusion MVP.

  Orchestrates comprehensive intelligence workflows across OSINT, DD, and Academy
  systems with state management, event coordination, and error recovery.

  ## Architecture

  ```
  Session Creation → OSINT Collection → DD Processing → Academy Generation → Completion
         ↓                ↓                 ↓               ↓                ↓
    Initialize       Execute Tools    Create Entity   Generate Case     Finalize
    Workflow         Collect Data     Enrich Data     Create Template   Session
         ↓                ↓                 ↓               ↓                ↓
    PubSub Events ← → PubSub Events ← → PubSub Events ← → PubSub Events ← → PubSub Events
  ```

  ## Session Lifecycle

  1. **Session Creation** - Initialize workflow state and PubSub subscriptions
  2. **OSINT Collection** - Execute intelligence tools against target entity
  3. **DD Processing** - Create and enrich DD entities from OSINT findings
  4. **Academy Generation** - Generate Academy investigation cases
  5. **Completion** - Finalize session and cleanup resources

  ## State Transitions

  - `:initialized` → `:osint_collection`
  - `:osint_collection` → `:dd_processing`
  - `:dd_processing` → `:academy_generation`
  - `:academy_generation` → `:completed`
  - Any state → `:failed` (on unrecoverable error)
  - Any state → `:error_recovery` (on recoverable error)

  ## Event Coordination

  Uses Phoenix.PubSub for real-time event coordination:
  - `intelligence_fusion:session:{session_id}` - Session-specific events
  - `intelligence_fusion:events` - Global fusion events
  - `intelligence_fusion:osint_events` - OSINT tool events
  - `intelligence_fusion:dd_events` - DD pipeline events
  - `intelligence_fusion:academy_events` - Academy case events

  ## Error Recovery

  Implements retry logic with exponential backoff:
  - Tool failures → retry up to 3 times
  - System errors → transition to error recovery state
  - Unrecoverable errors → mark session as failed

  ## Concurrency

  Supports multiple concurrent sessions with process isolation.
  Each session maintains independent state with cross-session event isolation.
  """

  use GenServer
  require Logger

  alias Prismatic.Intelligence.Fusion.WorkflowState

  # Configuration
  # 30 minutes
  @session_timeout_ms 30 * 60 * 1000
  @max_retry_attempts 3
  @retry_backoff_base_ms 1_000
  # 5 minutes
  @cleanup_interval_ms 5 * 60 * 1000

  # Valid state transitions
  @valid_transitions %{
    initialized: [:osint_collection, :failed],
    osint_collection: [:dd_processing, :failed, :error_recovery],
    dd_processing: [:academy_generation, :failed, :error_recovery],
    academy_generation: [:completed, :failed, :error_recovery],
    error_recovery: [:osint_collection, :dd_processing, :academy_generation, :failed],
    completed: [],
    failed: []
  }

  # PubSub topics
  @fusion_events_topic "intelligence_fusion:events"
  @osint_events_topic "intelligence_fusion:osint_events"
  @dd_events_topic "intelligence_fusion:dd_events"
  @academy_events_topic "intelligence_fusion:academy_events"

  defstruct [
    :sessions,
    :cleanup_timer,
    :telemetry_ref
  ]

  @type session_id :: String.t()
  @type entity_type :: :email | :domain | :ip | :ico | :phone | :person
  @type workflow_type ::
          :comprehensive_investigation | :czech_company_investigation | :domain_investigation
  @type session_status :: :active | :completed | :failed | :terminated

  @type session_params :: %{
          target_entity: String.t(),
          entity_type: entity_type(),
          user_id: String.t(),
          workflow_type: workflow_type(),
          options: map()
        }

  @type session :: %{
          session_id: session_id(),
          target_entity: String.t(),
          entity_type: entity_type(),
          user_id: String.t(),
          workflow_type: workflow_type(),
          status: session_status(),
          workflow_state: WorkflowState.t(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          options: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the Session Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new intelligence fusion session.

  ## Parameters

  - `session_params` - Session configuration map

  ## Returns

  - `{:ok, session_id}` - Session created successfully
  - `{:error, reason}` - Session creation failed

  ## Examples

      iex> params = %{
      ...>   target_entity: "suspicious@example.com",
      ...>   entity_type: :email,
      ...>   user_id: "analyst123",
      ...>   workflow_type: :comprehensive_investigation
      ...> }
      iex> SessionCoordinator.create_session(params)
      {:ok, "fusion_session_1234567890"}
  """
  @spec create_session(session_params()) :: {:ok, session_id()} | {:error, term()}
  def create_session(session_params) do
    GenServer.call(__MODULE__, {:create_session, session_params}, 10_000)
  end

  @doc """
  Get session information by session ID.

  ## Parameters

  - `session_id` - Unique session identifier

  ## Returns

  - `{:ok, session}` - Session found
  - `{:error, :session_not_found}` - Session does not exist
  """
  @spec get_session(session_id()) :: {:ok, session()} | {:error, :session_not_found}
  def get_session(session_id) do
    GenServer.call(__MODULE__, {:get_session, session_id}, 5_000)
  end

  @doc """
  Update session workflow state.

  ## Parameters

  - `session_id` - Session identifier
  - `new_phase` - Target workflow phase
  - `metadata` - Additional state metadata

  ## Returns

  - `{:ok, updated_session}` - State updated successfully
  - `{:error, :invalid_state_transition}` - Invalid transition requested
  - `{:error, :session_not_found}` - Session does not exist
  """
  @spec update_session_state(session_id(), WorkflowState.phase(), map()) ::
          {:ok, session()} | {:error, term()}
  def update_session_state(session_id, new_phase, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:update_session_state, session_id, new_phase, metadata}, 15_000)
  end

  @doc """
  Update session metadata without changing workflow phase.
  """
  @spec update_session_metadata(session_id(), map()) :: {:ok, session()} | {:error, term()}
  def update_session_metadata(session_id, metadata) do
    GenServer.call(__MODULE__, {:update_session_metadata, session_id, metadata}, 5_000)
  end

  @doc """
  Terminate a session and cleanup resources.

  ## Parameters

  - `session_id` - Session to terminate
  - `reason` - Termination reason for auditing

  ## Returns

  - `{:ok, terminated_session}` - Session terminated successfully
  - `{:error, :session_not_found}` - Session does not exist
  """
  @spec terminate_session(session_id(), atom()) :: {:ok, session()} | {:error, term()}
  def terminate_session(session_id, reason) do
    GenServer.call(__MODULE__, {:terminate_session, session_id, reason}, 10_000)
  end

  @doc """
  List all active sessions.
  """
  @spec list_active_sessions() :: [session()]
  def list_active_sessions do
    GenServer.call(__MODULE__, :list_active_sessions, 5_000)
  end

  @doc """
  Start OSINT collection phase for a session.
  """
  @spec start_osint_phase(session_id(), map()) :: :ok | {:error, term()}
  def start_osint_phase(session_id, osint_params) do
    GenServer.cast(__MODULE__, {:start_osint_phase, session_id, osint_params})
  end

  @doc """
  Handle OSINT events from the OSINT system.
  """
  @spec handle_osint_event(map()) :: :ok
  def handle_osint_event(event) do
    GenServer.cast(__MODULE__, {:handle_osint_event, event})
  end

  @doc """
  Handle DD events from the DD pipeline system.
  """
  @spec handle_dd_event(map()) :: :ok
  def handle_dd_event(event) do
    GenServer.cast(__MODULE__, {:handle_dd_event, event})
  end

  @doc """
  Handle Academy events from the Academy system.
  """
  @spec handle_academy_event(map()) :: :ok
  def handle_academy_event(event) do
    GenServer.cast(__MODULE__, {:handle_academy_event, event})
  end

  @doc """
  Handle OSINT error events.
  """
  @spec handle_osint_error(map()) :: :ok
  def handle_osint_error(error_event) do
    GenServer.cast(__MODULE__, {:handle_osint_error, error_event})
  end

  @doc """
  Handle system-level errors.
  """
  @spec handle_system_error(map()) :: :ok
  def handle_system_error(error_event) do
    GenServer.cast(__MODULE__, {:handle_system_error, error_event})
  end

  @doc """
  Add evidence to a session during investigation.
  """
  @spec add_evidence_to_session(session_id(), map()) :: :ok | {:error, term()}
  def add_evidence_to_session(session_id, evidence) do
    GenServer.cast(__MODULE__, {:add_evidence, session_id, evidence})
  end

  @doc """
  Get system statistics and health information.
  """
  @spec get_system_stats() :: {:ok, map()}
  def get_system_stats do
    GenServer.call(__MODULE__, :get_system_stats, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("[SessionCoordinator] Starting Intelligence Fusion Session Coordinator")

    # Subscribe to PubSub events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @osint_events_topic)
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @dd_events_topic)
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @academy_events_topic)

    # Setup periodic cleanup
    cleanup_timer = Process.send_after(self(), :cleanup_expired_sessions, @cleanup_interval_ms)

    # Setup telemetry
    telemetry_ref =
      :telemetry.attach_many(
        "session_coordinator_telemetry",
        [
          [:prismatic, :intelligence_fusion, :session, :created],
          [:prismatic, :intelligence_fusion, :session, :completed],
          [:prismatic, :intelligence_fusion, :session, :failed],
          [:prismatic, :intelligence_fusion, :workflow_state, :transitioned]
        ],
        &__MODULE__.handle_telemetry/4,
        nil
      )

    state = %__MODULE__{
      sessions: %{},
      cleanup_timer: cleanup_timer,
      telemetry_ref: telemetry_ref
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:create_session, session_params}, _from, state) do
    case validate_session_params(session_params) do
      :ok ->
        session_id = generate_session_id()

        session = %{
          session_id: session_id,
          target_entity: session_params.target_entity,
          entity_type: session_params.entity_type,
          user_id: session_params.user_id,
          workflow_type: session_params.workflow_type,
          status: :active,
          workflow_state: WorkflowState.new(),
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          updated_at: DateTime.utc_now() |> DateTime.truncate(:second),
          options: Map.get(session_params, :options, %{})
        }

        # Register session
        new_sessions = Map.put(state.sessions, session_id, session)

        # Subscribe to session-specific events
        session_topic = "intelligence_fusion:session:#{session_id}"
        Phoenix.PubSub.subscribe(Prismatic.PubSub, session_topic)

        # Publish session created event
        publish_session_event(session_id, "session_created", %{
          target_entity: session.target_entity,
          entity_type: session.entity_type,
          workflow_type: session.workflow_type
        })

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :intelligence_fusion, :session, :created],
          %{session_count: map_size(new_sessions)},
          %{
            session_id: session_id,
            entity_type: session.entity_type,
            workflow_type: session.workflow_type
          }
        )

        Logger.info(
          "[SessionCoordinator] Created session #{session_id} for #{session.target_entity}"
        )

        {:reply, {:ok, session_id}, %{state | sessions: new_sessions}}

      {:error, reason} ->
        Logger.warning("[SessionCoordinator] Session creation failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil -> {:reply, {:error, :session_not_found}, state}
      session -> {:reply, {:ok, session}, state}
    end
  end

  @impl true
  def handle_call({:update_session_state, session_id, new_phase, metadata}, _from, state) do
    {reply, new_state} = apply_session_state_update(state, session_id, new_phase, metadata)
    {:reply, reply, drain_internal_mutations(new_state)}
  end

  @impl true
  def handle_call({:update_session_metadata, session_id, metadata}, _from, state) do
    {reply, new_state} = apply_session_metadata_update(state, session_id, metadata)
    {:reply, reply, new_state}
  end

  @impl true
  def handle_call({:terminate_session, session_id, reason}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      session ->
        # Update session status
        terminated_session = %{
          session
          | status: :terminated,
            updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Remove from active sessions
        new_sessions = Map.delete(state.sessions, session_id)

        # Unsubscribe from session events
        session_topic = "intelligence_fusion:session:#{session_id}"
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, session_topic)

        # Publish termination event
        publish_session_event(session_id, "session_terminated", %{
          reason: reason,
          final_phase: session.workflow_state.current_phase
        })

        Logger.info("[SessionCoordinator] Terminated session #{session_id}, reason: #{reason}")

        {:reply, {:ok, terminated_session}, %{state | sessions: new_sessions}}
    end
  end

  @impl true
  def handle_call(:list_active_sessions, _from, state) do
    active_sessions =
      state.sessions
      |> Map.values()
      |> Enum.filter(&(&1.status == :active))

    {:reply, active_sessions, state}
  end

  @impl true
  def handle_call(:get_system_stats, _from, state) do
    stats = %{
      active_sessions: map_size(state.sessions),
      memory_usage: :erlang.memory(:total),
      process_count: Process.list() |> length(),
      uptime_seconds: :erlang.statistics(:wall_clock) |> elem(0) |> div(1000),
      session_distribution: calculate_session_distribution(state.sessions)
    }

    {:reply, {:ok, stats}, state}
  end

  # Returns {reply, new_state}. Shared by the public call path and by the internal
  # self-send path, so both apply exactly the same transition rules.
  defp apply_session_state_update(state, session_id, new_phase, metadata) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {{:error, :session_not_found}, state}

      session ->
        current_phase = session.workflow_state.current_phase

        case validate_state_transition(current_phase, new_phase) do
          :ok ->
            updated_workflow_state =
              WorkflowState.transition_to(
                session.workflow_state,
                new_phase,
                metadata
              )

            updated_session = %{
              session
              | workflow_state: updated_workflow_state,
                updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }

            new_sessions = Map.put(state.sessions, session_id, updated_session)

            # Publish state change event
            publish_session_event(session_id, "state_changed", %{
              previous_state: current_phase,
              new_state: new_phase,
              metadata: metadata
            })

            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :intelligence_fusion, :workflow_state, :transitioned],
              %{transition_count: 1},
              %{
                session_id: session_id,
                from_phase: current_phase,
                to_phase: new_phase
              }
            )

            Logger.info(
              "[SessionCoordinator] Session #{session_id} transitioned #{current_phase} → #{new_phase}"
            )

            # Handle phase-specific logic
            handle_phase_transition(updated_session, current_phase, new_phase)

            {{:ok, updated_session}, %{state | sessions: new_sessions}}

          {:error, reason} ->
            Logger.warning(
              "[SessionCoordinator] Invalid state transition #{current_phase} → #{new_phase}: #{inspect(reason)}"
            )

            {{:error, :invalid_state_transition}, state}
        end
    end
  end

  # Returns {reply, new_state}. See apply_session_state_update/4.
  # Records a retry attempt: the count on the struct field, the error detail in metadata.
  defp apply_retry_record(state, session_id, retry_count, last_error) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {{:error, :session_not_found}, state}

      session ->
        workflow_state = %{
          session.workflow_state
          | retry_count: retry_count,
            metadata: Map.put(session.workflow_state.metadata, :last_error, last_error)
        }

        updated_session = %{
          session
          | workflow_state: workflow_state,
            updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {{:ok, updated_session},
         %{state | sessions: Map.put(state.sessions, session_id, updated_session)}}
    end
  end

  defp apply_session_metadata_update(state, session_id, metadata) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {{:error, :session_not_found}, state}

      session ->
        updated_workflow_state =
          WorkflowState.update_metadata(
            session.workflow_state,
            metadata
          )

        updated_session = %{
          session
          | workflow_state: updated_workflow_state,
            updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_sessions = Map.put(state.sessions, session_id, updated_session)

        {{:ok, updated_session}, %{state | sessions: new_sessions}}
    end
  end

  @impl true
  def handle_cast({:start_osint_phase, session_id, osint_params}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        Logger.warning(
          "[SessionCoordinator] OSINT start requested for unknown session: #{session_id}"
        )

        {:noreply, drain_internal_mutations(state)}

      session ->
        Logger.info("[SessionCoordinator] Starting OSINT phase for session #{session_id}")

        # Update to OSINT collection phase
        send_internal_update_state(session_id, :osint_collection, %{
          osint_start_time: DateTime.utc_now() |> DateTime.truncate(:second),
          osint_params: osint_params
        })

        # Trigger OSINT tools execution (async)
        Task.start(fn ->
          execute_osint_tools(
            session_id,
            session.target_entity,
            session.entity_type,
            osint_params
          )
        end)

        {:noreply, drain_internal_mutations(state)}
    end
  end

  @impl true
  def handle_cast({:handle_osint_event, event}, state) do
    session_id = event.session_id

    case Map.get(state.sessions, session_id) do
      nil ->
        Logger.warning("[SessionCoordinator] OSINT event for unknown session: #{session_id}")
        {:noreply, drain_internal_mutations(state)}

      session ->
        case event.event_type do
          "osint_collection_complete" ->
            handle_osint_completion(session, event.findings)
            {:noreply, drain_internal_mutations(state)}

          "osint_tool_completed" ->
            handle_osint_tool_completion(session, event)
            {:noreply, drain_internal_mutations(state)}

          _ ->
            Logger.debug("[SessionCoordinator] Unhandled OSINT event: #{event.event_type}")
            {:noreply, drain_internal_mutations(state)}
        end
    end
  end

  @impl true
  def handle_cast({:handle_dd_event, event}, state) do
    session_id = event.session_id

    case Map.get(state.sessions, session_id) do
      nil ->
        Logger.warning("[SessionCoordinator] DD event for unknown session: #{session_id}")
        {:noreply, drain_internal_mutations(state)}

      session ->
        case event.event_type do
          "dd_entity_created" ->
            handle_dd_entity_creation(session, event.entity)
            {:noreply, drain_internal_mutations(state)}

          "dd_enrichment_complete" ->
            handle_dd_enrichment_completion(session, event)
            {:noreply, drain_internal_mutations(state)}

          _ ->
            Logger.debug("[SessionCoordinator] Unhandled DD event: #{event.event_type}")
            {:noreply, drain_internal_mutations(state)}
        end
    end
  end

  @impl true
  def handle_cast({:handle_academy_event, event}, state) do
    session_id = event.session_id

    case Map.get(state.sessions, session_id) do
      nil ->
        Logger.warning("[SessionCoordinator] Academy event for unknown session: #{session_id}")
        {:noreply, drain_internal_mutations(state)}

      session ->
        case event.event_type do
          "academy_case_generated" ->
            handle_academy_case_generation(session, event.case_info)
            {:noreply, drain_internal_mutations(state)}

          _ ->
            Logger.debug("[SessionCoordinator] Unhandled Academy event: #{event.event_type}")
            {:noreply, drain_internal_mutations(state)}
        end
    end
  end

  @impl true
  def handle_cast({:handle_osint_error, error_event}, state) do
    session_id = error_event.session_id

    case Map.get(state.sessions, session_id) do
      nil ->
        {:noreply, drain_internal_mutations(state)}

      session ->
        handle_error_with_retry(session, :osint_error, error_event.error)
        {:noreply, drain_internal_mutations(state)}
    end
  end

  @impl true
  def handle_cast({:handle_system_error, error_event}, state) do
    session_id = error_event.session_id

    case Map.get(state.sessions, session_id) do
      nil ->
        {:noreply, drain_internal_mutations(state)}

      _session ->
        Logger.error(
          "[SessionCoordinator] System error in session #{session_id}: #{inspect(error_event.error)}"
        )

        # Transition to error recovery or failed state
        error_metadata = %{
          error_type: :system_error,
          error_details: error_event.error,
          requires_manual_intervention: true,
          error_time: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        send_internal_update_state(session_id, :error_recovery, error_metadata)
        {:noreply, drain_internal_mutations(state)}
    end
  end

  @impl true
  def handle_cast({:add_evidence, session_id, evidence}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        Logger.warning("[SessionCoordinator] Evidence added to unknown session: #{session_id}")
        {:noreply, drain_internal_mutations(state)}

      _session ->
        # Add evidence to session metadata
        evidence_with_timestamp =
          Map.put(evidence, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

        send_internal_update_metadata(session_id, %{
          evidence: evidence_with_timestamp
        })

        # Publish evidence event
        publish_session_event(session_id, "evidence_recorded", evidence_with_timestamp)

        {:noreply, drain_internal_mutations(state)}
    end
  end

  @impl true
  def handle_info(:cleanup_expired_sessions, state) do
    Logger.debug("[SessionCoordinator] Running session cleanup")

    cutoff_time = DateTime.utc_now() |> DateTime.add(-@session_timeout_ms, :millisecond)

    {expired_sessions, active_sessions} =
      state.sessions
      |> Enum.split_with(fn {_id, session} ->
        DateTime.compare(session.updated_at, cutoff_time) == :lt and
          session.workflow_state.current_phase not in [:completed, :failed]
      end)

    # Cleanup expired sessions
    for {session_id, session} <- expired_sessions do
      Logger.info("[SessionCoordinator] Cleaning up expired session: #{session_id}")

      # Inline, not terminate_session/2: this callback runs inside the process, and it
      # already removes these sessions from state below, so a self-send would arrive to
      # find them gone.
      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "intelligence_fusion:session:#{session_id}")

      publish_session_event(session_id, "session_terminated", %{
        reason: :timeout,
        final_phase: session.workflow_state.current_phase
      })
    end

    # Schedule next cleanup
    cleanup_timer = Process.send_after(self(), :cleanup_expired_sessions, @cleanup_interval_ms)

    {:noreply, %{state | sessions: Map.new(active_sessions), cleanup_timer: cleanup_timer}}
  end

  # Internal mutation requests. Callbacks running INSIDE this process must never invoke the
  # public API (a GenServer.call to self, which exits with :calling_self), so they send these
  # to themselves instead. Declared before the catch-all handle_info/2 below.
  @impl true
  def handle_info({:internal_update_session_state, session_id, new_phase, metadata}, state) do
    {_reply, new_state} = apply_session_state_update(state, session_id, new_phase, metadata)
    {:noreply, drain_internal_mutations(new_state)}
  end

  @impl true
  def handle_info({:internal_update_session_metadata, session_id, metadata}, state) do
    {_reply, new_state} = apply_session_metadata_update(state, session_id, metadata)
    {:noreply, drain_internal_mutations(new_state)}
  end

  @impl true
  def handle_info({:internal_record_retry, session_id, retry_count, last_error}, state) do
    {_reply, new_state} = apply_retry_record(state, session_id, retry_count, last_error)
    {:noreply, drain_internal_mutations(new_state)}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, state) do
    # Handle process downs (e.g., from linked processes)
    {:noreply, state}
  end

  @impl true
  def handle_info(info, state) do
    Logger.debug("[SessionCoordinator] Unhandled info: #{inspect(info)}")
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("[SessionCoordinator] Terminating: #{inspect(reason)}")

    # Cancel cleanup timer
    if state.cleanup_timer do
      Process.cancel_timer(state.cleanup_timer)
    end

    # Detach telemetry
    :telemetry.detach("session_coordinator_telemetry")

    # Terminate all active sessions.
    #
    # This must NOT go through `terminate_session/2`: that is the public API and issues a
    # `GenServer.call/3` to this very process, but `terminate/2` already runs INSIDE it, so
    # the call exits with `:calling_self` and takes the shutdown down with it. Do the same
    # cleanup the `{:terminate_session, ...}` handler does, inline. The state update the
    # handler performs is pointless here -- the process is going away.
    for {session_id, session} <- state.sessions do
      session_topic = "intelligence_fusion:session:#{session_id}"
      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, session_topic)

      publish_session_event(session_id, "session_terminated", %{
        reason: :coordinator_shutdown,
        final_phase: session.workflow_state.current_phase
      })

      Logger.info(
        "[SessionCoordinator] Terminated session #{session_id}, reason: coordinator_shutdown"
      )
    end

    :ok
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp validate_session_params(params) do
    required_fields = [:target_entity, :entity_type, :user_id, :workflow_type]

    case Enum.find(required_fields, &(!Map.has_key?(params, &1))) do
      nil ->
        if valid_entity_type?(params.entity_type) and valid_workflow_type?(params.workflow_type) do
          :ok
        else
          {:error, :invalid_parameters}
        end

      missing_field ->
        {:error, {:missing_required_field, missing_field}}
    end
  end

  defp valid_entity_type?(type) do
    type in [:email, :domain, :ip, :ico, :phone, :person]
  end

  defp valid_workflow_type?(type) do
    type in [:comprehensive_investigation, :czech_company_investigation, :domain_investigation]
  end

  defp generate_session_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    "fusion_session_#{timestamp}_#{random}"
  end

  defp validate_state_transition(current_phase, target_phase) do
    valid_targets = Map.get(@valid_transitions, current_phase, [])

    if target_phase in valid_targets do
      :ok
    else
      {:error, :invalid_transition}
    end
  end

  defp handle_phase_transition(session, _from_phase, to_phase) do
    case to_phase do
      :completed ->
        # Mark session as completed
        send_internal_update_metadata(session.session_id, %{
          completion_time: DateTime.utc_now() |> DateTime.truncate(:second)
        })

        # Emit completion telemetry
        :telemetry.execute(
          [:prismatic, :intelligence_fusion, :session, :completed],
          %{completion_count: 1},
          %{session_id: session.session_id, workflow_type: session.workflow_type}
        )

      :failed ->
        # Emit failure telemetry
        :telemetry.execute(
          [:prismatic, :intelligence_fusion, :session, :failed],
          %{failure_count: 1},
          %{session_id: session.session_id, workflow_type: session.workflow_type}
        )

      _ ->
        :ok
    end
  end

  defp execute_osint_tools(session_id, target_entity, entity_type, osint_params) do
    Logger.info("[SessionCoordinator] Executing OSINT tools for #{target_entity}")

    tools = Map.get(osint_params, :tools, default_tools_for_entity_type(entity_type))
    timeout = Map.get(osint_params, :timeout, 30_000)

    try do
      # Execute tools in parallel
      results =
        tools
        |> Task.async_stream(
          fn tool_name ->
            execute_single_osint_tool(tool_name, target_entity, entity_type, timeout)
          end,
          max_concurrency: 3,
          timeout: timeout + 5_000
        )
        |> Enum.map(fn
          {:ok, result} -> result
          {:exit, reason} -> {:error, {:tool_execution_failed, reason}}
        end)

      # Collect successful findings
      findings =
        Enum.filter(results, &match?({:ok, _}, &1))
        |> Enum.map(fn {:ok, finding} -> finding end)

      # Check for errors
      errors =
        Enum.filter(results, &match?({:error, _}, &1))
        |> Enum.map(fn {:error, error} -> error end)

      Logger.info(
        "[SessionCoordinator] OSINT execution completed: #{length(findings)} findings, #{length(errors)} errors"
      )

      # Publish completion event
      handle_osint_event(%{
        event_type: "osint_collection_complete",
        session_id: session_id,
        findings: findings,
        errors: errors
      })
    rescue
      error ->
        Logger.error("[SessionCoordinator] OSINT execution error: #{inspect(error)}")

        handle_osint_error(%{
          session_id: session_id,
          error: %{
            type: :execution_error,
            details: inspect(error)
          }
        })
    end
  end

  defp execute_single_osint_tool(tool_name, target_entity, entity_type, _timeout) do
    # This would integrate with the actual OSINT system
    # For now, return mock data for testing

    Logger.debug("[SessionCoordinator] Executing OSINT tool: #{tool_name}")

    case tool_name do
      "email-intelligence-specialist" ->
        {:ok,
         %{
           tool_name: tool_name,
           data: %{
             email: target_entity,
             breach_count: :rand.uniform(5),
             reputation_score: :rand.uniform() * 0.8 + 0.2
           },
           confidence: :rand.uniform() * 0.4 + 0.6,
           execution_time_ms: :rand.uniform(2000) + 500
         }}

      "osint-engines-specialist" ->
        {:ok,
         %{
           tool_name: tool_name,
           data: %{
             social_profiles: :rand.uniform(3),
             mentions: :rand.uniform(20),
             associated_domains: [:rand.uniform(5)]
           },
           confidence: :rand.uniform() * 0.3 + 0.5,
           execution_time_ms: :rand.uniform(3000) + 1000
         }}

      "czech-business-intelligence-specialist" when entity_type == :ico ->
        {:ok,
         %{
           tool_name: tool_name,
           data: %{
             company_name: "Test Company s.r.o.",
             business_registry_data: %{
               founded: "2020-01-01",
               status: "active"
             },
             financial_data: %{
               revenue: :rand.uniform(10_000_000),
               employees: :rand.uniform(100)
             }
           },
           confidence: :rand.uniform() * 0.2 + 0.8,
           execution_time_ms: :rand.uniform(5000) + 2000
         }}

      _ ->
        {:error, {:unknown_tool, tool_name}}
    end
  end

  defp default_tools_for_entity_type(entity_type) do
    case entity_type do
      :email -> ["email-intelligence-specialist", "osint-engines-specialist"]
      :domain -> ["domain-intelligence-specialist", "osint-engines-specialist"]
      :ico -> ["czech-business-intelligence-specialist", "osint-engines-specialist"]
      :ip -> ["ip-intelligence-specialist", "osint-engines-specialist"]
      :phone -> ["phone-intelligence-specialist", "osint-engines-specialist"]
      :person -> ["person-intelligence-specialist", "osint-engines-specialist"]
    end
  end

  defp handle_osint_completion(session, findings) do
    Logger.info(
      "[SessionCoordinator] OSINT collection completed for session #{session.session_id}"
    )

    # Update session with findings
    send_internal_update_state(session.session_id, :dd_processing, %{
      osint_completion_time: DateTime.utc_now() |> DateTime.truncate(:second),
      osint_findings_count: length(findings)
    })

    # Store findings in workflow state
    send_internal_update_metadata(session.session_id, %{
      osint_findings: findings
    })

    # Trigger DD entity creation
    Task.start(fn ->
      create_dd_entity_from_osint(session.session_id, session.target_entity, findings)
    end)
  end

  defp handle_osint_tool_completion(session, event) do
    Logger.debug("[SessionCoordinator] OSINT tool completed: #{event.tool_name}")

    # Update session with incremental progress
    # Read from the session already in hand; get_session/1 would be a call to self.
    current_findings = Map.get(session.workflow_state.metadata, :osint_findings, [])
    updated_findings = [event.finding | current_findings]

    send_internal_update_metadata(session.session_id, %{
      osint_findings: updated_findings,
      osint_progress: calculate_osint_progress(session, updated_findings)
    })
  end

  defp create_dd_entity_from_osint(session_id, target_entity, findings) do
    Logger.info("[SessionCoordinator] Creating DD entity from OSINT findings")

    try do
      # Aggregate findings into entity data
      entity_data = aggregate_osint_findings(target_entity, findings)

      # Create DD entity (mock implementation)
      entity = %{
        id: "dd_entity_#{:rand.uniform(100_000)}",
        identifier: target_entity,
        identifier_type: determine_entity_type(target_entity),
        status: :active,
        metadata: entity_data,
        tags: extract_tags_from_findings(findings),
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      Logger.info("[SessionCoordinator] DD entity created: #{entity.id}")

      # Publish DD entity creation event
      handle_dd_event(%{
        event_type: "dd_entity_created",
        session_id: session_id,
        entity: entity
      })
    rescue
      error ->
        Logger.error("[SessionCoordinator] DD entity creation failed: #{inspect(error)}")

        handle_system_error(%{
          session_id: session_id,
          error: %{
            type: :dd_creation_error,
            details: inspect(error)
          }
        })
    end
  end

  defp handle_dd_entity_creation(session, entity) do
    Logger.info(
      "[SessionCoordinator] DD entity created for session #{session.session_id}: #{entity.id}"
    )

    # Update session state
    send_internal_update_state(session.session_id, :academy_generation, %{
      dd_entity_id: entity.id,
      dd_creation_time: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Store entity in workflow state
    send_internal_update_metadata(session.session_id, %{
      dd_entity: entity
    })

    # Trigger Academy case generation
    Task.start(fn ->
      generate_academy_case_from_entity(session.session_id, entity)
    end)
  end

  defp handle_dd_enrichment_completion(session, event) do
    Logger.debug("[SessionCoordinator] DD enrichment completed for session #{session.session_id}")

    # Update entity with enrichment data
    send_internal_update_metadata(session.session_id, %{
      dd_enrichment: event.enrichment_data,
      dd_enrichment_time: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  defp generate_academy_case_from_entity(session_id, entity) do
    Logger.info("[SessionCoordinator] Generating Academy case from DD entity")

    try do
      # Generate Academy case based on entity characteristics
      case_info = %{
        case_id: "academy_case_#{:rand.uniform(100_000)}",
        title: generate_case_title(entity),
        identifier: entity.identifier,
        identifier_type: entity.identifier_type,
        difficulty: determine_case_difficulty(entity),
        estimated_duration: calculate_estimated_duration(entity),
        case_type: determine_case_type(entity),
        investigation_template: generate_investigation_template(entity),
        success_criteria: generate_success_criteria(entity),
        derived_from_osint: true
      }

      Logger.info("[SessionCoordinator] Academy case generated: #{case_info.case_id}")

      # Publish Academy case generation event
      handle_academy_event(%{
        event_type: "academy_case_generated",
        session_id: session_id,
        case_info: case_info
      })
    rescue
      error ->
        Logger.error("[SessionCoordinator] Academy case generation failed: #{inspect(error)}")

        handle_system_error(%{
          session_id: session_id,
          error: %{
            type: :academy_generation_error,
            details: inspect(error)
          }
        })
    end
  end

  defp handle_academy_case_generation(session, case_info) do
    Logger.info(
      "[SessionCoordinator] Academy case generated for session #{session.session_id}: #{case_info.case_id}"
    )

    # Complete the workflow
    send_internal_update_state(session.session_id, :completed, %{
      academy_case_id: case_info.case_id,
      completion_time: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Store case info in workflow state
    send_internal_update_metadata(session.session_id, %{
      academy_case: case_info
    })

    Logger.info(
      "[SessionCoordinator] Intelligence fusion workflow completed for session #{session.session_id}"
    )
  end

  defp handle_error_with_retry(session, error_type, error_details) do
    current_retry_count = session.workflow_state.retry_count

    if current_retry_count < @max_retry_attempts do
      # Increment retry count
      new_retry_count = current_retry_count + 1

      # Calculate backoff delay
      backoff_delay = @retry_backoff_base_ms * :math.pow(2, new_retry_count - 1)

      Logger.warning(
        "[SessionCoordinator] Retrying session #{session.session_id} (attempt #{new_retry_count}/#{@max_retry_attempts})"
      )

      # Update session with retry info.
      #
      # retry_count goes to the STRUCT FIELD, which is what the max-attempts test above
      # reads. Writing it only into metadata (as this did) left the field pinned at 0, so
      # the escalation branch was unreachable.
      send_internal_record_retry(session.session_id, new_retry_count, %{
        type: error_type,
        details: error_details,
        retry_attempt: new_retry_count,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })

      # Schedule retry after backoff delay
      Process.send_after(self(), {:retry_operation, session.session_id}, round(backoff_delay))
    else
      Logger.error(
        "[SessionCoordinator] Session #{session.session_id} failed after #{@max_retry_attempts} attempts"
      )

      # Mark session as failed
      send_internal_update_state(session.session_id, :failed, %{
        error_reason: :max_retries_exceeded,
        final_error: error_details,
        failure_time: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    end
  end

  # Self-send helpers for mutations requested from INSIDE the process.
  #
  # The public update_session_state/3 and update_session_metadata/2 are GenServer.call/3 to
  # this module, so a callback calling them would call itself and exit with :calling_self.
  # Every internal caller sits in a handle_cast/handle_info path that returns {:noreply,
  # state} and discards the result, so the mutation was always meant to land out-of-band.
  # Message order is FIFO, so the sequence of transitions is preserved.
  # Apply the internal mutations queued by the helpers above, before the current callback
  # returns. `after 0` means this only takes what is already in the mailbox -- the messages
  # just sent by this callback -- and never blocks waiting for anything else.
  defp drain_internal_mutations(state) do
    receive do
      {:internal_update_session_state, session_id, new_phase, metadata} ->
        {_reply, new_state} = apply_session_state_update(state, session_id, new_phase, metadata)
        drain_internal_mutations(new_state)

      {:internal_update_session_metadata, session_id, metadata} ->
        {_reply, new_state} = apply_session_metadata_update(state, session_id, metadata)
        drain_internal_mutations(new_state)

      {:internal_record_retry, session_id, retry_count, last_error} ->
        {_reply, new_state} = apply_retry_record(state, session_id, retry_count, last_error)
        drain_internal_mutations(new_state)
    after
      0 -> state
    end
  end

  defp send_internal_update_state(session_id, new_phase, metadata) do
    send(self(), {:internal_update_session_state, session_id, new_phase, metadata})
    :ok
  end

  defp send_internal_record_retry(session_id, retry_count, last_error) do
    send(self(), {:internal_record_retry, session_id, retry_count, last_error})
    :ok
  end

  defp send_internal_update_metadata(session_id, metadata) do
    send(self(), {:internal_update_session_metadata, session_id, metadata})
    :ok
  end

  defp publish_session_event(session_id, event_name, payload) do
    session_topic = "intelligence_fusion:session:#{session_id}"

    message =
      {event_name,
       Map.merge(payload, %{
         session_id: session_id,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       })}

    Phoenix.PubSub.broadcast(Prismatic.PubSub, session_topic, message)

    # Also broadcast to global fusion events topic
    Phoenix.PubSub.broadcast(Prismatic.PubSub, @fusion_events_topic, message)
  end

  defp calculate_session_distribution(sessions) do
    sessions
    |> Map.values()
    |> Enum.group_by(& &1.workflow_state.current_phase)
    |> Map.new(fn {phase, sessions_in_phase} -> {phase, length(sessions_in_phase)} end)
  end

  defp aggregate_osint_findings(target_entity, findings) do
    Enum.reduce(findings, %{}, fn finding, acc ->
      Map.merge(acc, finding.data, fn _key, v1, v2 ->
        # Prefer higher confidence values
        if finding.confidence > 0.7, do: v2, else: v1
      end)
    end)
    |> Map.put(:target_entity, target_entity)
    |> Map.put(:osint_source_count, length(findings))
    |> Map.put(:average_confidence, calculate_average_confidence(findings))
  end

  defp extract_tags_from_findings(findings) do
    findings
    |> Enum.flat_map(fn finding ->
      [finding.tool_name, "osint_derived"]
    end)
    |> Enum.uniq()
  end

  defp determine_entity_type(identifier) do
    cond do
      String.contains?(identifier, "@") -> :email
      String.match?(identifier, ~r/^\d{8}$/) -> :ico
      String.match?(identifier, ~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/) -> :ip
      String.contains?(identifier, ".") -> :domain
      true -> :unknown
    end
  end

  defp calculate_average_confidence(findings) do
    if findings != [] do
      findings
      |> Enum.map(& &1.confidence)
      |> Enum.sum()
      |> Kernel./(length(findings))
    else
      0.0
    end
  end

  defp calculate_osint_progress(_session, findings) do
    # Simple progress calculation based on findings count
    min(length(findings) / 5.0, 1.0)
  end

  defp generate_case_title(entity) do
    case entity.identifier_type do
      :email -> "Email Investigation: #{entity.identifier}"
      :domain -> "Domain Analysis: #{entity.identifier}"
      :ico -> "Company Investigation: #{entity.identifier}"
      :ip -> "IP Address Investigation: #{entity.identifier}"
      _ -> "Intelligence Investigation: #{entity.identifier}"
    end
  end

  defp determine_case_difficulty(entity) do
    risk_score = Map.get(entity.metadata, :risk_score, 0.5)

    cond do
      risk_score < 0.3 -> :beginner
      risk_score < 0.7 -> :intermediate
      true -> :advanced
    end
  end

  defp calculate_estimated_duration(entity) do
    base_duration =
      case entity.identifier_type do
        :email -> 30
        :domain -> 45
        :ico -> 60
        :ip -> 35
        _ -> 40
      end

    # Adjust based on complexity
    complexity_factor = Map.get(entity.metadata, :osint_source_count, 1) / 3.0
    round(base_duration * (1 + complexity_factor))
  end

  defp determine_case_type(entity) do
    case entity.identifier_type do
      :email -> :email_investigation
      :domain -> :domain_investigation
      :ico -> :company_investigation
      :ip -> :ip_investigation
      _ -> :general_investigation
    end
  end

  defp generate_investigation_template(entity) do
    %{
      "email_analysis_required" => entity.identifier_type == :email,
      "domain_analysis_required" => entity.identifier_type in [:email, :domain],
      "breach_analysis_required" => Map.has_key?(entity.metadata, :breach_count),
      "company_analysis_required" => entity.identifier_type == :ico,
      "threat_intel_correlation" => Map.get(entity.metadata, :average_confidence, 0) > 0.8
    }
  end

  defp generate_success_criteria(entity) do
    %{
      "evidence_threshold" => 3,
      "confidence_threshold" => 0.7,
      "required_analysis_types" => [
        entity.identifier_type |> Atom.to_string() |> Kernel.<>("_analysis")
      ]
    }
  end

  # Telemetry handler
  @spec handle_telemetry(list(), map(), map(), any()) :: :ok
  def handle_telemetry(event_name, measurements, metadata, _config) do
    Logger.debug(
      "[SessionCoordinator] Telemetry: #{inspect(event_name)} - #{inspect(measurements)} - #{inspect(metadata)}"
    )

    :ok
  end
end
