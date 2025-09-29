defmodule PrismaticWeb.AgentCoordinationLive do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time coordination updates
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "agent_coordination")
    end

    {:ok,
     socket
     |> assign(:page_title, "Agent Coordination")
     |> assign(:active_collaborations, get_active_collaborations())
     |> assign(:handoff_queue, get_handoff_queue())
     |> assign(:coordination_metrics, get_coordination_metrics())
     |> assign(:selected_collaboration, nil)}
  end

  @impl true
  def handle_info({:coordination_update, data}, socket) do
    {:noreply,
     socket
     |> assign(:active_collaborations, data.collaborations)
     |> assign(:handoff_queue, data.handoffs)
     |> assign(:coordination_metrics, data.metrics)}
  end

  @impl true
  def handle_event("view_collaboration", %{"collaboration_id" => id}, socket) do
    collaboration = Enum.find(socket.assigns.active_collaborations, &(&1.id == id))

    {:noreply,
     socket
     |> assign(:selected_collaboration, collaboration)}
  end

  @impl true
  def handle_event("approve_handoff", %{"handoff_id" => id}, socket) do
    case approve_handoff(id) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Handoff approved successfully")
         |> assign(:handoff_queue, get_handoff_queue())}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to approve handoff: #{reason}")}
    end
  end

  @impl true
  def handle_event("reject_handoff", %{"handoff_id" => id}, socket) do
    case reject_handoff(id) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Handoff rejected")
         |> assign(:handoff_queue, get_handoff_queue())}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to reject handoff: #{reason}")}
    end
  end

  @impl true
  def handle_event("close_collaboration_details", _params, socket) do
    {:noreply, assign(socket, :selected_collaboration, nil)}
  end

  # Private functions for data fetching
  defp get_active_collaborations do
    [
      %{
        id: "collab-001",
        name: "Czech Legal Investigation",
        agents: ["czech-legal-specialist", "osint-operative", "document-analyst"],
        status: "active",
        progress: 78,
        started_at: DateTime.add(DateTime.utc_now(), -7200, :second),
        description: "Multi-agent investigation of corporate documentation",
        current_phase: "Document verification",
        coordination_score: 95.2
      },
      %{
        id: "collab-002",
        name: "Financial Intelligence Analysis",
        agents: ["financial-analyst", "crypto-specialist", "risk-assessor"],
        status: "active",
        progress: 45,
        started_at: DateTime.add(DateTime.utc_now(), -3600, :second),
        description: "Cross-border financial transaction analysis",
        current_phase: "Transaction pattern analysis",
        coordination_score: 89.7
      },
      %{
        id: "collab-003",
        name: "Enterprise Due Diligence",
        agents: ["business-intelligence", "asset-discovery", "network-analyst"],
        status: "pending_review",
        progress: 92,
        started_at: DateTime.add(DateTime.utc_now(), -10800, :second),
        description: "Comprehensive enterprise background check",
        current_phase: "Final verification",
        coordination_score: 97.1
      }
    ]
  end

  defp get_handoff_queue do
    [
      %{
        id: "handoff-001",
        from_agent: "primary-investigator",
        to_agent: "specialized-analyst",
        task: "Deep technical analysis required",
        priority: "high",
        created_at: DateTime.add(DateTime.utc_now(), -900, :second),
        reason: "Specialized expertise needed for cryptographic analysis",
        context: %{
          case_id: "CASE-2024-001",
          evidence_count: 15,
          complexity: "high"
        }
      },
      %{
        id: "handoff-002",
        from_agent: "osint-collector",
        to_agent: "social-media-specialist",
        task: "Social media profile investigation",
        priority: "medium",
        created_at: DateTime.add(DateTime.utc_now(), -1800, :second),
        reason: "Platform-specific expertise required",
        context: %{
          case_id: "CASE-2024-002",
          platforms: ["LinkedIn", "Twitter", "Facebook"],
          complexity: "medium"
        }
      },
      %{
        id: "handoff-003",
        from_agent: "document-processor",
        to_agent: "legal-reviewer",
        task: "Legal document validation",
        priority: "low",
        created_at: DateTime.add(DateTime.utc_now(), -2700, :second),
        reason: "Legal compliance verification needed",
        context: %{
          case_id: "CASE-2024-003",
          document_count: 8,
          complexity: "low"
        }
      }
    ]
  end

  defp get_coordination_metrics do
    %{
      total_collaborations: 47,
      active_collaborations: 12,
      completed_today: 8,
      pending_handoffs: 3,
      avg_coordination_score: 93.4,
      success_rate: 97.2,
      avg_collaboration_time: 4.2,
      efficiency_trend: "+5.3%"
    }
  end

  defp approve_handoff(handoff_id) do
    # Simulate handoff approval
    Process.sleep(100)
    {:ok, handoff_id}
  end

  defp reject_handoff(handoff_id) do
    # Simulate handoff rejection
    Process.sleep(50)
    {:ok, handoff_id}
  end
end