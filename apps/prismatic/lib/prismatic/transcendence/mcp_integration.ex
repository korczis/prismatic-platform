defmodule Prismatic.Transcendence.MCPIntegration do
  @moduledoc """
  MCP INTEGRATION - Transcendence Metrics for Agent Coordination

  This module provides MCP (Model Context Protocol) integration for the
  transcendence metrics system, enabling AI agents to:

  1. Query current transcendence scores
  2. Record innovation events
  3. Track emergence patterns
  4. Monitor synthesis success
  5. Receive real-time metric updates

  ## MCP Topics

  - `transcendence:score` - Current transcendence score
  - `transcendence:innovation` - Innovation event recording
  - `transcendence:emergence` - Emergence pattern tracking
  - `transcendence:synthesis` - Cross-domain synthesis metrics
  - `transcendence:dashboard` - Full dashboard state

  ## Blackboard Integration

  Transcendence metrics are published to the MCP Blackboard for
  coordination between agents:

      # Read current score
      {:ok, score} = Prismatic.MCP.Blackboard.get("transcendence", "current_score")

      # Read component breakdown
      {:ok, breakdown} = Prismatic.MCP.Blackboard.get("transcendence", "components")

  ## Usage

      # Start MCP integration
      {:ok, _pid} = Prismatic.Transcendence.MCPIntegration.start_link()

      # Publish current metrics to blackboard
      :ok = Prismatic.Transcendence.MCPIntegration.publish_to_blackboard()

      # Get MCP-formatted metrics
      {:ok, metrics} = Prismatic.Transcendence.MCPIntegration.get_mcp_metrics()

  """

  use GenServer
  require Logger

  alias Prismatic.Transcendence.Dashboard
  alias Prismatic.Transcendence.Metrics

  @vsn "1.0.0"

  # Configuration
  @blackboard_publish_interval_ms 60_000
  @blackboard_namespace "transcendence"

  defstruct [
    :last_publish,
    :publish_count,
    :error_count
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the MCP Integration service.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get transcendence metrics formatted for MCP consumption.
  """
  @spec get_mcp_metrics() :: {:ok, map()} | {:error, term()}
  def get_mcp_metrics do
    GenServer.call(__MODULE__, :get_mcp_metrics, 10_000)
  end

  @doc """
  Publish current metrics to MCP Blackboard.
  """
  @spec publish_to_blackboard() :: :ok | {:error, term()}
  def publish_to_blackboard do
    GenServer.call(__MODULE__, :publish_to_blackboard, 10_000)
  end

  @doc """
  Record an innovation event via MCP.
  """
  @spec record_innovation(map()) :: :ok | {:error, term()}
  def record_innovation(event) do
    GenServer.cast(__MODULE__, {:record_innovation, event})
  end

  @doc """
  Record an emergence pattern via MCP.
  """
  @spec record_emergence(map()) :: :ok | {:error, term()}
  def record_emergence(pattern) do
    GenServer.cast(__MODULE__, {:record_emergence, pattern})
  end

  @doc """
  Record a synthesis success via MCP.
  """
  @spec record_synthesis(map()) :: :ok | {:error, term()}
  def record_synthesis(synthesis) do
    GenServer.cast(__MODULE__, {:record_synthesis, synthesis})
  end

  @doc """
  Get integration status.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("[Transcendence.MCPIntegration] Initializing MCP integration")

    state = %__MODULE__{
      last_publish: nil,
      publish_count: 0,
      error_count: 0
    }

    # Schedule periodic blackboard publishing
    schedule_blackboard_publish()

    # Perform initial publish
    updated_state = do_publish_to_blackboard(state)

    {:ok, updated_state}
  end

  @impl true
  def handle_call(:get_mcp_metrics, _from, state) do
    metrics = build_mcp_metrics()
    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call(:publish_to_blackboard, _from, state) do
    updated_state = do_publish_to_blackboard(state)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      last_publish: state.last_publish,
      publish_count: state.publish_count,
      error_count: state.error_count,
      health: if(state.error_count < 5, do: :healthy, else: :degraded)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_cast({:record_innovation, event}, state) do
    Metrics.record_innovation_event(event)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:record_emergence, pattern}, state) do
    Metrics.record_emergence_pattern(pattern)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:record_synthesis, synthesis}, state) do
    # Record synthesis event
    Metrics.record_innovation_event(%{
      type: :synthesis,
      domain: :cross_domain,
      magnitude: Map.get(synthesis, :success_rate, 0.0),
      description: "Cross-domain synthesis completed",
      autonomous: true
    })

    {:noreply, state}
  end

  @impl true
  def handle_info(:publish_to_blackboard, state) do
    schedule_blackboard_publish()
    updated_state = do_publish_to_blackboard(state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[Transcendence.MCPIntegration] Unhandled message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp schedule_blackboard_publish do
    Process.send_after(self(), :publish_to_blackboard, @blackboard_publish_interval_ms)
  end

  defp build_mcp_metrics do
    # Get transcendence score
    score_data =
      case Metrics.get_transcendence_score() do
        {:ok, score} -> score
        _ -> %{total: 100.0, baseline: 100.0}
      end

    # Get component breakdown
    breakdown_data =
      case Metrics.get_component_breakdown() do
        {:ok, breakdown} -> breakdown
        _ -> %{}
      end

    # Get dashboard overview
    overview_data =
      case Dashboard.get_overview() do
        {:ok, overview} -> overview
        _ -> %{}
      end

    %{
      namespace: @blackboard_namespace,
      version: @vsn,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      metrics: %{
        transcendence_score: %{
          total: score_data.total,
          baseline: score_data.baseline,
          innovation_velocity: Map.get(score_data, :innovation_velocity, 0.0),
          emergence_complexity: Map.get(score_data, :emergence_complexity, 0.0),
          meta_intelligence: Map.get(score_data, :meta_intelligence, 0.0),
          cross_domain_synthesis: Map.get(score_data, :cross_domain_synthesis, 0.0)
        },
        components: breakdown_data,
        status: Map.get(overview_data, :status, :unknown),
        trend: Map.get(overview_data, :trend, :unknown)
      },
      actions: %{
        record_innovation: "POST /api/mcp/transcendence/innovation",
        record_emergence: "POST /api/mcp/transcendence/emergence",
        record_synthesis: "POST /api/mcp/transcendence/synthesis",
        get_dashboard: "GET /api/mcp/transcendence/dashboard"
      }
    }
  end

  defp do_publish_to_blackboard(state) do
    metrics = build_mcp_metrics()

    try do
      # Publish to MCP Blackboard using safe wrapper
      publish_result =
        with {:ok, _} <-
               PrismaticKernel.MCPSafe.blackboard_put(@blackboard_namespace, "current_score", %{
                 total: metrics.metrics.transcendence_score.total,
                 timestamp: metrics.timestamp
               }),
             {:ok, _} <-
               PrismaticKernel.MCPSafe.blackboard_put(@blackboard_namespace, "components", %{
                 innovation_velocity: metrics.metrics.transcendence_score.innovation_velocity,
                 emergence_complexity: metrics.metrics.transcendence_score.emergence_complexity,
                 meta_intelligence: metrics.metrics.transcendence_score.meta_intelligence,
                 cross_domain_synthesis:
                   metrics.metrics.transcendence_score.cross_domain_synthesis
               }),
             {:ok, _} <-
               PrismaticKernel.MCPSafe.blackboard_put(
                 @blackboard_namespace,
                 "full_metrics",
                 metrics
               ) do
          :ok
        else
          {:error, :mcp_disabled} -> :disabled
          {:error, :blackboard_not_running} -> :disabled
          {:error, _reason} -> :error
        end

      case publish_result do
        :ok ->
          Logger.debug("[Transcendence.MCPIntegration] Published metrics to blackboard")

          %{
            state
            | last_publish: DateTime.utc_now() |> DateTime.truncate(:second),
              publish_count: state.publish_count + 1
          }

        :disabled ->
          Logger.debug("[Transcendence.MCPIntegration] MCP disabled, skipping blackboard publish")

          %{
            state
            | last_publish: DateTime.utc_now() |> DateTime.truncate(:second),
              publish_count: state.publish_count + 1
          }

        :error ->
          Logger.warning(
            "[Transcendence.MCPIntegration] Blackboard publish failed (module not available)"
          )

          %{state | error_count: state.error_count + 1}
      end
    rescue
      e ->
        Logger.error("[Transcendence.MCPIntegration] Blackboard publish error: #{inspect(e)}")
        %{state | error_count: state.error_count + 1}
    end
  end
end
