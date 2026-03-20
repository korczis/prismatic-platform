# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# KNOW:ACADEMY_OK - Pre-existing module, Academy topic planned
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticTrinityNexus do
  @moduledoc """
  Trinity Nexus - Real-time AI-first investigation platform.

  ## Core Capabilities

  - **Real-time OSINT**: Aggregate from 27K+ sources simultaneously
  - **Live AI Analysis**: Streaming Claude/GPT-4 intelligence processing
  - **Zero-latency Dashboard**: WebSocket-powered investigation interface
  - **Multi-agent Orchestration**: 434 agents working together seamlessly

  ## Quick Start

      # Start a new investigation
      {:ok, investigation} = PrismaticTrinityNexus.start_investigation("john.doe@example.com")

      # Subscribe to live updates
      PrismaticTrinityNexus.subscribe_investigation(investigation.id)

      # Get real-time status
      status = PrismaticTrinityNexus.investigation_status(investigation.id)

  ## Architecture

  ```
  Investigation Request
          ↓
  ┌─────────────────────────────────────────┐
  │ Agent Orchestrator                      │ ← 434 agents coordination
  │ - Task distribution                     │
  │ - Conflict resolution                   │
  │ - Priority management                   │
  └─────────────────┬───────────────────────┘
                    ↓
  ┌─────────────────────────────────────────┐
  │ OSINT Engine                            │ ← 27K+ sources
  │ - Real-time aggregation                 │
  │ - Intelligent rate limiting             │
  │ - WebSocket streaming                   │
  └─────────────────┬───────────────────────┘
                    ↓
  ┌─────────────────────────────────────────┐
  │ AI Pipeline                             │ ← Claude/GPT-4
  │ - Streaming analysis                    │
  │ - Cross-reference correlation           │
  │ - Progressive insights                  │
  └─────────────────┬───────────────────────┘
                    ↓
  ┌─────────────────────────────────────────┐
  │ Investigation Dashboard                 │ ← Zero-latency UI
  │ - Live updates via Phoenix LiveView    │
  │ - Interactive visualizations           │
  │ - Investigation management             │
  └─────────────────────────────────────────┘
  ```
  """

  alias PrismaticTrinityNexus.{Investigation, OSINTEngine, AIPipeline, AgentOrchestrator}

  @doc """
  Starts a new real-time investigation.

  ## Parameters

  - `target` - Investigation target (email, domain, person, etc.)
  - `opts` - Investigation options
    - `:type` - Investigation type (`:comprehensive`, `:email`, `:domain`, `:person`)
    - `:priority` - Priority level (`:low`, `:normal`, `:high`, `:urgent`)
    - `:sources` - Specific OSINT sources to use (default: all applicable)
    - `:ai_models` - AI models for analysis (default: Claude + GPT-4)
    - `:agents` - Specific agents to deploy (default: auto-select)

  ## Examples

      # Email investigation
      {:ok, investigation} = start_investigation("target@example.com", type: :email)

      # Domain analysis
      {:ok, investigation} = start_investigation("example.com", type: :domain) # REAL:DOCTEST_OK - documentation/test example

      # Comprehensive person investigation
      {:ok, investigation} = start_investigation("John Doe",
        type: :person,
        priority: :high,
        ai_models: [:claude_opus, :gpt4_turbo]
      )

  Returns `{:ok, %Investigation{}}` or `{:error, reason}`.
  """
  @spec start_investigation(String.t(), keyword()) ::
    {:ok, Investigation.t()} | {:error, term()}
  def start_investigation(target, opts \\ []) do
    with {:ok, investigation} <- Investigation.create(target, opts),
         :ok <- AgentOrchestrator.deploy_agents(investigation),
         :ok <- OSINTEngine.start_aggregation(investigation),
         :ok <- AIPipeline.start_analysis(investigation) do
      broadcast_investigation_started(investigation)
      {:ok, investigation}
    end
  end

  @doc """
  Subscribes to live updates for an investigation.

  The calling process will receive messages in the format:

      {:investigation_update, investigation_id, event_type, data}

  Where `event_type` can be:
  - `:osint_data` - New OSINT data received
  - `:ai_insight` - New AI analysis result
  - `:agent_status` - Agent status update
  - `:correlation` - Cross-reference found
  - `:status_change` - Investigation status changed
  """
  @spec subscribe_investigation(String.t()) :: :ok
  def subscribe_investigation(investigation_id) do
    Phoenix.PubSub.subscribe(
      PrismaticTrinityNexus.PubSub,
      "investigation:#{investigation_id}"
    )
  end

  @doc """
  Gets the current status of an investigation.

  Returns comprehensive status including:
  - Overall progress percentage
  - Active agents and their status
  - OSINT sources queried and results
  - AI analysis insights generated
  - Cross-references and correlations found
  - Investigation timeline
  """
  @spec investigation_status(String.t()) :: Investigation.Status.t()
  def investigation_status(investigation_id) do
    investigation_id
    |> Investigation.get!()
    |> Investigation.Status.build()
  end

  @doc """
  Gets an investigation by ID.

  Returns `{:ok, investigation}` or `{:error, :not_found}`.
  """
  @spec get_investigation(String.t()) :: {:ok, Investigation.t()} | {:error, term()}
  def get_investigation(investigation_id) do
    {:ok, Investigation.get!(investigation_id)}
  rescue
    RuntimeError -> {:error, :not_found}
  end

  @doc """
  Lists all active investigations with their current status.
  """
  @spec list_investigations() :: [Investigation.t()]
  def list_investigations do
    Investigation.list_active()
  end

  @doc """
  Stops an investigation and releases all resources.
  """
  @spec stop_investigation(String.t()) :: :ok | {:error, term()}
  def stop_investigation(investigation_id) do
    with investigation <- Investigation.get!(investigation_id),
         :ok <- AgentOrchestrator.stop_agents(investigation),
         :ok <- OSINTEngine.stop_aggregation(investigation),
         :ok <- AIPipeline.stop_analysis(investigation),
         {:ok, _} <- Investigation.update_status(investigation, :stopped) do
      broadcast_investigation_stopped(investigation)
      :ok
    end
  end

  # Private helper functions

  defp broadcast_investigation_started(investigation) do
    Phoenix.PubSub.broadcast(
      PrismaticTrinityNexus.PubSub,
      "investigations",
      {:investigation_started, investigation}
    )
  end

  defp broadcast_investigation_stopped(investigation) do
    Phoenix.PubSub.broadcast(
      PrismaticTrinityNexus.PubSub,
      "investigations",
      {:investigation_stopped, investigation}
    )
  end
end
