defmodule PrismaticWeb.Components.Telemetry.RefreshControlComponent do
  @moduledoc """
  Mycelial Component: Auto-Refresh Control Panel

  ## Mycelial Architecture Pattern

  This component represents a **control node** in the telemetry network:

  - **Input Hyphae**: Receives current refresh interval setting from LiveView socket
  - **Processing**: Manages user selection and visual feedback
  - **Output**: User events trigger interval changes in parent LiveView
  - **Evolution**: Self-contained UI logic, independently evolvable

  ## Refresh Intervals

  - **Off**: Manual refresh only (no automatic updates)
  - **5 seconds**: High-frequency updates (intensive)
  - **10 seconds**: Moderate updates (balanced)
  - **30 seconds**: Low-frequency updates (lightweight)
  - **1 minute**: Minimal updates (background monitoring)

  ## User Experience

  - Visual indicator shows current interval
  - Active interval highlighted with primary color
  - One-click interval switching
  - Immediate feedback on selection

  ## Usage

      <.refresh_control
        current_interval={@refresh_interval}
        class="..."
      />

  Parent LiveView must handle the "set_refresh_interval" event:

      @spec handle_event(term(), term(), term()) :: term()
      def handle_event("set_refresh_interval", %{"interval" => interval}, socket) do
        # Update interval and reschedule
      end

  """
  use Phoenix.Component

  @doc """
  Renders the auto-refresh control panel with interval selection buttons.

  ## Attributes

  - `current_interval` (required): Current refresh interval in milliseconds (0 = off)
  - `class` (optional): Additional CSS classes for styling
  """
  attr :current_interval, :integer, required: true, doc: "Current refresh interval in milliseconds (0 = off)"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec refresh_control(term()) :: term()
  def refresh_control(assigns) do
    # Calculate which interval is active for visual feedback
    assigns = assign(assigns, :intervals, interval_options())

    ~H"""
    <div class={["flex items-center gap-3", @class]}>
      <!-- Label -->
      <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
        Auto-refresh:
      </span>
      
    <!-- Interval Buttons -->
      <div class="inline-flex rounded-lg shadow-sm" role="group">
        <%= for interval <- @intervals do %>
          <button
            type="button"
            phx-click="set_refresh_interval"
            phx-value-interval={interval.value}
            class={[
              "px-4 py-2 text-sm font-medium border",
              interval_button_classes(interval, @current_interval)
            ]}
          >
            {interval.label}
          </button>
        <% end %>
      </div>
      
    <!-- Visual Indicator (pulse when active) -->
      <%= if @current_interval > 0 do %>
        <div class="flex items-center gap-1.5">
          <span class="relative flex h-2.5 w-2.5">
            <span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-green-400 opacity-75"></span>
            <span class="relative inline-flex rounded-full h-2.5 w-2.5 bg-green-500"></span>
          </span>
          <span class="text-xs text-gray-500 dark:text-gray-400">
            Active
          </span>
        </div>
      <% end %>
    </div>
    """
  end

  # Private Helpers

  defp interval_options do
    [
      %{value: 0, label: "Off"},
      %{value: 5_000, label: "5s"},
      %{value: 10_000, label: "10s"},
      %{value: 30_000, label: "30s"},
      %{value: 60_000, label: "1m"}
    ]
  end

  defp interval_button_classes(interval, current_interval) do
    base_classes = "focus:ring-2 focus:ring-blue-500 focus:outline-none transition-colors duration-150"

    if interval.value == current_interval do
      # Active interval - primary color
      [
        base_classes,
        "bg-blue-600 hover:bg-blue-700 text-white border-blue-600 dark:bg-blue-500 dark:hover:bg-blue-600"
      ]
    else
      # Inactive interval - secondary color
      [
        base_classes,
        "bg-white hover:bg-gray-100 text-gray-700 border-gray-200 dark:bg-gray-800 dark:hover:bg-gray-700 dark:text-gray-300 dark:border-gray-600"
      ]
    end
  end
end
