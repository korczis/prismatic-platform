defmodule PrismaticWeb.Components.SystemStatusComponent do
  @moduledoc """
  Reusable component for displaying system status indicators.

  Provides visual indicators for health status with Flowbite design patterns.
  """

  use Phoenix.Component

  @doc """
  Renders a status indicator badge with appropriate styling.

  ## Attributes

  - `status` - Status atom (`:healthy`, `:degraded`, `:offline`, `:warning`, `:unknown`)
  - `label` - Label text to display
  - `timestamp` - Optional timestamp (DateTime)
  - `details` - Optional additional details

  ## Examples

      <.status_indicator status={:healthy} label="System Health" timestamp={DateTime.utc_now() |> DateTime.truncate(:second)} />
      <.status_indicator status={:degraded} label="Meilisearch" details="Circuit half-open" />
  """
  attr :status, :atom, required: true
  attr :label, :string, required: true
  attr :timestamp, :any, default: nil
  attr :details, :string, default: nil
  attr :class, :string, default: ""

  @spec status_indicator(term()) :: term()
  def status_indicator(assigns) do
    ~H"""
    <div class={[
      "flex items-center justify-between p-4 rounded-lg border",
      status_bg_class(@status),
      @class
    ]}>
      <div class="flex items-center space-x-3">
        <div class={["w-3 h-3 rounded-full", status_dot_class(@status)]} />
        <div>
          <div class="font-medium text-white">{@label}</div>
          <div :if={@details} class="text-sm text-gray-400">{@details}</div>
          <div :if={@timestamp} class="text-xs text-gray-500">
            {format_timestamp(@timestamp)}
          </div>
        </div>
      </div>
      <span class={["px-3 py-1 text-xs font-semibold rounded-full", status_badge_class(@status)]}>
        {status_text(@status)}
      </span>
    </div>
    """
  end

  @doc """
  Renders a metric card for displaying numerical values.

  ## Attributes

  - `label` - Metric label
  - `value` - Metric value
  - `unit` - Optional unit (e.g., "ms", "MB", "%")
  - `trend` - Optional trend indicator (`:up`, `:down`, `:stable`)
  - `color` - Optional color theme (`:blue`, `:green`, `:purple`, `:orange`, `:red`)
  """
  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :unit, :string, default: ""
  attr :trend, :atom, default: nil
  attr :color, :atom, default: :blue
  attr :class, :string, default: ""

  @spec metric_card(term()) :: term()
  def metric_card(assigns) do
    ~H"""
    <div class={["bg-white/[0.03] rounded-lg shadow p-6", @class]}>
      <div class="flex justify-between items-start mb-2">
        <div class="text-sm font-medium text-gray-400">{@label}</div>
        <div :if={@trend} class={["text-xs font-medium", trend_color(@trend)]}>
          <span :if={@trend == :up}>↑</span>
          <span :if={@trend == :down}>↓</span>
          <span :if={@trend == :stable}>→</span>
        </div>
      </div>
      <div class={["text-3xl font-bold", metric_color(@color)]}>
        {@value}<span :if={@unit != ""} class="text-xl ml-1">{@unit}</span>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp status_bg_class(:healthy), do: "bg-green-50 bg-green-500/10/20 border-green-500/20"
  defp status_bg_class(:degraded), do: "bg-yellow-50 bg-yellow-500/10/20 border-yellow-500/20"
  defp status_bg_class(:warning), do: "bg-orange-50 bg-orange-500/10/20 border-orange-200 border-orange-800"
  defp status_bg_class(:offline), do: "bg-red-50 bg-red-500/10/20 border-red-500/20"
  defp status_bg_class(_), do: "bg-white/[0.03] border-white/5"

  defp status_dot_class(:healthy), do: "bg-green-500 animate-pulse"
  defp status_dot_class(:degraded), do: "bg-yellow-500"
  defp status_dot_class(:warning), do: "bg-orange-500"
  defp status_dot_class(:offline), do: "bg-red-500"
  defp status_dot_class(_), do: "bg-gray-400"

  defp status_badge_class(:healthy), do: "bg-green-100 text-green-800 bg-green-500/10 text-green-300"
  defp status_badge_class(:degraded), do: "bg-yellow-100 text-yellow-800 bg-yellow-500/10 text-yellow-300"
  defp status_badge_class(:warning), do: "bg-orange-100 text-orange-800 bg-orange-500/10 text-orange-300"
  defp status_badge_class(:offline), do: "bg-red-100 text-red-800 bg-red-500/10 text-red-300"
  defp status_badge_class(_), do: "bg-gray-100 text-gray-200 bg-white/5 text-gray-200"

  defp status_text(:healthy), do: "ONLINE"
  defp status_text(:degraded), do: "DEGRADED"
  defp status_text(:warning), do: "WARNING"
  defp status_text(:offline), do: "OFFLINE"
  defp status_text(_), do: "UNKNOWN"

  defp trend_color(:up), do: "text-green-400"
  defp trend_color(:down), do: "text-red-400"
  defp trend_color(:stable), do: "text-gray-400"

  defp metric_color(:blue), do: "text-blue-400"
  defp metric_color(:green), do: "text-green-400"
  defp metric_color(:purple), do: "text-purple-400"
  defp metric_color(:orange), do: "text-orange-600 text-orange-400"
  defp metric_color(:red), do: "text-red-400"
  defp metric_color(_), do: "text-white"

  defp format_timestamp(nil), do: "N/A"

  defp format_timestamp(%DateTime{} = dt) do
    Calendar.strftime(dt, "%H:%M:%S")
  end

  defp format_timestamp(_), do: "N/A"
end
