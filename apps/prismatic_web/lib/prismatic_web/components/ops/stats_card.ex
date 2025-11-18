defmodule PrismaticWeb.Components.Ops.StatsCard do
  @moduledoc """
  Stats card component for OPS metrics display.
  Shows current value, 7-day trend, and status indicator.
  """

  use Phoenix.Component

  attr :title, :string, required: true
  attr :value, :any, required: true
  attr :trend, :float, required: true
  attr :status, :string, required: true
  attr :unit, :string, default: ""

  @spec stats_card(term()) :: term()
  def stats_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between">
        <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">
          {@title}
        </h3>
        <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_color(@status)}"}>
          {@status}
        </span>
      </div>

      <div class="mt-3 flex items-baseline">
        <p class="text-3xl font-semibold text-gray-900 dark:text-white">
          {@value}{@unit}
        </p>
        <p class={"ml-2 flex items-baseline text-sm font-semibold #{trend_color(@trend)}"}>
          <svg
            :if={@trend != 0}
            class={"h-5 w-5 flex-shrink-0 self-center #{if @trend > 0, do: "rotate-180", else: ""}"}
            viewBox="0 0 20 20"
            fill="currentColor"
          >
            <path
              fill-rule="evenodd"
              d="M5.293 7.293a1 1 0 011.414 0L10 10.586l3.293-3.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414z"
              clip-rule="evenodd"
            />
          </svg>
          <span class="ml-1">
            {format_trend(@trend)}
          </span>
        </p>
      </div>

      <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
        7-day trend
      </p>
    </div>
    """
  end

  defp status_color("improving"), do: "bg-green-100 text-green-800"
  defp status_color("stable"), do: "bg-gray-100 text-gray-800"
  defp status_color("degrading"), do: "bg-red-100 text-red-800"
  defp status_color(_), do: "bg-gray-100 text-gray-800"

  defp trend_color(trend) when trend > 0, do: "text-green-600"
  defp trend_color(trend) when trend < 0, do: "text-red-600"
  defp trend_color(_), do: "text-gray-500"

  defp format_trend(trend) when trend > 0, do: "+#{abs(trend)}"
  defp format_trend(trend) when trend < 0, do: "#{trend}"
  defp format_trend(_), do: "0"
end
