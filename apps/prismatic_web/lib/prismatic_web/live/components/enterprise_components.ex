defmodule PrismaticWebWeb.EnterpriseComponents do
  @moduledoc """
  Modular interactive LiveView components for Enterprise dashboards.

  Provides reusable, interactive components with real-time updates and consistent UX patterns:
  - Interactive metric cards with trend indicators and drill-down actions
  - Real-time progress bars with smooth animations
  - Live status badges with click actions and state management
  - Live notification toasts with animations and auto-dismiss
  """
  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  alias Phoenix.LiveView.Rendered

  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :value, :any, required: true
  attr :format, :string, default: nil
  attr :trend, :atom, default: nil
  attr :trend_percent, :float, default: nil
  attr :icon, :string, default: nil
  attr :color, :string, default: "blue"
  attr :clickable, :boolean, default: false
  attr :loading, :boolean, default: false
  attr :subtitle, :string, default: nil

  slot :inner_block

  @spec metric_card(map()) :: Rendered.t()
  def metric_card(assigns) do
    ~H"""
    <div
      id={@id}
      class={[
        "bg-white/[0.03] rounded-lg border border-white/5 p-6 transition-all duration-200",
        @clickable && "hover:bg-white/[0.05] cursor-pointer hover:border-white/10",
        @loading && "animate-pulse"
      ]}
      phx-click={@clickable && "metric_clicked"}
      phx-value-metric={@clickable && @id}
    >
      <div class="flex items-center justify-between">
        <div class="flex-1">
          <p class="text-sm text-gray-400">{@title}</p>
          <div class="flex items-center mt-1">
            <p class={[
              "text-2xl font-bold",
              color_text_class(@color)
            ]}>
              {if @loading, do: "Loading...", else: do_format_value(@value, @format)}
            </p>

            <span
              :if={@trend && @trend_percent}
              class={[
                "ml-2 text-sm font-medium inline-flex items-center px-2.5 py-0.5 rounded-full",
                trend_color_class(@trend)
              ]}
            >
              <svg class="w-3 h-3 mr-1" fill="currentColor" viewBox="0 0 20 20">
                <path :if={@trend == :up} d="M3 10l7-7 7 7-1.5 1.5L10 6l-5.5 5.5L3 10z" />
                <path :if={@trend == :down} d="M17 10l-7 7-7-7 1.5-1.5L10 14l5.5-5.5L17 10z" />
                <path :if={@trend == :neutral} d="M3 10h14v2H3z" />
              </svg>
              {do_format_percent(@trend_percent)}
            </span>
          </div>

          <p :if={@subtitle} class="text-xs text-gray-500 mt-1">{@subtitle}</p>
        </div>

        <div
          :if={@icon}
          class={[
            "flex items-center justify-center w-12 h-12 rounded-lg",
            color_bg_class(@color)
          ]}
        >
          <.icon name={@icon} class="w-6 h-6 text-white" />
        </div>
      </div>

      <div :if={@inner_block != []} class="mt-4 border-t border-white/5 pt-4">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  attr :value, :integer, required: true
  attr :label, :string, default: nil
  attr :description, :string, default: nil
  attr :color, :string, default: "blue"
  attr :size, :string, default: "md"
  attr :animated, :boolean, default: true
  attr :show_percentage, :boolean, default: true
  attr :striped, :boolean, default: false

  @spec live_progress_bar(map()) :: Rendered.t()
  def live_progress_bar(assigns) do
    ~H"""
    <div class="w-full">
      <div :if={@label} class="flex justify-between items-center mb-2">
        <span class="text-sm text-gray-300">{@label}</span>
        <span :if={@show_percentage} class="text-sm text-gray-400">{@value}%</span>
      </div>

      <div class={[
        "bg-gray-700 rounded-full overflow-hidden",
        progress_size_class(@size)
      ]}>
        <div
          class={[
            "h-full transition-all duration-500 ease-out rounded-full",
            color_bg_solid_class(@color),
            @striped && "bg-stripes",
            @animated && "bg-animate"
          ]}
          style={"width: #{min(@value, 100)}%"}
        >
          <div
            :if={@animated}
            class="h-full w-full bg-gradient-to-r from-transparent via-white/20 to-transparent animate-pulse"
          >
          </div>
        </div>
      </div>

      <p :if={@description} class="text-xs text-gray-500 mt-1">{@description}</p>
    </div>
    """
  end

  attr :status, :string, required: true
  attr :label, :string, required: true
  attr :clickable, :boolean, default: false
  attr :size, :string, default: "md"
  attr :variant, :string, default: "solid"

  @spec status_badge(map()) :: Rendered.t()
  def status_badge(assigns) do
    ~H"""
    <span
      class={[
        "inline-flex items-center font-medium rounded-full transition-all duration-200",
        badge_classes(@status, @variant, @size),
        @clickable && "cursor-pointer hover:scale-105 hover:shadow-lg"
      ]}
      phx-click={@clickable && "status_clicked"}
      phx-value-status={@clickable && @status}
    >
      <div class={[
        "rounded-full mr-1.5",
        badge_dot_size(@size),
        status_dot_color(@status)
      ]}>
      </div>
      {@label}
    </span>
    """
  end

  attr :type, :string, default: "info"
  attr :message, :string, required: true
  attr :title, :string, default: nil
  attr :position, :string, default: "top-right"
  attr :duration, :integer, default: 5000
  attr :closable, :boolean, default: true

  @spec notification_toast(map()) :: Rendered.t()
  def notification_toast(assigns) do
    ~H"""
    <div
      class={[
        "fixed z-50 pointer-events-none",
        toast_position_class(@position)
      ]}
      x-data="{ show: true, timeout: null }"
      x-init={"timeout = setTimeout(() => show = false, #{@duration})"}
      x-show="show"
      x-transition:enter="transition ease-out duration-300"
      x-transition:enter-start="opacity-0 translate-y-2 sm:translate-x-2"
      x-transition:enter-end="opacity-100 translate-y-0 sm:translate-x-0"
      x-transition:leave="transition ease-in duration-200"
      x-transition:leave-start="opacity-100 translate-y-0 sm:translate-x-0"
      x-transition:leave-end="opacity-0 translate-y-2 sm:translate-x-2"
    >
      <div class={[
        "pointer-events-auto w-full max-w-sm rounded-lg shadow-lg border",
        toast_color_classes(@type)
      ]}>
        <div class="p-4">
          <div class="flex items-start">
            <div class="flex-shrink-0">
              <.icon name={toast_icon(@type)} class="w-5 h-5" />
            </div>
            <div class="ml-3 flex-1">
              <p :if={@title} class="text-sm font-medium">{@title}</p>
              <p class="text-sm opacity-90">{@message}</p>
            </div>
            <div :if={@closable} class="ml-4 flex-shrink-0 flex">
              <button
                class="inline-flex rounded-md hover:opacity-75 focus:outline-none"
                x-on:click="show = false"
              >
                <.icon name="hero-x-mark" class="w-4 h-4" />
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp do_format_value(value, "currency") when is_number(value) do
    "$#{:erlang.float_to_binary(value / 1.0, decimals: 2)}M"
  end

  defp do_format_value(value, "percentage"), do: "#{value}%"
  defp do_format_value(value, "number") when is_number(value), do: Integer.to_string(value)
  defp do_format_value(value, _), do: to_string(value)

  defp do_format_percent(value) when is_number(value) do
    sign = if value >= 0, do: "+", else: ""
    "#{sign}#{:erlang.float_to_binary(value / 1.0, decimals: 1)}%"
  end

  defp do_format_percent(_), do: ""

  defp color_text_class("blue"), do: "text-blue-400"
  defp color_text_class("green"), do: "text-green-400"
  defp color_text_class("red"), do: "text-red-400"
  defp color_text_class("yellow"), do: "text-yellow-400"
  defp color_text_class("purple"), do: "text-purple-400"
  defp color_text_class(_), do: "text-gray-400"

  defp color_bg_class("blue"), do: "bg-blue-500/20"
  defp color_bg_class("green"), do: "bg-green-500/20"
  defp color_bg_class("red"), do: "bg-red-500/20"
  defp color_bg_class("yellow"), do: "bg-yellow-500/20"
  defp color_bg_class("purple"), do: "bg-purple-500/20"
  defp color_bg_class(_), do: "bg-gray-500/20"

  defp color_bg_solid_class("blue"), do: "bg-blue-500"
  defp color_bg_solid_class("green"), do: "bg-green-500"
  defp color_bg_solid_class("red"), do: "bg-red-500"
  defp color_bg_solid_class("yellow"), do: "bg-yellow-500"
  defp color_bg_solid_class("purple"), do: "bg-purple-500"
  defp color_bg_solid_class(_), do: "bg-gray-500"

  defp trend_color_class(:up), do: "text-green-300 bg-green-500/10"
  defp trend_color_class(:down), do: "text-red-300 bg-red-500/10"
  defp trend_color_class(:neutral), do: "text-gray-300 bg-gray-500/10"
  defp trend_color_class(_), do: "text-gray-300 bg-gray-500/10"

  defp progress_size_class("sm"), do: "h-2"
  defp progress_size_class("md"), do: "h-3"
  defp progress_size_class("lg"), do: "h-4"
  defp progress_size_class(_), do: "h-3"

  defp badge_classes(status, variant, size) do
    "#{badge_size_class(size)} #{badge_color_class(status, variant)}"
  end

  defp badge_size_class("sm"), do: "px-2 py-1 text-xs"
  defp badge_size_class("md"), do: "px-2.5 py-1.5 text-sm"
  defp badge_size_class("lg"), do: "px-3 py-2 text-sm"
  defp badge_size_class(_), do: "px-2.5 py-1.5 text-sm"

  defp badge_color_class("active", "solid"), do: "bg-green-500 text-white"
  defp badge_color_class("active", "outline"), do: "border border-green-500 text-green-400 bg-transparent"
  defp badge_color_class("active", _), do: "bg-green-500/10 text-green-400"
  defp badge_color_class("inactive", "solid"), do: "bg-gray-500 text-white"
  defp badge_color_class("inactive", "outline"), do: "border border-gray-500 text-gray-400 bg-transparent"
  defp badge_color_class("inactive", _), do: "bg-gray-500/10 text-gray-400"
  defp badge_color_class("warning", "solid"), do: "bg-yellow-500 text-white"
  defp badge_color_class("warning", "outline"), do: "border border-yellow-500 text-yellow-400 bg-transparent"
  defp badge_color_class("warning", _), do: "bg-yellow-500/10 text-yellow-400"
  defp badge_color_class("error", "solid"), do: "bg-red-500 text-white"
  defp badge_color_class("error", "outline"), do: "border border-red-500 text-red-400 bg-transparent"
  defp badge_color_class("error", _), do: "bg-red-500/10 text-red-400"
  defp badge_color_class(_, "solid"), do: "bg-blue-500 text-white"
  defp badge_color_class(_, "outline"), do: "border border-blue-500 text-blue-400 bg-transparent"
  defp badge_color_class(_, _), do: "bg-blue-500/10 text-blue-400"

  defp badge_dot_size("sm"), do: "w-1.5 h-1.5"
  defp badge_dot_size("md"), do: "w-2 h-2"
  defp badge_dot_size("lg"), do: "w-2.5 h-2.5"
  defp badge_dot_size(_), do: "w-2 h-2"

  defp status_dot_color("active"), do: "bg-green-400"
  defp status_dot_color("inactive"), do: "bg-gray-400"
  defp status_dot_color("warning"), do: "bg-yellow-400"
  defp status_dot_color("error"), do: "bg-red-400"
  defp status_dot_color(_), do: "bg-blue-400"

  defp toast_position_class("top-right"), do: "top-4 right-4"
  defp toast_position_class("top-left"), do: "top-4 left-4"
  defp toast_position_class("bottom-right"), do: "bottom-4 right-4"
  defp toast_position_class("bottom-left"), do: "bottom-4 left-4"
  defp toast_position_class(_), do: "top-4 right-4"

  defp toast_color_classes("success"), do: "bg-green-900 border-green-500/50 text-green-100"
  defp toast_color_classes("error"), do: "bg-red-900 border-red-500/50 text-red-100"
  defp toast_color_classes("warning"), do: "bg-yellow-900 border-yellow-500/50 text-yellow-100"
  defp toast_color_classes("info"), do: "bg-blue-900 border-blue-500/50 text-blue-100"
  defp toast_color_classes(_), do: "bg-gray-800 border-gray-600 text-gray-100"

  defp toast_icon("success"), do: "hero-check-circle"
  defp toast_icon("error"), do: "hero-x-circle"
  defp toast_icon("warning"), do: "hero-exclamation-triangle"
  defp toast_icon("info"), do: "hero-information-circle"
  defp toast_icon(_), do: "hero-information-circle"
end
