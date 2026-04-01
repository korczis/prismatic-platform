# TACH:EXEMPT - Simple stateless component, tested via integration
# DOCS:OK - @moduledoc + @doc + @spec present
# OTEL:NO_LOGGING_OK - UI component, no business logic
# KNOW:INTERNAL - Platform UI component
defmodule PrismaticWeb.Components.ProgressBar do
  @moduledoc """
  Unified progress bar component for the Prismatic Platform.

  Provides a consistent, FLLM-compliant progress bar with dynamic width.

  Dynamic percentage widths require inline `style` attributes because Tailwind
  does not support arbitrary runtime percentages. This is the single canonical
  location for that pattern — all progress bars across the platform should use
  this component instead of inline `style={"width: ..."}` in templates.

  ## Usage

      <.progress_bar value={75} />
      <.progress_bar value={@score} color="green" size="lg" />
      <.progress_bar value={@progress * 100} color="yellow" label="Processing..." />

  ## Examples

      iex> assigns = %{value: 50, color: "blue", size: "md", label: nil, max: 100, class: nil}
      iex> PrismaticWeb.Components.ProgressBar.progress_bar(assigns)
      #Phoenix.LiveView.Rendered<>
  """

  use Phoenix.Component

  @doc """
  Renders a progress bar with dynamic width.

  ## Attributes

  - `value` - Current progress value (0-100 by default, see `max`)
  - `max` - Maximum value (default: 100). Value is clamped to [0, max].
  - `color` - Bar color: "blue" (default), "green", "yellow", "red", "indigo", "purple"
  - `size` - Bar height: "xs", "sm", "md" (default), "lg"
  - `label` - Optional text label shown inside or below the bar
  - `class` - Additional CSS classes for the outer container
  """
  attr :value, :any, required: true
  attr :max, :integer, default: 100
  attr :color, :string, default: "blue"
  attr :size, :string, default: "md"
  attr :label, :string, default: nil
  attr :class, :string, default: nil

  @spec progress_bar(map()) :: Phoenix.LiveView.Rendered.t()
  def progress_bar(assigns) do
    pct = clamp_percentage(assigns.value, assigns.max)
    assigns = assign(assigns, :pct, pct)

    ~H"""
    <div
      class={[
        "w-full bg-white/[0.08] rounded-full overflow-hidden",
        size_class(@size),
        @class
      ]}
      role="progressbar"
      aria-valuenow={@pct}
      aria-valuemin="0"
      aria-valuemax="100"
      aria-label={@label}
    >
      <div
        class={[
          "h-full rounded-full transition-all duration-500 ease-out",
          color_class(@color)
        ]}
        style={"width: #{@pct}%"}
      >
      </div>
    </div>
    <span :if={@label} class="text-xs text-gray-400 mt-1 block">{@label}</span>
    """
  end

  @spec clamp_percentage(any(), number()) :: float()
  defp clamp_percentage(value, max) when is_number(value) and is_number(max) and max > 0 do
    (value / max * 100)
    |> max(0.0)
    |> min(100.0)
    |> Float.round(1)
  end

  defp clamp_percentage(value, _max) when is_binary(value) do
    case Float.parse(value) do
      {num, _} -> clamp_percentage(num, 100)
      :error -> 0.0
    end
  end

  defp clamp_percentage(%Decimal{} = value, max) do
    clamp_percentage(Decimal.to_float(value), max)
  end

  defp clamp_percentage(_value, _max), do: 0.0

  @spec size_class(String.t()) :: String.t()
  defp size_class("xs"), do: "h-1"
  defp size_class("sm"), do: "h-1.5"
  defp size_class("md"), do: "h-2"
  defp size_class("lg"), do: "h-3"
  defp size_class(_), do: "h-2"

  @spec color_class(String.t()) :: String.t()
  defp color_class("blue"), do: "bg-blue-500"
  defp color_class("green"), do: "bg-green-500"
  defp color_class("yellow"), do: "bg-yellow-500"
  defp color_class("red"), do: "bg-red-500"
  defp color_class("indigo"), do: "bg-indigo-500"
  defp color_class("purple"), do: "bg-purple-500"
  defp color_class(_), do: "bg-blue-500"
end
