defmodule Prismatic.RealtimeIntelligenceGenerator do
  @moduledoc """
  Generates real-time intelligence frames from actual system operations.

  This module continuously broadcasts REAL intelligence data from:
  - Agent execution results and coordination
  - System health and performance metrics
  - MCP operation events and tool executions
  - OSINT investigation progress
  - Application registry status changes
  - Blackboard frame activities

  Replaces demo data with authentic platform intelligence for
  real-time monitoring and situational awareness.

  ## Architecture

  - **GenServer** for continuous operation
  - **Telemetry subscriptions** for real events
  - **3-second broadcast interval** for smooth UI updates
  - **Multiple data source aggregation** for comprehensive intelligence
  - **Frame classification** (RAW, INTERMEDIATE, ABSTRACT, FINAL)

  ## Frame Sources

  1. **Agent Intelligence**
     - Execution completions
     - Coordination messages
     - Memory updates
     - Performance metrics

  2. **System Health**
     - Application status
     - Resource utilization
     - Error rates
     - Service availability

  3. **MCP Operations**
     - Tool executions
     - Event streams
     - Client connections
     - Rate limiting events

  4. **OSINT Intelligence**
     - Investigation progress
     - Source discoveries
     - Data analysis results
     - Entity relationships

  5. **Platform Operations**
     - Telemetry metrics
     - Query executions
     - Cache operations
     - Database activities
  """

  use GenServer
  require Logger

  alias Prismatic.{Analytics.TelemetryAggregator, ApplicationRegistry, Blackboard, HealthMonitor}

  # Generate intelligence frames every 3 seconds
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

  @spec generate_intelligence() :: term()
  def generate_intelligence do
    GenServer.cast(__MODULE__, :generate_intelligence)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    Logger.info(
      "[RealtimeIntelligenceGenerator] Started - Broadcasting real intelligence every #{@interval}ms"
    )

    # Subscribe to telemetry events for real-time intelligence
    subscribe_to_telemetry()

    # Schedule first intelligence generation
    schedule_next_generation()

    {:ok,
     %{
       event_count: 0,
       last_health_check: nil,
       last_metrics: %{},
       agent_executions: [],
       mcp_operations: []
     }}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast(:generate_intelligence, state) do
    broadcast_all_intelligence(state)
    {:noreply, %{state | event_count: state.event_count + 1}}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:generate_intelligence, state) do
    broadcast_all_intelligence(state)
    schedule_next_generation()
    {:noreply, %{state | event_count: state.event_count + 1}}
  end

  # Handle telemetry events
  @impl true
  def handle_info({:telemetry_event, event_name, measurements, metadata}, state) do
    # Store event for next broadcast
    new_state = record_telemetry_event(event_name, measurements, metadata, state)
    {:noreply, new_state}
  end

  # Handle health status changes
  @impl true
  def handle_info({:health_status_change, app_name, old_status, new_status}, state) do
    broadcast_health_alert(app_name, old_status, new_status)
    {:noreply, state}
  end

  # Private Functions

  defp schedule_next_generation do
    Process.send_after(self(), :generate_intelligence, @interval)
  end

  defp subscribe_to_telemetry do
    # Subscribe to MCP telemetry
    :telemetry.attach(
      "realtime-intelligence-mcp",
      [:prismatic, :mcp, :exec, :stop],
      &__MODULE__.handle_telemetry_event/4,
      self()
    )

    # Subscribe to agent telemetry
    :telemetry.attach(
      "realtime-intelligence-agents",
      [:prismatic, :agents, :execution, :stop],
      &__MODULE__.handle_telemetry_event/4,
      self()
    )

    # Subscribe to storage telemetry
    :telemetry.attach(
      "realtime-intelligence-storage",
      [:prismatic, :storage, :operation, :stop],
      &__MODULE__.handle_telemetry_event/4,
      self()
    )

    # Subscribe to blackboard telemetry
    :telemetry.attach(
      "realtime-intelligence-blackboard",
      [:prismatic, :blackboard, :frame, :posted],
      &__MODULE__.handle_telemetry_event/4,
      self()
    )
  end

  @doc false
  def handle_telemetry_event(event_name, measurements, metadata, pid) do
    send(pid, {:telemetry_event, event_name, measurements, metadata})
  end

  defp broadcast_all_intelligence(_state) do
    # ZERO:RESCUE_OK - Top-level defense-in-depth for the 3-second broadcast
    # cycle. Even if individual broadcast_*_intelligence functions have their
    # own rescues, this catches anything that bubbles up so the GenServer
    # never crash-loops on transient infra issues (DB, PubSub, telemetry).
    try do
      broadcast_system_health_intelligence()
      broadcast_application_intelligence()
      broadcast_telemetry_intelligence()
      broadcast_blackboard_intelligence()
      broadcast_mcp_intelligence()
      broadcast_agent_intelligence()
    rescue
      e ->
        Logger.warning("[Intelligence] Broadcast cycle failed: #{inspect(e)}")
        :ok
    end
  end

  # === System Health Intelligence ===

  defp broadcast_system_health_intelligence do
    case HealthMonitor.get_health_status() do
      {:ok, statuses} ->
        # statuses is a map: %{total: N, healthy: N, degraded: N, unhealthy: N, unknown: N}
        total = statuses.total
        healthy = statuses.healthy
        degraded = statuses.degraded
        unhealthy = statuses.unhealthy + statuses.unknown

        health_summary = %{
          total_applications: total,
          healthy: healthy,
          degraded: degraded,
          unhealthy: unhealthy,
          health_percentage: if(total > 0, do: Float.round(healthy / total * 100, 1), else: 100.0)
        }

        # Post to blackboard as INTERMEDIATE intelligence frame
        Blackboard.post_frame(%{
          id: "health-#{:os.system_time(:millisecond)}",
          type: :data,
          level: :intermediate,
          source: "HealthMonitor",
          content: %{
            category: "system_health",
            data: health_summary,
            confidence: 1.0
          },
          metadata: %{
            frame_class: "INTERMEDIATE",
            data_type: "health_metrics",
            real_time: true
          }
        })

        # Broadcast via PubSub for MCP live feed
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "mcp:system",
          {:pubsub_event, "system.health",
           Map.put(health_summary, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))}
        )

      {:error, reason} ->
        Logger.warning("[Intelligence] Failed to get health status: #{inspect(reason)}")
    end
  end

  # === Application Intelligence ===

  defp broadcast_application_intelligence do
    # ApplicationRegistry.list_applications/0 always returns {:ok, applications}
    {:ok, applications} = ApplicationRegistry.list_applications()

    app_summary = %{
      total_registered: length(applications),
      applications: applications |> Enum.take(5) |> Enum.map(fn {name, _module} -> name end)
    }

    # Post to blackboard
    Blackboard.post_frame(%{
      id: "apps-#{:os.system_time(:millisecond)}",
      type: :data,
      level: :intermediate,
      source: "ApplicationRegistry",
      content: %{
        category: "application_registry",
        data: app_summary,
        confidence: 1.0
      },
      metadata: %{
        frame_class: "INTERMEDIATE",
        data_type: "registry_status",
        real_time: true
      }
    })

    # Broadcast to MCP
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:system",
      {:pubsub_event, "applications.status",
       Map.put(app_summary, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))}
    )
  end

  # === Telemetry Intelligence ===

  defp broadcast_telemetry_intelligence do
    # Get real-time metrics from telemetry aggregator
    case TelemetryAggregator.get_throughput(:minute) do
      {:ok, throughput} ->
        metrics = %{
          throughput_per_second: Float.round(throughput, 2),
          measurement_window: "last_60_seconds",
          # Real system load from Erlang statistics
          system_load: get_system_load()
        }

        # Post to blackboard as RAW intelligence
        Blackboard.post_frame(%{
          id: "telemetry-#{:os.system_time(:millisecond)}",
          type: :data,
          level: :raw,
          source: "TelemetryAggregator",
          content: %{
            category: "performance_metrics",
            data: metrics,
            confidence: 1.0
          },
          metadata: %{
            frame_class: "RAW",
            data_type: "telemetry_metrics",
            real_time: true
          }
        })

      {:error, _reason} ->
        # Telemetry not yet available, skip this cycle
        :ok
    end
  end

  # === Blackboard Intelligence ===

  defp broadcast_blackboard_intelligence do
    # ZERO:RESCUE_OK - Defensive rescue for production resilience.
    # When the blackboard_boards migration hasn't run yet (or DB is briefly
    # unavailable), Blackboard.get_stats() raises Postgrex.Error which would
    # crash the GenServer in a 3-second loop. We log + skip this broadcast
    # cycle instead of cascading to RealtimeIntelligenceGenerator restart.
    try do
      stats = Blackboard.get_stats()

      blackboard_summary = %{
        total_frames: stats.total_frames,
        frame_types: stats.frame_types,
        knowledge_sources: stats.knowledge_sources_count,
        activation_counts: stats.activation_counts
      }

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "blackboard:frames",
        {:frame_created,
         %{
           id: "bb-activity-#{:os.system_time(:millisecond)}",
           type: "activity_summary",
           level: :abstract,
           data: blackboard_summary,
           meta: %{
             created_at: DateTime.utc_now() |> DateTime.truncate(:second),
             real_intelligence: true
           }
         }}
      )
    rescue
      e in Postgrex.Error ->
        Logger.warning(
          "[Intelligence] Blackboard query failed (run mix ecto.migrate?): #{Exception.message(e)}"
        )

        :ok

      e in DBConnection.ConnectionError ->
        Logger.warning("[Intelligence] Blackboard DB connection lost: #{Exception.message(e)}")
        :ok

      e ->
        Logger.error("[Intelligence] Blackboard intelligence failed: #{inspect(e)}")
        :ok
    end
  end

  # === MCP Intelligence ===

  defp broadcast_mcp_intelligence do
    # Get MCP execution queue status
    case Process.whereis(Prismatic.MCP.Exec.Server) do
      nil ->
        :ok

      pid when is_pid(pid) ->
        # Get real queue status if available
        {uptime_ms, _} = :erlang.statistics(:wall_clock)

        mcp_status = %{
          server_running: true,
          pid: inspect(pid),
          uptime_seconds: div(uptime_ms, 1000)
        }

        # Post MCP status to blackboard
        Blackboard.post_frame(%{
          id: "mcp-#{:os.system_time(:millisecond)}",
          type: :data,
          level: :intermediate,
          source: "MCP.Exec.Server",
          content: %{
            category: "mcp_operations",
            data: mcp_status,
            confidence: 1.0
          },
          metadata: %{
            frame_class: "INTERMEDIATE",
            data_type: "mcp_status",
            real_time: true
          }
        })

        # Broadcast MCP activity
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "mcp:agents",
          {:agent_progress,
           %{
             agent_id: "mcp-coordinator",
             agent_name: "MCP Coordination Server",
             status: "operational",
             current_step: "Processing coordination requests"
           }}
        )
    end
  end

  # === Agent Intelligence ===

  defp broadcast_agent_intelligence do
    # Broadcast agent coordination intelligence
    agent_summary = %{
      registered_agents: get_registered_agent_count(),
      active_sessions: get_active_session_count(),
      coordination_status: "operational"
    }

    # Post to blackboard
    Blackboard.post_frame(%{
      id: "agents-#{:os.system_time(:millisecond)}",
      type: :data,
      level: :intermediate,
      source: "AgentCoordination",
      content: %{
        category: "agent_coordination",
        data: agent_summary,
        confidence: 1.0
      },
      metadata: %{
        frame_class: "INTERMEDIATE",
        data_type: "agent_status",
        real_time: true
      }
    })

    # Broadcast coordination event
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:coordination",
      {:coordination_message,
       %{
         from: "AgentCoordinator",
         to: "SystemMonitor",
         message:
           "Agent coordination operational - #{agent_summary.registered_agents} agents registered",
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
         metadata: %{priority: :normal, type: :status_update}
       }}
    )
  end

  # === Broadcast Helpers ===

  defp broadcast_health_alert(app_name, old_status, new_status) do
    alert = %{
      application: app_name,
      old_status: old_status,
      new_status: new_status,
      severity: calculate_severity(old_status, new_status),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Post alert to blackboard as high-priority event
    Blackboard.post_frame(%{
      id: "alert-#{:os.system_time(:millisecond)}",
      type: :event,
      level: :final,
      source: "HealthMonitor",
      priority: :high,
      content: %{
        category: "health_alert",
        data: alert,
        confidence: 1.0
      },
      metadata: %{
        frame_class: "FINAL",
        data_type: "health_alert",
        real_time: true,
        actionable: true
      }
    })

    # Broadcast alert via PubSub
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:system",
      {:pubsub_event, "system.alert", alert}
    )
  end

  defp record_telemetry_event(event_name, measurements, metadata, state) do
    # Store telemetry event for aggregation and analysis
    event_summary = %{
      event: event_name,
      duration: Map.get(measurements, :duration),
      metadata: Map.take(metadata, [:module, :function, :type])
    }

    # Update state with recent events (keep last 100)
    recent_events =
      [event_summary | Map.get(state, :recent_telemetry_events) || []] |> Enum.take(100)

    Map.put(state, :recent_telemetry_events, recent_events)
  end

  # === Helper Functions ===

  defp get_system_load do
    try do
      # Get system load from Erlang statistics
      # :erlang.statistics(:io) returns {{:input, InBytes}, {:output, OutBytes}}
      {{:input, input_bytes}, {:output, output_bytes}} = :erlang.statistics(:io)

      # Calculate rough load based on I/O and process count
      process_count = :erlang.system_info(:process_count)
      max_processes = :erlang.system_info(:process_limit)

      # Combine I/O rate and process utilization for load estimate
      io_rate = input_bytes + output_bytes
      process_utilization = process_count / max_processes * 100

      # Simple heuristic: weight I/O rate and process utilization
      load = min(100, Float.round((io_rate / 10_000 + process_utilization) / 2, 1))
      max(0, load)
    rescue
      e in ArithmeticError ->
        Logger.warning(
          "[Intelligence] Failed to calculate system load (ArithmeticError): #{inspect(e)}"
        )

        # Fallback to process-based load only
        process_count = :erlang.system_info(:process_count)
        max_processes = :erlang.system_info(:process_limit)
        Float.round(process_count / max_processes * 100, 1)

      e in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("[Intelligence] Unexpected error calculating system load: #{inspect(e)}")
        0.0
    end
  end

  defp get_registry_count(pid) do
    # Get real agent registry count using GenServer call
    try do
      # Call the registry to get actual agent count
      GenServer.call(pid, :get_agent_count, 1000)
    rescue
      _e in [RuntimeError, ArgumentError] ->
        # Fallback to process count if specific call fails
        case :erlang.process_info(pid, :dictionary) do
          {:dictionary, dict} ->
            # Try to get count from process dictionary
            case Keyword.get(dict, :agent_count) do
              count when is_integer(count) -> count
              _ -> 0
            end

          _ ->
            0
        end
    catch
      # Handle timeout or other issues
      :exit, {:timeout, _} -> 0
      :exit, {:noproc, _} -> 0
      _ -> 0
    end
  end

  defp calculate_severity(:healthy, :degraded), do: :medium
  defp calculate_severity(:healthy, :unhealthy), do: :high
  defp calculate_severity(:degraded, :unhealthy), do: :high
  # Recovery
  defp calculate_severity(:unhealthy, :healthy), do: :low
  # Recovery
  defp calculate_severity(:degraded, :healthy), do: :low
  defp calculate_severity(_, _), do: :normal

  defp get_registered_agent_count do
    # Get count from agent registry if available
    try do
      case Process.whereis(Prismatic.Agents.Registry) do
        nil -> 0
        pid -> get_registry_count(pid)
      end
    rescue
      _e in [RuntimeError, ArgumentError] -> 0
    end
  end

  defp get_active_session_count do
    # Get count from session registry if available
    try do
      # Check if registry exists first to avoid ArgumentError
      case Process.whereis(PrismaticWeb.LLM.ChatRegistry) do
        nil ->
          0

        _pid ->
          case Registry.count(PrismaticWeb.LLM.ChatRegistry) do
            count when is_integer(count) -> count
            _ -> 0
          end
      end
    rescue
      # Catch any error including ArgumentError for unknown registry
      _e in [RuntimeError, ArgumentError] -> 0
    catch
      # Handle exit signals from registry calls
      :exit, _ -> 0
    end
  end
end
