defmodule PrismaticWeb.AgentPerformanceLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time performance updates
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "agent_performance")
      # Update metrics every 5 seconds
      :timer.send_interval(5000, self(), :update_metrics)
    end

    {:ok,
     socket
     |> assign(:page_title, "Agent Performance")
     |> assign(:performance_data, get_performance_data())
     |> assign(:top_performers, get_top_performers())
     |> assign(:performance_trends, get_performance_trends())
     |> assign(:selected_agent, nil)
     |> assign(:time_range, "24h")}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    {:noreply,
     socket
     |> assign(:performance_data, get_performance_data())
     |> assign(:top_performers, get_top_performers())
     |> assign(:performance_trends, get_performance_trends())}
  end

  @impl true
  def handle_info({:performance_update, data}, socket) do
    {:noreply,
     socket
     |> assign(:performance_data, data.performance)
     |> assign(:top_performers, data.top_performers)}
  end

  @impl true
  def handle_event("select_time_range", %{"range" => range}, socket) do
    {:noreply,
     socket
     |> assign(:time_range, range)
     |> assign(:performance_trends, get_performance_trends(range))}
  end

  @impl true
  def handle_event("view_agent_details", %{"agent_id" => agent_id}, socket) do
    agent_details = get_agent_details(agent_id)

    {:noreply, assign(socket, :selected_agent, agent_details)}
  end

  @impl true
  def handle_event("close_agent_details", _params, socket) do
    {:noreply, assign(socket, :selected_agent, nil)}
  end

  @impl true
  def handle_event("reset_agent_metrics", %{"agent_id" => agent_id}, socket) do
    case reset_agent_metrics(agent_id) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Agent metrics reset successfully")
         |> assign(:performance_data, get_performance_data())}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to reset metrics: #{reason}")}
    end
  end

  # Private functions for data fetching
  defp get_performance_data do
    %{
      overall_metrics: %{
        avg_response_time: 1.2,
        success_rate: 96.8,
        throughput: 847.5,
        error_rate: 3.2,
        uptime: 99.7
      },
      agent_breakdown: [
        %{
          id: "archer-supreme",
          name: "Archer Supreme Commander",
          response_time: 0.8,
          success_rate: 98.9,
          throughput: 156.2,
          tasks_completed: 1247,
          errors_today: 2,
          uptime: 99.9,
          specialization: "Intelligence Coordination"
        },
        %{
          id: "osint-specialist",
          name: "OSINT Intelligence Operative",
          response_time: 1.1,
          success_rate: 97.4,
          throughput: 134.8,
          tasks_completed: 892,
          errors_today: 5,
          uptime: 99.5,
          specialization: "Open Source Intelligence"
        },
        %{
          id: "czech-legal",
          name: "Czech Legal Intelligence",
          response_time: 1.8,
          success_rate: 94.2,
          throughput: 89.3,
          tasks_completed: 534,
          errors_today: 8,
          uptime: 98.8,
          specialization: "Legal Document Analysis"
        },
        %{
          id: "financial-analyst",
          name: "Financial Intelligence Specialist",
          response_time: 1.5,
          success_rate: 95.7,
          throughput: 112.4,
          tasks_completed: 678,
          errors_today: 4,
          uptime: 99.2,
          specialization: "Financial Investigation"
        }
      ]
    }
  end

  defp get_top_performers do
    [
      %{
        rank: 1,
        agent_id: "archer-supreme",
        name: "Archer Supreme Commander",
        score: 98.9,
        improvement: "+2.3%",
        badge: "🏆"
      },
      %{
        rank: 2,
        agent_id: "osint-specialist",
        name: "OSINT Intelligence Operative",
        score: 97.4,
        improvement: "+1.8%",
        badge: "🥈"
      },
      %{
        rank: 3,
        agent_id: "financial-analyst",
        name: "Financial Intelligence Specialist",
        score: 95.7,
        improvement: "+0.9%",
        badge: "🥉"
      }
    ]
  end

  defp get_performance_trends(time_range \\ "24h") do
    case time_range do
      "1h" ->
        %{
          response_time_trend: [1.1, 1.0, 1.2, 1.1, 1.3, 1.2],
          success_rate_trend: [97.2, 97.8, 96.9, 97.5, 96.8, 97.1],
          throughput_trend: [820, 875, 902, 847, 891, 856]
        }

      "24h" ->
        %{
          response_time_trend: [1.3, 1.1, 1.2, 1.0, 1.1, 1.2, 1.1, 1.3, 1.2, 1.1, 1.0, 1.2],
          success_rate_trend: [
            96.5,
            97.2,
            97.8,
            98.1,
            97.9,
            96.8,
            97.3,
            97.1,
            96.9,
            97.4,
            97.8,
            96.8
          ],
          throughput_trend: [780, 820, 875, 902, 887, 847, 891, 856, 923, 867, 842, 847]
        }

      "7d" ->
        %{
          response_time_trend: [1.5, 1.3, 1.2, 1.1, 1.0, 1.2, 1.2],
          success_rate_trend: [95.8, 96.2, 96.9, 97.2, 97.5, 97.1, 96.8],
          throughput_trend: [720, 780, 820, 875, 902, 867, 847]
        }
    end
  end

  defp get_agent_details(agent_id) do
    %{
      id: agent_id,
      name: "Archer Supreme Commander",
      specialization: "Intelligence Coordination",
      current_status: "active",
      performance_score: 98.9,
      detailed_metrics: %{
        total_tasks: 1247,
        completed_tasks: 1224,
        failed_tasks: 23,
        avg_task_duration: "2.3 minutes",
        peak_performance_time: "14:00-16:00",
        efficiency_rating: "Excellent",
        collaboration_score: 97.2,
        knowledge_utilization: 94.8
      },
      recent_activities: [
        %{time: "10 minutes ago", action: "Completed intelligence briefing", status: "success"},
        %{time: "25 minutes ago", action: "Coordinated multi-agent operation", status: "success"},
        %{time: "1 hour ago", action: "Analyzed threat assessment", status: "success"},
        %{time: "2 hours ago", action: "Supervised agent handoff", status: "warning"}
      ],
      performance_history: %{
        last_24h: [98.1, 98.5, 98.9, 98.7, 98.3, 98.9],
        last_7d: [97.8, 98.2, 98.5, 98.1, 98.7, 98.4, 98.9],
        last_30d: [96.9, 97.3, 97.8, 98.1, 98.2, 98.5, 98.9]
      }
    }
  end

  defp reset_agent_metrics(agent_id) do
    # Simulate metrics reset
    Process.sleep(100)
    {:ok, agent_id}
  end
end
