defmodule Prismatic.SessionContext.MycelialCoordinator do
  @moduledoc """
  Mycelial coordination layer for SessionContext OSINT investigations.

  This module integrates SessionContext with the Mycelium network, enabling:
  - Real-time signal propagation for investigation events
  - Agent Society coordination for multi-agent investigations
  - MCP blackboard synchronization for cross-instance coordination
  - Telemetry for performance monitoring and observability

  ## Architecture

  ```
  SessionContext
       ↓
  MycelialCoordinator (coordination hub)
       ↓
       ├─→ Mycelium.Signals (event broadcasting)
       ├─→ Mycelium.AgentSociety (agent allocation)
       ├─→ MCP.Blackboard (state synchronization)
       └─→ Telemetry (observability)
  ```

  ## Signal Types

  Investigation lifecycle signals:
  - `:investigation_started` - New investigation created
  - `:investigation_progress` - Progress update (phase change, percentage)
  - `:investigation_completed` - Investigation successfully completed
  - `:investigation_failed` - Investigation failed with error

  Agent coordination signals:
  - `:agents_requested` - Request agent allocation for investigation
  - `:agents_allocated` - Agents successfully allocated
  - `:agent_result_ready` - Individual agent completed its work

  Detection signals:
  - `:artifact_collected` - New artifact added to detection state
  - `:signal_detected` - New signal detected by Detection Engine

  ## Usage

      # Initialize investigation coordination
      {:ok, ctx} = SessionContext.create(:email, "target@example.com")
      :ok = MycelialCoordinator.start_investigation(ctx)

      # Signal progress updates
      :ok = MycelialCoordinator.update_progress(ctx, 50, "detection_phase")

      # Request agent allocation
      {:ok, agents} = MycelialCoordinator.request_agents(ctx, [:email, :domain_intel])

      # Report agent completion
      :ok = MycelialCoordinator.agent_completed(ctx, "email-osint", result)

      # Complete investigation
      :ok = MycelialCoordinator.complete_investigation(ctx)

  ## MCP Integration

  Each investigation creates a blackboard frame for coordination:
  - Key: `investigation:<session_id>`
  - Contains: Agent assignments, intermediate results, coordination state

  ## Performance

  - Signal propagation: <100ms
  - Agent allocation: <500ms
  - Blackboard sync: <50ms
  - Total coordination overhead: <150ms per operation
  """

  require Logger
  alias Prismatic.SessionContext
  alias Prismatic.Mycelium.{Signals, AgentSociety}
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  ## Investigation Lifecycle

  @doc """
  Start investigation coordination.

  Emits `:investigation_started` signal and initializes MCP blackboard frame.
  """
  @spec start_investigation(SessionContext.t()) :: :ok | {:error, term()}
  def start_investigation(%SessionContext{} = ctx) do
    # Create blackboard frame for investigation
    blackboard_key = "investigation:#{ctx.id}"

    case MCPClient.store(blackboard_key, %{
           session_id: ctx.id,
           investigation_type: ctx.investigation_type,
           identifier: ctx.identifier,
           status: :started,
           started_at: DateTime.utc_now(),
           agents: [],
           results: []
         }) do
      {:ok, _} ->
        # Emit mycelial signal
        Signals.emit(:investigation_started, :moderate, %{
          session_id: ctx.id,
          investigation_type: ctx.investigation_type,
          identifier: ctx.identifier,
          priority: Map.get(ctx.metadata, "priority", :normal),
          tags: ctx.tags
        })

        # Emit telemetry
        emit_telemetry([:investigation, :started], %{session_id: ctx.id}, %{
          investigation_type: ctx.investigation_type,
          tags: ctx.tags
        })

        Logger.info(
          "Investigation started: #{ctx.investigation_type} investigation for #{ctx.identifier}",
          session_id: ctx.id
        )

        :ok

      {:error, reason} ->
        Logger.error("Failed to initialize investigation blackboard: #{inspect(reason)}",
          session_id: ctx.id
        )

        {:error, reason}
    end
  end

  @doc """
  Update investigation progress.

  Broadcasts progress to mycelial network and updates blackboard state.
  """
  @spec update_progress(SessionContext.t(), integer(), String.t()) :: :ok | {:error, term()}
  def update_progress(%SessionContext{} = ctx, percentage, phase)
      when is_integer(percentage) and is_binary(phase) do
    blackboard_key = "investigation:#{ctx.id}"

    # Update blackboard
    case MCPClient.patch(blackboard_key, %{
           status: :running,
           progress: percentage,
           current_phase: phase,
           updated_at: DateTime.utc_now()
         }) do
      {:ok, _} ->
        # Emit progress signal
        Signals.emit(:investigation_progress, :subtle, %{
          session_id: ctx.id,
          progress: percentage,
          phase: phase
        })

        # Emit telemetry
        emit_telemetry(
          [:investigation, :progress],
          %{progress_percentage: percentage},
          %{
            session_id: ctx.id,
            phase: phase
          }
        )

        :ok

      {:error, reason} ->
        Logger.warning("Failed to update investigation progress: #{inspect(reason)}",
          session_id: ctx.id
        )

        {:error, reason}
    end
  end

  @doc """
  Complete investigation.

  Emits completion signal and archives blackboard state.
  """
  @spec complete_investigation(SessionContext.t()) :: :ok | {:error, term()}
  def complete_investigation(%SessionContext{} = ctx) do
    blackboard_key = "investigation:#{ctx.id}"

    # Update final status
    case MCPClient.patch(blackboard_key, %{
           status: :completed,
           completed_at: DateTime.utc_now(),
           duration_ms: ctx.duration_ms
         }) do
      {:ok, _} ->
        # Emit completion signal
        Signals.emit(:investigation_completed, :strong, %{
          session_id: ctx.id,
          investigation_type: ctx.investigation_type,
          duration_ms: ctx.duration_ms,
          results_count: length(Map.get(ctx.detection_state, "artifacts", []))
        })

        # Emit telemetry
        emit_telemetry(
          [:investigation, :completed],
          %{duration_ms: ctx.duration_ms || 0},
          %{
            session_id: ctx.id,
            investigation_type: ctx.investigation_type
          }
        )

        Logger.info("Investigation completed successfully",
          session_id: ctx.id,
          duration_ms: ctx.duration_ms
        )

        :ok

      {:error, reason} ->
        Logger.error("Failed to complete investigation: #{inspect(reason)}",
          session_id: ctx.id
        )

        {:error, reason}
    end
  end

  @doc """
  Fail investigation with error.

  Emits failure signal and records error in blackboard.
  """
  @spec fail_investigation(SessionContext.t(), String.t()) :: :ok | {:error, term()}
  def fail_investigation(%SessionContext{} = ctx, error_message) do
    blackboard_key = "investigation:#{ctx.id}"

    # Update error status
    case MCPClient.patch(blackboard_key, %{
           status: :failed,
           error_message: error_message,
           failed_at: DateTime.utc_now()
         }) do
      {:ok, _} ->
        # Emit failure signal
        Signals.emit(:investigation_failed, :critical, %{
          session_id: ctx.id,
          error_message: error_message,
          investigation_type: ctx.investigation_type
        })

        # Emit telemetry
        emit_telemetry(
          [:investigation, :failed],
          %{},
          %{
            session_id: ctx.id,
            error_message: error_message
          }
        )

        Logger.error("Investigation failed: #{error_message}", session_id: ctx.id)

        :ok

      {:error, reason} ->
        Logger.error("Failed to record investigation failure: #{inspect(reason)}",
          session_id: ctx.id
        )

        {:error, reason}
    end
  end

  ## Agent Coordination

  @doc """
  Request agent allocation for investigation.

  Queries Agent Society for available agents matching required capabilities.

  Returns list of allocated agent IDs.
  """
  @spec request_agents(SessionContext.t(), [atom()]) ::
          {:ok, [String.t()]} | {:error, term()}
  def request_agents(%SessionContext{} = ctx, capabilities) when is_list(capabilities) do
    # Emit agent request signal
    Signals.emit(:agents_requested, :moderate, %{
      session_id: ctx.id,
      capabilities: capabilities,
      investigation_type: ctx.investigation_type
    })

    # Query Agent Society for matching agents
    allocated_agents =
      capabilities
      |> Enum.flat_map(fn capability ->
        case AgentSociety.agents_for_capability(capability) do
          {:ok, agents} -> agents
          {:error, _} -> []
        end
      end)
      |> Enum.uniq()

    if Enum.empty?(allocated_agents) do
      Logger.warning("No agents available for capabilities: #{inspect(capabilities)}",
        session_id: ctx.id
      )

      {:error, :no_agents_available}
    else
      # Update blackboard with agent assignments
      blackboard_key = "investigation:#{ctx.id}"

      case MCPClient.patch(blackboard_key, %{
             agents: allocated_agents,
             agent_allocation_at: DateTime.utc_now()
           }) do
        {:ok, _} ->
          # Emit allocation signal
          Signals.emit(:agents_allocated, :moderate, %{
            session_id: ctx.id,
            agents: allocated_agents,
            count: length(allocated_agents)
          })

          # Emit telemetry
          emit_telemetry(
            [:agents, :allocated],
            %{agent_count: length(allocated_agents)},
            %{
              session_id: ctx.id,
              capabilities: capabilities
            }
          )

          Logger.info("Allocated #{length(allocated_agents)} agents for investigation",
            session_id: ctx.id,
            agents: allocated_agents
          )

          {:ok, allocated_agents}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Report agent completion with result.

  Stores agent result in blackboard and emits signal for aggregation.
  """
  @spec agent_completed(SessionContext.t(), String.t(), map()) :: :ok | {:error, term()}
  def agent_completed(%SessionContext{} = ctx, agent_id, result)
      when is_binary(agent_id) and is_map(result) do
    blackboard_key = "investigation:#{ctx.id}"

    # Append agent result
    case MCPClient.append(blackboard_key, "results", %{
           agent_id: agent_id,
           result: result,
           completed_at: DateTime.utc_now()
         }) do
      {:ok, _} ->
        # Emit result ready signal
        Signals.emit(:agent_result_ready, :moderate, %{
          session_id: ctx.id,
          agent_id: agent_id,
          result_size: map_size(result)
        })

        # Emit telemetry
        emit_telemetry(
          [:agent, :completed],
          %{result_size: map_size(result)},
          %{
            session_id: ctx.id,
            agent_id: agent_id
          }
        )

        Logger.debug("Agent #{agent_id} completed work", session_id: ctx.id)

        :ok

      {:error, reason} ->
        Logger.error("Failed to record agent result: #{inspect(reason)}",
          session_id: ctx.id,
          agent_id: agent_id
        )

        {:error, reason}
    end
  end

  ## Detection Integration

  @doc """
  Report artifact collection.

  Emits signal for new artifact added to detection state.
  """
  @spec artifact_collected(SessionContext.t(), map()) :: :ok
  def artifact_collected(%SessionContext{} = ctx, artifact) when is_map(artifact) do
    # Emit artifact signal
    Signals.emit(:artifact_collected, :subtle, %{
      session_id: ctx.id,
      artifact_type: Map.get(artifact, :type, :unknown),
      source: Map.get(artifact, :source, :unknown)
    })

    # Emit telemetry
    emit_telemetry(
      [:detection, :artifact],
      %{artifact_count: 1},
      %{
        session_id: ctx.id,
        artifact_type: Map.get(artifact, :type, :unknown)
      }
    )

    :ok
  end

  @doc """
  Report signal detection.

  Emits signal for new detection engine signal.
  """
  @spec signal_detected(SessionContext.t(), map()) :: :ok
  def signal_detected(%SessionContext{} = ctx, signal) when is_map(signal) do
    # Emit detection signal
    Signals.emit(:signal_detected, :subtle, %{
      session_id: ctx.id,
      signal_type: Map.get(signal, :type, :unknown),
      severity: Map.get(signal, :severity, :low)
    })

    # Emit telemetry
    emit_telemetry(
      [:detection, :signal],
      %{signal_count: 1},
      %{
        session_id: ctx.id,
        signal_type: Map.get(signal, :type, :unknown)
      }
    )

    :ok
  end

  ## MCP Blackboard Operations

  @doc """
  Get investigation state from blackboard.

  Returns current coordination state including agents and results.
  """
  @spec get_blackboard_state(SessionContext.t()) :: {:ok, map()} | {:error, term()}
  def get_blackboard_state(%SessionContext{} = ctx) do
    blackboard_key = "investigation:#{ctx.id}"
    MCPClient.retrieve(blackboard_key)
  end

  @doc """
  Clear investigation blackboard (cleanup after completion).
  """
  @spec clear_blackboard(SessionContext.t()) :: :ok | {:error, term()}
  def clear_blackboard(%SessionContext{} = ctx) do
    blackboard_key = "investigation:#{ctx.id}"

    case MCPClient.delete(blackboard_key) do
      {:ok, _} ->
        Logger.debug("Cleared investigation blackboard", session_id: ctx.id)
        :ok

      {:error, reason} ->
        Logger.warning("Failed to clear investigation blackboard: #{inspect(reason)}",
          session_id: ctx.id
        )

        {:error, reason}
    end
  end

  ## Telemetry

  @spec emit_telemetry([atom()], map(), map()) :: :ok
  defp emit_telemetry(event_name, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :session_context] ++ event_name,
      measurements,
      metadata
    )

    :ok
  end
end
