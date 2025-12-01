defmodule PrismaticWeb.Components.HeartbeatIndicator do
  @moduledoc """
  # Heartbeat Indicator - The Living Pulse UI

  Real-time heartbeat component that shows system vitality with < 1 second latency.
  Subscribes to prismatic:heartbeat events from Runtime.Coordinator and displays:

  - **Green pulse**: System active (inflight > 0)
  - **Gray steady**: System idle (inflight = 0)
  - **Red flash**: System error/unhealthy
  - **Metrics display**: ok: X | fail: Y | timeout: Z | avg: Nms

  ## Usage in LiveView

      @spec mount(term(), term(), term()) :: term()
      def mount(_params, _session, socket) do
        if connected?(socket) do
          Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:heartbeat")
        end

        {:ok, assign(socket, :heartbeat, %{status: :idle, metrics: %{}})}
      end

      def handle_info({:prismatic, "prismatic:heartbeat", payload}, socket) do
        heartbeat = HeartbeatIndicator.extract_heartbeat_data(payload)
        {:noreply, assign(socket, :heartbeat, heartbeat)}
      end

      # In template
      <.heartbeat_indicator heartbeat={@heartbeat} />

  ## Component Features

  1. **Real-time Updates**: < 1s latency from event to display
  2. **Visual States**: Animated pulse for active, static for idle
  3. **Compact Metrics**: Essential numbers in minimal space
  4. **Responsive Design**: Works on mobile and desktop
  5. **Accessibility**: Screen reader friendly with ARIA labels
  """

  use Phoenix.Component

  attr :heartbeat, :map, required: true, doc: "Heartbeat data from coordinator"
  attr :size, :string, default: "normal", values: ~w(small normal large)
  attr :show_metrics, :boolean, default: true
  attr :class, :string, default: ""

  @spec heartbeat_indicator(term()) :: term()
  def heartbeat_indicator(assigns) do
    ~H"""
    <div class={[
      "flex items-center gap-2",
      size_classes(@size),
      @class
    ]}>
      <!-- Pulse indicator -->
      <div class="relative">
        <div class={[
          "rounded-full transition-all duration-300",
          pulse_size_classes(@size),
          status_classes(@heartbeat)
        ]}>
          <!-- Pulse animation for active state -->
          <div
            :if={@heartbeat.status == :active}
            class={[
              "absolute inset-0 rounded-full animate-ping opacity-30",
              status_color_classes(@heartbeat)
            ]}
          >
          </div>
        </div>
      </div>
      
    <!-- Metrics display -->
      <div :if={@show_metrics} class={metrics_text_classes(@size)}>
        <span class="text-green-600 dark:text-green-400 font-medium">
          {@heartbeat.metrics.ok || 0}
        </span>
        <span class="text-gray-400">|</span>
        <span class="text-red-500 dark:text-red-400 font-medium">
          {@heartbeat.metrics.failed || 0}
        </span>
        <span class="text-gray-400">|</span>
        <span class="text-yellow-600 dark:text-yellow-400 font-medium">
          {@heartbeat.metrics.timeout || 0}
        </span>
        <span class="text-gray-400">|</span>
        <span class="text-blue-600 dark:text-blue-400 font-medium">
          {format_latency(@heartbeat.metrics.avg_latency_ms)}
        </span>
      </div>
      
    <!-- Status text for accessibility -->
      <span class="sr-only">
        System status: {humanize_status(@heartbeat.status)}, {@heartbeat.metrics.inflight || 0} tasks in progress,
        Average latency {format_latency(@heartbeat.metrics.avg_latency_ms)}
      </span>
    </div>
    """
  end

  attr :heartbeat, :map, required: true
  attr :class, :string, default: ""

  @spec heartbeat_badge(term()) :: term()
  def heartbeat_badge(assigns) do
    ~H"""
    <div class={[
      "inline-flex items-center gap-1 px-2 py-1 rounded-full text-xs font-medium",
      badge_classes(@heartbeat),
      @class
    ]}>
      <div class={[
        "w-2 h-2 rounded-full",
        status_color_classes(@heartbeat)
      ]}>
        <div
          :if={@heartbeat.status == :active}
          class={[
            "w-2 h-2 rounded-full animate-pulse",
            status_color_classes(@heartbeat)
          ]}
        >
        </div>
      </div>
      <span>{humanize_status(@heartbeat.status)}</span>
      <span class="text-gray-500">({@heartbeat.metrics.inflight || 0})</span>
    </div>
    """
  end

  attr :heartbeat, :map, required: true
  attr :class, :string, default: ""

  @spec heartbeat_detailed(term()) :: term()
  def heartbeat_detailed(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-4",
      @class
    ]}>
      <div class="flex items-center justify-between mb-3">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          System Heartbeat
        </h3>
        <.heartbeat_badge heartbeat={@heartbeat} />
      </div>

      <div class="grid grid-cols-2 md:grid-cols-4 gap-4 mb-4">
        <div class="text-center">
          <div class="text-2xl font-bold text-green-600 dark:text-green-400">
            {@heartbeat.metrics.ok || 0}
          </div>
          <div class="text-sm text-gray-500">Success</div>
        </div>
        <div class="text-center">
          <div class="text-2xl font-bold text-red-500 dark:text-red-400">
            {@heartbeat.metrics.failed || 0}
          </div>
          <div class="text-sm text-gray-500">Failed</div>
        </div>
        <div class="text-center">
          <div class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">
            {@heartbeat.metrics.timeout || 0}
          </div>
          <div class="text-sm text-gray-500">Timeout</div>
        </div>
        <div class="text-center">
          <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
            {format_latency(@heartbeat.metrics.avg_latency_ms)}
          </div>
          <div class="text-sm text-gray-500">Avg Latency</div>
        </div>
      </div>

      <div class="flex items-center justify-between text-sm text-gray-600 dark:text-gray-400">
        <span>
          {@heartbeat.metrics.inflight || 0} tasks in progress
        </span>
        <span :if={@heartbeat.last_update}>
          Updated {format_relative_time(@heartbeat.last_update)}
        </span>
      </div>
    </div>
    """
  end

  ## Helper Functions

  defp size_classes("small"), do: "text-sm"
  defp size_classes("normal"), do: "text-base"
  defp size_classes("large"), do: "text-lg"

  defp pulse_size_classes("small"), do: "w-3 h-3"
  defp pulse_size_classes("normal"), do: "w-4 h-4"
  defp pulse_size_classes("large"), do: "w-5 h-5"

  defp metrics_text_classes("small"), do: "text-xs space-x-1"
  defp metrics_text_classes("normal"), do: "text-sm space-x-1"
  defp metrics_text_classes("large"), do: "text-base space-x-1"

  defp status_classes(heartbeat) do
    base_classes = ["transition-all duration-300"]

    status_classes =
      case determine_status(heartbeat) do
        :active -> ["bg-green-500", "shadow-green-500/50"]
        :idle -> ["bg-gray-400", "shadow-gray-400/30"]
        :degraded -> ["bg-yellow-500", "shadow-yellow-500/50"]
        :critical -> ["bg-red-500", "shadow-red-500/50", "animate-pulse"]
      end

    base_classes ++ status_classes
  end

  defp status_color_classes(heartbeat) do
    case determine_status(heartbeat) do
      :active -> "bg-green-500"
      :idle -> "bg-gray-400"
      :degraded -> "bg-yellow-500"
      :critical -> "bg-red-500"
    end
  end

  defp badge_classes(heartbeat) do
    case determine_status(heartbeat) do
      :active -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
      :idle -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"
      :degraded -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
      :critical -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
    end
  end

  defp determine_status(heartbeat) do
    inflight = heartbeat.metrics.inflight || 0
    failed = heartbeat.metrics.failed || 0
    ok = heartbeat.metrics.ok || 0
    avg_latency = heartbeat.metrics.avg_latency_ms || 0

    # Calculate failure rate
    total_completed = failed + ok
    failure_rate = if total_completed > 0, do: failed / total_completed, else: 0

    cond do
      # Critical: High failure rate or very high latency
      failure_rate > 0.2 or avg_latency > 10_000 -> :critical
      # Degraded: Moderate failure rate or high latency
      failure_rate > 0.1 or avg_latency > 5_000 -> :degraded
      # Active: Tasks in progress
      inflight > 0 -> :active
      # Idle: No tasks running
      true -> :idle
    end
  end

  defp humanize_status(:active), do: "Active"
  defp humanize_status(:idle), do: "Idle"
  defp humanize_status(:degraded), do: "Degraded"
  defp humanize_status(:critical), do: "Critical"

  defp format_latency(nil), do: "0ms"

  defp format_latency(latency) when is_number(latency) do
    cond do
      latency < 1000 -> "#{round(latency)}ms"
      latency < 60_000 -> "#{Float.round(latency / 1000, 1)}s"
      true -> "#{round(latency / 60_000)}m"
    end
  end

  defp format_latency(_), do: "0ms"

  defp format_relative_time(nil), do: "never"

  defp format_relative_time(datetime) when is_binary(datetime) do
    case DateTime.from_iso8601(datetime) do
      {:ok, dt, _} -> format_relative_time(dt)
      _ -> "unknown"
    end
  end

  defp format_relative_time(%DateTime{} = datetime) do
    diff_seconds = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime)

    cond do
      diff_seconds < 60 -> "#{diff_seconds}s ago"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      true -> "#{div(diff_seconds, 86_400)}d ago"
    end
  end

  defp format_relative_time(_), do: "unknown"

  ## LiveView Helper Functions

  @doc """
  Extract heartbeat data from runtime coordinator payload.

  Transforms the raw coordinator payload into the format expected by components.
  """
  @spec extract_heartbeat_data(term()) :: term()
  def extract_heartbeat_data(payload) do
    data = payload["data"] || %{}

    %{
      status: determine_status_from_data(data),
      metrics: %{
        inflight: data["inflight"] || 0,
        ok: data["ok"] || 0,
        failed: data["failed"] || 0,
        timeout: data["timeout"] || 0,
        avg_latency_ms: data["avg_latency_ms"] || 0
      },
      agents: data["agents"] || %{},
      system: data["system"] || %{},
      last_update: payload["t"]
    }
  end

  defp determine_status_from_data(data) do
    inflight = data["inflight"] || 0
    failed = data["failed"] || 0
    ok = data["ok"] || 0
    avg_latency = data["avg_latency_ms"] || 0

    # Calculate failure rate
    total_completed = failed + ok
    failure_rate = if total_completed > 0, do: failed / total_completed, else: 0

    cond do
      failure_rate > 0.2 or avg_latency > 10_000 -> :critical
      failure_rate > 0.1 or avg_latency > 5_000 -> :degraded
      inflight > 0 -> :active
      true -> :idle
    end
  end

  @doc """
  Subscribe to heartbeat events in LiveView mount.

  Call this in your LiveView's mount/3 callback.
  """
  @spec subscribe_to_heartbeat() :: term()
  def subscribe_to_heartbeat do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:heartbeat")
  end

  @doc """
  Handle heartbeat PubSub messages in LiveView.

  Add this to your LiveView's handle_info/2 callback:

      def handle_info({:prismatic, "prismatic:heartbeat", payload}, socket) do
        HeartbeatIndicator.handle_heartbeat_event(payload, socket, :heartbeat)
      end
  """
  @spec handle_heartbeat_event(term(), term(), term()) :: term()
  def handle_heartbeat_event(payload, socket, assign_key) do
    heartbeat = extract_heartbeat_data(payload)
    assign(socket, assign_key, heartbeat)
  end
end
