defmodule PrismaticWeb.HealthLive do
  @moduledoc """
  Real-time health monitoring dashboard LiveView.

  Provides live component health status with automatic refresh every 2 seconds.
  Uses the centralized Prismatic.Health module for consistent health checks.
  """

  use PrismaticWeb, :live_view

  @refresh_interval 2000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      send(self(), :load_health)
    end

    {:ok, assign(socket, :health_result, nil)}
  end

  @impl true
  def handle_info(:load_health, socket) do
    health_result = Prismatic.Health.check(timeout: 2000)
    Process.send_after(self(), :refresh_health, @refresh_interval)
    {:noreply, assign(socket, :health_result, health_result)}
  end

  def handle_info(:refresh_health, socket) do
    health_result = Prismatic.Health.check(timeout: 2000)
    Process.send_after(self(), :refresh_health, @refresh_interval)
    {:noreply, assign(socket, :health_result, health_result)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8">
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-white mb-2">
          System Health Dashboard
        </h1>
        <p class="text-gray-400">
          Real-time monitoring of all platform components (refreshes every 2 seconds)
        </p>
      </div>

      <%= if @health_result do %>
        <!-- Overall Status Card -->
        <div class="mb-8">
          <div class="bg-white/[0.03] rounded-lg shadow-sm p-6">
            <div class="flex items-center justify-between">
              <div>
                <h2 class="text-xl font-semibold text-white mb-1">
                  Overall Status
                </h2>
                <p class="text-sm text-gray-400">
                  Last checked: {@health_result.checked_at}
                </p>
              </div>
              <div class="flex items-center">
                {render_status_badge(assigns)}
              </div>
            </div>
          </div>
        </div>
        
    <!-- Component Status Table -->
        <div class="bg-white/[0.03] rounded-lg shadow-sm overflow-hidden">
          <div class="px-6 py-4 border-b border-white/5">
            <h3 class="text-lg font-semibold text-white">
              Component Status
            </h3>
          </div>
          <div class="overflow-x-auto">
            <table class="w-full text-sm text-left text-gray-400">
              <thead class="text-xs text-gray-300 uppercase bg-white/[0.03] text-gray-400">
                <tr>
                  <th scope="col" class="px-6 py-3">Component</th>
                  <th scope="col" class="px-6 py-3">Status</th>
                  <th scope="col" class="px-6 py-3">Latency</th>
                  <th scope="col" class="px-6 py-3">Details</th>
                </tr>
              </thead>
              <tbody>
                <%= for component <- @health_result.components do %>
                  <tr class="bg-white/[0.03] border-b bg-white/[0.03] border-white/5 hover:bg-white/5">
                    <th
                      scope="row"
                      class="px-6 py-4 font-medium text-white whitespace-nowrap text-white"
                    >
                      {format_component_name(component.name)}
                    </th>
                    <td class="px-6 py-4">
                      {render_component_status_badge(assigns, component)}
                    </td>
                    <td class="px-6 py-4">
                      <%= if component.latency_ms do %>
                        <span class="text-white font-mono">
                          {component.latency_ms}ms
                        </span>
                      <% else %>
                        <span class="text-gray-500">-</span>
                      <% end %>
                    </td>
                    <td class="px-6 py-4">
                      <%= if component.error do %>
                        <span class="text-xs text-red-400 font-mono">
                          {component.error}
                        </span>
                      <% else %>
                        <span class="text-gray-500">-</span>
                      <% end %>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      <% else %>
        <!-- Loading State -->
        <div class="mb-8">
          <div class="bg-white/[0.03] rounded-lg shadow-sm p-6">
            <div class="flex items-center justify-between">
              <div>
                <h2 class="text-xl font-semibold text-white mb-1">
                  Overall Status
                </h2>
                <p class="text-sm text-gray-400">
                  Checking components...
                </p>
              </div>
              <div class="flex items-center">
                <span class="inline-flex items-center px-4 py-2 text-sm font-medium rounded-lg bg-gray-900 text-gray-300">
                  <svg class="w-4 h-4 me-2 animate-spin" fill="none" viewBox="0 0 24 24">
                    <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                    <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z"></path>
                  </svg>
                  Loading
                </span>
              </div>
            </div>
          </div>
        </div>

        <div class="bg-white/[0.03] rounded-lg shadow-sm overflow-hidden">
          <div class="px-6 py-4 border-b border-white/5">
            <h3 class="text-lg font-semibold text-white">
              Component Status
            </h3>
          </div>
          <div class="p-6">
            <div class="animate-pulse space-y-4">
              <div :for={_i <- 1..6} class="flex items-center space-x-4">
                <div class="h-4 bg-white/5 rounded w-1/4"></div>
                <div class="h-4 bg-white/5 rounded w-16"></div>
                <div class="h-4 bg-white/5 rounded w-16"></div>
                <div class="h-4 bg-white/5 rounded w-1/3"></div>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_status_badge(assigns) do
    status = assigns.health_result.status

    {badge_color, text} =
      case status do
        "ok" -> {"green", "Operational"}
        "degraded" -> {"yellow", "Degraded"}
        "down" -> {"red", "Down"}
        _ -> {"gray", "Unknown"}
      end

    assigns = assign(assigns, badge_color: badge_color, status_text: text)

    ~H"""
    <span class={"inline-flex items-center px-4 py-2 text-sm font-medium rounded-lg bg-#{@badge_color}-100 text-#{@badge_color}-800 bg-#{@badge_color}-900 text-#{@badge_color}-300"}>
      <%= if @badge_color == "green" do %>
        <svg
          class="w-4 h-4 me-2"
          fill="currentColor"
          viewBox="0 0 20 20"
          xmlns="http://www.w3.org/2000/svg"
        >
          <path
            fill-rule="evenodd"
            d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
            clip-rule="evenodd"
          >
          </path>
        </svg>
      <% else %>
        <svg
          class="w-4 h-4 me-2"
          fill="currentColor"
          viewBox="0 0 20 20"
          xmlns="http://www.w3.org/2000/svg"
        >
          <path
            fill-rule="evenodd"
            d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
            clip-rule="evenodd"
          >
          </path>
        </svg>
      <% end %>
      {@status_text}
    </span>
    """
  end

  defp render_component_status_badge(assigns, component) do
    status = component.status

    badge_color =
      case status do
        "ok" -> "green"
        "degraded" -> "yellow"
        "down" -> "red"
        "unknown" -> "gray"
        _ -> "gray"
      end

    assigns = assign(assigns, badge_color: badge_color, status: status)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 text-xs font-medium rounded-full bg-#{@badge_color}-100 text-#{@badge_color}-800 bg-#{@badge_color}-900 text-#{@badge_color}-300"}>
      {String.upcase(@status)}
    </span>
    """
  end

  defp format_component_name(name) do
    name
    |> String.split("_")
    |> Enum.map_join(" ", &String.capitalize/1)
  end
end
