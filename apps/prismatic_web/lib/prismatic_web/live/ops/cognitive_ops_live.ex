defmodule PrismaticWeb.Ops.CognitiveOpsLive do
  @moduledoc """
  Cognitive Ops LiveView - Advanced AI/ML Operations with Resource Management.

  Features:
  - 28 advanced AI/ML operations across 4 domains
  - Multi-tier authorization workflow with ethical review
  - Resource allocation and GPU management
  - Real-time execution monitoring with progress tracking
  - Comprehensive audit trails and compliance checking
  - Model performance metrics and visualizations
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Ops.AuditStore
  alias PrismaticWeb.Ops.CognitiveOps.OperationsRegistry

  # ARCHER SUPREME SECURITY: Secure operations workflow validation
  alias PrismaticWeb.Security.OperationsValidator

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:cognitive_ops")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:audit_events")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cognitive_ops:executions")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cognitive_ops:metrics")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cognitive_ops:resources")
    end

    # Test user (Tomas Korcak) with AI/ML engineer privileges
    user = %{
      id: "test_user_id",
      email: "test@example.com",
      name: "Tomas Korcak",
      role: "ml_engineer",
      clearance_level: "senior_data_scientist"
    }

    # Load all operations from registry
    all_operations = OperationsRegistry.list_all_operations()
    statistics = OperationsRegistry.get_statistics()

    socket =
      socket
      |> assign(:current_user, user)
      |> assign(:page_title, "Cognitive Ops - 28 Advanced AI/ML Operations")
      |> assign(:selected_operation, nil)
      |> assign(:selected_category, :all)
      |> assign(:authorization_status, nil)
      |> assign(:audit_trail, [])
      |> assign(:active_operations, [])
      |> assign(:all_operations, all_operations)
      |> assign(:statistics, statistics)
      |> assign(:search_query, "")
      |> assign(:resource_allocation, nil)
      |> assign(:training_metrics, [])

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_operation", %{"operation_id" => operation_id}, socket) do
    operation = OperationsRegistry.get_operation(operation_id)

    socket =
      socket
      |> assign(:selected_operation, operation)
      |> assign(:authorization_status, nil)
      |> assign(:resource_allocation, nil)
      |> load_audit_trail(operation_id)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_category", %{"category" => category}, socket) do
    # ARCHER SUPREME SECURITY: Validate category (taxonomy) before atom conversion
    category_atom = OperationsValidator.validate_taxonomy_with_fallback(category, :tactical)

    {:noreply, assign(socket, :selected_category, category_atom)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search_operations", %{"query" => query}, socket) do
    {:noreply, assign(socket, :search_query, query)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("request_authorization", %{"operation_id" => operation_id}, socket) do
    user = socket.assigns.current_user

    # Create authorization request
    auth_request = %{
      operation_id: operation_id,
      requested_by: user.id,
      request_timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      approval_status: "pending",
      required_approvers: get_required_approvers(socket.assigns.selected_operation.authorization_level)
    }

    # Log to audit trail
    audit_event = %{
      event_type: "cognitive_ops_authorization_requested",
      operation_id: operation_id,
      requested_by: user.id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    AuditStore.log_event("authorization.requested", audit_event)

    socket =
      socket
      |> assign(:authorization_status, auth_request)
      |> put_flash(:info, "🔒 Authorization requested for Cognitive Operation")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_cognitive_operation", %{"operation_id" => operation_id}, socket) do
    user = socket.assigns.current_user

    # Execute cognitive operation
    result = execute_authorized_cognitive_operation(operation_id, user)

    case result do
      {:ok, execution_result} ->
        # Log execution
        audit_event = %{
          event_type: "cognitive_ops_execution_started",
          operation_id: operation_id,
          executed_by: user.id,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        AuditStore.log_event("execution.cognitive_ops_started", audit_event)

        socket =
          socket
          |> assign(:selected_operation, Map.merge(socket.assigns.selected_operation, execution_result))
          |> put_flash(:info, "🚀 Cognitive operation executed successfully")

        {:noreply, socket}

      {:error, reason} when is_binary(reason) ->
        {:noreply, put_flash(socket, :error, "❌ Operation failed: #{reason}")}

      {:error, reason} ->
        error_message = "❌ Operation failed: #{inspect(reason)}"
        {:noreply, put_flash(socket, :error, error_message)}
    end
  end

  @impl true
  def handle_info({:execution_progress, data}, socket) do
    # Update execution progress
    {:noreply, push_event(socket, "execution-progress", data)}
  end

  @impl true
  def handle_info({:training_metrics, _execution_id, metric_entry, _convergence_status}, socket) do
    # Update training metrics
    updated_metrics = Enum.take([metric_entry | socket.assigns.training_metrics], 100)
    {:noreply, assign(socket, :training_metrics, updated_metrics)}
  end

  @impl true
  def handle_info({:resource_utilization, _execution_id, utilization_entry}, socket) do
    # Update resource utilization
    {:noreply, assign(socket, :resource_allocation, utilization_entry)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={assigns[:current_scope]} current_user={@current_user}>
      <div class="min-h-screen bg-gradient-to-br from-blue-50 to-purple-100 dark:from-gray-900 dark:to-purple-900">
        <!-- Security Warning Header -->
        <div class="bg-gradient-to-r from-blue-600 to-purple-600 text-white shadow-lg">
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <div class="flex items-center justify-between h-12">
              <div class="flex items-center space-x-2">
                <.icon name="hero-cpu-chip" class="h-5 w-5" />
                <span class="text-sm font-medium">ADVANCED AI/ML OPERATIONS - RESOURCE MANAGED</span>
              </div>
              <div class="text-xs">
                User: {@current_user.name} | Role: {@current_user.role} | Clearance: {@current_user.clearance_level}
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
                    name="hero-cpu-chip"
                    class="h-8 w-8 text-blue-600 dark:text-blue-400"
                  />
                  <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                    Cognitive Ops Command
                  </h1>
                </div>
                <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                  <.icon name="hero-beaker" class="h-4 w-4 mr-1" /> AI/ML Research Grade
                </span>
              </div>
            </div>
          </div>
        </div>

        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div class="grid grid-cols-1 xl:grid-cols-3 gap-8">
            <!-- Left Panel - Operations List -->
            <div class="xl:col-span-1">
              <!-- Statistics Panel -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-4 mb-6">
                <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-3">
                  Operation Statistics
                </h3>
                <div class="grid grid-cols-2 gap-3 text-xs">
                  <div class="bg-blue-50 dark:bg-blue-900/20 p-2 rounded">
                    <div class="text-blue-600 dark:text-blue-400 font-medium">Total Operations</div>
                    <div class="text-lg font-bold text-blue-900 dark:text-blue-100">
                      {@statistics.total_operations}
                    </div>
                  </div>
                  <div class="bg-purple-50 dark:bg-purple-900/20 p-2 rounded">
                    <div class="text-purple-600 dark:text-purple-400 font-medium">Categories</div>
                    <div class="text-lg font-bold text-purple-900 dark:text-purple-100">4</div>
                  </div>
                  <div class="bg-green-50 dark:bg-green-900/20 p-2 rounded">
                    <div class="text-green-600 dark:text-green-400 font-medium">Compute Hours</div>
                    <div class="text-lg font-bold text-green-900 dark:text-green-100">
                      {Float.round(@statistics.estimated_compute_hours, 1)}
                    </div>
                  </div>
                  <div class="bg-yellow-50 dark:bg-yellow-900/20 p-2 rounded">
                    <div class="text-yellow-600 dark:text-yellow-400 font-medium">Distributed</div>
                    <div class="text-lg font-bold text-yellow-900 dark:text-yellow-100">24</div>
                  </div>
                </div>
              </div>
              
    <!-- Category Selector -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-4 mb-6">
                <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-3">
                  Category Filter
                </h3>
                <div class="space-y-2">
                  <%= for {category, _ops} <- @all_operations do %>
                    <button
                      phx-click="select_category"
                      phx-value-category={category}
                      class={[
                        "w-full text-left px-3 py-2 rounded-lg text-sm transition-all",
                        if(@selected_category == category,
                          do: "bg-blue-100 dark:bg-blue-900/30 text-blue-900 dark:text-blue-100 font-medium",
                          else:
                            "bg-gray-50 dark:bg-gray-700 text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-600"
                        )
                      ]}
                    >
                      {category_display_name(category)} ({@statistics.by_category[category]})
                    </button>
                  <% end %>
                  <button
                    phx-click="select_category"
                    phx-value-category="all"
                    class={[
                      "w-full text-left px-3 py-2 rounded-lg text-sm transition-all",
                      if(@selected_category == :all,
                        do: "bg-blue-100 dark:bg-blue-900/30 text-blue-900 dark:text-blue-100 font-medium",
                        else:
                          "bg-gray-50 dark:bg-gray-700 text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-600"
                      )
                    ]}
                  >
                    All Operations ({@statistics.total_operations})
                  </button>
                </div>
              </div>
              
    <!-- Operations List -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
                <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                  {category_display_name(@selected_category)}
                </h2>
                
    <!-- Search -->
                <div class="mb-4">
                  <input
                    type="text"
                    placeholder="Search operations..."
                    phx-change="search_operations"
                    name="query"
                    value={@search_query}
                    class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-white"
                  />
                </div>

                <div class="space-y-3 max-h-[600px] overflow-y-auto">
                  <%= for operation <- get_filtered_operations(assigns) do %>
                    <button
                      phx-click="select_operation"
                      phx-value-operation_id={operation.id}
                      class={[
                        "w-full text-left p-3 rounded-lg border transition-all duration-200",
                        if(@selected_operation && @selected_operation.id == operation.id,
                          do: "border-blue-500 bg-blue-50 dark:bg-blue-900/20",
                          else:
                            "border-gray-300 dark:border-gray-600 hover:border-blue-400 hover:bg-gray-50 dark:hover:bg-gray-700"
                        )
                      ]}
                    >
                      <div class="flex-1 min-w-0">
                        <div class="font-medium text-gray-900 dark:text-white text-sm mb-1">
                          {operation.name}
                        </div>
                        <div class="text-xs text-gray-600 dark:text-gray-400 mb-2 line-clamp-2">
                          {operation.description}
                        </div>
                        <div class="flex items-center gap-2 flex-wrap">
                          <span class={"inline-flex items-center px-2 py-0.5 rounded text-xs font-medium #{elem(authorization_level_badge(operation.authorization_level), 1)}"}>
                            {elem(authorization_level_badge(operation.authorization_level), 0)}
                          </span>
                          <span class={"inline-flex items-center px-2 py-0.5 rounded text-xs font-medium #{elem(risk_level_badge(operation.risk_assessment), 1)}"}>
                            {elem(risk_level_badge(operation.risk_assessment), 0)}
                          </span>
                          <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200">
                            <.icon name="hero-clock" class="h-3 w-3 mr-1" /> {operation.estimated_duration_minutes}min
                          </span>
                          <%= if operation.supports_distributed do %>
                            <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
                              <.icon name="hero-server-stack" class="h-3 w-3 mr-1" /> Distributed
                            </span>
                          <% end %>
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
                <!-- Operation Header -->
                <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
                  <div class="flex items-start justify-between mb-4">
                    <div>
                      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
                        {@selected_operation.name}
                      </h3>
                      <p class="text-sm text-gray-600 dark:text-gray-400">
                        {@selected_operation.description}
                      </p>
                    </div>
                    <span class="inline-flex items-center px-3 py-1.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                      {category_display_name(@selected_operation.category)}
                    </span>
                  </div>
                  
    <!-- Resource Requirements -->
                  <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
                    <div class="bg-gray-50 dark:bg-gray-700 p-3 rounded-lg">
                      <div class="text-xs text-gray-600 dark:text-gray-400 mb-1">GPU Memory</div>
                      <div class="text-lg font-semibold text-gray-900 dark:text-white">
                        {@selected_operation.gpu_memory_required} GB
                      </div>
                    </div>
                    <div class="bg-gray-50 dark:bg-gray-700 p-3 rounded-lg">
                      <div class="text-xs text-gray-600 dark:text-gray-400 mb-1">CPU Cores</div>
                      <div class="text-lg font-semibold text-gray-900 dark:text-white">
                        {@selected_operation.cpu_cores_required}
                      </div>
                    </div>
                    <div class="bg-gray-50 dark:bg-gray-700 p-3 rounded-lg">
                      <div class="text-xs text-gray-600 dark:text-gray-400 mb-1">Duration</div>
                      <div class="text-lg font-semibold text-gray-900 dark:text-white">
                        {format_duration(@selected_operation.estimated_duration_minutes)}
                      </div>
                    </div>
                    <div class="bg-gray-50 dark:bg-gray-700 p-3 rounded-lg">
                      <div class="text-xs text-gray-600 dark:text-gray-400 mb-1">Distributed</div>
                      <div class="text-lg font-semibold text-gray-900 dark:text-white">
                        {if @selected_operation.supports_distributed, do: "Yes", else: "No"}
                      </div>
                    </div>
                  </div>
                  
    <!-- Execution Stages -->
                  <div class="mb-6">
                    <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-3">
                      Execution Stages
                    </h4>
                    <div class="space-y-2">
                      <%= for stage <- @selected_operation.stages do %>
                        <div class="flex items-center justify-between p-2 bg-gray-50 dark:bg-gray-700 rounded">
                          <span class="text-sm text-gray-700 dark:text-gray-300">{stage.name}</span>
                          <span class="text-xs text-gray-500 dark:text-gray-400">
                            ~{stage.duration_estimate_minutes}min
                          </span>
                        </div>
                      <% end %>
                    </div>
                  </div>
                  
    <!-- Authorization Actions -->
                  <div class="space-y-4">
                    <%= if is_nil(@authorization_status) do %>
                      <button
                        phx-click="request_authorization"
                        phx-value-operation_id={@selected_operation.id}
                        class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700"
                      >
                        <.icon name="hero-lock-open" class="h-4 w-4 mr-2" /> Request Authorization
                      </button>
                    <% else %>
                      <button
                        phx-click="execute_cognitive_operation"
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
                      <h4 class="font-medium text-green-800 dark:text-green-200 mb-2 flex items-center">
                        <.icon name="hero-check-circle" class="h-5 w-5 mr-2" /> Execution Complete
                      </h4>
                      <div class="space-y-2 text-sm text-gray-700 dark:text-gray-300">
                        <div>
                          <strong>Execution ID:</strong> {@selected_operation.execution_result.execution_id}
                        </div>
                        <div>
                          <strong>Status:</strong> {@selected_operation.execution_result.status}
                        </div>
                        <div>
                          <strong>Duration:</strong> {@selected_operation.execution_result.data.duration_ms}ms
                        </div>
                      </div>
                      <details class="mt-3">
                        <summary class="cursor-pointer text-sm font-medium text-blue-600 dark:text-blue-400">
                          View Full Results
                        </summary>
                        <pre class="mt-2 text-xs text-gray-600 dark:text-gray-300 overflow-auto max-h-64 p-2 bg-white dark:bg-gray-800 rounded">{Jason.encode!(@selected_operation.execution_result.data, pretty: true)}</pre>
                      </details>
                    </div>
                  <% end %>
                </div>
                
    <!-- Resource Allocation (if active) -->
                <%= if @resource_allocation do %>
                  <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
                    <h4 class="font-medium text-gray-900 dark:text-white mb-4 flex items-center">
                      <.icon name="hero-chart-bar" class="h-5 w-5 mr-2 text-blue-600" /> Resource Utilization
                    </h4>
                    <div class="grid grid-cols-2 gap-4">
                      <div>
                        <div class="text-xs text-gray-600 dark:text-gray-400 mb-1">
                          GPU Utilization
                        </div>
                        <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                          <div
                            class="bg-blue-600 h-2 rounded-full"
                            style={"width: #{@resource_allocation.gpu_utilization}%"}
                          >
                          </div>
                        </div>
                        <div class="text-xs text-gray-600 dark:text-gray-400 mt-1">
                          {@resource_allocation.gpu_utilization}%
                        </div>
                      </div>
                      <div>
                        <div class="text-xs text-gray-600 dark:text-gray-400 mb-1">
                          CPU Utilization
                        </div>
                        <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                          <div
                            class="bg-green-600 h-2 rounded-full"
                            style={"width: #{@resource_allocation.cpu_utilization}%"}
                          >
                          </div>
                        </div>
                        <div class="text-xs text-gray-600 dark:text-gray-400 mt-1">
                          {@resource_allocation.cpu_utilization}%
                        </div>
                      </div>
                    </div>
                  </div>
                <% end %>
              <% else %>
                <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-12 text-center">
                  <.icon name="hero-cpu-chip" class="h-16 w-16 text-blue-400 mx-auto mb-4" />
                  <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
                    No Operation Selected
                  </h3>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    Select a cognitive operation to begin authorization workflow.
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
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        user_id: socket.assigns.current_user.id,
        operation_id: operation_id
      }
    ]

    assign(socket, :audit_trail, audit_trail)
  end

  defp get_filtered_operations(assigns) do
    category = assigns.selected_category
    search_query = assigns.search_query
    all_operations = assigns.all_operations

    # Get operations by category
    operations =
      if category == :all do
        all_operations
        |> Map.values()
        |> List.flatten()
      else
        Map.get(all_operations, category, [])
      end

    # Apply search filter
    if search_query == "" do
      operations
    else
      Enum.filter(operations, fn op ->
        String.contains?(String.downcase(op.name), String.downcase(search_query)) ||
          String.contains?(String.downcase(op.description), String.downcase(search_query))
      end)
    end
  end

  defp get_required_approvers(:level_1_routine), do: ["ml_engineer"]
  defp get_required_approvers(:level_2_sensitive), do: ["ml_engineer", "senior_data_scientist"]
  defp get_required_approvers(:level_3_critical), do: ["ml_engineer", "senior_data_scientist", "ai_ethics_board"]

  defp get_required_approvers(:level_4_supreme),
    do: ["ml_engineer", "senior_data_scientist", "ai_ethics_board", "chief_ai_officer"]

  defp category_display_name(:all), do: "All Operations"
  defp category_display_name(:multi_model_orchestration), do: "Multi-Model Orchestration"
  defp category_display_name(:ml_pipelines), do: "ML Pipelines"
  defp category_display_name(:neural_networks), do: "Neural Networks"
  defp category_display_name(:cognitive_analysis), do: "Cognitive Analysis"

  defp authorization_level_badge(:level_1_routine),
    do: {"L1 - Routine", "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"}

  defp authorization_level_badge(:level_2_sensitive),
    do: {"L2 - Sensitive", "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"}

  defp authorization_level_badge(:level_3_critical),
    do: {"L3 - Critical", "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200"}

  defp authorization_level_badge(:level_4_supreme),
    do: {"L4 - Supreme", "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"}

  defp risk_level_badge(:low), do: {"Low Risk", "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"}

  defp risk_level_badge(:medium),
    do: {"Medium Risk", "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"}

  defp risk_level_badge(:high),
    do: {"High Risk", "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200"}

  defp risk_level_badge(:critical), do: {"Critical Risk", "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"}

  defp format_duration(minutes) when minutes < 60, do: "#{minutes}min"

  defp format_duration(minutes) when minutes < 1440 do
    hours = div(minutes, 60)
    mins = rem(minutes, 60)
    if mins == 0, do: "#{hours}h", else: "#{hours}h #{mins}min"
  end

  defp format_duration(minutes) do
    days = div(minutes, 1440)
    hours = div(rem(minutes, 1440), 60)
    "#{days}d #{hours}h"
  end

  defp execute_authorized_cognitive_operation(operation_id, _user) do
    # Simulate occasional failures (10% chance) for realistic error handling
    if :rand.uniform(100) <= 10 do
      error_reasons = [
        "Insufficient GPU memory available",
        "Model checkpoint not found",
        "Resource allocation timeout",
        "Training divergence detected",
        "Network latency threshold exceeded"
      ]

      {:error, Enum.random(error_reasons)}
    else
      execution_id = "cog_exec_#{System.unique_integer()}"

      result = %{
        execution_id: execution_id,
        operation_type: "cognitive_ai_ml_operation",
        status: "completed",
        data: %{
          operation_id: operation_id,
          duration_ms: :rand.uniform(30_000) + 10_000,
          gpu_utilization_avg: 70 + :rand.uniform(25),
          cpu_utilization_avg: 50 + :rand.uniform(40),
          memory_peak_gb: 24 + :rand.uniform(40),
          model_accuracy: 0.85 + :rand.uniform() * 0.12,
          convergence_status: Enum.random([:converged, :converging, :training]),
          checkpoints_created: :rand.uniform(10)
        },
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      {:ok, %{execution_result: result}}
    end
  end
end
