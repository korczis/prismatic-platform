defmodule PrismaticIntelligenceFusion.SessionCoordinator do
  @moduledoc """
  GenServer-based session coordinator for intelligence fusion workflows.

  This module orchestrates complete intelligence workflows across OSINT, DD,
  and Academy systems, managing state transitions, cross-system integration,
  and event coordination through PubSub.

  ## Workflow Phases

  1. `:initializing` - Session setup and entity validation
  2. `:osint_running` - Execute relevant OSINT tools for entity type
  3. `:dd_processing` - Create/update DD entity records from OSINT findings
  4. `:academy_generating` - Generate learning cases from intelligence workflow
  5. `:complete` - Intelligence fusion finished, all systems integrated

  ## State Structure

  The session state is structured as:

      %{
        session_id: "uuid-string",
        entity: %{type: :company | :person | :domain, identifier: "string"},
        status: :initializing | :osint_running | :dd_processing | :academy_generating | :complete,
        osint_results: %{"tool_slug" => result_map},
        dd_entity_id: "uuid-string" | nil,
        academy_cases: ["case_id_1", "case_id_2"],
        evidence_chain: [event_map],
        started_at: %DateTime{},
        updated_at: %DateTime{},
        metadata: %{}
      }

  ## PubSub Integration

  The coordinator publishes events to `"intelligence:fusion:<session_id>"`:
  * `{:phase_started, session_id, phase, metadata}`
  * `{:phase_completed, session_id, phase, result}`
  * `{:phase_failed, session_id, phase, error}`
  * `{:session_completed, session_id, final_state}`

  ## Cross-System Integration

  The coordinator integrates with:
  * **OSINT System** - Tool execution via PrismaticOSINT facade
  * **DD System** - Entity creation via PrismaticDd facade
  * **Academy System** - Case generation via PrismaticAcademy facade
  """

  use GenServer

  alias PrismaticIntelligenceFusion.{SessionRegistry, PubSubBridge}

  require Logger

  @timeout 30_000
  @session_timeout 3_600_000  # 1 hour

  # Client API

  @doc """
  Start a session coordinator process for the given entity.

  ## Parameters
  * `entity` - Map with `:type` and `:identifier`

  ## Returns
  * `{:ok, session_id}` - Success with session UUID
  * `{:error, reason}` - Startup error
  """
  @spec start_session(map()) :: {:ok, String.t()} | {:error, any()}
  def start_session(entity) do
    session_id = Ecto.UUID.generate()

    case DynamicSupervisor.start_child(
           PrismaticIntelligenceFusion.SessionSupervisor,
           {__MODULE__, [entity: entity, session_id: session_id]}
         ) do
      {:ok, pid} ->
        case SessionRegistry.register_session(session_id, pid) do
          :ok ->
            {:ok, session_id}

          {:error, reason} ->
            DynamicSupervisor.terminate_child(
              PrismaticIntelligenceFusion.SessionSupervisor,
              pid
            )

            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get the current state of a session coordinator.

  ## Parameters
  * `pid` - GenServer PID

  ## Returns
  * `{:ok, state}` - Current session state
  * `{:error, reason}` - Error retrieving state
  """
  @spec get_state(pid()) :: {:ok, map()} | {:error, any()}
  def get_state(pid) do
    try do
      state = GenServer.call(pid, :get_state, @timeout)
      {:ok, state}
    catch
      :exit, reason ->
        Logger.error("Error getting session state: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Trigger progression to the next workflow phase.

  ## Parameters
  * `pid` - GenServer PID

  ## Returns
  * `{:ok, state}` - Updated session state after phase transition
  * `{:error, reason}` - Phase transition error
  """
  @spec trigger_next_phase(pid()) :: {:ok, map()} | {:error, any()}
  def trigger_next_phase(pid) do
    try do
      GenServer.call(pid, :trigger_next_phase, @timeout)
    catch
      :exit, reason ->
        Logger.error("Error triggering next phase: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Stop a session coordinator process.

  ## Parameters
  * `pid` - GenServer PID

  ## Returns
  * `:ok` - Process stopped successfully
  """
  @spec stop(pid()) :: :ok
  def stop(pid) do
    GenServer.stop(pid, :normal, @timeout)
  end

  # GenServer Implementation

  @doc false
  def start_link(opts) do
    entity = Keyword.fetch!(opts, :entity)
    session_id = Keyword.fetch!(opts, :session_id)

    GenServer.start_link(__MODULE__, %{entity: entity, session_id: session_id})
  end

  @impl true
  def init(%{entity: entity, session_id: session_id}) do
    Logger.info("Initializing session coordinator: #{session_id}")

    # Subscribe to cross-system events
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "osint:*")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "dd:*")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "academy:*")

    now = DateTime.utc_now()

    state = %{
      session_id: session_id,
      entity: entity,
      status: :initializing,
      osint_results: %{},
      dd_entity_id: nil,
      academy_cases: [],
      evidence_chain: [],
      started_at: now,
      updated_at: now,
      metadata: %{}
    }

    # Set session timeout
    Process.send_after(self(), :session_timeout, @session_timeout)

    # Start the workflow
    send(self(), :initialize_session)

    {:ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_call(:trigger_next_phase, _from, state) do
    case advance_workflow(state) do
      {:ok, new_state} ->
        {:reply, {:ok, new_state}, new_state}

      {:error, reason} = error ->
        Logger.error("Failed to advance workflow: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_info(:initialize_session, state) do
    Logger.info("Initializing intelligence session: #{state.session_id}")

    # Add initialization event to evidence chain
    event = %{
      timestamp: DateTime.utc_now(),
      phase: :initializing,
      action: :session_started,
      data: %{entity: state.entity}
    }

    evidence_chain = [event | state.evidence_chain]

    # Publish initialization event
    PubSubBridge.publish_session_event(
      state.session_id,
      {:phase_started, state.session_id, :initializing, %{entity: state.entity}}
    )

    # Update state and trigger next phase
    new_state = %{state | evidence_chain: evidence_chain, updated_at: DateTime.utc_now()}

    # Auto-advance to OSINT phase
    send(self(), :advance_to_osint)

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:advance_to_osint, state) do
    {:ok, new_state} = advance_to_osint_phase(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:session_timeout, state) do
    Logger.warning("Session timeout reached: #{state.session_id}")

    # Add timeout event to evidence chain
    event = %{
      timestamp: DateTime.utc_now(),
      phase: state.status,
      action: :session_timeout,
      data: %{reason: "Session exceeded maximum duration"}
    }

    evidence_chain = [event | state.evidence_chain]

    # Publish timeout event
    PubSubBridge.publish_session_event(
      state.session_id,
      {:session_timeout, state.session_id, state.status}
    )

    {:stop, :timeout, %{state | evidence_chain: evidence_chain}}
  end

  @impl true
  def handle_info({:osint_completed, run_id, result}, state) do
    # Handle OSINT tool completion
    Logger.info("OSINT tool completed for session #{state.session_id}: #{run_id}")

    # Update OSINT results
    osint_results = Map.put(state.osint_results, run_id, result)

    # Add event to evidence chain
    event = %{
      timestamp: DateTime.utc_now(),
      phase: :osint_running,
      action: :osint_tool_completed,
      data: %{run_id: run_id, result: result}
    }

    evidence_chain = [event | state.evidence_chain]
    new_state = %{state | osint_results: osint_results, evidence_chain: evidence_chain, updated_at: DateTime.utc_now()}

    # Check if all OSINT tools are complete
    if osint_phase_complete?(new_state) do
      send(self(), :advance_to_dd)
    end

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:dd_entity_created, entity_id}, state) do
    Logger.info("DD entity created for session #{state.session_id}: #{entity_id}")

    # Add event to evidence chain
    event = %{
      timestamp: DateTime.utc_now(),
      phase: :dd_processing,
      action: :dd_entity_created,
      data: %{entity_id: entity_id}
    }

    evidence_chain = [event | state.evidence_chain]
    new_state = %{state | dd_entity_id: entity_id, evidence_chain: evidence_chain, updated_at: DateTime.utc_now()}

    # Advance to Academy phase
    send(self(), :advance_to_academy)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:academy_case_generated, case_id}, state) do
    Logger.info("Academy case generated for session #{state.session_id}: #{case_id}")

    # Add case to academy cases list
    academy_cases = [case_id | state.academy_cases]

    # Add event to evidence chain
    event = %{
      timestamp: DateTime.utc_now(),
      phase: :academy_generating,
      action: :academy_case_generated,
      data: %{case_id: case_id}
    }

    evidence_chain = [event | state.evidence_chain]
    new_state = %{state | academy_cases: academy_cases, evidence_chain: evidence_chain, updated_at: DateTime.utc_now()}

    # Check if Academy phase is complete
    if academy_phase_complete?(new_state) do
      send(self(), :complete_session)
    end

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:advance_to_dd, state) do
    {:ok, new_state} = advance_to_dd_phase(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:advance_to_academy, state) do
    {:ok, new_state} = advance_to_academy_phase(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:complete_session, state) do
    Logger.info("Completing intelligence session: #{state.session_id}")

    # Add completion event to evidence chain
    event = %{
      timestamp: DateTime.utc_now(),
      phase: :complete,
      action: :session_completed,
      data: %{
        osint_tools_count: map_size(state.osint_results),
        dd_entity_id: state.dd_entity_id,
        academy_cases_count: length(state.academy_cases)
      }
    }

    evidence_chain = [event | state.evidence_chain]

    new_state = %{
      state |
      status: :complete,
      evidence_chain: evidence_chain,
      updated_at: DateTime.utc_now()
    }

    # Publish completion event
    PubSubBridge.publish_session_event(
      state.session_id,
      {:session_completed, state.session_id, new_state}
    )

    {:noreply, new_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("Unhandled message in session #{state.session_id}: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("Session coordinator terminating: #{state.session_id}, reason: #{inspect(reason)}")
    :ok
  end

  # Private helper functions

  @spec advance_workflow(map()) :: {:ok, map()} | {:error, any()}
  defp advance_workflow(%{status: :initializing} = state) do
    advance_to_osint_phase(state)
  end

  defp advance_workflow(%{status: :osint_running} = state) do
    if osint_phase_complete?(state) do
      advance_to_dd_phase(state)
    else
      {:error, :osint_still_running}
    end
  end

  defp advance_workflow(%{status: :dd_processing} = state) do
    advance_to_academy_phase(state)
  end

  defp advance_workflow(%{status: :academy_generating} = state) do
    if academy_phase_complete?(state) do
      complete_session(state)
    else
      {:error, :academy_still_generating}
    end
  end

  defp advance_workflow(%{status: :complete}) do
    {:error, :already_complete}
  end

  @spec advance_to_osint_phase(map()) :: {:ok, map()}
  defp advance_to_osint_phase(state) do
    Logger.info("Advancing session #{state.session_id} to OSINT phase")

    # Determine relevant OSINT tools for entity type
    tools = get_relevant_osint_tools(state.entity.type)

    # Start OSINT tool execution
    {:ok, run_ids} = execute_osint_tools(tools, state.entity)

    event = %{
      timestamp: DateTime.utc_now(),
      phase: :osint_running,
      action: :osint_phase_started,
      data: %{tools: tools, run_ids: run_ids}
    }

    evidence_chain = [event | state.evidence_chain]

    new_state = %{
      state |
      status: :osint_running,
      evidence_chain: evidence_chain,
      updated_at: DateTime.utc_now(),
      metadata: Map.put(state.metadata, :osint_run_ids, run_ids)
    }

    PubSubBridge.publish_session_event(
      state.session_id,
      {:phase_started, state.session_id, :osint_running, %{tools: tools}}
    )

    {:ok, new_state}
  end

  @spec advance_to_dd_phase(map()) :: {:ok, map()}
  defp advance_to_dd_phase(state) do
    Logger.info("Advancing session #{state.session_id} to DD phase")

    # Create DD entity from OSINT results
    _entity_data = compile_entity_data_from_osint(state.osint_results, state.entity)

    # In real implementation: PrismaticDd.create_entity(entity_data.type, entity_data.identifier, entity_data.attributes)
    entity_id = Ecto.UUID.generate()

    event = %{
      timestamp: DateTime.utc_now(),
      phase: :dd_processing,
      action: :dd_phase_started,
      data: %{entity_id: entity_id}
    }

    evidence_chain = [event | state.evidence_chain]

    new_state = %{
      state |
      status: :dd_processing,
      dd_entity_id: entity_id,
      evidence_chain: evidence_chain,
      updated_at: DateTime.utc_now()
    }

    PubSubBridge.publish_session_event(
      state.session_id,
      {:phase_started, state.session_id, :dd_processing, %{entity_id: entity_id}}
    )

    # Simulate DD processing completion
    send(self(), {:dd_entity_created, entity_id})

    {:ok, new_state}
  end

  @spec advance_to_academy_phase(map()) :: {:ok, map()}
  defp advance_to_academy_phase(state) do
    Logger.info("Advancing session #{state.session_id} to Academy phase")

    # Generate learning cases from intelligence workflow
    {:ok, case_ids} = generate_academy_cases(state)

    event = %{
      timestamp: DateTime.utc_now(),
      phase: :academy_generating,
      action: :academy_phase_started,
      data: %{case_ids: case_ids}
    }

    evidence_chain = [event | state.evidence_chain]

    new_state = %{
      state |
      status: :academy_generating,
      academy_cases: case_ids,
      evidence_chain: evidence_chain,
      updated_at: DateTime.utc_now()
    }

    PubSubBridge.publish_session_event(
      state.session_id,
      {:phase_started, state.session_id, :academy_generating, %{case_ids: case_ids}}
    )

    # Simulate Academy case generation completion
    for case_id <- case_ids do
      send(self(), {:academy_case_generated, case_id})
    end

    {:ok, new_state}
  end

  @spec complete_session(map()) :: {:ok, map()}
  defp complete_session(state) do
    event = %{
      timestamp: DateTime.utc_now(),
      phase: :complete,
      action: :session_completed,
      data: %{
        total_duration_ms: DateTime.diff(DateTime.utc_now(), state.started_at, :millisecond),
        evidence_chain_length: length(state.evidence_chain)
      }
    }

    evidence_chain = [event | state.evidence_chain]

    new_state = %{
      state |
      status: :complete,
      evidence_chain: evidence_chain,
      updated_at: DateTime.utc_now()
    }

    PubSubBridge.publish_session_event(
      state.session_id,
      {:session_completed, state.session_id, new_state}
    )

    {:ok, new_state}
  end

  @spec get_relevant_osint_tools(atom()) :: [String.t()]
  defp get_relevant_osint_tools(:company) do
    ["czech-ares", "czech-commercial-register", "czech-justice"]
  end

  defp get_relevant_osint_tools(:person) do
    ["czech-justice", "social-media-osint", "email-intelligence"]
  end

  defp get_relevant_osint_tools(:domain) do
    ["domain-analyzer", "whois-lookup", "shodan"]
  end

  @spec execute_osint_tools([String.t()], map()) :: {:ok, [String.t()]} | {:error, any()}
  defp execute_osint_tools(tools, _entity) do
    run_ids = for _tool <- tools do
      # Simulate OSINT tool execution
      run_id = Ecto.UUID.generate()

      # In real implementation, this would call:
      # PrismaticOSINT.execute_tool(tool, %{query: entity.identifier})

      run_id
    end

    {:ok, run_ids}
  end

  @spec compile_entity_data_from_osint(map(), map()) :: map()
  defp compile_entity_data_from_osint(osint_results, entity) do
    %{
      type: entity.type,
      identifier: entity.identifier,
      attributes: %{
        osint_findings: osint_results,
        created_via: "intelligence_fusion"
      }
    }
  end

  @spec generate_academy_cases(map()) :: {:ok, [String.t()]} | {:error, any()}
  defp generate_academy_cases(_state) do
    # Generate learning cases based on the intelligence workflow
    case_ids = [
      "osint-analysis-case-#{Ecto.UUID.generate()}",
      "entity-investigation-case-#{Ecto.UUID.generate()}"
    ]

    {:ok, case_ids}
  end

  @spec osint_phase_complete?(map()) :: boolean()
  defp osint_phase_complete?(state) do
    # In real implementation, check if all OSINT tools have completed
    map_size(state.osint_results) >= 2
  end

  @spec academy_phase_complete?(map()) :: boolean()
  defp academy_phase_complete?(state) do
    # In real implementation, check if all Academy cases are generated
    length(state.academy_cases) >= 2
  end

  @doc false
  @spec add_error_to_evidence(map(), atom(), any()) :: map()
  def add_error_to_evidence(state, action, error) do
    event = %{
      timestamp: DateTime.utc_now(),
      phase: state.status,
      action: action,
      error: inspect(error)
    }

    evidence_chain = [event | state.evidence_chain]
    %{state | evidence_chain: evidence_chain, updated_at: DateTime.utc_now()}
  end
end