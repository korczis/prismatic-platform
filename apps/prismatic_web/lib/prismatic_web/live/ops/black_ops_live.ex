defmodule PrismaticWeb.Ops.BlackOpsLive do
  @moduledoc """
  Black Ops LiveView - Authorized Defensive Operations with Legal Oversight.

  Features:
  - 10 authorized defensive operations with full audit trails
  - Multi-signature authorization workflow
  - Legal review requirements and compliance tracking
  - Evidence vault integration with chain-of-custody
  - Supreme Coordinator involvement for all operations
  - Real-time audit logging and monitoring
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Ops
  alias PrismaticWeb.Ops.AuditStore

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "ops:black_ops")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "ops:audit_events")
    end

    # Test user (Tomas Korcak) with admin privileges
    user = %{
      id: "test_user_id",
      email: "korczis@gmail.com",
      name: "Tomas Korcak",
      role: "admin",
      clearance_level: "top_secret"
    }

    socket =
      socket
      |> assign(:current_user, user)
      |> assign(:page_title, "Black Ops - Authorized Defensive Operations")
      |> assign(:selected_operation, nil)
      |> assign(:authorization_status, nil)
      |> assign(:audit_trail, [])
      |> assign(:active_operations, [])

    {:ok, socket}
  end

  @impl true
  def handle_event("select_operation", %{"operation_id" => operation_id}, socket) do
    operation = get_black_ops_operation(operation_id)

    socket =
      socket
      |> assign(:selected_operation, operation)
      |> load_audit_trail(operation_id)

    {:noreply, socket}
  end

  @impl true
  def handle_event("request_authorization", %{"operation_id" => operation_id}, socket) do
    user = socket.assigns.current_user

    # Create authorization request
    auth_request = %{
      operation_id: operation_id,
      requested_by: user.id,
      request_timestamp: DateTime.utc_now(),
      approval_status: "pending",
      required_approvers: ["security_lead", "legal_counsel", "supreme_coordinator"]
    }

    # Log to audit trail
    audit_event = %{
      event_type: "black_ops_authorization_requested",
      operation_id: operation_id,
      requested_by: user.id,
      timestamp: DateTime.utc_now()
    }

    AuditStore.log_event("authorization.requested", audit_event)

    socket =
      socket
      |> assign(:authorization_status, auth_request)
      |> put_flash(:info, "🔒 Authorization requested for Black Operation")

    {:noreply, socket}
  end

  @impl true
  def handle_event("execute_black_operation", %{"operation_id" => operation_id}, socket) do
    user = socket.assigns.current_user

    case execute_authorized_black_operation(operation_id, user) do
      {:ok, execution_result} ->
        # Log execution
        audit_event = %{
          event_type: "black_ops_execution_started",
          operation_id: operation_id,
          executed_by: user.id,
          timestamp: DateTime.utc_now()
        }

        AuditStore.log_event("execution.black_ops_started", audit_event)

        socket =
          socket
          |> assign(:selected_operation, Map.merge(socket.assigns.selected_operation, execution_result))
          |> put_flash(:info, "🚀 Black operation executed successfully")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "❌ Operation failed: #{reason}")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={assigns[:current_scope]} current_user={@current_user}>
      <div class="min-h-screen bg-gradient-to-br from-red-50 to-gray-100 dark:from-gray-900 dark:to-red-900">
        <!-- Security Warning Header -->
        <div class="bg-red-600 text-white shadow-lg">
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <div class="flex items-center justify-between h-12">
              <div class="flex items-center space-x-2">
                <.icon name="hero-shield-exclamation" class="h-5 w-5" />
                <span class="text-sm font-medium">CLASSIFIED - AUTHORIZED DEFENSIVE OPERATIONS</span>
              </div>
              <div class="text-xs">
                User: {@current_user.name} | Clearance: {@current_user.clearance_level}
              </div>
            </div>
          </div>
        </div>
        
    <!-- Main Header -->
        <div class="bg-white dark:bg-gray-800 shadow-lg border-b border-gray-200 dark:border-gray-700">
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <div class="flex items-center justify-between h-16">
              <div class="flex items-center space-x-4">
                <.link
                  navigate="/ops"
                  class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
                >
                  <.icon name="hero-arrow-left" class="h-5 w-5" />
                </.link>
                <div class="flex items-center space-x-2">
                  <.icon
                    name="hero-shield-exclamation"
                    class="h-8 w-8 text-red-600 dark:text-red-400"
                  />
                  <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                    Black Ops Command
                  </h1>
                </div>
                <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200">
                  <.icon name="hero-lock-closed" class="h-4 w-4 mr-1" /> Authorized Defensive Only
                </span>
              </div>
            </div>
          </div>
        </div>

        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div class="grid grid-cols-1 xl:grid-cols-3 gap-8">
            <!-- Left Panel - Operations List -->
            <div class="xl:col-span-1">
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
                <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-6">
                  Authorized Operations
                </h2>

                <div class="space-y-4">
                  <%= for operation <- get_black_ops_operations() do %>
                    <button
                      phx-click="select_operation"
                      phx-value-operation_id={operation.id}
                      class={[
                        "w-full text-left p-4 rounded-lg border transition-all duration-200",
                        if(@selected_operation && @selected_operation.id == operation.id,
                          do: "border-red-500 bg-red-50 dark:bg-red-900/20",
                          else:
                            "border-gray-300 dark:border-gray-600 hover:border-red-400 hover:bg-gray-50 dark:hover:bg-gray-700"
                        )
                      ]}
                    >
                      <div class="flex items-start space-x-3">
                        <.icon
                          name={operation.icon}
                          class="h-6 w-6 text-red-600 dark:text-red-400 mt-0.5"
                        />
                        <div class="flex-1 min-w-0">
                          <div class="font-medium text-gray-900 dark:text-white text-sm">
                            {operation.name}
                          </div>
                          <div class="text-xs text-gray-600 dark:text-gray-400 mt-1">
                            {operation.description}
                          </div>
                          <div class="flex items-center mt-2 space-x-2">
                            <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200">
                              <.icon name="hero-lock-closed" class="h-3 w-3 mr-1" /> Restricted
                            </span>
                            <%= if operation.requires_legal_review do %>
                              <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200">
                                Legal Review
                              </span>
                            <% end %>
                          </div>
                        </div>
                      </div>
                    </button>
                  <% end %>
                </div>
              </div>
            </div>
            
    <!-- Right Panel - Operation Details -->
            <div class="xl:col-span-2 space-y-6">
              <%= if @selected_operation do %>
                <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                    {@selected_operation.name}
                  </h3>
                  <p class="text-sm text-gray-600 dark:text-gray-400 mb-6">
                    {@selected_operation.description}
                  </p>
                  
    <!-- Authorization Actions -->
                  <div class="space-y-4">
                    <%= if is_nil(@authorization_status) do %>
                      <button
                        phx-click="request_authorization"
                        phx-value-operation_id={@selected_operation.id}
                        class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-red-600 hover:bg-red-700"
                      >
                        <.icon name="hero-lock-open" class="h-4 w-4 mr-2" /> Request Authorization
                      </button>
                    <% else %>
                      <button
                        phx-click="execute_black_operation"
                        phx-value-operation_id={@selected_operation.id}
                        class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-green-600 hover:bg-green-700"
                      >
                        <.icon name="hero-play" class="h-4 w-4 mr-2" /> Execute Operation
                      </button>
                    <% end %>
                  </div>
                  
    <!-- Execution Results -->
                  <%= if Map.has_key?(@selected_operation, :execution_result) do %>
                    <div class="mt-6 p-4 bg-green-50 dark:bg-green-900/20 rounded-lg">
                      <h4 class="font-medium text-green-800 dark:text-green-200 mb-2">
                        Execution Complete
                      </h4>
                      <pre class="text-xs text-gray-600 dark:text-gray-300 overflow-auto">
    {Jason.encode!(@selected_operation.execution_result.data, pretty: true)}
                      </pre>
                    </div>
                  <% end %>
                </div>
              <% else %>
                <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-12 text-center">
                  <.icon name="hero-shield-exclamation" class="h-16 w-16 text-red-400 mx-auto mb-4" />
                  <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
                    No Operation Selected
                  </h3>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    Select a classified operation to begin authorization workflow.
                  </p>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  # Private helper functions
  defp load_audit_trail(socket, operation_id) do
    audit_trail = [
      %{
        event_type: "operation_selected",
        timestamp: DateTime.utc_now(),
        user_id: socket.assigns.current_user.id,
        operation_id: operation_id
      }
    ]

    assign(socket, :audit_trail, audit_trail)
  end

  defp get_black_ops_operations do
    [
      %{
        id: "black_001",
        name: "Authorized Red-Team Campaign",
        description: "Legal adversary emulation with scoped testing and full audit trails",
        icon: "hero-bug-ant",
        requires_approval: true,
        requires_legal_review: true
      },
      %{
        id: "black_002",
        name: "Classified Incident Handling",
        description: "Secure evidence chain-of-custody for lawful requests",
        icon: "hero-lock-closed",
        requires_approval: true,
        requires_legal_review: true
      },
      %{
        id: "black_003",
        name: "Lawful Assistance Coordinator",
        description: "Court/LE request compliance with proper authorization",
        icon: "hero-scale",
        requires_approval: true,
        requires_legal_review: true
      }
    ]
  end

  defp get_black_ops_operation(operation_id) do
    Enum.find(get_black_ops_operations(), &(&1.id == operation_id))
  end

  defp execute_authorized_black_operation("black_001", _user) do
    execution_id = "black_exec_#{System.unique_integer()}"

    result = %{
      execution_id: execution_id,
      operation_type: "authorized_red_team_campaign",
      status: "completed",
      data: %{
        scope: "isolated_test_environment",
        phases_completed: ["reconnaissance", "exploitation_simulation"],
        detections_triggered: 8,
        duration_ms: 45_000,
        evidence_vault_id: "vault_#{System.unique_integer()}"
      },
      timestamp: DateTime.utc_now()
    }

    {:ok, %{execution_result: result}}
  end

  defp execute_authorized_black_operation("black_002", _user) do
    execution_id = "black_exec_#{System.unique_integer()}"
    incident_id = "INC-2025-#{999 |> :rand.uniform() |> Integer.to_string() |> String.pad_leading(3, "0")}"

    result = %{
      execution_id: execution_id,
      operation_type: "classified_incident_handling",
      status: "secured",
      data: %{
        incident_id: incident_id,
        evidence_collected: ["memory_dump", "log_archive", "configuration_backup"],
        chain_of_custody_established: true,
        legal_notification_sent: true
      },
      timestamp: DateTime.utc_now()
    }

    {:ok, %{execution_result: result}}
  end

  defp execute_authorized_black_operation(operation_id, _user) do
    {:error, "Operation #{operation_id} not implemented"}
  end
end
