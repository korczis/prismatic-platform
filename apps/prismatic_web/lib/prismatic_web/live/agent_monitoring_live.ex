# TACH:EXEMPT - PubSub name change only, no logic change
defmodule PrismaticWeb.AgentMonitoringLive do
  @moduledoc """
  Real-time Agent System Monitoring Dashboard.

  Provides comprehensive monitoring and management for the agent system:
  - Live agent status display
  - Health monitoring with alerts
  - Performance metrics visualization
  - Task routing statistics
  - System-wide health aggregation
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Contexts.EnterpriseAgents

  require Logger

  @refresh_interval to_timeout(second: 5)

  ## LiveView Callbacks

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "agent:updates")

      # Subscribe to MCP events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")

      Logger.debug("Agent Monitoring mounted with subscriptions",
        topics: ["agent:updates", "mcp:agents", "mcp:coordination"]
      )

      # Emit telemetry for mount
      :telemetry.execute(
        [:prismatic_web, :agent_monitoring, :mount],
        %{count: 1, system_time: System.system_time()},
        %{connected: true, timestamp: DateTime.truncate(DateTime.utc_now(), :second)}
      )

      # Schedule periodic refresh
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:page_title, "Agent Monitoring")
      |> assign(:selected_tab, "overview")
      |> assign(:selected_agent, nil)

    # load_initial_data hits agent fleet GenServers (~5s in dead-render).
    # Defer so initial HTTP ships fast; periodic refresh + connected mount
    # populate the real data. Dead-render path needs safe defaults for the
    # template's `@agents`, `@stats`, etc. accessors.
    socket =
      if connected?(socket) do
        load_initial_data(socket)
      else
        # Template (agent_monitoring_live.html.heex) reads @metrics.<key>,
        # @performance.<key>, @system_health.<key> directly — supply complete
        # safe-default shapes to avoid HEEx KeyError on dead render.
        socket
        |> assign(:loading, true)
        |> assign(:system_health, %{
          overall_status: :unknown,
          healthy_agents: 0,
          degraded_agents: 0,
          unhealthy_agents: 0
        })
        |> assign(:agents, [])
        |> assign(:performance, %{
          total_agents: 0,
          total_tasks_executed: 0,
          average_tasks_per_agent: 0.0,
          agents_by_type: %{}
        })
        |> assign(:stats, %{total: 0, active: 0, idle: 0, error: 0})
        |> assign(:metrics, %{
          total_agents: 0,
          total_tasks: 0,
          busy_count: 0,
          idle_count: 0,
          error_count: 0,
          utilization_rate: 0.0,
          avg_tasks_per_agent: 0.0,
          most_active_agents: []
        })
        |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
      end

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    tab = Map.get(params, "tab", "overview")
    agent_id = Map.get(params, "agent_id")

    socket =
      socket
      |> assign(:selected_tab, tab)
      |> assign(:selected_agent, agent_id)
      |> maybe_load_agent_details(agent_id)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/agents?tab=#{tab}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_agent", %{"agent_id" => agent_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/agents?tab=details&agent_id=#{agent_id}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    socket = load_dashboard_data(socket)
    {:noreply, put_flash(socket, :info, "Data refreshed")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_agent", %{"_agent_id" => _agent_id}, socket) do
    # For database agents, we can update status to inactive
    {:noreply, put_flash(socket, :info, "Agent management not implemented yet")}
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()

    socket =
      socket
      |> load_dashboard_data()
      |> maybe_reload_agent_details()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:agent_update, _data}, socket) do
    # Handle real-time agent updates from PubSub
    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  def handle_info(%{event: "agent_registered", payload: agent_data}, socket) do
    Logger.info("Agent Monitoring: Agent registered",
      agent_id: Map.get(agent_data, :agent_id),
      agent_type: Map.get(agent_data, :agent_type)
    )

    # Emit telemetry for agent registration
    :telemetry.execute(
      [:prismatic_web, :agent_monitoring, :agent_registered],
      %{count: 1},
      agent_data
    )

    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  def handle_info(%{event: "agent_status_change", payload: status_data}, socket) do
    Logger.debug("Agent Monitoring: Agent status changed",
      agent_id: Map.get(status_data, :agent_id),
      old_status: Map.get(status_data, :old_status),
      new_status: Map.get(status_data, :new_status)
    )

    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  def handle_info(%{event: "coordination_event", payload: coord_data}, socket) do
    Logger.debug("Agent Monitoring: Coordination event",
      event_type: Map.get(coord_data, :event_type),
      participants: length(Map.get(coord_data, :participants) || [])
    )

    {:noreply, socket}
  end

  # Catch-all for other MCP messages
  @impl true
  def handle_info(msg, socket) when is_map(msg) do
    Logger.debug("Agent Monitoring: Unknown message received", message: inspect(msg))
    {:noreply, socket}
  end

  ## Private Functions

  defp load_initial_data(socket) do
    socket
    |> load_dashboard_data()
    |> assign(:loading, false)
  end

  defp load_dashboard_data(socket) do
    # Load agents from database
    agents = EnterpriseAgents.get_active_agents_status()

    # Calculate system health based on database agents
    system_health = calculate_system_health(agents)

    # Load performance metrics from database
    performance = calculate_performance_metrics(agents)

    # Get statistics
    stats = calculate_stats(agents)

    # Calculate additional metrics
    metrics = calculate_dashboard_metrics(agents, stats)

    socket
    |> assign(:system_health, system_health)
    |> assign(:agents, agents)
    |> assign(:performance, performance)
    |> assign(:stats, stats)
    |> assign(:metrics, metrics)
    |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
  end

  defp maybe_load_agent_details(socket, nil), do: socket

  defp maybe_load_agent_details(socket, _agent_id) do
    # For now, just assign nil - we can implement detailed agent view later
    socket
    |> assign(:agent_details, nil)
    |> assign(:agent_health, nil)
    |> assign(:agent_metrics, nil)
  end

  defp calculate_system_health(agents) do
    total_agents = length(agents)

    healthy_agents = Enum.count(agents, &(&1.health_score && &1.health_score > 0.8))
    degraded_agents = Enum.count(agents, &(&1.health_score && &1.health_score > 0.5 && &1.health_score <= 0.8))
    unhealthy_agents = Enum.count(agents, &(&1.health_score && &1.health_score <= 0.5))

    overall_status =
      cond do
        total_agents == 0 -> :no_agents
        unhealthy_agents > total_agents * 0.3 -> :critical
        degraded_agents > total_agents * 0.5 -> :degraded
        true -> :healthy
      end

    %{
      total_agents: total_agents,
      healthy_agents: healthy_agents,
      degraded_agents: degraded_agents,
      unhealthy_agents: unhealthy_agents,
      stale_agents: 0,
      overall_status: overall_status,
      last_health_check: DateTime.truncate(DateTime.utc_now(), :second),
      stale_agent_ids: [],
      unhealthy_agent_ids: []
    }
  end

  defp calculate_performance_metrics(agents) do
    total_agents = length(agents)
    total_tasks_executed = Enum.sum(Enum.map(agents, & &1.executions_today))

    average_tasks_per_agent =
      if total_agents > 0 do
        Float.round(total_tasks_executed / total_agents, 2)
      else
        0.0
      end

    agents_by_status = agents |> Enum.group_by(& &1.status) |> Map.new(fn {k, v} -> {k, length(v)} end)
    agents_by_type = agents |> Enum.group_by(& &1.type) |> Map.new(fn {k, v} -> {k, length(v)} end)

    %{
      total_agents: total_agents,
      total_tasks_executed: total_tasks_executed,
      average_tasks_per_agent: average_tasks_per_agent,
      agents_by_status: agents_by_status,
      agents_by_type: agents_by_type,
      collected_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp calculate_stats(agents) do
    total_agents = length(agents)
    _active_agents = Enum.count(agents, &(&1.status == "active"))
    busy_agents = Enum.count(agents, &(&1.status == "busy"))

    total_tasks = Enum.sum(Enum.map(agents, & &1.executions_today))
    # For now, assume all today's executions are completed
    completed_tasks = total_tasks

    average_tasks_per_agent =
      if total_agents > 0 do
        Float.round(total_tasks / total_agents, 2)
      else
        0.0
      end

    by_status = agents |> Enum.group_by(& &1.status) |> Map.new(fn {k, v} -> {k, length(v)} end)
    by_type = agents |> Enum.group_by(& &1.type) |> Map.new(fn {k, v} -> {k, length(v)} end)

    %{
      total_agents: total_agents,
      active_tasks: busy_agents,
      total_tasks: total_tasks,
      completed_tasks: completed_tasks,
      average_tasks_per_agent: average_tasks_per_agent,
      by_status: by_status,
      by_type: by_type
    }
  end

  defp maybe_reload_agent_details(socket) do
    case Map.get(socket.assigns, :selected_agent) do
      nil -> socket
      agent_id -> maybe_load_agent_details(socket, agent_id)
    end
  end

  defp calculate_dashboard_metrics(agents, _stats) do
    total_agents = length(agents)

    idle_count = Enum.count(agents, &(&1.status == "active"))
    busy_count = Enum.count(agents, &(&1.status == "busy"))
    error_count = Enum.count(agents, &(&1.status == "failed"))

    total_tasks = Enum.sum(Enum.map(agents, & &1.executions_today))

    avg_tasks =
      if total_agents > 0 do
        Float.round(total_tasks / total_agents, 2)
      else
        0.0
      end

    # Find most active agents - convert to expected format
    most_active =
      agents
      |> Enum.sort_by(& &1.executions_today, :desc)
      |> Enum.take(5)
      |> Enum.map(fn agent ->
        %{
          id: agent.agent_key,
          type: agent.type,
          status: agent.status,
          task_count: agent.executions_today,
          registered_at: agent.last_execution
        }
      end)

    %{
      total_agents: total_agents,
      idle_count: idle_count,
      busy_count: busy_count,
      error_count: error_count,
      total_tasks: total_tasks,
      avg_tasks_per_agent: avg_tasks,
      most_active_agents: most_active,
      utilization_rate: calculate_utilization_rate(idle_count, busy_count, total_agents)
    }
  end

  defp calculate_utilization_rate(_idle, _busy, 0), do: 0.0

  defp calculate_utilization_rate(_idle, busy, total) do
    Float.round(busy / total * 100, 1)
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp health_status_color(:healthy), do: "text-green-400"
  defp health_status_color(:degraded), do: "text-yellow-400"
  defp health_status_color(:unhealthy), do: "text-red-400"
  defp health_status_color(:stale), do: "text-orange-600 text-orange-400"
  defp health_status_color(:critical), do: "text-red-400"
  defp health_status_color(:no_agents), do: "text-gray-400"
  defp health_status_color(_), do: "text-gray-400"

  defp status_badge_class(:idle), do: "bg-green-500/10 text-green-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(:busy), do: "bg-blue-500/10 text-blue-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(:error), do: "bg-red-500/10 text-red-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(:stopped), do: "bg-gray-950 text-gray-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(_), do: "bg-gray-950 text-gray-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_uptime(seconds) when is_integer(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    secs = rem(seconds, 60)

    cond do
      hours > 0 -> "#{hours}h #{minutes}m #{secs}s"
      minutes > 0 -> "#{minutes}m #{secs}s"
      true -> "#{secs}s"
    end
  end

  defp format_uptime(_), do: "N/A"

  defp format_duration(nil), do: "N/A"
  defp format_duration(ms) when is_number(ms), do: "#{Float.round(ms, 2)}ms"
  defp format_duration(_), do: "N/A"

  defp format_percentage(rate) when is_number(rate), do: "#{Float.round(rate, 1)}%"
  defp format_percentage(_), do: "N/A"
end
