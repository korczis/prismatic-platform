# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function component
defmodule PrismaticWeb.Components.PrismaticUI.DynamicMetric do
  @moduledoc """
  Data-driven metric chip that consumes a `MetricSnapshot` struct.

  Sends a `metric_select` event upstream when `interactive?` is true and
  the user clicks the chip.
  """
  use Phoenix.Component

  alias Prismatic.PrismaticUI.MetricSnapshot
  alias PrismaticWeb.Components.PrismaticUI.Primitives

  attr :metric, MetricSnapshot, required: true
  attr :widget_id, :any, default: nil, doc: "Widget id forwarded with the select event."
  attr :compact, :boolean, default: false
  attr :interactive, :boolean, default: false
  attr :class, :string, default: nil
  attr :rest, :global

  @doc "Renders a metric chip backed by a MetricSnapshot."
  def dynamic_metric_chip(assigns) do
    ~H"""
    <button
      :if={@interactive}
      type="button"
      data-prismatic-dynamic-metric
      data-widget-id={@widget_id}
      data-metric-key={@metric.key}
      phx-click="metric_select"
      phx-value-widget-id={@widget_id}
      phx-value-metric-key={to_string(@metric.key)}
      class={["text-left", @class]}
    >
      <.chip metric={@metric} compact={@compact} />
    </button>

    <div
      :if={not @interactive}
      data-prismatic-dynamic-metric
      data-widget-id={@widget_id}
      data-metric-key={@metric.key}
      class={@class}
      {@rest}
    >
      <.chip metric={@metric} compact={@compact} />
    </div>
    """
  end

  attr :metric, MetricSnapshot, required: true
  attr :compact, :boolean, default: false

  defp chip(assigns) do
    ~H"""
    <Primitives.metric_chip
      label={@metric.label}
      value={format_value(@metric)}
      unit={@metric.unit}
      trend={@metric.trend}
      tone={@metric.tone}
      compact={@compact}
    />
    """
  end

  defp format_value(%MetricSnapshot{value: value, formatter: :percent}) when is_number(value),
    do: "#{Float.round(value * 1.0, 1)}"

  defp format_value(%MetricSnapshot{value: value, formatter: :bytes}) when is_number(value),
    do: "#{Float.round(value / 1.0, 1)}"

  defp format_value(%MetricSnapshot{value: value}) when is_float(value), do: Float.round(value, 2)

  defp format_value(%MetricSnapshot{value: value}), do: value
end
