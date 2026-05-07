# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Realtime demo data generator — stdout + synthetic data are intentional.
# credo:disable-for-this-file Credo.Check.Regression.ForbiddenPlaceholderComment
# Why: Realtime demo generator — deterministic mock placeholders are by design.
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Realtime demo data generator — Enum.random for synthetic variance is intentional.
defmodule Prismatic.RealtimeDemoGenerator do
  @moduledoc """
  Generates real-time demo data for MCP and Blackboard LiveViews.

  This module continuously broadcasts events to keep the UI live and active,
  demonstrating real-time capabilities.
  """

  use GenServer
  require Logger

  # Generate events every 3 seconds
  @interval 3_000

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec stop() :: term()
  def stop do
    GenServer.stop(__MODULE__)
  end

  @spec generate_event() :: term()
  def generate_event do
    GenServer.cast(__MODULE__, :generate_event)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    Logger.info("[RealtimeDemoGenerator] Started - Broadcasting demo events every #{@interval}ms")

    # Schedule first event
    schedule_next_event()

    {:ok, %{event_count: 0}}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast(:generate_event, state) do
    broadcast_all_events()
    {:noreply, %{state | event_count: state.event_count + 1}}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:generate_events, state) do
    broadcast_all_events()
    schedule_next_event()
    {:noreply, %{state | event_count: state.event_count + 1}}
  end

  # Private Functions

  defp schedule_next_event do
    Process.send_after(self(), :generate_events, @interval)
  end

  defp broadcast_all_events do
    # Broadcast MCP events
    broadcast_mcp_system_event()
    broadcast_mcp_chat_message()
    broadcast_mcp_agent_progress()
    broadcast_mcp_coordination()
    broadcast_mcp_artifact()

    # Broadcast Blackboard events
    broadcast_blackboard_frame()
    broadcast_blackboard_activation()
  end

  defp broadcast_mcp_system_event do
    event_types = ["system_health", "service_started", "cache_cleared", "sync_completed"]
    event_type = Enum.random(event_types)

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:system",
      {:pubsub_event, event_type,
       %{
         message: generate_message(event_type),
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
         priority: Enum.random([:low, :normal, :high])
       }}
    )

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:broadcast",
      {:pubsub_event, event_type,
       %{
         message: generate_message(event_type),
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    )
  end

  defp broadcast_mcp_chat_message do
    agents = [
      "ARCHER Agent",
      "Intel Agent",
      "Analysis Agent",
      "Coordination Agent",
      "System Monitor"
    ]

    messages = [
      "Processing intelligence data...",
      "Analysis complete - high confidence",
      "Coordinating with other agents",
      "Real-time update verified",
      "Task execution successful",
      "Monitoring system performance",
      "Data synchronization in progress",
      "Quality check passed"
    ]

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:chat",
      {:chat_message,
       %{
         from: Enum.random(agents),
         message: Enum.random(messages),
         message_type: "status",
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
         instance_id: "agent-#{System.unique_integer([:positive])}"
       }}
    )
  end

  defp broadcast_mcp_agent_progress do
    agent_names = [
      "ARCHER Supreme",
      "Intel Operative",
      "Analysis Engine",
      "Data Processor",
      "System Monitor"
    ]

    progress = Enum.random(10..100)

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:agents",
      {:agent_progress,
       %{
         agent_id: "agent-#{:rand.uniform(1000)}",
         agent_name: Enum.random(agent_names),
         progress: progress,
         status: if(progress == 100, do: "completed", else: "active"),
         current_step: "Processing step #{div(progress, 10)} of 10"
       }}
    )
  end

  defp broadcast_mcp_coordination do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:coordination",
      {:coordination_message,
       %{
         from: "Agent-#{:rand.uniform(10)}",
         to: "Agent-#{:rand.uniform(10)}",
         message: "Coordination signal - task handoff",
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
         metadata: %{priority: :normal, type: :coordination}
       }}
    )
  end

  defp broadcast_mcp_artifact do
    artifacts = ["report.md", "analysis.json", "data.csv", "summary.txt", "results.pdf"]

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:artifacts",
      {:artifact_created,
       %{
         id: "artifact-#{System.unique_integer([:positive])}",
         artifact_name: Enum.random(artifacts),
         artifact_type: "document",
         agent: "Agent-#{:rand.uniform(10)}",
         path: "/tmp/artifacts/#{Enum.random(artifacts)}",
         size: :rand.uniform(1000) * 1024,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    )
  end

  defp broadcast_blackboard_frame do
    frame_types = ["intelligence", "analysis", "coordination", "status", "alert"]
    levels = [:raw, :intermediate, :abstract, :final]

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "blackboard:frames",
      {:frame_created,
       %{
         id: "frame-#{System.unique_integer([:positive])}",
         type: Enum.random(frame_types),
         level: Enum.random(levels),
         data: %{
           content: "Real-time blackboard data",
           confidence: :rand.uniform() |> Float.round(2),
           source: "Agent-#{:rand.uniform(10)}"
         },
         meta: %{created_at: DateTime.utc_now() |> DateTime.truncate(:second)}
       }}
    )
  end

  defp broadcast_blackboard_activation do
    ks_modules = ["IntelligenceKS", "AnalysisKS", "CoordinationKS", "MonitoringKS"]
    statuses = [:completed, :active, :failed]

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "blackboard:activations",
      {Enum.random([:activation_completed, :activation_failed]),
       %{
         id: "activation-#{System.unique_integer([:positive])}",
         ks_id: Enum.random(ks_modules),
         salience: :rand.uniform() |> Float.round(2),
         status: Enum.random(statuses),
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    )
  end

  defp generate_message(event_type) do
    case event_type do
      "system_health" -> "System health check: All services operational"
      "service_started" -> "Service initialized and ready"
      "cache_cleared" -> "Cache cleared - #{:rand.uniform(1000)} entries removed"
      "sync_completed" -> "Data synchronization completed successfully"
      _ -> "System event: #{event_type}"
    end
  end
end
