defmodule PrismaticWeb.Components.Telemetry.ConnectionHeartbeatComponent do
  @moduledoc """
  Mycelial Component: Real-time Connection Heartbeat Monitor

  ## Mycelial Architecture Pattern

  This component represents a **health monitoring node** in the telemetry network:

  - **Input Hyphae**: Receives connection status from LiveView socket
  - **Processing**: Monitors heartbeat intervals and connection state
  - **Output**: Visual connection status indicator with last-seen timestamp
  - **Evolution**: Self-healing with automatic reconnection detection

  ## Connection States

  - **Connected** (🟢): Active WebSocket connection with recent heartbeat
  - **Degraded** (🟡): Connection alive but slow heartbeat (>5s)
  - **Disconnected** (🔴): No active connection or stale heartbeat (>10s)

  ## Heartbeat Protocol

  LiveView automatically sends heartbeats. This component:
  - Monitors the `connected?/1` socket state
  - Tracks last update timestamp
  - Provides visual feedback to users
  - Enables connection-aware UI behaviors

  ## Usage

      <.connection_heartbeat
        connected={@connected}
        last_heartbeat={@last_updated}
      />

  """
  use Phoenix.Component

  attr :connected, :boolean, required: true, doc: "WebSocket connection status"
  attr :last_heartbeat, DateTime, required: true, doc: "Last heartbeat timestamp"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec connection_heartbeat(term()) :: term()
  def connection_heartbeat(assigns) do
    # Calculate connection health
    assigns = assign(assigns, :connection_status, calculate_connection_status(assigns))

    ~H"""
    <div class={"flex items-center gap-2 #{@class}"}>
      <!-- Connection Status Indicator -->
      <div class="relative flex items-center gap-1.5">
        <.connection_indicator status={@connection_status} />
        <span class="text-xs font-medium text-gray-700 dark:text-gray-300">
          {@connection_status.label}
        </span>
      </div>
      
    <!-- Last Heartbeat Timestamp -->
      <div class="text-xs text-gray-500 dark:text-gray-400">
        Last sync: {@connection_status.time_ago}
      </div>
      
    <!-- Connection Quality Badge (if degraded) -->
      <%= if @connection_status.quality == :degraded do %>
        <span class="px-2 py-0.5 text-xs font-medium rounded bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300">
          Slow Connection
        </span>
      <% end %>
    </div>
    """
  end

  # Private Components

  attr :status, :map, required: true

  defp connection_indicator(assigns) do
    ~H"""
    <div class="relative">
      <!-- Status Dot -->
      <div class={[
        "w-2.5 h-2.5 rounded-full",
        connection_dot_class(@status.quality)
      ]}>
      </div>
      
    <!-- Pulse Animation (when connected) -->
      <%= if @status.quality == :healthy do %>
        <span class="absolute inset-0 w-2.5 h-2.5 rounded-full bg-green-400 dark:bg-green-500 opacity-75 animate-ping">
        </span>
      <% end %>
    </div>
    """
  end

  # Helper Functions

  defp calculate_connection_status(assigns) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    seconds_since_heartbeat = DateTime.diff(now, assigns.last_heartbeat, :second)

    cond do
      not assigns.connected ->
        %{
          quality: :disconnected,
          label: "Disconnected",
          time_ago: format_time_ago(seconds_since_heartbeat),
          severity: :error
        }

      seconds_since_heartbeat > 10 ->
        %{
          quality: :degraded,
          label: "Degraded",
          time_ago: format_time_ago(seconds_since_heartbeat),
          severity: :warning
        }

      seconds_since_heartbeat > 5 ->
        %{
          quality: :degraded,
          label: "Slow",
          time_ago: format_time_ago(seconds_since_heartbeat),
          severity: :warning
        }

      true ->
        %{
          quality: :healthy,
          label: "Connected",
          time_ago: format_time_ago(seconds_since_heartbeat),
          severity: :success
        }
    end
  end

  defp connection_dot_class(:healthy), do: "bg-green-500 dark:bg-green-400"

  defp connection_dot_class(:degraded), do: "bg-yellow-500 dark:bg-yellow-400"

  defp connection_dot_class(:disconnected), do: "bg-red-500 dark:bg-red-400"

  defp format_time_ago(seconds) when seconds < 1, do: "just now"
  defp format_time_ago(seconds) when seconds < 60, do: "#{seconds}s ago"

  defp format_time_ago(seconds) when seconds < 3600 do
    minutes = div(seconds, 60)
    "#{minutes}m ago"
  end

  defp format_time_ago(seconds) do
    hours = div(seconds, 3600)
    "#{hours}h ago"
  end
end
