defmodule PrismaticWeb.PromptQueueDashboardLive do
  @moduledoc """
  Real-time monitoring dashboard for Durable PromptQueue.

  Displays live metrics:
  - Queue status counts (queued, running, succeeded, failed, cancelled)
  - ETS cache size
  - Throughput and latency metrics
  - Historical trends with Chart.js visualization
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Prompts.PromptQueue

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to queue telemetry events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "prompt_queue:telemetry")

      # Start periodic updates every 2 seconds
      :timer.send_interval(2000, self(), :update_queue_dashboard)
    end

    socket =
      socket
      |> assign(:page_title, "Prompt Queue Dashboard")
      |> assign(:current_page, :queue_dashboard)
      |> assign(:queue_stats, get_queue_stats())
      |> assign(:execution_history, get_execution_history())
      |> assign(:chart_data, initialize_chart_data())
      |> assign(:selected_execution, nil)

    {:ok, socket}
  end

  @impl true
  def handle_info(:update_queue_dashboard, socket) do
    # Real-time updates for dashboard
    updated_stats = get_queue_stats()
    updated_history = get_execution_history()

    updated_socket =
      socket
      |> assign(:queue_stats, updated_stats)
      |> assign(:execution_history, updated_history)
      |> update_chart_data(updated_stats)

    # Push Chart.js updates
    push_event(updated_socket, "update_queue_charts", %{
      stats: updated_stats,
      timestamp: DateTime.to_unix(DateTime.utc_now(), :millisecond)
    })

    {:noreply, updated_socket}
  end

  @impl true
  def handle_info({:queue_telemetry, _event_data}, socket) do
    # Handle real-time telemetry events from queue operations
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.live_component
      module={PrismaticWeb.Components.Navigation}
      id="navigation"
      current_page={:queue_dashboard}
      current_path="/queue/dashboard"
      page_title="Prompt Queue Dashboard"
    />

    <div class="min-h-screen bg-gray-50 dark:bg-gray-900 py-8">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Header -->
        <div class="mb-8">
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            🚀 Prompt Queue Dashboard
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-400">
            Real-time monitoring of durable prompt queue with Postgres persistence
          </p>
        </div>

        <!-- Queue Status Cards -->
        <div class="grid grid-cols-1 md:grid-cols-3 lg:grid-cols-5 gap-6 mb-8">
          <%= render_status_card(assigns, "Queued", @queue_stats["queued"] || 0, "bg-blue-500") %>
          <%= render_status_card(assigns, "Running", @queue_stats["running"] || 0, "bg-yellow-500") %>
          <%= render_status_card(assigns, "Succeeded", @queue_stats["succeeded"] || 0, "bg-green-500") %>
          <%= render_status_card(assigns, "Failed", @queue_stats["failed"] || 0, "bg-red-500") %>
          <%= render_status_card(assigns, "Cancelled", @queue_stats["cancelled"] || 0, "bg-gray-500") %>
        </div>

        <!-- Cache Info Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6 mb-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            💾 ETS Cache
          </h2>
          <div class="text-3xl font-bold text-blue-600 dark:text-blue-400">
            <%= @queue_stats[:cache_size] || 0 %> items
          </div>
          <p class="text-sm text-gray-600 dark:text-gray-400 mt-2">
            In-memory cache for fast access
          </p>
        </div>

        <!-- Chart.js Visualization Placeholder -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6 mb-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            📈 Queue Activity Over Time
          </h2>
          <canvas id="queue-activity-chart" phx-hook="QueueActivityChart" class="w-full h-64"></canvas>
        </div>

        <!-- Execution History (A1: Replay Minimal Loop) -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            🔄 Execution History (Last 50)
          </h2>

          <%= if Enum.empty?(@execution_history) do %>
            <div class="text-center py-8 text-gray-500 dark:text-gray-400">
              No executions yet. Start running prompts to see history here.
            </div>
          <% else %>
            <div class="overflow-x-auto">
              <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
                <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
                  <tr>
                    <th scope="col" class="px-6 py-3">UUID</th>
                    <th scope="col" class="px-6 py-3">Source</th>
                    <th scope="col" class="px-6 py-3">Client</th>
                    <th scope="col" class="px-6 py-3">Status</th>
                    <th scope="col" class="px-6 py-3">Priority</th>
                    <th scope="col" class="px-6 py-3">Runs</th>
                    <th scope="col" class="px-6 py-3">Created</th>
                    <th scope="col" class="px-6 py-3">Duration</th>
                  </tr>
                </thead>
                <tbody>
                  <%= for item <- @execution_history do %>
                    <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-700">
                      <td class="px-6 py-4 font-mono text-xs">
                        <%= String.slice(item.uuid, 0..7) %>
                      </td>
                      <td class="px-6 py-4"><%= item.source %></td>
                      <td class="px-6 py-4"><%= item.client %></td>
                      <td class="px-6 py-4">
                        <%= render_status_badge(item.status) %>
                      </td>
                      <td class="px-6 py-4"><%= item.priority %></td>
                      <td class="px-6 py-4 text-center">
                        <%= length(item.runs || []) %>
                      </td>
                      <td class="px-6 py-4 text-xs">
                        <%= format_timestamp(item.inserted_at) %>
                      </td>
                      <td class="px-6 py-4">
                        <%= format_duration(item.runs) %>
                      </td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp get_queue_stats do
    PromptQueue.stats()
  end

  defp initialize_chart_data do
    %{
      labels: [],
      queued: [],
      running: [],
      succeeded: [],
      failed: []
    }
  end

  defp update_chart_data(socket, _stats) do
    # TODO: Implement chart data accumulation
    socket
  end

  defp render_status_card(assigns, label, count, color_class) do
    icon = get_status_icon(label)

    assigns =
      assigns
      |> assign(:label, label)
      |> assign(:count, count)
      |> assign(:color_class, color_class)
      |> assign(:icon, icon)

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
      <div class={"w-12 h-12 rounded-full #{@color_class} flex items-center justify-center mb-4"}>
        <span class="text-2xl text-white">
          <%= @icon %>
        </span>
      </div>
      <h3 class="text-sm font-medium text-gray-600 dark:text-gray-400 mb-2">
        <%= @label %>
      </h3>
      <div class="text-3xl font-bold text-gray-900 dark:text-white">
        <%= @count %>
      </div>
    </div>
    """
  end

  defp get_status_icon("Queued"), do: "⏳"
  defp get_status_icon("Running"), do: "⚡"
  defp get_status_icon("Succeeded"), do: "✅"
  defp get_status_icon("Failed"), do: "❌"
  defp get_status_icon("Cancelled"), do: "🚫"
  defp get_status_icon(_), do: "❓"

  defp get_execution_history do
    PromptQueue.history(limit: 50)
  end

  defp render_status_badge(status) do
    {color_class, icon} =
      case status do
        "queued" -> {"bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300", "⏳"}
        "running" -> {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300", "⚡"}
        "succeeded" -> {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "✅"}
        "failed" -> {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "❌"}
        "cancelled" -> {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300", "🚫"}
        _ -> {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300", "❓"}
      end

    Phoenix.HTML.raw("""
    <span class="#{color_class} text-xs font-medium px-2.5 py-0.5 rounded">
      #{icon} #{String.upcase(status)}
    </span>
    """)
  end

  defp format_timestamp(datetime) do
    case datetime do
      %DateTime{} ->
        Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")

      %NaiveDateTime{} = naive ->
        naive
        |> DateTime.from_naive!("Etc/UTC")
        |> format_timestamp()

      _ ->
        "N/A"
    end
  end

  defp format_duration(runs) when is_list(runs) do
    case calculate_total_duration_ms(runs) do
      0 -> "-"
      duration_ms when duration_ms < 1000 -> "#{duration_ms}ms"
      duration_ms -> "#{Float.round(duration_ms / 1000, 2)}s"
    end
  end

  defp format_duration(_), do: "-"

  defp calculate_total_duration_ms(runs) do
    Enum.reduce(runs, 0, fn run, acc ->
      if run.started_at && run.finished_at do
        duration_ms = DateTime.diff(run.finished_at, run.started_at, :millisecond)
        acc + duration_ms
      else
        acc
      end
    end)
  end
end
