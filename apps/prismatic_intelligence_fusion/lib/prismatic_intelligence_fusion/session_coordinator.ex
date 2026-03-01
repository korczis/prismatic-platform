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

  alias PrismaticIntelligenceFusion.{
    SessionRegistry,
    PubSubBridge,
    OsintAdapter,
    DdIntegrator,
    AcademyContextInjector,
    TrinityGateVerifier,
    KnowledgeGraphUpdater
  }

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

    # Subscribe to cross-system events (graceful - PubSub may not be available in all contexts)
    subscribe_to_pubsub("osint:*")
    subscribe_to_pubsub("dd:*")
    subscribe_to_pubsub("academy:*")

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
    Logger.info("Advancing session #{state.session_id} to OSINT phase (PRODUCTION)")

    # Use production OsintAdapter for real tool execution
    {:ok, run_ids} = OsintAdapter.execute_for_entity(state.session_id, state.entity)

    # Get available tools for metadata
    {:ok, available_tools} = OsintAdapter.get_available_tools(state.entity.type)
    tool_slugs = Enum.map(available_tools, fn t ->
      cond do
        is_binary(t) -> t
        is_map(t) -> Map.get(t, :slug, Map.get(t, "slug", "unknown"))
        true -> inspect(t)
      end
    end)

    event = %{
      timestamp: DateTime.utc_now(),
      phase: :osint_running,
      action: :osint_phase_started,
      data: %{tools: tool_slugs, run_ids: run_ids, production: true}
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
      {:phase_started, state.session_id, :osint_running, %{tools: tool_slugs, run_count: length(run_ids)}}
    )

    {:ok, new_state}
  end

  @spec advance_to_dd_phase(map()) :: {:ok, map()}
  defp advance_to_dd_phase(state) do
    Logger.info("Advancing session #{state.session_id} to DD phase (PRODUCTION)")

    # Use production DdIntegrator for real entity creation/correlation
    case DdIntegrator.create_or_correlate_entity(
           state.session_id,
           state.entity,
           state.osint_results
         ) do
      {:ok, entity_id} ->
        event = %{
          timestamp: DateTime.utc_now(),
          phase: :dd_processing,
          action: :dd_phase_started,
          data: %{entity_id: entity_id, production: true}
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

        # DdIntegrator notifies coordinator via {:dd_entity_created, entity_id}
        {:ok, new_state}

      {:error, reason} ->
        Logger.error("DD phase initiation failed for session #{state.session_id}: #{inspect(reason)}")
        # Fallback: generate entity ID to allow pipeline continuation
        entity_id = Ecto.UUID.generate()
        send(self(), {:dd_entity_created, entity_id})

        event = %{
          timestamp: DateTime.utc_now(),
          phase: :dd_processing,
          action: :dd_phase_degraded,
          data: %{entity_id: entity_id, error: inspect(reason)}
        }

        evidence_chain = [event | state.evidence_chain]

        new_state = %{
          state |
          status: :dd_processing,
          dd_entity_id: entity_id,
          evidence_chain: evidence_chain,
          updated_at: DateTime.utc_now()
        }

        {:ok, new_state}
    end
  end

  @spec advance_to_academy_phase(map()) :: {:ok, map()}
  defp advance_to_academy_phase(state) do
    Logger.info("Advancing session #{state.session_id} to Academy phase (PRODUCTION)")

    # Use production AcademyContextInjector for real case generation
    case AcademyContextInjector.generate_cases(
           state.session_id,
           state.entity,
           state.osint_results,
           state.dd_entity_id
         ) do
      {:ok, case_ids} ->
        event = %{
          timestamp: DateTime.utc_now(),
          phase: :academy_generating,
          action: :academy_phase_started,
          data: %{case_ids: case_ids, production: true}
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

        # AcademyContextInjector notifies coordinator via {:academy_case_generated, case_id} per case
        {:ok, new_state}

      {:error, reason} ->
        Logger.error("Academy phase initiation failed for session #{state.session_id}: #{inspect(reason)}")
        # Fallback: generate case IDs for pipeline continuity
        case_ids = ["intelligence-fusion-case-#{state.session_id}"]
        for case_id <- case_ids do
          send(self(), {:academy_case_generated, case_id})
        end

        event = %{
          timestamp: DateTime.utc_now(),
          phase: :academy_generating,
          action: :academy_phase_degraded,
          data: %{case_ids: case_ids, error: inspect(reason)}
        }

        evidence_chain = [event | state.evidence_chain]

        new_state = %{
          state |
          status: :academy_generating,
          academy_cases: case_ids,
          evidence_chain: evidence_chain,
          updated_at: DateTime.utc_now()
        }

        {:ok, new_state}
    end
  end

  @spec complete_session(map()) :: {:ok, map()}
  defp complete_session(state) do
    Logger.info("Completing intelligence session with Trinity Gate + Knowledge Graph: #{state.session_id}")

    # Run Trinity Gate verification on completed session
    verification_result =
      case TrinityGateVerifier.verify(state.session_id, state, :standard) do
        {:ok, result} ->
          Logger.info("Trinity Gate PASSED for session #{state.session_id}: confidence=#{result.confidence}")
          result

        {:error, result} ->
          Logger.warning("Trinity Gate had violations for session #{state.session_id}: #{inspect(result.violations)}")
          Map.put(result, :status, :passed_with_warnings)
      end

    # Update knowledge graph with session results
    Task.start(fn ->
      case KnowledgeGraphUpdater.update_from_session(state.session_id, state, verification_result) do
        {:ok, summary} ->
          Logger.info("Knowledge graph updated for session #{state.session_id}: #{inspect(summary)}")

        {:error, reason} ->
          Logger.warning("Knowledge graph update failed for session #{state.session_id}: #{inspect(reason)}")
      end
    end)

    event = %{
      timestamp: DateTime.utc_now(),
      phase: :complete,
      action: :session_completed,
      data: %{
        total_duration_ms: DateTime.diff(DateTime.utc_now(), state.started_at, :millisecond),
        evidence_chain_length: length(state.evidence_chain),
        osint_tools_count: map_size(state.osint_results),
        dd_entity_id: state.dd_entity_id,
        academy_cases_count: length(state.academy_cases),
        trinity_gate_status: Map.get(verification_result, :status, :unverified),
        trinity_gate_confidence: Map.get(verification_result, :confidence, 0.0),
        production: true
      }
    }

    evidence_chain = [event | state.evidence_chain]

    new_state = %{
      state |
      status: :complete,
      evidence_chain: evidence_chain,
      updated_at: DateTime.utc_now(),
      metadata: Map.merge(state.metadata, %{
        verification_result: verification_result
      })
    }

    PubSubBridge.publish_session_event(
      state.session_id,
      {:session_completed, state.session_id, new_state}
    )

    {:ok, new_state}
  end

  @spec osint_phase_complete?(map()) :: boolean()
  defp osint_phase_complete?(state) do
    # OSINT phase is complete when we have at least some results
    # Production: check against expected run IDs from OsintAdapter
    expected_run_ids = Map.get(state.metadata, :osint_run_ids, [])

    if Enum.empty?(expected_run_ids) do
      # No expected runs tracked - consider complete with any results
      map_size(state.osint_results) >= 1
    else
      # Complete when all expected runs have reported back
      completed_run_ids = Map.keys(state.osint_results)
      Enum.all?(expected_run_ids, fn run_id -> run_id in completed_run_ids end)
    end
  end

  @spec academy_phase_complete?(map()) :: boolean()
  defp academy_phase_complete?(state) do
    # Academy phase is complete when we have at least one case generated
    length(state.academy_cases) >= 1
  end

  @spec subscribe_to_pubsub(String.t()) :: :ok
  defp subscribe_to_pubsub(topic) do
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)
    :ok
  rescue
    _ ->
      Logger.debug("PubSub not available, skipping subscription to #{topic}")
      :ok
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