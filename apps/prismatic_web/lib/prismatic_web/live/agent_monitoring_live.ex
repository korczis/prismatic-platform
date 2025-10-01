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

  alias PrismaticAgents
  alias PrismaticAgents.{Registry, Health}

  require Logger

  @refresh_interval :timer.seconds(5)

  ## LiveView Callbacks

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(Prismatic.AgentPubSub, "agent:updates")

      # Schedule periodic refresh
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:page_title, "Agent Monitoring")
      |> assign(:selected_tab, "overview")
      |> assign(:selected_agent, nil)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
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
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/agents?tab=#{tab}")}
  end

  @impl true
  def handle_event("select_agent", %{"agent_id" => agent_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/agents?tab=details&agent_id=#{agent_id}")}
  end

  @impl true
  def handle_event("refresh_data", _params, socket) do
    socket = load_dashboard_data(socket)
    {:noreply, put_flash(socket, :info, "Data refreshed")}
  end

  @impl true
  def handle_event("stop_agent", %{"agent_id" => agent_id}, socket) do
    case PrismaticAgents.stop_agent(agent_id) do
      :ok ->
        socket =
          socket
          |> load_dashboard_data()
          |> put_flash(:info, "Agent #{agent_id} stopped successfully")

        {:noreply, socket}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Agent not found")}
    end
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

  ## Private Functions

  defp load_initial_data(socket) do
    socket
    |> load_dashboard_data()
    |> assign(:loading, false)
  end

  defp load_dashboard_data(socket) do
    # Load system health
    {:ok, system_health} = PrismaticAgents.system_health()

    # Load all agents
    {:ok, agents} = PrismaticAgents.list_agents()

    # Load performance metrics
    {:ok, performance} = PrismaticAgents.system_performance()

    # Get statistics
    stats = Registry.get_statistics()

    # Calculate additional metrics
    metrics = calculate_dashboard_metrics(agents, stats)

    socket
    |> assign(:system_health, system_health)
    |> assign(:agents, agents)
    |> assign(:performance, performance)
    |> assign(:stats, stats)
    |> assign(:metrics, metrics)
    |> assign(:last_updated, DateTime.utc_now())
  end

  defp maybe_load_agent_details(socket, nil), do: socket

  defp maybe_load_agent_details(socket, agent_id) do
    case Registry.get_agent_metadata(agent_id) do
      {:ok, metadata} ->
        {:ok, health} = PrismaticAgents.health_check(agent_id)
        {:ok, metrics} = PrismaticAgents.get_metrics(agent_id)

        socket
        |> assign(:agent_details, metadata)
        |> assign(:agent_health, health)
        |> assign(:agent_metrics, metrics)

      {:error, :not_found} ->
        socket
        |> assign(:agent_details, nil)
        |> put_flash(:error, "Agent not found")
    end
  end

  defp maybe_reload_agent_details(socket) do
    case socket.assigns[:selected_agent] do
      nil -> socket
      agent_id -> maybe_load_agent_details(socket, agent_id)
    end
  end

  defp calculate_dashboard_metrics(agents, stats) do
    total_agents = length(agents)

    idle_count = Enum.count(agents, &(&1.status == :idle))
    busy_count = Enum.count(agents, &(&1.status == :busy))
    error_count = Enum.count(agents, &(&1.status == :error))

    total_tasks = Enum.sum(Enum.map(agents, & &1.task_count))

    avg_tasks =
      if total_agents > 0 do
        Float.round(total_tasks / total_agents, 2)
      else
        0.0
      end

    # Find most active agents
    most_active =
      agents
      |> Enum.sort_by(& &1.task_count, :desc)
      |> Enum.take(5)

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

  defp status_color(:idle), do: "text-green-600 dark:text-green-400"
  defp status_color(:busy), do: "text-blue-600 dark:text-blue-400"
  defp status_color(:error), do: "text-red-600 dark:text-red-400"
  defp status_color(:stopped), do: "text-gray-600 dark:text-gray-400"
  defp status_color(_), do: "text-gray-600 dark:text-gray-400"

  defp health_status_color(:healthy), do: "text-green-600 dark:text-green-400"
  defp health_status_color(:degraded), do: "text-yellow-600 dark:text-yellow-400"
  defp health_status_color(:unhealthy), do: "text-red-600 dark:text-red-400"
  defp health_status_color(:stale), do: "text-orange-600 dark:text-orange-400"
  defp health_status_color(:critical), do: "text-red-600 dark:text-red-400"
  defp health_status_color(:no_agents), do: "text-gray-600 dark:text-gray-400"
  defp health_status_color(_), do: "text-gray-600 dark:text-gray-400"

  defp status_badge_class(:idle),
    do:
      "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(:busy),
    do:
      "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(:error),
    do:
      "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(:stopped),
    do:
      "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(_),
    do:
      "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300 text-xs font-medium px-2.5 py-0.5 rounded"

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
