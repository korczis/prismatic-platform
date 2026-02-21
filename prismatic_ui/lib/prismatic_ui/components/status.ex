defmodule PrismaticUI.Components.Status do
  @moduledoc """
  Status indicator components for showing health, progress, and state information.

  These components provide consistent visual indicators for various system states,
  health statuses, and progress tracking across your application.

  ## Component Categories

  - **Status Badges** - Colored badges showing system status (active, error, pending, etc.)
  - **Health Indicators** - Dot indicators with optional text for health status
  - **Progress Bars** - Animated progress indicators with percentage display
  - **Confidence Gauges** - Circular gauges for confidence scoring
  - **Activity Indicators** - Pulse animations and loading states

  ## Usage

      <.status_badge status={:active} size={:lg} />
      <.health_indicator status={:healthy} show_text />
      <.progress_bar value={85} max={100} label="Processing..." />
      <.confidence_gauge score={0.89} size={:lg} />

  ## Theming

  All components support dark mode and follow Flowbite color conventions:
  - Green: Success, healthy, active states
  - Yellow: Warning, degraded states
  - Red: Error, critical, failed states
  - Blue: Information, processing states
  - Gray: Neutral, unknown, inactive states
  """

  use Phoenix.Component

  @doc """
  Renders a status badge with customizable color and size.

  ## Attributes

  - `status` (atom, required) - Status type (:active, :running, :complete, :error, :queued, :pending, :healthy, :degraded, :unhealthy, :critical)
  - `size` (atom, default: :md) - Badge size (:sm, :md, :lg)
  - `class` (string, default: "") - Additional CSS classes

  ## Examples

      <.status_badge status={:active} />
      <.status_badge status={:error} size={:lg} />
      <.status_badge status={:pending} size={:sm} />
  """
  attr :status, :atom, required: true
  attr :size, :atom, default: :md
  attr :class, :string, default: ""

  def status_badge(assigns) do
    {color_classes, label} = get_status_config(assigns.status)
    size_classes = get_size_classes(assigns.size)

    assigns =
      assign(assigns,
        color_classes: color_classes,
        label: label,
        size_classes: size_classes
      )

    ~H"""
    <span class={[
      "inline-flex items-center font-medium rounded-full",
      @color_classes,
      @size_classes,
      @class
    ]}>
      {@label}
    </span>
    """
  end

  @doc """
  Renders a health indicator with a colored dot and optional text.

  ## Attributes

  - `status` (atom, required) - Health status (:healthy, :degraded, :unhealthy, :critical, :unknown)
  - `show_text` (boolean, default: false) - Show status text next to dot
  - `pulse` (boolean, default: false) - Add pulse animation
  - `size` (atom, default: :md) - Indicator size (:sm, :md, :lg)
  - `class` (string, default: "") - Additional CSS classes

  ## Examples

      <.health_indicator status={:healthy} />
      <.health_indicator status={:degraded} show_text pulse />
      <.health_indicator status={:critical} size={:lg} />
  """
  attr :status, :atom, required: true
  attr :show_text, :boolean, default: false
  attr :pulse, :boolean, default: false
  attr :size, :atom, default: :md
  attr :class, :string, default: ""

  def health_indicator(assigns) do
    dot_color = get_health_dot_color(assigns.status)
    {dot_size, text_size} = get_health_indicator_sizes(assigns.size)
    status_text = get_status_text(assigns.status)

    assigns =
      assign(assigns,
        dot_color: dot_color,
        dot_size: dot_size,
        text_size: text_size,
        status_text: status_text
      )

    ~H"""
    <div class={["flex items-center space-x-2", @class]}>
      <div class={[
        "rounded-full",
        @dot_color,
        @dot_size,
        if(@pulse, do: "animate-pulse", else: "")
      ]}>
      </div>
      <span :if={@show_text} class={["text-gray-400", @text_size]}>
        {@status_text}
      </span>
    </div>
    """
  end

  @doc """
  Renders an animated progress bar with percentage display.

  ## Attributes

  - `value` (integer, required) - Current progress value
  - `max` (integer, default: 100) - Maximum value
  - `label` (string, optional) - Progress label text
  - `show_percentage` (boolean, default: true) - Show percentage text
  - `animated` (boolean, default: true) - Enable progress animation
  - `color` (atom, default: :blue) - Progress bar color (:blue, :green, :yellow, :red, :purple)
  - `size` (atom, default: :md) - Progress bar height (:sm, :md, :lg)
  - `class` (string, default: "") - Additional CSS classes

  ## Examples

      <.progress_bar value={75} label="Upload Progress" />
      <.progress_bar value={42} max={200} color={:green} />
      <.progress_bar value={90} size={:lg} animated={false} />
  """
  attr :value, :integer, required: true
  attr :max, :integer, default: 100
  attr :label, :string, default: nil
  attr :show_percentage, :boolean, default: true
  attr :animated, :boolean, default: true
  attr :color, :atom, default: :blue
  attr :size, :atom, default: :md
  attr :class, :string, default: ""

  def progress_bar(assigns) do
    percentage = min(100, round(assigns.value / assigns.max * 100))
    progress_color = get_progress_color(assigns.color)
    height_class = get_progress_height(assigns.size)

    assigns =
      assign(assigns,
        percentage: percentage,
        progress_color: progress_color,
        height_class: height_class
      )

    ~H"""
    <div class={@class}>
      <div :if={@label || @show_percentage} class="flex justify-between items-center mb-2">
        <span :if={@label} class="text-sm font-medium text-gray-300">
          {@label}
        </span>
        <span :if={@show_percentage} class="text-sm text-gray-400">
          {@percentage}%
        </span>
      </div>
      <div class={["w-full bg-gray-800 rounded-full", @height_class]}>
        <div
          class={[
            "rounded-full transition-all duration-500 ease-out",
            @progress_color,
            if(@animated, do: "animate-pulse", else: "")
          ]}
          style={"width: #{@percentage}%"}
        >
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a circular confidence gauge with score display.

  ## Attributes

  - `score` (float, required) - Confidence score (0.0 to 1.0)
  - `size` (atom, default: :md) - Gauge size (:sm, :md, :lg, :xl)
  - `label` (string, optional) - Gauge label
  - `show_score` (boolean, default: true) - Show numeric score
  - `color` (atom, default: :auto) - Color theme (:auto, :blue, :green, :yellow, :red)
  - `class` (string, default: "") - Additional CSS classes

  ## Examples

      <.confidence_gauge score={0.89} />
      <.confidence_gauge score={0.42} size={:lg} label="Confidence" />
      <.confidence_gauge score={0.95} color={:green} />
  """
  attr :score, :float, required: true
  attr :size, :atom, default: :md
  attr :label, :string, default: nil
  attr :show_score, :boolean, default: true
  attr :color, :atom, default: :auto
  attr :class, :string, default: ""

  def confidence_gauge(assigns) do
    clamped_score = max(0.0, min(1.0, assigns.score))
    percentage = round(clamped_score * 100)
    circumference = 2 * :math.pi() * 45  # radius = 45
    stroke_dasharray = circumference
    stroke_dashoffset = circumference * (1 - clamped_score)

    gauge_color = if assigns.color == :auto do
      get_confidence_color(clamped_score)
    else
      get_gauge_color(assigns.color)
    end

    {container_size, text_size} = get_gauge_sizes(assigns.size)

    assigns =
      assign(assigns,
        percentage: percentage,
        stroke_dasharray: stroke_dasharray,
        stroke_dashoffset: stroke_dashoffset,
        gauge_color: gauge_color,
        container_size: container_size,
        text_size: text_size
      )

    ~H"""
    <div class={["flex flex-col items-center", @class]}>
      <div class={["relative", @container_size]}>
        <svg class="w-full h-full transform -rotate-90" viewBox="0 0 100 100">
          <!-- Background circle -->
          <circle
            cx="50"
            cy="50"
            r="45"
            stroke="rgb(55, 65, 81)"
            stroke-width="8"
            fill="transparent"
            class="opacity-20"
          />
          <!-- Progress circle -->
          <circle
            cx="50"
            cy="50"
            r="45"
            stroke={@gauge_color}
            stroke-width="8"
            fill="transparent"
            stroke-dasharray={@stroke_dasharray}
            stroke-dashoffset={@stroke_dashoffset}
            stroke-linecap="round"
            class="transition-all duration-1000 ease-out"
          />
        </svg>
        <div :if={@show_score} class="absolute inset-0 flex items-center justify-center">
          <span class={["font-bold text-white", @text_size]}>
            {@percentage}%
          </span>
        </div>
      </div>
      <span :if={@label} class="mt-2 text-sm text-gray-400">
        {@label}
      </span>
    </div>
    """
  end

  @doc """
  Renders a pulsing activity indicator.

  ## Attributes

  - `active` (boolean, default: true) - Whether indicator is active
  - `size` (atom, default: :md) - Indicator size (:sm, :md, :lg)
  - `color` (atom, default: :blue) - Indicator color
  - `class` (string, default: "") - Additional CSS classes

  ## Examples

      <.activity_indicator />
      <.activity_indicator active={false} />
      <.activity_indicator size={:lg} color={:green} />
  """
  attr :active, :boolean, default: true
  attr :size, :atom, default: :md
  attr :color, :atom, default: :blue
  attr :class, :string, default: ""

  def activity_indicator(assigns) do
    size_class = get_activity_size(assigns.size)
    color_class = get_activity_color(assigns.color)

    assigns =
      assign(assigns,
        size_class: size_class,
        color_class: color_class
      )

    ~H"""
    <div class={[
      "rounded-full",
      @size_class,
      @color_class,
      if(@active, do: "animate-pulse", else: "opacity-50"),
      @class
    ]}>
    </div>
    """
  end

  # Private helper functions

  defp get_status_config(status) do
    case status do
      :active ->
        {"bg-green-900/50 text-green-300 border border-green-700", "active"}

      :running ->
        {"bg-blue-900/50 text-blue-300 border border-blue-700", "running"}

      :complete ->
        {"bg-green-900/50 text-green-300 border border-green-700", "complete"}

      :error ->
        {"bg-red-900/50 text-red-300 border border-red-700", "error"}

      :queued ->
        {"bg-yellow-900/50 text-yellow-300 border border-yellow-700", "queued"}

      :pending ->
        {"bg-gray-900/50 text-gray-300 border border-gray-600", "pending"}

      :healthy ->
        {"bg-green-900/50 text-green-300 border border-green-700", "healthy"}

      :degraded ->
        {"bg-yellow-900/50 text-yellow-300 border border-yellow-700", "degraded"}

      :unhealthy ->
        {"bg-red-900/50 text-red-300 border border-red-700", "unhealthy"}

      :critical ->
        {"bg-red-900/50 text-red-100 border border-red-600", "critical"}

      _ ->
        {"bg-gray-900/50 text-gray-300 border border-gray-600", "unknown"}
    end
  end

  defp get_size_classes(size) do
    case size do
      :sm -> "px-2 py-0.5 text-xs"
      :md -> "px-2.5 py-0.5 text-sm"
      :lg -> "px-3 py-1 text-base"
    end
  end

  defp get_health_dot_color(status) do
    case status do
      :healthy -> "bg-green-400"
      :degraded -> "bg-yellow-400"
      :unhealthy -> "bg-red-400"
      :critical -> "bg-red-500"
      _ -> "bg-gray-400"
    end
  end

  defp get_health_indicator_sizes(size) do
    case size do
      :sm -> {"w-2 h-2", "text-xs"}
      :md -> {"w-2.5 h-2.5", "text-sm"}
      :lg -> {"w-3 h-3", "text-base"}
    end
  end

  defp get_status_text(status) do
    case status do
      :healthy -> "Healthy"
      :degraded -> "Degraded"
      :unhealthy -> "Unhealthy"
      :critical -> "Critical"
      _ -> "Unknown"
    end
  end

  defp get_progress_color(color) do
    case color do
      :blue -> "bg-blue-500"
      :green -> "bg-green-500"
      :yellow -> "bg-yellow-500"
      :red -> "bg-red-500"
      :purple -> "bg-purple-500"
      _ -> "bg-blue-500"
    end
  end

  defp get_progress_height(size) do
    case size do
      :sm -> "h-1.5"
      :md -> "h-2.5"
      :lg -> "h-4"
    end
  end

  defp get_confidence_color(score) when score >= 0.8, do: "rgb(34, 197, 94)"   # green-500
  defp get_confidence_color(score) when score >= 0.6, do: "rgb(234, 179, 8)"  # yellow-500
  defp get_confidence_color(score) when score >= 0.4, do: "rgb(249, 115, 22)" # orange-500
  defp get_confidence_color(_score), do: "rgb(239, 68, 68)"                   # red-500

  defp get_gauge_color(color) do
    case color do
      :blue -> "rgb(59, 130, 246)"    # blue-500
      :green -> "rgb(34, 197, 94)"    # green-500
      :yellow -> "rgb(234, 179, 8)"   # yellow-500
      :red -> "rgb(239, 68, 68)"      # red-500
      :purple -> "rgb(168, 85, 247)"  # purple-500
      _ -> "rgb(59, 130, 246)"        # blue-500
    end
  end

  defp get_gauge_sizes(size) do
    case size do
      :sm -> {"w-16 h-16", "text-xs"}
      :md -> {"w-20 h-20", "text-sm"}
      :lg -> {"w-24 h-24", "text-base"}
      :xl -> {"w-32 h-32", "text-lg"}
    end
  end

  defp get_activity_size(size) do
    case size do
      :sm -> "w-2 h-2"
      :md -> "w-3 h-3"
      :lg -> "w-4 h-4"
    end
  end

  defp get_activity_color(color) do
    case color do
      :blue -> "bg-blue-500"
      :green -> "bg-green-500"
      :yellow -> "bg-yellow-500"
      :red -> "bg-red-500"
      :purple -> "bg-purple-500"
      _ -> "bg-blue-500"
    end
  end
end