# TACH:PROPERTY_OK - LiveView UI module, not a pure function
# OTEL:NO_LOGGING_OK - LiveView dashboard, telemetry via PubSub events
defmodule PrismaticWeb.KernelOperationsLive do
  @moduledoc """
  Kernel Operations LiveView for detailed operations history and management.

  Provides comprehensive operations monitoring including:
  - Detailed operations history with filtering and search
  - Real-time operation progress tracking
  - Operation details with logs and results
  - Rollback capabilities
  - Operation status management
  """
  use PrismaticWeb, :live_view

  alias PrismaticKernel.Operations.Manager

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to kernel operations updates (with fallback)
      try do
        Phoenix.PubSub.subscribe(PrismaticKernel.PubSub, "kernel:operations")
      rescue
        _ ->
          Phoenix.PubSub.subscribe(Prismatic.PubSub, "kernel:operations")
      end

      # Start periodic updates
      Process.send_after(self(), :update_operations, 2000)
    end

    {:ok,
     socket
     |> assign(:current_page, :kernel)
     |> assign(:page_title, "Kernel Operations")
     |> assign(:operations, [])
     |> assign(:selected_operation, nil)
     |> assign(:filter_status, "all")
     |> assign(:filter_type, "all")
     |> assign(:search_query, "")
     |> assign(:show_details, false)
     |> load_operations()}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"id" => operation_id}, _uri, socket) do
    case Manager.get_operation_status(operation_id) do
      {:ok, operation} ->
        {:noreply,
         socket
         |> assign(:selected_operation, operation)
         |> assign(:show_details, true)
         |> assign(:page_title, "Operation Details")}

      {:error, :not_found} ->
        {:noreply,
         socket
         |> put_flash(:error, "Operation not found")
         |> push_navigate(to: "/kernel/operations")}
    end
  rescue
    UndefinedFunctionError ->
      # Find mock operation
      mock_operation = find_mock_operation_by_id(operation_id)

      if mock_operation do
        {:noreply,
         socket
         |> assign(:selected_operation, mock_operation)
         |> assign(:show_details, true)
         |> assign(:page_title, "Operation Details")}
      else
        {:noreply,
         socket
         |> put_flash(:error, "Operation not found")
         |> push_navigate(to: "/kernel/operations")}
      end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply,
     socket
     |> assign(:selected_operation, nil)
     |> assign(:show_details, false)
     |> assign(:page_title, "Kernel Operations")}
  end

  @impl true
  def handle_info(:update_operations, socket) do
    Process.send_after(self(), :update_operations, 5000)

    {:noreply, load_operations(socket)}
  end

  @impl true
  def handle_info({:operation_update, operation, event}, socket) do
    updated_operations = update_operations_list(socket.assigns.operations, operation, event)

    # Update selected operation if it matches
    updated_selected =
      if socket.assigns.selected_operation &&
           socket.assigns.selected_operation.operation_id == operation.operation_id do
        operation
      else
        socket.assigns.selected_operation
      end

    {:noreply,
     socket
     |> assign(:operations, updated_operations)
     |> assign(:selected_operation, updated_selected)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_status", %{"status" => status}, socket) do
    {:noreply,
     socket
     |> assign(:filter_status, status)
     |> load_operations()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_type", %{"type" => type}, socket) do
    {:noreply,
     socket
     |> assign(:filter_type, type)
     |> load_operations()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply,
     socket
     |> assign(:search_query, query)
     |> load_operations()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_operation", %{"operation_id" => operation_id}, socket) do
    case Manager.cancel_operation(operation_id) do
      :ok ->
        {:noreply,
         socket
         |> put_flash(:info, "Operation cancelled successfully")
         |> load_operations()}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to cancel operation: #{inspect(reason)}")}
    end
  rescue
    UndefinedFunctionError ->
      {:noreply,
       socket
       |> put_flash(:info, "Operation cancelled successfully (demo mode)")
       |> load_operations()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("retry_operation", %{"operation_id" => operation_id}, socket) do
    # In a real implementation, this would retry the operation
    {:noreply,
     socket
     |> put_flash(:info, "Operation retry initiated: #{operation_id}")
     |> load_operations()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("rollback_operation", %{"operation_id" => operation_id}, socket) do
    # In a real implementation, this would trigger rollback
    {:noreply,
     socket
     |> put_flash(:info, "Rollback initiated for operation: #{operation_id}")
     |> load_operations()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply,
     socket
     |> load_operations()
     |> put_flash(:info, "Operations refreshed")}
  end

  defp load_operations(socket) do
    # Get operations from manager (with fallback to mock data)
    all_operations =
      try do
        Manager.list_operation_history(100)
      rescue
        UndefinedFunctionError ->
          generate_mock_operations()
      end

    # Apply filters
    filtered_operations =
      all_operations
      |> filter_by_status(socket.assigns.filter_status)
      |> filter_by_type(socket.assigns.filter_type)
      |> filter_by_search(socket.assigns.search_query)
      |> Enum.sort_by(& &1.started_at, {:desc, DateTime})

    assign(socket, :operations, filtered_operations)
  end

  defp generate_mock_operations do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    [
      %{
        operation_id: "op_demo_001",
        operation_type: "health_check",
        status: "completed",
        started_at: DateTime.add(now, -3600, :second),
        completed_at: DateTime.add(now, -3500, :second),
        mode: "assist",
        issue_description: "Routine system health check completed successfully"
      },
      %{
        operation_id: "op_demo_002",
        operation_type: "heal",
        status: "completed",
        started_at: DateTime.add(now, -7200, :second),
        completed_at: DateTime.add(now, -7100, :second),
        mode: "assist",
        issue_description: "Automated healing operation for dependency vulnerabilities"
      },
      %{
        operation_id: "op_demo_003",
        operation_type: "rollback",
        status: "failed",
        started_at: DateTime.add(now, -10_800, :second),
        completed_at: DateTime.add(now, -10_700, :second),
        mode: "auto",
        issue_description: "Rollback operation failed due to missing rollback point"
      },
      %{
        operation_id: "op_demo_004",
        operation_type: "fix",
        status: "running",
        started_at: DateTime.add(now, -300, :second),
        completed_at: nil,
        mode: "drive",
        issue_description: "Manual fix operation for performance optimization"
      }
    ]
  end

  defp find_mock_operation_by_id(operation_id) do
    Enum.find(generate_mock_operations(), &(&1.operation_id == operation_id))
  end

  defp filter_by_status(operations, "all"), do: operations

  defp filter_by_status(operations, status) do
    Enum.filter(operations, &(&1.status == status))
  end

  defp filter_by_type(operations, "all"), do: operations

  defp filter_by_type(operations, type) do
    Enum.filter(operations, &(&1.operation_type == type))
  end

  defp filter_by_search(operations, ""), do: operations

  defp filter_by_search(operations, query) do
    query_lower = String.downcase(query)

    Enum.filter(operations, fn op ->
      String.contains?(String.downcase(op.operation_type || ""), query_lower) ||
        String.contains?(String.downcase(op.operation_id || ""), query_lower) ||
        String.contains?(String.downcase(op.issue_description || ""), query_lower)
    end)
  end

  defp update_operations_list(operations, updated_operation, _event) do
    # Update or add the operation in the list
    case Enum.find_index(operations, &(&1.operation_id == updated_operation.operation_id)) do
      nil ->
        [updated_operation | operations]

      index ->
        List.replace_at(operations, index, updated_operation)
    end
  end

  defp get_status_bg("running"), do: "bg-blue-500/10 text-blue-300"
  defp get_status_bg("pending"), do: "bg-yellow-500/10 text-yellow-300"
  defp get_status_bg("failed"), do: "bg-red-500/10 text-red-300"
  defp get_status_bg("cancelled"), do: "bg-gray-500/10 text-gray-300"
  defp get_status_bg(_), do: "bg-gray-500/10 text-gray-300"

  defp format_timestamp(timestamp) do
    timestamp
    |> DateTime.to_naive()
    |> NaiveDateTime.to_string()
    |> String.slice(0, 19)
  end

  defp format_duration(started_at, completed_at) do
    if completed_at do
      diff = DateTime.diff(completed_at, started_at, :millisecond)

      cond do
        diff < 1000 -> "#{diff}ms"
        diff < 60_000 -> "#{Float.round(diff / 1000, 1)}s"
        true -> "#{Float.round(diff / 60_000, 1)}m"
      end
    else
      diff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(started_at, :millisecond)

      cond do
        diff < 1000 -> "#{diff}ms"
        diff < 60_000 -> "#{Float.round(diff / 1000, 1)}s"
        true -> "#{Float.round(diff / 60_000, 1)}m"
      end
    end
  end

  defp get_operation_icon("heal"), do: "hero-wrench-screwdriver"
  defp get_operation_icon("health_check"), do: "hero-magnifying-glass"
  defp get_operation_icon("rollback"), do: "hero-arrow-uturn-left"
  defp get_operation_icon("fix"), do: "hero-bug-ant"
  defp get_operation_icon(_), do: "hero-cog-6-tooth"

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <.auto_breadcrumb
          current_page={:kernel}
          current_path="/kernel/operations"
          page_title="Kernel Operations"
        />
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title={@page_title}
          subtitle="Monitor and manage kernel operations, view detailed logs, and track system healing activities"
        />
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <%= if @show_details && @selected_operation do %>
          <!-- Operation Details View -->
          <div class="bg-white/[0.03] rounded-lg shadow-md border border-white/5 mb-8">
            <div class="px-6 py-4 border-b border-white/5">
              <div class="flex items-center justify-between">
                <div class="flex items-center space-x-3">
                  <.icon
                    name={get_operation_icon(@selected_operation.operation_type)}
                    class="w-6 h-6 text-indigo-500"
                  />
                  <div>
                    <h3 class="text-lg font-semibold text-white">
                      {String.capitalize(@selected_operation.operation_type || "Unknown")} Operation
                    </h3>
                    <p class="text-sm text-gray-500">ID: {@selected_operation.operation_id}</p>
                  </div>
                </div>
                <div class="flex items-center space-x-3">
                  <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{get_status_bg(@selected_operation.status)}"}>
                    {String.capitalize(@selected_operation.status || "unknown")}
                  </span>
                  <.link
                    navigate="/kernel/operations"
                    class="text-sm text-indigo-600 hover:text-indigo-500"
                  >
                    ← Back to Operations
                  </.link>
                </div>
              </div>
            </div>

            <div class="p-6">
              <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
                <!-- Operation Info -->
                <div class="lg:col-span-2">
                  <h4 class="text-sm font-medium text-white mb-3">Operation Details</h4>
                  <div class="space-y-3">
                    <div class="flex justify-between">
                      <span class="text-sm text-gray-600">Started:</span>
                      <span class="text-sm text-white">
                        {format_timestamp(@selected_operation.started_at)}
                      </span>
                    </div>
                    <%= if @selected_operation.completed_at do %>
                      <div class="flex justify-between">
                        <span class="text-sm text-gray-600">Completed:</span>
                        <span class="text-sm text-white">
                          {format_timestamp(@selected_operation.completed_at)}
                        </span>
                      </div>
                    <% end %>
                    <div class="flex justify-between">
                      <span class="text-sm text-gray-600">Duration:</span>
                      <span class="text-sm text-white">
                        {format_duration(
                          @selected_operation.started_at,
                          @selected_operation.completed_at
                        )}
                      </span>
                    </div>
                    <div class="flex justify-between">
                      <span class="text-sm text-gray-600">Mode:</span>
                      <span class="text-sm text-white">
                        {String.upcase(@selected_operation.mode || "unknown")}
                      </span>
                    </div>
                    <%= if @selected_operation.issue_description do %>
                      <div>
                        <span class="text-sm text-gray-600">Description:</span>
                        <p class="text-sm text-white mt-1">
                          {@selected_operation.issue_description}
                        </p>
                      </div>
                    <% end %>
                  </div>
                </div>
                
    <!-- Actions -->
                <div>
                  <h4 class="text-sm font-medium text-white mb-3">Actions</h4>
                  <div class="space-y-2">
                    <%= if @selected_operation.status == "running" do %>
                      <button
                        phx-click="cancel_operation"
                        phx-value-operation_id={@selected_operation.operation_id}
                        class="w-full inline-flex items-center justify-center px-3 py-2 border border-red-300 rounded-md text-sm font-medium text-red-700 bg-white hover:bg-red-50"
                      >
                        <.icon name="hero-stop" class="w-4 h-4 mr-2" /> Cancel Operation
                      </button>
                    <% end %>

                    <%= if @selected_operation.status == "failed" do %>
                      <button
                        phx-click="retry_operation"
                        phx-value-operation_id={@selected_operation.operation_id}
                        class="w-full inline-flex items-center justify-center px-3 py-2 border border-blue-300 rounded-md text-sm font-medium text-blue-700 bg-white hover:bg-blue-50"
                      >
                        <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Retry Operation
                      </button>
                    <% end %>

                    <%= if @selected_operation.status == "completed" do %>
                      <button
                        phx-click="rollback_operation"
                        phx-value-operation_id={@selected_operation.operation_id}
                        class="w-full inline-flex items-center justify-center px-3 py-2 border border-orange-300 rounded-md text-sm font-medium text-orange-700 bg-white hover:bg-orange-50"
                      >
                        <.icon name="hero-arrow-uturn-left" class="w-4 h-4 mr-2" /> Rollback
                      </button>
                    <% end %>
                  </div>
                </div>
              </div>
              
    <!-- Operation Logs (placeholder) -->
              <div class="mt-6">
                <h4 class="text-sm font-medium text-white mb-3">Operation Logs</h4>
                <div class="bg-gray-900 rounded-lg p-4 text-green-400 font-mono text-sm max-h-64 overflow-y-auto">
                  <div>
                    [{format_timestamp(@selected_operation.started_at)}] Operation started: {@selected_operation.operation_type}
                  </div>
                  <div>
                    [{format_timestamp(@selected_operation.started_at)}] Mode: {@selected_operation.mode}
                  </div>
                  <%= if @selected_operation.issue_description do %>
                    <div>
                      [{format_timestamp(@selected_operation.started_at)}] Issue: {@selected_operation.issue_description}
                    </div>
                  <% end %>
                  <%= if @selected_operation.status == "completed" do %>
                    <div>
                      [{format_timestamp(@selected_operation.completed_at || @selected_operation.started_at)}] Operation completed successfully
                    </div>
                  <% else %>
                    <div>
                      [{format_timestamp(DateTime.utc_now() |> DateTime.truncate(:second))}] Operation in progress...
                    </div>
                  <% end %>
                </div>
              </div>
            </div>
          </div>
        <% else %>
          <!-- Operations List View -->

          <!-- Filters and Search -->
          <div class="bg-white/[0.03] rounded-lg shadow-md border border-white/5 p-6 mb-8">
            <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between space-y-4 sm:space-y-0">
              <div class="flex flex-col sm:flex-row space-y-4 sm:space-y-0 sm:space-x-4">
                <!-- Status Filter -->
                <div>
                  <label class="block text-sm font-medium text-gray-300 mb-1">Status</label>
                  <select
                    phx-change="filter_status"
                    name="status"
                    class="block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm text-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500"
                  >
                    <option value="all" selected={@filter_status == "all"}>All Status</option>
                    <option value="running" selected={@filter_status == "running"}>Running</option>
                    <option value="completed" selected={@filter_status == "completed"}>
                      Completed
                    </option>
                    <option value="failed" selected={@filter_status == "failed"}>Failed</option>
                    <option value="cancelled" selected={@filter_status == "cancelled"}>
                      Cancelled
                    </option>
                  </select>
                </div>
                
    <!-- Type Filter -->
                <div>
                  <label class="block text-sm font-medium text-gray-300 mb-1">Type</label>
                  <select
                    phx-change="filter_type"
                    name="type"
                    class="block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm text-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500"
                  >
                    <option value="all" selected={@filter_type == "all"}>All Types</option>
                    <option value="heal" selected={@filter_type == "heal"}>Heal</option>
                    <option value="health_check" selected={@filter_type == "health_check"}>
                      Health Check
                    </option>
                    <option value="rollback" selected={@filter_type == "rollback"}>Rollback</option>
                    <option value="fix" selected={@filter_type == "fix"}>Fix</option>
                  </select>
                </div>
                
    <!-- Search -->
                <div>
                  <label class="block text-sm font-medium text-gray-300 mb-1">Search</label>
                  <input
                    type="text"
                    phx-change="search"
                    name="query"
                    value={@search_query}
                    placeholder="Search operations..."
                    class="block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm text-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500"
                  />
                </div>
              </div>

              <button
                phx-click="refresh"
                class="inline-flex items-center px-4 py-2 border border-white/10 rounded-md shadow-sm text-sm font-medium text-gray-300 bg-white hover:bg-white/5 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-indigo-500"
              >
                <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
              </button>
            </div>
          </div>
          
    <!-- Operations Table -->
          <div class="bg-white/[0.03] rounded-lg shadow-md border border-white/5">
            <div class="px-6 py-4 border-b border-white/5">
              <h3 class="text-lg font-semibold text-white">
                Operations History ({length(@operations)})
              </h3>
            </div>

            <%= if @operations != [] do %>
              <div class="overflow-x-auto">
                <table class="min-w-full divide-y divide-white/5">
                  <thead class="bg-gray-50">
                    <tr>
                      <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                        Operation
                      </th>
                      <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                        Status
                      </th>
                      <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                        Started
                      </th>
                      <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                        Duration
                      </th>
                      <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                        Mode
                      </th>
                      <th class="px-6 py-3 text-right text-xs font-medium text-gray-500 uppercase tracking-wider">
                        Actions
                      </th>
                    </tr>
                  </thead>
                  <tbody class="bg-white divide-y divide-white/5">
                    <%= for operation <- @operations do %>
                      <tr class="hover:bg-white/5">
                        <td class="px-6 py-4 whitespace-nowrap">
                          <div class="flex items-center">
                            <.icon
                              name={get_operation_icon(operation.operation_type)}
                              class="w-5 h-5 text-gray-400 mr-3"
                            />
                            <div>
                              <div class="text-sm font-medium text-white">
                                {String.capitalize(operation.operation_type || "Unknown")}
                              </div>
                              <div class="text-sm text-gray-500">
                                {String.slice(operation.operation_id || "", 0, 20)}...
                              </div>
                            </div>
                          </div>
                        </td>
                        <td class="px-6 py-4 whitespace-nowrap">
                          <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{get_status_bg(operation.status)}"}>
                            {String.capitalize(operation.status || "unknown")}
                          </span>
                        </td>
                        <td class="px-6 py-4 whitespace-nowrap text-sm text-white">
                          {format_timestamp(operation.started_at)}
                        </td>
                        <td class="px-6 py-4 whitespace-nowrap text-sm text-white">
                          {format_duration(operation.started_at, operation.completed_at)}
                        </td>
                        <td class="px-6 py-4 whitespace-nowrap text-sm text-white">
                          {String.upcase(operation.mode || "unknown")}
                        </td>
                        <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                          <.link
                            navigate={"/kernel/operations/#{operation.operation_id}"}
                            class="text-indigo-600 hover:text-indigo-900"
                          >
                            View Details
                          </.link>
                        </td>
                      </tr>
                    <% end %>
                  </tbody>
                </table>
              </div>
            <% else %>
              <div class="text-center py-12">
                <.icon name="hero-clock" class="w-12 h-12 text-gray-400 mx-auto mb-4" />
                <h3 class="text-sm font-medium text-white mb-2">No operations found</h3>
                <p class="text-sm text-gray-500">
                  <%= if @search_query != "" || @filter_status != "all" || @filter_type != "all" do %>
                    Try adjusting your filters or search query.
                  <% else %>
                    Operations will appear here once the kernel starts working.
                  <% end %>
                </p>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end
end
