defmodule PrismaticWeb.AgentManagementLive do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time agent updates
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "agent_management")
    end

    {:ok,
     socket
     |> assign(:page_title, "Agent Management")
     |> assign(:active_agents, get_active_agents())
     |> assign(:agent_performance, get_agent_performance_metrics())
     |> assign(:coordination_status, get_coordination_status())}
  end

  @impl true
  def handle_info({:agent_update, data}, socket) do
    {:noreply,
     socket
     |> assign(:active_agents, data.active_agents)
     |> assign(:agent_performance, data.performance)
     |> assign(:coordination_status, data.coordination)}
  end

  @impl true
  def handle_event("restart_agent", %{"agent_id" => agent_id}, socket) do
    case restart_agent(agent_id) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Agent #{agent_id} restarted successfully")
         |> assign(:active_agents, get_active_agents())}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to restart agent: #{reason}")}
    end
  end

  @impl true
  def handle_event("pause_agent", %{"agent_id" => agent_id}, socket) do
    case pause_agent(agent_id) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Agent #{agent_id} paused")
         |> assign(:active_agents, get_active_agents())}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to pause agent: #{reason}")}
    end
  end

  # Private functions for data fetching
  defp get_active_agents do
    [
      %{
        id: "archer-supreme",
        name: "Archer Supreme Commander",
        status: "active",
        health: "healthy",
        last_activity: DateTime.utc_now(),
        performance_score: 98.5,
        tasks_completed: 1247,
        current_task: "Intelligence coordination"
      },
      %{
        id: "osint-specialist",
        name: "OSINT Intelligence Operative",
        status: "active",
        health: "healthy",
        last_activity: DateTime.utc_now(),
        performance_score: 96.2,
        tasks_completed: 892,
        current_task: "Email investigation"
      },
      %{
        id: "czech-legal",
        name: "Czech Legal Intelligence",
        status: "active",
        health: "warning",
        last_activity: DateTime.add(DateTime.utc_now(), -300, :second),
        performance_score: 89.1,
        tasks_completed: 534,
        current_task: "Document analysis"
      }
    ]
  end

  defp get_agent_performance_metrics do
    %{
      total_agents: 47,
      active_agents: 34,
      idle_agents: 8,
      error_agents: 2,
      offline_agents: 3,
      avg_response_time: 1.2,
      success_rate: 96.8,
      total_operations: 15_847
    }
  end

  defp get_coordination_status do
    %{
      active_collaborations: 12,
      pending_handoffs: 3,
      coordination_efficiency: 94.2,
      cross_domain_tasks: 8,
      escalations_today: 2
    }
  end

  defp restart_agent(agent_id) do
    # Simulate agent restart
    Process.sleep(100)
    {:ok, agent_id}
  end

  defp pause_agent(agent_id) do
    # Simulate agent pause
    Process.sleep(50)
    {:ok, agent_id}
  end
end