defmodule PrismaticWeb.Ops.DashboardLive do
  @moduledoc """
  Operations Dashboard for comprehensive operational monitoring and analytics.

  Provides real-time monitoring of all operational activities with BI-style
  dashboards showing execution metrics, success rates, and system health.

  ## Features

  - Real-time operations monitoring
  - Operation success/failure rate analytics
  - Category-based execution statistics
  - Recent operations timeline
  - Active operations tracking
  - Resource utilization metrics

  ## Supported Views

  - `:index` - Main dashboard overview
  - `:execute` - Execute specific operation type

  ## Examples

      # View main dashboard
      live "/ops/dashboard"

      # Execute operation type
      live "/ops/dashboard/reconnaissance"

  """

  use PrismaticWeb, :live_view

  @refresh_interval 5_000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to operations events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "operations:*")

      # Schedule periodic refresh
      :timer.send_interval(@refresh_interval, self(), :refresh_metrics)
    end

    {:ok,
     socket
     |> assign(:metrics, load_metrics())
     |> assign(:active_operations, load_active_operations())
     |> assign(:recent_operations, load_recent_operations())
     |> assign(:operation_stats, load_operation_stats())
     |> assign(:selected_operation_type, nil)}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"operation_type" => operation_type}, _url, socket) do
    {:noreply, assign(socket, :selected_operation_type, operation_type)}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_metrics, socket) do
    {:noreply,
     socket
     |> assign(:metrics, load_metrics())
     |> assign(:active_operations, load_active_operations())
     |> assign(:operation_stats, load_operation_stats())}
  end

  @impl true
  def handle_info({:operation_started, operation}, socket) do
    {:noreply, update(socket, :active_operations, &[operation | &1])}
  end

  @impl true
  def handle_info({:operation_completed, operation_id}, socket) do
    {:noreply,
     socket
     |> update(:active_operations, &Enum.reject(&1, fn op -> op.id == operation_id end))
     |> update(:recent_operations, &[load_operation(operation_id) | Enum.take(&1, 9)])}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_operation", %{"type" => operation_type}, socket) do
    {:noreply, push_patch(socket, to: ~p"/ops/dashboard/#{operation_type}")}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <.link
                navigate="/ops"
                class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
              >
                <.icon name="hero-arrow-left" class="h-5 w-5" />
              </.link>

              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white flex items-center space-x-2">
                  <.icon name="hero-chart-bar" class="h-6 w-6" />
                  <span>Operations Dashboard</span>
                </h1>
                <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                  Real-time operational monitoring and analytics
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-4">
              <div class="flex items-center space-x-2">
                <span class="w-2 h-2 bg-green-500 rounded-full animate-pulse"></span>
                <span class="text-sm text-gray-500 dark:text-gray-400">Live</span>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Key Metrics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm text-gray-600 dark:text-gray-300">Total Operations</p>
                <p class="text-3xl font-bold text-gray-900 dark:text-white mt-2">
                  {format_number(@metrics.total_operations)}
                </p>
              </div>
              <div class="p-3 bg-blue-100 dark:bg-blue-900 rounded-lg">
                <.icon name="hero-chart-bar" class="h-8 w-8 text-blue-600 dark:text-blue-400" />
              </div>
            </div>
            <p class="text-xs text-gray-500 dark:text-gray-400 mt-4">
              {format_change(@metrics.operations_change)}% vs last period
            </p>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm text-gray-600 dark:text-gray-300">Success Rate</p>
                <p class="text-3xl font-bold text-gray-900 dark:text-white mt-2">
                  {@metrics.success_rate}%
                </p>
              </div>
              <div class="p-3 bg-green-100 dark:bg-green-900 rounded-lg">
                <.icon name="hero-check-circle" class="h-8 w-8 text-green-600 dark:text-green-400" />
              </div>
            </div>
            <p class="text-xs text-gray-500 dark:text-gray-400 mt-4">
              {format_change(@metrics.success_rate_change)}% vs last period
            </p>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm text-gray-600 dark:text-gray-300">Active Operations</p>
                <p class="text-3xl font-bold text-gray-900 dark:text-white mt-2">
                  {length(@active_operations)}
                </p>
              </div>
              <div class="p-3 bg-yellow-100 dark:bg-yellow-900 rounded-lg">
                <.icon name="hero-arrow-path" class="h-8 w-8 text-yellow-600 dark:text-yellow-400" />
              </div>
            </div>
            <p class="text-xs text-gray-500 dark:text-gray-400 mt-4">
              Currently executing
            </p>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm text-gray-600 dark:text-gray-300">Avg Duration</p>
                <p class="text-3xl font-bold text-gray-900 dark:text-white mt-2">
                  {format_duration(@metrics.avg_duration)}
                </p>
              </div>
              <div class="p-3 bg-purple-100 dark:bg-purple-900 rounded-lg">
                <.icon name="hero-clock" class="h-8 w-8 text-purple-600 dark:text-purple-400" />
              </div>
            </div>
            <p class="text-xs text-gray-500 dark:text-gray-400 mt-4">
              {format_change(@metrics.duration_change)}% vs last period
            </p>
          </div>
        </div>

        <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
          <!-- Operation Stats by Category -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                Operations by Category
              </h3>
            </div>
            <div class="p-6">
              <div class="space-y-4">
                <%= for stat <- @operation_stats do %>
                  <div>
                    <div class="flex items-center justify-between mb-2">
                      <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                        {stat.category}
                      </span>
                      <span class="text-sm text-gray-500 dark:text-gray-400">
                        {stat.count} ops ({stat.percentage}%)
                      </span>
                    </div>
                    <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                      <div
                        class={"bg-#{stat.color}-600 h-2 rounded-full"}
                        style={"width: #{stat.percentage}%"}
                      >
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Active Operations -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                Active Operations
              </h3>
            </div>
            <div class="p-6">
              <%= if length(@active_operations) == 0 do %>
                <div class="text-center py-8">
                  <.icon name="hero-check-circle" class="h-12 w-12 text-gray-400 mx-auto mb-3" />
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    No active operations
                  </p>
                </div>
              <% else %>
                <div class="space-y-4">
                  <%= for operation <- @active_operations do %>
                    <div class="p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                      <div class="flex items-center justify-between mb-2">
                        <span class="text-sm font-medium text-gray-900 dark:text-white">
                          {operation.name}
                        </span>
                        <span class="text-xs text-gray-500 dark:text-gray-400">
                          {format_elapsed(operation.started_at)}
                        </span>
                      </div>
                      <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-1">
                        <div class="bg-blue-600 h-1 rounded-full animate-pulse w-1/2"></div>
                      </div>
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Recent Operations -->
        <div class="mt-8 bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
              Recent Operations
            </h3>
          </div>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead>
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Operation
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Category
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Status
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Duration
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Completed
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for operation <- @recent_operations do %>
                  <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                      {operation.name}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {operation.category}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class={status_badge_class(operation.status)}>
                        {operation.status}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {format_duration(operation.duration)}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {format_timestamp(operation.completed_at)}
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp load_metrics do
    %{
      total_operations: 1_234,
      operations_change: 12.5,
      success_rate: 94.2,
      success_rate_change: 2.1,
      avg_duration: 2.5,
      duration_change: -5.3
    }
  end

  defp load_active_operations do
    []
  end

  defp load_recent_operations do
    []
  end

  defp load_operation_stats do
    [
      %{category: "White Ops", count: 450, percentage: 36, color: "blue"},
      %{category: "Tactical Ops", count: 280, percentage: 23, color: "yellow"},
      %{category: "Recon Ops", count: 220, percentage: 18, color: "indigo"},
      %{category: "Gray Ops", count: 150, percentage: 12, color: "slate"},
      %{category: "Strategic Ops", count: 134, percentage: 11, color: "purple"}
    ]
  end

  defp load_operation(_operation_id) do
    %{
      id: "op_#{:rand.uniform(1000)}",
      name: "Sample Operation",
      category: "White Ops",
      status: "success",
      duration: 2.3,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp format_number(num) when num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 1)}M"
  end

  defp format_number(num) when num >= 1_000 do
    "#{Float.round(num / 1_000, 1)}K"
  end

  defp format_number(num), do: "#{num}"

  defp format_change(change) when change >= 0, do: "+#{Float.round(change, 1)}"
  defp format_change(change), do: "#{Float.round(change, 1)}"

  defp format_duration(seconds) when is_float(seconds) or is_integer(seconds) do
    cond do
      seconds < 60 -> "#{Float.round(seconds, 1)}s"
      seconds < 3600 -> "#{Float.round(seconds / 60, 1)}m"
      true -> "#{Float.round(seconds / 3600, 1)}h"
    end
  end

  defp format_duration(_), do: "N/A"

  defp format_elapsed(started_at) do
    diff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(started_at)
    format_duration(diff)
  end

  defp format_timestamp(timestamp) do
    Calendar.strftime(timestamp, "%Y-%m-%d %H:%M")
  end

  defp status_badge_class("success"),
    do:
      "px-2 py-1 inline-flex text-xs leading-5 font-semibold rounded-full bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp status_badge_class("failure"),
    do:
      "px-2 py-1 inline-flex text-xs leading-5 font-semibold rounded-full bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp status_badge_class(_),
    do:
      "px-2 py-1 inline-flex text-xs leading-5 font-semibold rounded-full bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"
end
