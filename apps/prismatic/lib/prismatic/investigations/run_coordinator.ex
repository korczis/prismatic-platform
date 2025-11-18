defmodule Prismatic.Investigations.RunCoordinator do
  @moduledoc """
  GenServer coordinator for epistemic run orchestration.

  Coordinates the lifecycle of an epistemic investigation run, managing:
  - Phase transitions and state machine progression
  - Agent society activation and coordination
  - Progress tracking and real-time updates
  - Error recovery and graceful degradation
  - MCP context management and agent result aggregation

  ## State Machine

  The coordinator manages run progression through these phases:
  - `:init` (pending) → `:osint_collection` (collecting)
  - → `:ir_analysis` (analyzing) → `:quality_validation` (validating)
  - → `:report_synthesis` (synthesizing) → `:complete` (completed)

  Terminal states: `:failed`, `:cancelled`

  ## Usage

      # Start coordinator for a run
      {:ok, pid} = RunCoordinator.start_link(run_id: "uuid")

      # Execute run phases
      RunCoordinator.execute_phase(pid, :collecting)
      RunCoordinator.update_progress(pid, 50, %{agents_active: ["osint-1"]})

      # Complete run
      RunCoordinator.complete(pid)

  ## MCP Integration

  Coordinates agents via MCP blackboard:
  - Creates blackboard context on init
  - Broadcasts phase transitions via Phoenix.PubSub
  - Aggregates IRResults from agent outputs
  """

  use GenServer
  require Logger

  alias Prismatic.Investigations
  alias Prismatic.Investigations.StateMachine
  alias Prismatic.Investigations.AgentSelector
  alias Prismatic.Investigations.MCPContextManager
  alias Prismatic.Investigations.PhaseExecutor
  alias Prismatic.Investigations.MCPClient

  # Intelligence Fusion Network imports
  alias Prismatic.Config.FeatureFlags
  alias Prismatic.Telemetry.IntelligenceFusion
  alias Prismatic.NanoPubSub
  alias Prismatic.DirectChannel

  @vsn "1.0.0"

  # MCP server configuration
  @mcp_server_url "http://localhost:3000/api/mcp/exec"
  @mcp_timeout 30_000
  @mcp_max_retries 3
  @mcp_retry_delay 1_000

  @type run_id :: Ecto.UUID.t()
  @type phase ::
          :init
          | :osint_collection
          | :ir_analysis
          | :quality_validation
          | :report_synthesis
          | :complete
  @type state :: %{
          run_id: run_id(),
          current_phase: phase(),
          completion_pct: integer(),
          agents_active: [String.t()],
          agents_completed: [String.t()],
          artifacts_collected: integer(),
          mcp_context: map(),
          started_at: DateTime.t(),
          errors: [map()],
          version: String.t()
        }

  ## Client API

  @doc """
  Start coordinator for epistemic run.

  ## Examples

      iex> RunCoordinator.start_link(run_id: "uuid")
      {:ok, #PID<0.123.0>}
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    run_id = Keyword.fetch!(opts, :run_id)
    GenServer.start_link(__MODULE__, run_id, name: via_tuple(run_id))
  end

  @doc """
  Start a new run with full initialization.

  ## Examples

      iex> RunCoordinator.start_run(run_id)
      {:ok, %{run_id: run_id, phase: :osint_collection, ...}}
  """
  @spec start_run(run_id()) :: {:ok, map()} | {:error, term()}
  def start_run(run_id) do
    GenServer.call(via_tuple(run_id), :start_run)
  end

  @doc """
  Execute specific phase of the run.

  ## Examples

      iex> RunCoordinator.execute_phase(pid, :collecting)
      :ok
  """
  @spec execute_phase(pid(), phase()) :: :ok | {:error, term()}
  def execute_phase(pid, phase) do
    GenServer.call(pid, {:execute_phase, phase})
  end

  @doc """
  Advance to next phase in state machine progression.

  ## Examples

      iex> RunCoordinator.advance_phase(pid, %{agents_active: ["osint-1"]})
      {:ok, :osint_collection}
  """
  @spec advance_phase(pid(), map()) :: {:ok, phase()} | {:error, term()}
  def advance_phase(pid, progress_data \\ %{}) do
    GenServer.call(pid, {:advance_phase, progress_data})
  end

  @doc """
  Handle agent response (IRResult) from MCP agent.

  ## Examples

      iex> RunCoordinator.handle_agent_response(pid, "osint-1", %{...})
      :ok
  """
  @spec handle_agent_response(pid(), String.t(), map()) :: :ok | {:error, term()}
  def handle_agent_response(pid, agent_id, result_data) do
    GenServer.cast(pid, {:agent_response, agent_id, result_data})
  end

  @doc """
  Update run progress with real-time broadcasting.

  ## Examples

      iex> RunCoordinator.update_progress(pid, 50, %{agents_active: ["osint-1"]})
      :ok
  """
  @spec update_progress(pid(), integer(), map()) :: :ok
  def update_progress(pid, completion_pct, extra_data \\ %{}) do
    GenServer.cast(pid, {:update_progress, completion_pct, extra_data})
  end

  @doc """
  Complete the run successfully.

  ## Examples

      iex> RunCoordinator.complete(pid)
      :ok
  """
  @spec complete(pid()) :: :ok | {:error, term()}
  def complete(pid) do
    GenServer.call(pid, :complete)
  end

  @doc """
  Fail the run with error message.

  ## Examples

      iex> RunCoordinator.fail(pid, "Agent timeout")
      :ok
  """
  @spec fail(pid(), String.t()) :: :ok
  def fail(pid, error_message) do
    GenServer.call(pid, {:fail, error_message})
  end

  @doc """
  Get current run status and state.

  ## Examples

      iex> RunCoordinator.get_run_status(pid)
      {:ok, %{run_id: "...", phase: :collecting, completion: 50, ...}}
  """
  @spec get_run_status(pid()) :: {:ok, map()} | {:error, term()}
  def get_run_status(pid) do
    GenServer.call(pid, :get_status)
  end

  ## Server Callbacks

  @impl true
  def init(run_id) do
    Logger.info("Starting RunCoordinator for run: #{run_id}")

<<<<<<< HEAD
    started_at = DateTime.utc_now() |> DateTime.truncate(:second)

    # Fetch run from database (get_run! will raise if not found)
    try do
      _run = Investigations.get_run!(run_id)

      state = %{
        run_id: run_id,
        current_phase: :init,
        completion_pct: 0,
        agents_active: [],
        agents_completed: [],
        artifacts_collected: 0,
        mcp_context: %{},
        started_at: started_at,
        errors: [],
        version: "1.0.0"
      }

      # Use handle_continue for async initialization
      {:ok, state, {:continue, :initialize_run}}
    rescue
      Ecto.NoResultsError ->
        Logger.error("Run not found: #{run_id}")
        {:stop, :run_not_found}
    end
  end

  @impl true
  @spec handle_continue(term(), term()) :: term()
  def handle_continue(:initialize_run, state) do
    Logger.info("Initializing run: #{state.run_id}")

    # Check MCP health before initialization
    mcp_healthy =
      case MCPClient.health_check() do
        :ok ->
          Logger.info("MCP server health check passed")
          true

        {:error, reason} ->
          Logger.warning(
            "MCP server health check failed: #{inspect(reason)} (continuing with ETS fallback)"
          )

          false
      end

    # Create MCP blackboard context for agent coordination
    blackboard_key = "epistemic_run:#{state.run_id}"

    mcp_context = %{
      blackboard_key: blackboard_key,
      society_id: "osint-society",
      mcp_healthy: mcp_healthy,
      run_metadata: %{
        run_id: state.run_id,
        started_at: state.started_at
      }
=======
    state = %{
      run_id: run_id,
      current_phase: :init,
      completion_pct: 0,
      agents_active: [],
      started_at: DateTime.utc_now(),
      errors: []
>>>>>>> origin/feat/rc1-siege-G1toG3
    }

    # Initialize MCP blackboard only if health check passed
    if mcp_healthy do
      case initialize_blackboard(state.run_id, mcp_context) do
        :ok ->
          Logger.info("MCP blackboard initialized for run: #{state.run_id}")

        {:error, reason} ->
          Logger.warning(
            "MCP blackboard initialization failed for run: #{state.run_id}: #{inspect(reason)} (continuing with ETS fallback)"
          )
      end
    else
      Logger.info(
        "Skipping MCP blackboard initialization due to health check failure (using ETS fallback)"
      )
    end

    # Update state with MCP context
    updated_state = %{state | mcp_context: mcp_context}

    # Update run in database with MCP context
    run = Investigations.get_run!(state.run_id)

    run
    |> Prismatic.Investigations.EpistemicRun.set_mcp_context(mcp_context)
    |> Prismatic.Repo.update()

    # Broadcast initialization
    broadcast_phase_change(updated_state, :init, :osint_collection)

    # Auto-advance to first phase
    send(self(), :auto_advance_phase)

    {:noreply, updated_state}
  end

  @impl true
  def handle_call(:start_run, _from, state) do
    Logger.info("Starting run: #{state.run_id}")

    run = Investigations.get_run!(state.run_id)

    # Select agents based on case identifier type
    case_record = Investigations.get_case!(run.case_id)

    agents =
      case AgentSelector.select_agents(case_record) do
        {:ok, selected_agents} ->
          Logger.info("Selected #{length(selected_agents)} agents: #{inspect(selected_agents)}")
          selected_agents

        {:error, reason} ->
          Logger.error("Agent selection failed: #{inspect(reason)}, using default agents")
          AgentSelector.reasoning_agents()
      end

    # Create MCP context with selected agents
    mcp_options = %{
      identifier: case_record.identifier,
      identifier_type: case_record.identifier_type,
      agents: agents,
      priority: case_record.priority
    }

    {:ok, mcp_context} = MCPContextManager.create_context(state.run_id, mcp_options)

    # Update state with MCP context and agents
    updated_state = %{
      state
      | mcp_context: mcp_context,
        agents_active: Enum.map(agents, &Atom.to_string/1)
    }

    # Update database to initializing with MCP context
    {:ok, _updated_run} =
      run
      |> Prismatic.Investigations.EpistemicRun.start()
      |> Prismatic.Investigations.EpistemicRun.set_mcp_context(mcp_context)
      |> Prismatic.Repo.update()

    # Broadcast initialization
    MCPContextManager.broadcast_phase(state.run_id, :init, :osint_collection, mcp_context)

    # Advance to collecting phase automatically
    send(self(), {:execute_phase, :osint_collection})

    result = %{
      run_id: updated_state.run_id,
      phase: :init,
      started_at: updated_state.started_at,
      mcp_context: mcp_context,
      agents: agents
    }

    {:reply, {:ok, result}, updated_state}
  end

  @impl true
  def handle_call({:execute_phase, phase}, _from, state) do
    Logger.info("Executing phase #{phase} for run: #{state.run_id}")

    # Convert phases to statuses for state machine validation
    current_status = StateMachine.phase_to_status(state.current_phase)
    target_status = StateMachine.phase_to_status(phase)
<<<<<<< HEAD
=======

    case StateMachine.validate_transition(current_status, target_status) do
      :ok ->
        # Update storage with new phase (Storage expects phase, not status)
        {:ok, _run} =
          Storage.update_run_progress(
            state.run_id,
            phase,
            state.completion_pct,
            %{agents_active: state.agents_active}
          )
>>>>>>> origin/feat/rc1-siege-G1toG3

    case StateMachine.validate_transition(current_status, target_status) do
      :ok ->
        # Calculate completion percentage based on phase
        completion_pct = StateMachine.phase_completion(phase)

        # Update database
        run = Investigations.get_run!(state.run_id)

        {:ok, _run} =
          run
          |> Prismatic.Investigations.EpistemicRun.update_progress(
            phase,
            completion_pct,
            %{
              agents_active: state.agents_active,
              agents_completed: state.agents_completed,
              artifacts_collected: state.artifacts_collected
            }
          )
          |> Prismatic.Repo.update()

        # Broadcast phase change (both internal and MCP)
        broadcast_phase_change(state, state.current_phase, phase)

        MCPContextManager.broadcast_phase(
          state.run_id,
          state.current_phase,
          phase,
          state.mcp_context
        )

        new_state = %{state | current_phase: phase, completion_pct: completion_pct}
        {:reply, :ok, new_state}

      {:error, reason} ->
        Logger.error(
          "Invalid phase transition #{current_status} -> #{target_status}: #{inspect(reason)}"
        )

        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:advance_phase, progress_data}, _from, state) do
    Logger.info("Advancing phase for run: #{state.run_id}")

    case StateMachine.next_phase(state.current_phase) do
      {:ok, next_phase} ->
        # Update state with progress data
        updated_state =
          state
          |> update_state_with_progress(progress_data)

        # Execute the phase transition
        case handle_call({:execute_phase, next_phase}, nil, updated_state) do
          {:reply, :ok, final_state} ->
            # Execute phase logic after successful transition
            execute_phase_async(final_state.run_id, next_phase, final_state)
            {:reply, {:ok, next_phase}, final_state}

          {:reply, error, final_state} ->
            {:reply, error, final_state}
        end

      {:error, :final_phase} ->
        # Already at final phase, complete the run
        handle_call(:complete, nil, state)

      {:error, reason} = error ->
        Logger.error("Cannot advance phase: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      run_id: state.run_id,
      current_phase: state.current_phase,
      completion_pct: state.completion_pct,
      agents_active: state.agents_active,
      agents_completed: state.agents_completed,
      artifacts_collected: state.artifacts_collected,
      started_at: state.started_at,
      errors: state.errors,
      mcp_context: state.mcp_context
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:fail, error_message}, _from, state) do
    Logger.error("Run failed: #{error_message}")

    run = Investigations.get_run!(state.run_id)

    {:ok, _run} =
      run
      |> Prismatic.Investigations.EpistemicRun.fail(error_message)
      |> Prismatic.Repo.update()

    new_state = %{
      state
      | errors: [%{message: error_message, timestamp: DateTime.utc_now()} | state.errors]
    }

    # Cleanup MCP context (both MCPContextManager and blackboard)
    MCPContextManager.cleanup_context(state.run_id)
    cleanup_blackboard(state.run_id)

    # Broadcast failure
    broadcast_run_failed(new_state, error_message)

    {:stop, :normal, :ok, new_state}
  end

  @impl true
  def handle_call(:complete, _from, state) do
    Logger.info("Completing run: #{state.run_id}")

<<<<<<< HEAD
    run = Investigations.get_run!(state.run_id)

    {:ok, _run} =
      run
      |> Prismatic.Investigations.EpistemicRun.complete()
      |> Prismatic.Repo.update()

    # Cleanup MCP context (both MCPContextManager and blackboard)
    MCPContextManager.cleanup_context(state.run_id)
    cleanup_blackboard(state.run_id)

    # Broadcast completion
    broadcast_run_completed(state)

    {:stop, :normal, :ok, state}
  end

  @impl true
  def handle_cast({:update_progress, completion_pct, extra_data}, state) do
    agents_active = Map.get(extra_data, :agents_active, state.agents_active)
    agents_completed = Map.get(extra_data, :agents_completed, state.agents_completed)
    artifacts_collected = Map.get(extra_data, :artifacts_collected, state.artifacts_collected)

    # Update database
    run = Investigations.get_run!(state.run_id)

    {:ok, _run} =
      run
      |> Prismatic.Investigations.EpistemicRun.update_progress(
        state.current_phase,
        completion_pct,
        %{
          agents_active: agents_active,
          agents_completed: agents_completed,
          artifacts_collected: artifacts_collected
        }
      )
      |> Prismatic.Repo.update()

    # Broadcast progress update
    broadcast_progress_update(state, completion_pct)

    new_state = %{
      state
      | completion_pct: completion_pct,
        agents_active: agents_active,
        agents_completed: agents_completed,
        artifacts_collected: artifacts_collected
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:agent_response, agent_id, result_data}, state) do
    Logger.info("Received agent response from #{agent_id}")

    # Normalize result_data to IRResult schema format
    normalized_data = normalize_result_data(result_data, state.run_id, agent_id)

    # Create IRResult in database
    case Investigations.create_ir_result(normalized_data) do
      {:ok, _ir_result} ->
        # Update agents_completed if not already present
        agents_completed =
          if agent_id in state.agents_completed do
            state.agents_completed
          else
            [agent_id | state.agents_completed]
          end

        # Remove from agents_active
        agents_active = List.delete(state.agents_active, agent_id)

        # Increment artifacts count
        artifacts_collected = state.artifacts_collected + 1

        updated_state = %{
          state
          | agents_completed: agents_completed,
            agents_active: agents_active,
            artifacts_collected: artifacts_collected
        }

        # Broadcast artifact received
        broadcast_artifact_received(updated_state, agent_id)

        {:noreply, updated_state}

      {:error, reason} ->
        Logger.error("Failed to create IRResult: #{inspect(reason)}")

        error = %{
          agent_id: agent_id,
          reason: reason,
          timestamp: DateTime.utc_now()
        }

        {:noreply, %{state | errors: [error | state.errors]}}
    end
  end

  @impl true
  def handle_cast(:auto_advance, state) do
    Logger.info("Auto-advancing to next phase for run: #{state.run_id}")

    case handle_call({:advance_phase, %{}}, nil, state) do
      {:reply, {:ok, _next_phase}, new_state} ->
        {:noreply, new_state}

      {:reply, {:error, reason}, new_state} ->
        Logger.error("Auto-advance failed: #{inspect(reason)}")
        {:noreply, new_state}

      {:reply, :ok, new_state} ->
        {:noreply, new_state}

      {:stop, :normal, :ok, new_state} ->
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:auto_advance_phase, state) do
    Logger.info("Auto-advancing to first phase for run: #{state.run_id}")

=======
>>>>>>> origin/feat/rc1-siege-G1toG3
    # Transition to OSINT collection phase
    send(self(), {:execute_phase, :osint_collection})

    {:noreply, state}
  end

  @impl true
  def handle_info({:execute_phase, phase}, state) do
<<<<<<< HEAD
    Logger.info("Executing phase #{phase} (async) for run: #{state.run_id}")

    # Use synchronous handle_call internally
    case handle_call({:execute_phase, phase}, nil, state) do
      {:reply, :ok, new_state} ->
        {:noreply, new_state}

      {:reply, {:error, reason}, new_state} ->
        Logger.error("Failed to execute phase #{phase}: #{inspect(reason)}")

        error = %{
          phase: phase,
          reason: reason,
          timestamp: DateTime.utc_now()
        }

        {:noreply, %{new_state | errors: [error | new_state.errors]}}
=======
    Logger.info("Executing phase #{phase} for run: #{state.run_id}")

    # Convert phases to statuses for state machine validation
    current_status = StateMachine.phase_to_status(state.current_phase)
    target_status = StateMachine.phase_to_status(phase)

    case StateMachine.validate_transition(current_status, target_status) do
      :ok ->
        # Update storage with new phase (Storage expects phase, not status)
        {:ok, _run} =
          Storage.update_run_progress(
            state.run_id,
            phase,
            state.completion_pct,
            %{agents_active: state.agents_active}
          )

        new_state = %{state | current_phase: phase}
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error(
          "Invalid phase transition #{current_status} -> #{target_status}: #{inspect(reason)}"
        )

        {:noreply, %{state | errors: [%{phase: phase, reason: reason} | state.errors]}}
>>>>>>> origin/feat/rc1-siege-G1toG3
    end
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  def terminate(reason, state) do
    Logger.info("RunCoordinator terminating for run #{state.run_id}: #{inspect(reason)}")

    # Cleanup: Cancel any pending MCP operations if needed
    # For now, just log termination

    :ok
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.0.0", state, _extra) do
    # No changes needed for version 1.0.0
    {:ok, state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  def code_change(old_vsn, state, _extra) do
    Logger.info("Hot-swapping RunCoordinator from version #{old_vsn}")

    # Default migration: add new fields with defaults
    migrated_state =
      state
      |> Map.put_new(:agents_completed, [])
      |> Map.put_new(:artifacts_collected, 0)
      |> Map.put_new(:mcp_context, %{})
      |> Map.put_new(:version, "1.0.0")

    {:ok, migrated_state}
  end

  ## Private Functions

  @spec via_tuple(run_id()) :: {:via, Registry, {Prismatic.Investigations.Registry, run_id()}}
  defp via_tuple(run_id) do
    {:via, Registry, {Prismatic.Investigations.Registry, run_id}}
  end

  @spec update_state_with_progress(state(), map()) :: state()
  defp update_state_with_progress(state, progress_data) do
    state
    |> Map.merge(%{
      agents_active: Map.get(progress_data, :agents_active, state.agents_active),
      agents_completed: Map.get(progress_data, :agents_completed, state.agents_completed),
      artifacts_collected: Map.get(progress_data, :artifacts_collected, state.artifacts_collected)
    })
  end

  @spec broadcast_phase_change(state(), phase(), phase()) :: :ok
  defp broadcast_phase_change(state, from_phase, to_phase) do
    message = {:phase_change, %{run_id: state.run_id, from: from_phase, to: to_phase}}

    # Intelligence Fusion Network: Dual-mode coordination
    if Prismatic.Config.FeatureFlags.intelligence_fusion_enabled?(state.run_id) do
      # Track performance with telemetry
      Prismatic.Telemetry.IntelligenceFusion.track_coordination_latency(fn ->
        # NanoPubSub: <1ms latency, 100× improvement
        Prismatic.NanoPubSub.send_direct(
          :run_coordinator,
          :investigation_ui,
          message,
          # Priority routing
          :high
        )

        # DirectChannel for agent coordination: <50μs
        Prismatic.DirectChannel.broadcast(
          :investigation_agents,
          {:phase_transition, state.run_id, from_phase, to_phase}
        )
      end)

      Logger.debug("Intelligence Fusion: Phase change #{from_phase} → #{to_phase} via NanoPubSub")
    else
      # Legacy PubSub fallback (dual-mode safety)
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_run:#{state.run_id}",
        message
      )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_runs",
        {:phase_change, state.run_id, from_phase, to_phase}
      )

      Logger.debug("Legacy PubSub: Phase change #{from_phase} → #{to_phase}")
    end

    :ok
  end

  @spec broadcast_progress_update(state(), integer()) :: :ok
  defp broadcast_progress_update(state, completion_pct) do
    message =
      {:progress_update,
       %{
         run_id: state.run_id,
         phase: state.current_phase,
         completion_pct: completion_pct,
         agents_active: state.agents_active,
         artifacts_collected: state.artifacts_collected
       }}

    # Intelligence Fusion Network: Dual-mode coordination
    if Prismatic.Config.FeatureFlags.intelligence_fusion_enabled?(state.run_id) do
      # Track performance with telemetry
      Prismatic.Telemetry.IntelligenceFusion.track_coordination_latency(fn ->
        # NanoPubSub: <1ms latency for progress updates
        Prismatic.NanoPubSub.send_direct(
          :run_coordinator,
          :investigation_ui,
          message,
          # Progress updates are normal priority
          :normal
        )
      end)

      Logger.debug("Intelligence Fusion: Progress update via NanoPubSub - #{completion_pct}%")
    else
      # Legacy PubSub fallback (dual-mode safety)
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_run:#{state.run_id}",
        message
      )

      Logger.debug("Legacy PubSub: Progress update - #{completion_pct}%")
    end

    :ok
  end

  @spec broadcast_artifact_received(state(), String.t()) :: :ok
  defp broadcast_artifact_received(state, agent_id) do
    message =
      {:artifact_received,
       %{
         run_id: state.run_id,
         agent_id: agent_id,
         artifacts_collected: state.artifacts_collected
       }}

    # Intelligence Fusion Network: Dual-mode coordination
    if Prismatic.Config.FeatureFlags.intelligence_fusion_enabled?(state.run_id) do
      # Track performance with telemetry
      Prismatic.Telemetry.IntelligenceFusion.track_coordination_latency(fn ->
        # NanoPubSub: <1ms latency for artifact notifications
        Prismatic.NanoPubSub.send_direct(
          :run_coordinator,
          :investigation_ui,
          message,
          # Artifact notifications are normal priority
          :normal
        )

        # DirectChannel for agent-to-agent coordination: <50μs
        Prismatic.DirectChannel.broadcast(
          :investigation_agents,
          {:artifact_received, state.run_id, agent_id}
        )
      end)

      Logger.debug("Intelligence Fusion: Artifact received via NanoPubSub - #{agent_id}")
    else
      # Legacy PubSub fallback (dual-mode safety)
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_run:#{state.run_id}",
        message
      )

      Logger.debug("Legacy PubSub: Artifact received - #{agent_id}")
    end

    :ok
  end

  @spec broadcast_run_completed(state()) :: :ok
  defp broadcast_run_completed(state) do
    run_message =
      {:run_completed,
       %{
         run_id: state.run_id,
         agents_completed: state.agents_completed,
         artifacts_collected: state.artifacts_collected
       }}

    global_message = {:run_completed, state.run_id}

    # Intelligence Fusion Network: Dual-mode coordination
    if Prismatic.Config.FeatureFlags.intelligence_fusion_enabled?(state.run_id) do
      # Track performance with telemetry
      Prismatic.Telemetry.IntelligenceFusion.track_coordination_latency(fn ->
        # NanoPubSub: <1ms latency for completion notifications
        Prismatic.NanoPubSub.send_direct(
          :run_coordinator,
          :investigation_ui,
          run_message,
          # Run completion is high priority
          :high
        )

        # DirectChannel for agent coordination: <50μs
        Prismatic.DirectChannel.broadcast(
          :investigation_agents,
          {:run_completed, state.run_id}
        )

        # Global broadcast for dashboard
        Prismatic.NanoPubSub.send_direct(
          :run_coordinator,
          :dashboard_ui,
          global_message,
          # Global updates are high priority
          :high
        )
      end)

      Logger.info("Intelligence Fusion: Run completed via NanoPubSub - #{state.run_id}")
    else
      # Legacy PubSub fallback (dual-mode safety)
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_run:#{state.run_id}",
        run_message
      )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_runs",
        global_message
      )

      Logger.info("Legacy PubSub: Run completed - #{state.run_id}")
    end

    :ok
  end

  @spec broadcast_run_failed(state(), String.t()) :: :ok
  defp broadcast_run_failed(state, error_message) do
    run_message = {:run_failed, %{run_id: state.run_id, error: error_message}}
    global_message = {:run_failed, state.run_id, error_message}

    # Intelligence Fusion Network: Dual-mode coordination
    if Prismatic.Config.FeatureFlags.intelligence_fusion_enabled?(state.run_id) do
      # Track performance with telemetry
      Prismatic.Telemetry.IntelligenceFusion.track_coordination_latency(fn ->
        # NanoPubSub: <1ms latency for error notifications
        Prismatic.NanoPubSub.send_direct(
          :run_coordinator,
          :investigation_ui,
          run_message,
          # Run failure is critical priority
          :critical
        )

        # DirectChannel for agent coordination: <50μs
        Prismatic.DirectChannel.broadcast(
          :investigation_agents,
          {:run_failed, state.run_id, error_message}
        )

        # Global broadcast for dashboard
        Prismatic.NanoPubSub.send_direct(
          :run_coordinator,
          :dashboard_ui,
          global_message,
          # Error notifications are critical priority
          :critical
        )
      end)

      Logger.error(
        "Intelligence Fusion: Run failed via NanoPubSub - #{state.run_id}: #{error_message}"
      )
    else
      # Legacy PubSub fallback (dual-mode safety)
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_run:#{state.run_id}",
        run_message
      )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_runs",
        global_message
      )

      Logger.error("Legacy PubSub: Run failed - #{state.run_id}: #{error_message}")
    end

    :ok
  end

  @spec execute_phase_async(run_id(), phase(), state()) :: :ok
  defp execute_phase_async(run_id, phase, state) do
    Logger.info("Executing phase #{phase} asynchronously for run: #{run_id}")

    # Get run and case data
    run = Investigations.get_run!(run_id)
    case_record = Investigations.get_case!(run.case_id)

    # Build phase options
    phase_opts = %{
      identifier: case_record.identifier,
      identifier_type: case_record.identifier_type,
      case_id: case_record.id,
      agents: state.agents_active |> Enum.map(&String.to_existing_atom/1),
      reasoning_agents: [:risk_intelligence_commander, :identity_intelligence_commander],
      priority: case_record.priority
    }

    # Write phase start to MCP blackboard
    append_to_blackboard(run_id, "phase_events", %{
      event: :phase_started,
      phase: phase,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: phase_opts
    })

    # Broadcast phase start event to LiveView
    broadcast_phase_event(run_id, phase, :phase_started, %{case_id: case_record.id})

    # Execute phase in background
    Task.start(fn ->
      try do
        result =
          case phase do
            :osint_collection ->
              PhaseExecutor.execute_osint_collection(run_id, phase_opts)

            :ir_analysis ->
              # Fetch OSINT results first
              osint_results = Investigations.list_ir_results(run_id, artifact_type: :osint_data)
              PhaseExecutor.execute_ir_analysis(run_id, osint_results, phase_opts)

            :quality_validation ->
              all_results = Investigations.list_ir_results(run_id)
              PhaseExecutor.execute_quality_validation(run_id, all_results, phase_opts)

            :report_synthesis ->
              all_results = Investigations.list_ir_results(run_id)
              PhaseExecutor.execute_report_synthesis(run_id, all_results, phase_opts)

            _ ->
              Logger.warning("Unknown phase for execution: #{phase}")
              {:ok, []}
          end

        case result do
          {:ok, _data} ->
            Logger.info("Phase #{phase} execution completed successfully for run: #{run_id}")

            # Write phase completion to MCP blackboard
            append_to_blackboard(run_id, "phase_events", %{
              event: :phase_completed,
              phase: phase,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            })

            # Broadcast phase completion to LiveView
            broadcast_phase_event(run_id, phase, :phase_completed, %{case_id: case_record.id})

            # Auto-advance to next phase if not complete
            if phase != :report_synthesis do
              via = via_tuple(run_id)

              case GenServer.whereis(via) do
                nil ->
                  Logger.warning(
                    "RunCoordinator not found for run: #{run_id}, cannot auto-advance"
                  )

                pid ->
                  GenServer.cast(pid, :auto_advance)
              end
            else
              # Report synthesis complete, mark run as complete
              via = via_tuple(run_id)

              case GenServer.whereis(via) do
                nil ->
                  Logger.warning("RunCoordinator not found for run: #{run_id}")

                pid ->
                  GenServer.call(pid, :complete)
              end
            end

          {:error, reason} ->
            Logger.error("Phase #{phase} execution failed for run: #{run_id}: #{inspect(reason)}")

            # Write phase failure to MCP blackboard
            append_to_blackboard(run_id, "phase_events", %{
              event: :phase_failed,
              phase: phase,
              error: inspect(reason),
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            })

            # Broadcast phase failure to LiveView
            broadcast_phase_event(run_id, phase, :phase_failed, %{
              case_id: case_record.id,
              error: reason
            })

            # Fail the run
            via = via_tuple(run_id)

            case GenServer.whereis(via) do
              nil ->
                Logger.warning("RunCoordinator not found for run: #{run_id}, cannot fail run")

              pid ->
                GenServer.call(pid, {:fail, "Phase #{phase} failed: #{inspect(reason)}"})
            end
        end
      rescue
        error ->
          Logger.error("Phase #{phase} execution crashed for run: #{run_id}: #{inspect(error)}")

          # Broadcast crash to LiveView
          broadcast_phase_event(run_id, phase, :phase_crashed, %{
            case_id: case_record.id,
            error: error
          })

          via = via_tuple(run_id)

          case GenServer.whereis(via) do
            nil ->
              Logger.warning("RunCoordinator not found for run: #{run_id}")

            pid ->
              GenServer.call(pid, {:fail, "Phase #{phase} crashed: #{inspect(error)}"})
          end
      end
    end)

    :ok
  end

  ## MCP Blackboard Integration

  # Call MCP tool with exponential backoff retry.
  @spec call_mcp_tool_with_retry(String.t(), map(), integer()) ::
          {:ok, term()} | {:error, term()}
  defp call_mcp_tool_with_retry(tool_name, params, attempt \\ 1) do
    case call_mcp_tool(tool_name, params) do
      {:ok, result} ->
        {:ok, result}

      {:error, reason} when attempt < @mcp_max_retries ->
        delay = (@mcp_retry_delay * :math.pow(2, attempt - 1)) |> round()

        Logger.warning(
          "MCP tool #{tool_name} failed (attempt #{attempt}/#{@mcp_max_retries}), retrying in #{delay}ms: #{inspect(reason)}"
        )

        # Use receive with timeout instead of Process.sleep for interruptible backoff
        receive do
          :cancel_retry -> {:error, :retry_cancelled}
        after
          delay -> call_mcp_tool_with_retry(tool_name, params, attempt + 1)
        end

      {:error, reason} ->
        Logger.error(
          "MCP tool #{tool_name} failed after #{@mcp_max_retries} attempts: #{inspect(reason)}"
        )

        {:error, {:max_retries_exceeded, reason}}
    end
  end

  # Call MCP tool via HTTP POST.
  @spec call_mcp_tool(String.t(), map()) :: {:ok, term()} | {:error, term()}
  defp call_mcp_tool(tool_name, params) do
    payload = %{
      tool: tool_name,
      arguments: params
    }

    Logger.debug("Calling MCP tool: #{tool_name} with params: #{inspect(params)}")

    case Req.post(@mcp_server_url,
           json: payload,
           receive_timeout: @mcp_timeout,
           retry: false
         ) do
      {:ok, %Req.Response{status: 200, body: body}} ->
        Logger.debug("MCP tool #{tool_name} succeeded: #{inspect(body)}")
        {:ok, body}

      {:ok, %Req.Response{status: status, body: body}} ->
        Logger.error("MCP tool #{tool_name} failed with status #{status}: #{inspect(body)}")
        {:error, {:http_error, status, body}}

      {:error, reason} ->
        Logger.error("MCP tool #{tool_name} request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}
    end
  rescue
    error ->
      Logger.error("MCP tool #{tool_name} exception: #{inspect(error)}")
      {:error, {:exception, error}}
  end

  # Initialize MCP blackboard for run.
  @spec initialize_blackboard(run_id(), map()) :: :ok | {:error, term()}
  defp initialize_blackboard(run_id, context) do
    blackboard_key = "epistemic_run:#{run_id}"

    Logger.info("Initializing MCP blackboard for run: #{run_id}")

    case call_mcp_tool_with_retry("blackboard.create", %{
           key: blackboard_key,
           value: context,
           ttl: 3600
         }) do
      {:ok, _result} ->
        Logger.info("MCP blackboard initialized successfully for run: #{run_id}")
        :ok

      {:error, reason} ->
        Logger.error("Failed to initialize MCP blackboard for run: #{run_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Append data to MCP blackboard.
  @spec append_to_blackboard(run_id(), String.t(), term()) :: :ok | {:error, term()}
  defp append_to_blackboard(run_id, key, value) do
    blackboard_key = "epistemic_run:#{run_id}:#{key}"

    Logger.debug("Appending to MCP blackboard: #{blackboard_key}")

    case call_mcp_tool_with_retry("blackboard.append", %{
           key: blackboard_key,
           value: value
         }) do
      {:ok, _result} ->
        :ok

      {:error, reason} ->
        Logger.error("Failed to append to MCP blackboard: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Cleanup MCP blackboard for completed run (private helper)
  @spec cleanup_blackboard(run_id()) :: :ok | {:error, term()}
  defp cleanup_blackboard(run_id) do
    blackboard_key = "epistemic_run:#{run_id}"

    Logger.info("Cleaning up MCP blackboard for run: #{run_id}")

    case call_mcp_tool("blackboard.delete", %{key: blackboard_key}) do
      {:ok, _result} ->
        Logger.info("MCP blackboard cleanup successful for run: #{run_id}")
        :ok

      {:error, reason} ->
        Logger.warning(
          "MCP blackboard cleanup failed for run: #{run_id}: #{inspect(reason)} (non-critical)"
        )

        # Don't fail on cleanup errors
        :ok
    end
  end

  # Unified helper for broadcasting phase events (started, completed, failed, crashed).
  @spec broadcast_phase_event(run_id(), phase(), atom(), map()) :: :ok
  defp broadcast_phase_event(run_id, phase, event_type, extra_data \\ %{}) do
    case_message = {event_type, Map.merge(%{run_id: run_id, phase: phase}, extra_data)}

    run_message =
      {event_type, %{run_id: run_id, phase: phase} |> Map.merge(Map.drop(extra_data, [:case_id]))}

    # Determine priority based on event type
    priority =
      case event_type do
        :phase_started -> :normal
        :phase_completed -> :high
        :phase_failed -> :critical
        :phase_crashed -> :critical
      end

    # Intelligence Fusion Network: Dual-mode coordination
    if Prismatic.Config.FeatureFlags.intelligence_fusion_enabled?(run_id) do
      # Track performance with telemetry
      Prismatic.Telemetry.IntelligenceFusion.track_coordination_latency(fn ->
        # NanoPubSub: <1ms latency for phase events
        Prismatic.NanoPubSub.send_direct(
          :run_coordinator,
          :cases_ui,
          case_message,
          priority
        )

        Prismatic.NanoPubSub.send_direct(
          :run_coordinator,
          :investigation_ui,
          run_message,
          priority
        )

        # DirectChannel for agent coordination: <50μs
        Prismatic.DirectChannel.broadcast(
          :investigation_agents,
          {event_type, run_id, phase}
        )
      end)

      Logger.debug("Intelligence Fusion: #{event_type} via NanoPubSub - #{run_id}/#{phase}")
    else
      # Legacy PubSub fallback (dual-mode safety)
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "cases",
        case_message
      )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_run:#{run_id}",
        run_message
      )

      Logger.debug("Legacy PubSub: #{event_type} - #{run_id}/#{phase}")
    end

    :ok
  end

  # Normalize result_data to match IRResult schema format.
  #
  # Handles both old format (result_type, osint_data, confidence_score) and
  # new format (artifact_type, data, confidence).
  @spec normalize_result_data(map(), run_id(), String.t()) :: map()
  defp normalize_result_data(result_data, run_id, agent_id) do
    # Determine artifact_type (try new format first, then old format, default to :analysis)
    artifact_type =
      result_data[:artifact_type] ||
        result_data[:result_type] ||
        result_data["artifact_type"] ||
        result_data["result_type"] ||
        :analysis

    # Determine confidence (try new format first, then old format, default to 0.5)
    confidence =
      result_data[:confidence] ||
        result_data[:confidence_score] ||
        result_data["confidence"] ||
        result_data["confidence_score"] ||
        0.5

    # Determine data (try new format first, then construct from old format)
    data =
      cond do
        result_data[:data] ->
          result_data[:data]

        result_data["data"] ->
          result_data["data"]

        # Old format: consolidate all result fields into data
        true ->
          result_data
          |> Map.drop([:result_type, :confidence_score, "result_type", "confidence_score"])
          |> Map.drop([:artifact_type, :confidence, "artifact_type", "confidence"])
      end

    # Ensure data is a map
    data =
      if is_map(data) do
        data
      else
        %{value: data}
      end

    %{
      run_id: run_id,
      agent_id: agent_id,
      artifact_type: artifact_type,
      confidence: confidence,
      data: data,
      source: result_data[:source] || result_data["source"],
      metadata: result_data[:metadata] || result_data["metadata"] || %{}
    }
  end
end
