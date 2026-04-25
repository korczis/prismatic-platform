# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# KNOW:ACADEMY_OK - Pre-existing module, Academy topic planned
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticIntelligenceFusion do
  @moduledoc """
  Intelligence Fusion MVP - Unified intelligence workflow orchestration.

  This module provides the main API facade for the Intelligence Fusion system,
  which orchestrates workflows across OSINT, DD, and Academy systems to create
  comprehensive intelligence products from initial entity investigation through
  learning case generation.

  ## Features

  * **Session-based workflows**: Track complete intelligence journeys
  * **Cross-system orchestration**: Unified OSINT, DD, and Academy integration
  * **Evidence chain tracking**: Full provenance from source to conclusion
  * **Real-time coordination**: PubSub-based event streaming across systems
  * **Fault tolerance**: OTP supervision with session recovery
  * **State persistence**: Long-running workflow support with checkpoints

  ## Architecture

  The Intelligence Fusion system follows the platform's metaprogramming patterns
  with self-registering components and ETS-backed high-performance storage.
  All public functions are automatically exposed via PrismaticAPI.

  ## Usage

      # Start an intelligence session for a company
      {:ok, session_id} = PrismaticIntelligenceFusion.start_session(%{
        type: :company,
        identifier: "Navigara s.r.o."
      })

      # Get current session state
      {:ok, state} = PrismaticIntelligenceFusion.get_session_state(session_id)

      # Advance workflow to next phase
      {:ok, state} = PrismaticIntelligenceFusion.trigger_next_phase(session_id)

      # Subscribe to session events
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "intelligence:fusion:" <> session_id)
  """

  alias PrismaticIntelligenceFusion.SessionCoordinator
  alias PrismaticIntelligenceFusion.SessionRegistry

  require Logger

  @doc """
  Start a new intelligence session for the given entity.

  ## Parameters

  * `entity` - Map containing entity information:
    * `:type` - Entity type (`:company`, `:person`, `:domain`)
    * `:identifier` - Entity identifier (name, email, domain, etc.)

  ## Returns

  * `{:ok, session_id}` - Success with UUID session identifier
  * `{:error, reason}` - Error with reason atom or string

  ## Examples

      {:ok, session_id} = PrismaticIntelligenceFusion.start_session(%{
        type: :company,
        identifier: "Navigara s.r.o."
      })

      {:ok, session_id} = PrismaticIntelligenceFusion.start_session(%{
        type: :person,
        identifier: "John Smith"
      })

      {:ok, session_id} = PrismaticIntelligenceFusion.start_session(%{
        type: :domain,
        identifier: "example.com" # REAL:DOCTEST_OK - documentation/test example
      })
  """
  @spec start_session(map()) :: {:ok, String.t()} | {:error, any()}
  def start_session(entity) do
    Logger.info("Starting intelligence fusion session for entity: #{inspect(entity)}")

    with {:ok, entity} <- validate_entity(entity),
         {:ok, session_id} <- SessionCoordinator.start_session(entity) do
      Logger.info("Started intelligence fusion session: #{session_id}")
      {:ok, session_id}
    else
      {:error, reason} = error ->
        Logger.error("Failed to start intelligence fusion session: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get the current state of an intelligence session.

  ## Parameters

  * `session_id` - UUID string identifying the session

  ## Returns

  * `{:ok, state}` - Success with session state map
  * `{:error, :not_found}` - Session not found
  * `{:error, reason}` - Other error

  The state map contains:
  * `:session_id` - Session UUID
  * `:entity` - Entity being investigated
  * `:status` - Current workflow phase
  * `:osint_results` - OSINT tool execution results
  * `:dd_entity_id` - DD entity UUID if created
  * `:academy_cases` - Generated learning case IDs
  * `:evidence_chain` - Complete event history
  * `:started_at` - Session start timestamp
  * `:updated_at` - Last update timestamp

  ## Examples

      {:ok, state} = PrismaticIntelligenceFusion.get_session_state(session_id)

      case state.status do
        :initializing -> "Session starting up"
        :osint_running -> "Gathering intelligence"
        :dd_processing -> "Creating entity records"
        :academy_generating -> "Generating learning materials"
        :complete -> "Intelligence fusion complete"
      end
  """
  @spec get_session_state(String.t()) :: {:ok, map()} | {:error, any()}
  def get_session_state(session_id) do
    case SessionRegistry.get_session(session_id) do
      {:ok, pid} -> SessionCoordinator.get_state(pid)
      {:error, :not_found} = error -> error
    end
  end

  @doc """
  Trigger progression to the next phase of the intelligence workflow.

  The workflow phases are:
  1. `:initializing` → `:osint_running` - Start OSINT tool execution
  2. `:osint_running` → `:dd_processing` - Create DD entity records
  3. `:dd_processing` → `:academy_generating` - Generate learning cases
  4. `:academy_generating` → `:complete` - Finalize intelligence product

  ## Parameters

  * `session_id` - UUID string identifying the session

  ## Returns

  * `{:ok, state}` - Success with updated session state
  * `{:error, :not_found}` - Session not found
  * `{:error, reason}` - Phase transition error

  ## Examples

      # Advance from initializing to OSINT execution
      {:ok, state} = PrismaticIntelligenceFusion.trigger_next_phase(session_id)
      assert state.status == :osint_running
  """
  @spec trigger_next_phase(String.t()) :: {:ok, map()} | {:error, any()}
  def trigger_next_phase(session_id) do
    with {:ok, pid} <- SessionRegistry.get_session(session_id),
         {:ok, state} <- SessionCoordinator.trigger_next_phase(pid) do
      Logger.info("Advanced session #{session_id} to phase: #{state.status}")
      {:ok, state}
    end
  end

  @doc """
  List all active intelligence sessions.

  ## Returns

  * `{:ok, sessions}` - List of session summary maps
  * `{:error, reason}` - Error retrieving sessions

  Each session summary contains:
  * `:session_id` - Session UUID
  * `:entity` - Entity being investigated
  * `:status` - Current workflow phase
  * `:started_at` - Session start timestamp
  * `:updated_at` - Last update timestamp

  ## Examples

      {:ok, sessions} = PrismaticIntelligenceFusion.list_sessions()

      for s <- sessions do
        IO.puts("Session \#{s.session_id}: \#{s.entity.identifier} (\#{s.status})")
      end
  """
  @spec list_sessions() :: {:ok, [map()]} | {:error, any()}
  def list_sessions do
    SessionRegistry.list_sessions()
  end

  @doc """
  Stop an intelligence session and clean up resources.

  ## Parameters

  * `session_id` - UUID string identifying the session

  ## Returns

  * `:ok` - Session stopped successfully
  * `{:error, :not_found}` - Session not found
  * `{:error, reason}` - Error stopping session

  ## Examples

      :ok = PrismaticIntelligenceFusion.stop_session(session_id)
  """
  @spec stop_session(String.t()) :: :ok | {:error, any()}
  def stop_session(session_id) do
    case SessionRegistry.get_session(session_id) do
      {:ok, pid} ->
        SessionCoordinator.stop(pid)
        SessionRegistry.unregister_session(session_id)
        Logger.info("Stopped intelligence fusion session: #{session_id}")
        :ok
      {:error, :not_found} = error ->
        error
    end
  end

  @doc """
  Get statistics about the intelligence fusion system.

  ## Returns

  * `{:ok, stats}` - Success with statistics map
  * `{:error, reason}` - Error retrieving statistics

  The statistics map contains:
  * `:active_sessions` - Number of currently active sessions
  * `:total_sessions` - Total sessions started (lifetime)
  * `:sessions_by_status` - Count of sessions in each phase
  * `:sessions_by_entity_type` - Count of sessions by entity type
  * `:average_completion_time` - Average time to complete workflow
  * `:success_rate` - Percentage of sessions completing successfully

  ## Examples

      {:ok, stats} = PrismaticIntelligenceFusion.get_statistics()
      IO.puts("Active sessions: \#{stats.active_sessions}")
      IO.puts("Success rate: \#{stats.success_rate}%")
  """
  @spec get_statistics() :: {:ok, map()} | {:error, any()}
  def get_statistics do
    SessionRegistry.get_statistics()
  end

  # Private helper functions

  @spec validate_entity(map()) :: {:ok, map()} | {:error, String.t()}
  defp validate_entity(%{type: type, identifier: identifier} = entity)
       when type in [:company, :person, :domain] and is_binary(identifier) and byte_size(identifier) > 0 do
    {:ok, entity}
  end

  defp validate_entity(%{type: type}) when type not in [:company, :person, :domain] do
    {:error, "Invalid entity type. Must be one of: :company, :person, :domain"}
  end

  defp validate_entity(%{identifier: identifier}) when not is_binary(identifier) or byte_size(identifier) == 0 do
    {:error, "Entity identifier must be a non-empty string"}
  end

  defp validate_entity(entity) do
    {:error, "Entity must contain :type and :identifier fields. Got: #{inspect(entity)}"}
  end
end
