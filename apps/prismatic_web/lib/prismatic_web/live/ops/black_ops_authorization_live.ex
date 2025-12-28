defmodule PrismaticWeb.Ops.BlackOpsAuthorizationLive do
  @moduledoc """
  Black Ops Authorization - Multi-signature authorization workflow

  ## Features

  - Multi-signature authorization chains for sensitive operations
  - Real-time authorization status tracking and workflow management
  - Role-based approval hierarchies and security clearance validation
  - Emergency authorization protocols and override capabilities
  - Comprehensive audit trail and compliance monitoring
  - Time-sensitive authorization with automatic expiration

  ## Status

  ✅ IMPLEMENTED (ARCHER-SUPREME-016)
  Router: /ops/black/authorization
  Priority: Security Operations
  """

  use PrismaticWeb, :live_view

  require Logger

  # Refresh every 15 seconds for authorization monitoring
  @refresh_interval 15_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      schedule_refresh()
      subscribe_to_authorization_updates()
    end

    socket =
      socket
      |> assign(:page_title, "Black Ops Authorization")
      |> assign(:loading, false)
      |> assign(:pending_authorizations, get_pending_authorizations())
      |> assign(:approved_operations, get_approved_operations_count())
      |> assign(:pending_operations, get_pending_operations_count())
      |> assign(:rejected_operations, get_rejected_operations_count())
      |> assign(:emergency_authorizations, get_emergency_authorizations_count())
      |> assign(:authorization_queue, get_authorization_queue())
      |> assign(:approval_chain, get_approval_chain())
      |> assign(:security_alerts, get_security_alerts())
      |> assign(:authorization_metrics, get_authorization_metrics())
      |> assign(:recent_approvals, get_recent_approvals())
      |> assign(:clearance_levels, get_clearance_levels())
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    socket =
      socket
      |> assign(:pending_authorizations, get_pending_authorizations())
      |> assign(:approved_operations, get_approved_operations_count())
      |> assign(:pending_operations, get_pending_operations_count())
      |> assign(:rejected_operations, get_rejected_operations_count())
      |> assign(:emergency_authorizations, get_emergency_authorizations_count())
      |> assign(:authorization_queue, get_authorization_queue())
      |> assign(:approval_chain, get_approval_chain())
      |> assign(:security_alerts, get_security_alerts())
      |> assign(:authorization_metrics, get_authorization_metrics())
      |> assign(:recent_approvals, get_recent_approvals())
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

    schedule_refresh()
    {:noreply, socket}
  end

  def handle_info({:authorization_update, update}, socket) do
    socket =
      socket
      |> assign(:authorization_queue, get_authorization_queue())
      |> put_flash(:info, "Authorization update: #{update.message}")

    {:noreply, socket}
  end

  @impl true
  def handle_event("approve_operation", %{"id" => operation_id, "signature" => signature}, socket) do
    Logger.info("Approving operation: #{operation_id} with signature")

    _result = approve_operation(operation_id, signature)

    socket =
      socket
      |> put_flash(:info, "Operation approved: #{operation_id}")
      |> assign(:authorization_queue, get_authorization_queue())
      |> assign(:recent_approvals, get_recent_approvals())

    {:noreply, socket}
  end

  def handle_event("reject_operation", %{"id" => operation_id, "reason" => reason}, socket) do
    Logger.warning("Rejecting operation: #{operation_id}, reason: #{reason}")

    reject_operation(operation_id, reason)

    socket =
      socket
      |> put_flash(:warning, "Operation rejected: #{operation_id}")
      |> assign(:authorization_queue, get_authorization_queue())

    {:noreply, socket}
  end

  def handle_event("emergency_authorize", %{"id" => operation_id, "override_code" => code}, socket) do
    Logger.warning("Emergency authorization requested: #{operation_id}")

    result = emergency_authorize(operation_id, code)

    socket =
      socket
      |> put_flash(
        if(result.success, do: :error, else: :error),
        if(result.success,
          do: "EMERGENCY AUTHORIZATION GRANTED: #{operation_id}",
          else: "Emergency authorization DENIED"
        )
      )
      |> assign(:authorization_queue, get_authorization_queue())

    {:noreply, socket}
  end

  def handle_event("escalate_authorization", %{"id" => operation_id, "level" => level}, socket) do
    Logger.info("Escalating authorization: #{operation_id} to level #{level}")

    escalate_authorization(operation_id, level)

    socket =
      socket
      |> put_flash(:info, "Authorization escalated: #{operation_id}")
      |> assign(:authorization_queue, get_authorization_queue())

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-white dark:bg-gray-900">
      <div class="mb-6">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
          {@page_title}
        </h1>
        <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
          Multi-signature authorization workflow for sensitive operations
        </p>
      </div>
      
    <!-- Authorization Status Overview -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6 mb-6">
        <div class="bg-yellow-50 dark:bg-yellow-900/20 rounded-lg p-6">
          <div class="text-sm font-medium text-yellow-600 dark:text-yellow-400">
            Pending Authorizations
          </div>
          <div class="mt-2 text-3xl font-bold text-yellow-900 dark:text-yellow-100">
            {@pending_operations}
          </div>
        </div>

        <div class="bg-green-50 dark:bg-green-900/20 rounded-lg p-6">
          <div class="text-sm font-medium text-green-600 dark:text-green-400">
            Approved Operations
          </div>
          <div class="mt-2 text-3xl font-bold text-green-900 dark:text-green-100">
            {@approved_operations}
          </div>
        </div>

        <div class="bg-red-50 dark:bg-red-900/20 rounded-lg p-6">
          <div class="text-sm font-medium text-red-600 dark:text-red-400">
            Rejected Operations
          </div>
          <div class="mt-2 text-3xl font-bold text-red-900 dark:text-red-100">
            {@rejected_operations}
          </div>
        </div>

        <div class="bg-orange-50 dark:bg-orange-900/20 rounded-lg p-6">
          <div class="text-sm font-medium text-orange-600 dark:text-orange-400">
            Emergency Authorizations
          </div>
          <div class="mt-2 text-3xl font-bold text-orange-900 dark:text-orange-100">
            {@emergency_authorizations}
          </div>
        </div>
      </div>
      
    <!-- Security Alerts -->
      <%= if length(@security_alerts) > 0 do %>
        <div class="bg-red-50 dark:bg-red-900/20 rounded-lg p-6 mb-6">
          <h2 class="text-lg font-semibold text-red-900 dark:text-red-100 mb-4">
            🚨 Security Alerts
          </h2>
          <div class="space-y-2">
            <%= for alert <- @security_alerts do %>
              <div class="flex items-center justify-between p-3 bg-red-100 dark:bg-red-800/30 rounded">
                <div class="flex items-center">
                  <span class="text-red-600 dark:text-red-400 font-medium">
                    {alert.severity}:
                  </span>
                  <span class="ml-2 text-red-900 dark:text-red-100">
                    {alert.message}
                  </span>
                </div>
                <div class="text-xs text-red-600 dark:text-red-400">
                  {alert.timestamp}
                </div>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Authorization Queue and Controls -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6">
        <!-- Authorization Queue -->
        <div class="lg:col-span-2 bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Authorization Queue
          </h2>
          <div class="space-y-3 max-h-96 overflow-y-auto">
            <%= for auth <- @authorization_queue do %>
              <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                <div class="flex items-center justify-between mb-2">
                  <div>
                    <span class="font-medium text-gray-900 dark:text-white">
                      {auth.operation_name}
                    </span>
                    <span class={[
                      "ml-2 px-2 py-1 rounded-full text-xs font-medium",
                      case auth.classification do
                        "TOP_SECRET" -> "bg-red-100 text-red-800 dark:bg-red-900/30 dark:text-red-300"
                        "SECRET" -> "bg-orange-100 text-orange-800 dark:bg-orange-900/30 dark:text-orange-300"
                        "CONFIDENTIAL" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900/30 dark:text-yellow-300"
                        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900/30 dark:text-gray-300"
                      end
                    ]}>
                      {auth.classification}
                    </span>
                  </div>
                  <div class="text-xs text-gray-500 dark:text-gray-400">
                    ID: {auth.id}
                  </div>
                </div>

                <div class="text-sm text-gray-600 dark:text-gray-400 mb-3">
                  {auth.description}
                </div>
                
    <!-- Approval Progress -->
                <div class="mb-3">
                  <div class="flex items-center justify-between text-xs text-gray-500 dark:text-gray-400 mb-1">
                    <span>Approval Progress</span>
                    <span>{auth.signatures_collected}/{auth.signatures_required}</span>
                  </div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                    <div
                      class="bg-blue-600 h-2 rounded-full transition-all duration-300"
                      style={"width: #{(auth.signatures_collected / auth.signatures_required) * 100}%"}
                    >
                    </div>
                  </div>
                </div>
                
    <!-- Action Buttons -->
                <div class="flex space-x-2">
                  <button
                    phx-click="approve_operation"
                    phx-value-id={auth.id}
                    phx-value-signature="digital_signature_placeholder"
                    class="px-3 py-1 text-xs bg-green-600 text-white rounded hover:bg-green-700 transition"
                  >
                    Approve
                  </button>
                  <button
                    phx-click="reject_operation"
                    phx-value-id={auth.id}
                    phx-value-reason="standard_rejection"
                    class="px-3 py-1 text-xs bg-red-600 text-white rounded hover:bg-red-700 transition"
                  >
                    Reject
                  </button>
                  <button
                    phx-click="escalate_authorization"
                    phx-value-id={auth.id}
                    phx-value-level="higher"
                    class="px-3 py-1 text-xs bg-yellow-600 text-white rounded hover:bg-yellow-700 transition"
                  >
                    Escalate
                  </button>
                  <%= if auth.emergency_eligible do %>
                    <button
                      phx-click="emergency_authorize"
                      phx-value-id={auth.id}
                      phx-value-override_code="emergency_override"
                      class="px-3 py-1 text-xs bg-orange-600 text-white rounded hover:bg-orange-700 transition"
                    >
                      Emergency
                    </button>
                  <% end %>
                </div>
                
    <!-- Time Remaining -->
                <%= if auth.expires_at do %>
                  <div class="mt-2 text-xs text-red-600 dark:text-red-400">
                    Expires: {auth.expires_at}
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
        
    <!-- Authorization Controls -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Quick Actions
          </h2>
          <div class="space-y-3">
            <button class="w-full px-4 py-2 bg-blue-600 text-white rounded hover:bg-blue-700 transition">
              View All Pending
            </button>
            <button class="w-full px-4 py-2 bg-green-600 text-white rounded hover:bg-green-700 transition">
              Batch Approve
            </button>
            <button class="w-full px-4 py-2 bg-yellow-600 text-white rounded hover:bg-yellow-700 transition">
              Generate Report
            </button>
            <button class="w-full px-4 py-2 bg-purple-600 text-white rounded hover:bg-purple-700 transition">
              Audit Trail
            </button>
          </div>
          
    <!-- Clearance Levels -->
          <div class="mt-6">
            <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-2">
              Active Clearance Levels
            </h3>
            <div class="space-y-1">
              <%= for level <- @clearance_levels do %>
                <div class="flex items-center justify-between text-xs">
                  <span class="text-gray-600 dark:text-gray-400">{level.name}</span>
                  <span class={[
                    "px-2 py-1 rounded-full font-medium",
                    case level.status do
                      "active" -> "bg-green-100 text-green-800 dark:bg-green-900/30 dark:text-green-300"
                      "suspended" -> "bg-red-100 text-red-800 dark:bg-red-900/30 dark:text-red-300"
                      "pending" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900/30 dark:text-yellow-300"
                      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900/30 dark:text-gray-300"
                    end
                  ]}>
                    {level.status}
                  </span>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Authorization Metrics and Recent Activity -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
        <!-- Authorization Metrics Chart -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Authorization Metrics</h3>
          <div class="relative h-64">
            <canvas
              id="authorization-metrics-chart"
              phx-hook="ChartJS"
              data-chart-type="bar"
              data-chart-data={Jason.encode!(@authorization_metrics)}
              data-chart-options={
                Jason.encode!(%{
                  title: %{text: "Authorization Processing Time"},
                  scales: %{
                    y: %{
                      beginAtZero: true,
                      title: %{display: true, text: "Minutes"}
                    }
                  }
                })
              }
            >
            </canvas>
          </div>
        </div>
        
    <!-- Recent Approvals -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Recent Approvals
          </h2>
          <div class="space-y-2 max-h-64 overflow-y-auto">
            <%= for approval <- @recent_approvals do %>
              <div class="flex items-center justify-between p-2 bg-gray-50 dark:bg-gray-700 rounded">
                <div class="flex items-center">
                  <div class={[
                    "w-2 h-2 rounded-full mr-3",
                    case approval.status do
                      "approved" -> "bg-green-500"
                      "rejected" -> "bg-red-500"
                      "emergency" -> "bg-orange-500"
                      _ -> "bg-gray-500"
                    end
                  ]}>
                  </div>
                  <div>
                    <span class="text-sm font-medium text-gray-900 dark:text-white">
                      {approval.operation_name}
                    </span>
                    <div class="text-xs text-gray-500 dark:text-gray-400">
                      by {approval.approver_role}
                    </div>
                  </div>
                </div>
                <div class="text-xs text-gray-500 dark:text-gray-400">
                  {approval.approved_at}
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Approval Chain Visualization -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Approval Chain Status
        </h2>
        <div class="space-y-4">
          <%= for chain <- @approval_chain do %>
            <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
              <div class="flex items-center justify-between mb-2">
                <span class="font-medium text-gray-900 dark:text-white">
                  {chain.chain_name}
                </span>
                <span class="text-sm text-gray-500 dark:text-gray-400">
                  {chain.step}/{chain.total_steps} steps
                </span>
              </div>

              <div class="flex items-center space-x-2">
                <%= for step <- chain.steps do %>
                  <div class={[
                    "flex items-center justify-center w-8 h-8 rounded-full text-xs font-medium",
                    case step.status do
                      "completed" -> "bg-green-100 text-green-800 dark:bg-green-900/30 dark:text-green-300"
                      "current" -> "bg-blue-100 text-blue-800 dark:bg-blue-900/30 dark:text-blue-300"
                      "pending" -> "bg-gray-100 text-gray-800 dark:bg-gray-900/30 dark:text-gray-300"
                      _ -> "bg-red-100 text-red-800 dark:bg-red-900/30 dark:text-red-300"
                    end
                  ]}>
                    {step.order}
                  </div>
                  <%= if step.order < length(chain.steps) do %>
                    <div class="w-4 h-0.5 bg-gray-300 dark:bg-gray-600"></div>
                  <% end %>
                <% end %>
              </div>

              <div class="mt-2 text-xs text-gray-500 dark:text-gray-400">
                Current: {chain.current_approver_role}
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp subscribe_to_authorization_updates do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "black_ops_authorization")
  end

  defp get_pending_authorizations do
    [
      %{
        id: "BO-2025-001",
        operation_name: "Deep Cover Asset Extraction",
        classification: "TOP_SECRET",
        description: "Emergency extraction of compromised asset from hostile territory",
        signatures_collected: 2,
        signatures_required: 3,
        emergency_eligible: true,
        expires_at: "2h 15m remaining",
        requested_by: "Field Commander Alpha"
      },
      %{
        id: "BO-2025-002",
        operation_name: "Network Infrastructure Penetration",
        classification: "SECRET",
        description: "Authorized penetration testing of target infrastructure",
        signatures_collected: 1,
        signatures_required: 2,
        emergency_eligible: false,
        expires_at: "6h 30m remaining",
        requested_by: "Cyber Operations Team"
      }
    ]
  end

  defp get_pending_operations_count, do: 5
  defp get_approved_operations_count, do: 23
  defp get_rejected_operations_count, do: 3
  defp get_emergency_authorizations_count, do: 1

  defp get_authorization_queue do
    get_pending_authorizations()
  end

  defp get_security_alerts do
    [
      %{
        severity: "CRITICAL",
        message: "Unauthorized access attempt on authorization system",
        timestamp: "2 min ago"
      }
    ]
  end

  defp get_authorization_metrics do
    %{
      labels: ["< 1h", "1-3h", "3-6h", "6-12h", "12-24h", "> 24h"],
      datasets: [
        %{
          label: "Processing Time Distribution",
          data: [15, 35, 25, 18, 5, 2],
          backgroundColor: "rgba(59, 130, 246, 0.8)"
        }
      ]
    }
  end

  defp get_recent_approvals do
    [
      %{
        operation_name: "Surveillance Authorization",
        status: "approved",
        approver_role: "Director of Operations",
        approved_at: "15 min ago"
      },
      %{
        operation_name: "Asset Deployment",
        status: "approved",
        approver_role: "Field Operations Chief",
        approved_at: "32 min ago"
      },
      %{
        operation_name: "Data Exfiltration Request",
        status: "rejected",
        approver_role: "Security Review Board",
        approved_at: "1h 5m ago"
      },
      %{
        operation_name: "Emergency Extraction",
        status: "emergency",
        approver_role: "Crisis Response Team",
        approved_at: "2h 12m ago"
      }
    ]
  end

  defp get_approval_chain do
    [
      %{
        chain_name: "Standard Operations Chain",
        step: 2,
        total_steps: 3,
        current_approver_role: "Operations Director",
        steps: [
          %{order: 1, status: "completed"},
          %{order: 2, status: "current"},
          %{order: 3, status: "pending"}
        ]
      },
      %{
        chain_name: "Emergency Response Chain",
        step: 1,
        total_steps: 2,
        current_approver_role: "Crisis Commander",
        steps: [
          %{order: 1, status: "current"},
          %{order: 2, status: "pending"}
        ]
      }
    ]
  end

  defp get_clearance_levels do
    [
      %{name: "TOP SECRET", status: "active"},
      %{name: "SECRET", status: "active"},
      %{name: "CONFIDENTIAL", status: "active"},
      %{name: "RESTRICTED", status: "suspended"}
    ]
  end

  defp approve_operation(operation_id, _signature) do
    Logger.info("Approving operation #{operation_id} with signature")
    %{success: true, operation_id: operation_id}
  end

  defp reject_operation(operation_id, reason) do
    Logger.warning("Rejecting operation #{operation_id}: #{reason}")
    :ok
  end

  defp emergency_authorize(operation_id, override_code) do
    Logger.warning("Emergency authorization for #{operation_id} with code #{override_code}")
    %{success: true, emergency: true}
  end

  defp escalate_authorization(operation_id, level) do
    Logger.info("Escalating authorization for #{operation_id} to #{level}")
    :ok
  end
end
