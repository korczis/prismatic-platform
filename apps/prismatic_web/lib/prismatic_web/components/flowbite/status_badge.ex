defmodule PrismaticWeb.Components.Flowbite.StatusBadge do
  @moduledoc """
  Status badge component with semantic color mapping and optional pulse animation.

  Replaces 39+ duplicated inline badge patterns across templates with a reusable,
  consistent component following Flowbite design principles.

  ## Features
  - Semantic status mapping (:running → blue, :completed → green, :error → red, :idle → gray)
  - Optional pulse animation for active states
  - Consistent spacing and typography
  - Dark theme optimized
  - WCAG 2.1 AA compliant contrast ratios

  ## Example Usage

      <.status_badge status={:running} label="Processing" pulse={true} />
      <.status_badge status={:completed} label="Success" />
      <.status_badge status={:error} label="Failed" />
      <.status_badge status={:idle} label="Waiting" />

  """

  use Phoenix.Component

  # Module-level CSS constants for status variants
  @status_colors %{
    running: %{
      bg: "bg-blue-500/10",
      text: "text-blue-300",
      dot: "bg-blue-500"
    },
    completed: %{
      bg: "bg-green-500/10",
      text: "text-green-300",
      dot: "bg-green-500"
    },
    error: %{
      bg: "bg-red-500/10",
      text: "text-red-300",
      dot: "bg-red-500"
    },
    idle: %{
      bg: "bg-gray-500/10",
      text: "text-gray-300",
      dot: "bg-gray-500"
    },
    warning: %{
      bg: "bg-yellow-500/10",
      text: "text-yellow-300",
      dot: "bg-yellow-500"
    },
    info: %{
      bg: "bg-indigo-500/10",
      text: "text-indigo-300",
      dot: "bg-indigo-500"
    }
  }

  @base_classes "inline-flex items-center px-3 py-1 rounded-full text-xs font-medium"
  @dot_base_classes "w-2 h-2 rounded-full mr-2"

  attr :status, :atom, required: true, doc: "Status type: :running, :completed, :error, :idle, :warning, :info"
  attr :label, :string, required: true, doc: "Badge text content"
  attr :pulse, :boolean, default: false, doc: "Enable pulse animation for active states"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec status_badge(map()) :: Phoenix.LiveView.Rendered.t()
  def status_badge(assigns) do
    colors = Map.get(@status_colors, assigns.status, @status_colors.idle)

    assigns =
      assigns
      |> assign(:colors, colors)
      |> assign(:badge_classes, build_badge_classes(colors, assigns.class))
      |> assign(:dot_classes, build_dot_classes(colors, assigns.pulse))

    ~H"""
    <span class={@badge_classes}>
      <span class={@dot_classes}></span>
      {@label}
    </span>
    """
  end

  # Builds complete badge class string
  defp build_badge_classes(colors, additional_classes) do
    [
      @base_classes,
      colors.bg,
      colors.text,
      additional_classes
    ]
    |> Enum.reject(&(&1 == ""))
    |> Enum.join(" ")
  end

  # Builds dot class string with optional pulse animation
  defp build_dot_classes(colors, pulse) do
    pulse_class = if pulse, do: "animate-pulse", else: ""

    [
      @dot_base_classes,
      colors.dot,
      pulse_class
    ]
    |> Enum.reject(&(&1 == ""))
    |> Enum.join(" ")
  end

  @doc """
  Returns the available status options for documentation and validation.
  """
  @spec available_statuses() :: [atom()]
  def available_statuses, do: Map.keys(@status_colors)

  @doc """
  Returns the semantic meaning for each status for documentation.
  """
  @spec status_meanings() :: %{atom() => String.t()}
  def status_meanings do
    %{
      running: "Currently executing or in progress",
      completed: "Successfully finished",
      error: "Failed or encountered an error",
      idle: "Waiting or not active",
      warning: "Caution or potential issue",
      info: "Informational status"
    }
  end
end
