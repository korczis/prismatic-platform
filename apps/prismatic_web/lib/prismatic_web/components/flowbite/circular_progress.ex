defmodule PrismaticWeb.Components.Flowbite.CircularProgress do
  @moduledoc """
  Flowbite-compliant Circular Progress component with WCAG 2.1 AA accessibility.

  Provides animated circular progress indicators with customizable colors,
  sizes, and animations. Fully accessible with ARIA labels and semantic markup.

  ## Features

  - Multiple size variants (sm, md, lg, xl)
  - Color themes (blue, green, red, yellow, purple)
  - Smooth animations and transitions
  - ARIA labels for screen readers
  - Dark mode support
  - Responsive design

  ## Examples

      # Basic usage
      <.circular_progress value={72} />

      # With label
      <.circular_progress value={85} label="Trust Score" />

      # Large green variant
      <.circular_progress value={95} size="lg" color="green" />

      # With custom ARIA label
      <.circular_progress value={60} aria_label="Security rating: 60%" />
  """

  use Phoenix.Component

  @doc """
  Renders a circular progress indicator.

  ## Attributes

  - `value` - Progress percentage (0-100, required)
  - `size` - Size variant: "sm", "md", "lg", "xl" (default: "md")
  - `color` - Color theme: "blue", "green", "red", "yellow", "purple" (default: "blue")
  - `label` - Optional text label displayed below the progress
  - `show_percentage` - Show percentage text inside circle (default: true)
  - `stroke_width` - SVG stroke width (default: auto-scaled by size)
  - `animate` - Enable animation on mount (default: false)
  - `aria_label` - Custom ARIA label for accessibility
  - `class` - Additional CSS classes
  """
  attr :value, :integer, required: true
  attr :size, :string, default: "md"
  attr :color, :string, default: "blue"
  attr :label, :string, default: nil
  attr :show_percentage, :boolean, default: true
  attr :stroke_width, :integer, default: nil
  attr :animate, :boolean, default: false
  attr :aria_label, :string, default: nil
  attr :class, :string, default: ""

  @spec circular_progress(term()) :: term()
  def circular_progress(assigns) do
    assigns =
      assigns
      |> assign(:dimensions, get_dimensions(assigns.size))
      |> assign(:colors, get_colors(assigns.color))
      |> assign(:stroke, assigns.stroke_width || get_default_stroke(assigns.size))
      |> assign(:radius, get_radius(assigns.size, assigns.stroke_width))
      |> assign(:circumference, calculate_circumference(assigns))
      |> assign(:stroke_offset, calculate_stroke_offset(assigns))
      |> assign(:aria_label_text, assigns.aria_label || "Progress: #{assigns.value}%")

    ~H"""
    <div
      class={[
        "inline-flex flex-col items-center gap-2",
        @class
      ]}
      role="progressbar"
      aria-valuenow={@value}
      aria-valuemin="0"
      aria-valuemax="100"
      aria-label={@aria_label_text}
    >
      <div class="relative">
        <svg
          class={@dimensions.container}
          viewBox={@dimensions.viewBox}
          xmlns="http://www.w3.org/2000/svg"
        >
          <!-- Background circle -->
          <circle
            cx={@dimensions.center}
            cy={@dimensions.center}
            r={@radius}
            stroke-width={@stroke}
            class="fill-none stroke-gray-200 dark:stroke-gray-700"
          />
          <!-- Progress circle -->
          <circle
            cx={@dimensions.center}
            cy={@dimensions.center}
            r={@radius}
            stroke-width={@stroke}
            stroke-dasharray={@circumference}
            stroke-dashoffset={@stroke_offset}
            stroke-linecap="round"
            class={[
              "fill-none transition-all duration-1000 ease-out",
              if(@animate, do: "animate-dash", else: ""),
              @colors.stroke
            ]}
            style="transform: rotate(-90deg); transform-origin: center;"
          />
        </svg>
        
    <!-- Percentage text overlay -->
        <%= if @show_percentage do %>
          <div class="absolute inset-0 flex items-center justify-center">
            <span class={[
              "font-bold text-gray-900 dark:text-white",
              @dimensions.text
            ]}>
              {@value}<span class="text-xs">%</span>
            </span>
          </div>
        <% end %>
      </div>
      
    <!-- Optional label -->
      <%= if @label do %>
        <span class={[
          "text-center font-medium text-gray-700 dark:text-gray-300",
          @dimensions.label
        ]}>
          {@label}
        </span>
      <% end %>
    </div>
    """
  end

  # Private helper functions

  defp get_dimensions("sm") do
    %{
      container: "w-16 h-16",
      viewBox: "0 0 64 64",
      center: 32,
      text: "text-sm",
      label: "text-xs"
    }
  end

  defp get_dimensions("md") do
    %{
      container: "w-24 h-24",
      viewBox: "0 0 96 96",
      center: 48,
      text: "text-lg",
      label: "text-sm"
    }
  end

  defp get_dimensions("lg") do
    %{
      container: "w-32 h-32",
      viewBox: "0 0 128 128",
      center: 64,
      text: "text-2xl",
      label: "text-base"
    }
  end

  defp get_dimensions("xl") do
    %{
      container: "w-48 h-48",
      viewBox: "0 0 192 192",
      center: 96,
      text: "text-4xl",
      label: "text-lg"
    }
  end

  defp get_dimensions(_), do: get_dimensions("md")

  defp get_colors("blue") do
    %{
      stroke: "stroke-blue-600 dark:stroke-blue-500"
    }
  end

  defp get_colors("green") do
    %{
      stroke: "stroke-green-600 dark:stroke-green-500"
    }
  end

  defp get_colors("red") do
    %{
      stroke: "stroke-red-600 dark:stroke-red-500"
    }
  end

  defp get_colors("yellow") do
    %{
      stroke: "stroke-yellow-600 dark:stroke-yellow-500"
    }
  end

  defp get_colors("purple") do
    %{
      stroke: "stroke-purple-600 dark:stroke-purple-500"
    }
  end

  defp get_colors(_), do: get_colors("blue")

  defp get_default_stroke("sm"), do: 4
  defp get_default_stroke("md"), do: 6
  defp get_default_stroke("lg"), do: 8
  defp get_default_stroke("xl"), do: 12
  defp get_default_stroke(_), do: 6

  defp get_radius("sm", stroke), do: 28 - (stroke || 4)
  defp get_radius("md", stroke), do: 42 - (stroke || 6)
  defp get_radius("lg", stroke), do: 56 - (stroke || 8)
  defp get_radius("xl", stroke), do: 84 - (stroke || 12)
  defp get_radius(_, stroke), do: get_radius("md", stroke)

  defp calculate_circumference(assigns) do
    radius = get_radius(assigns.size, assigns.stroke_width)
    2 * :math.pi() * radius
  end

  defp calculate_stroke_offset(assigns) do
    circumference = calculate_circumference(assigns)
    # Clamp value between 0 and 100
    value = max(0, min(100, assigns.value))
    circumference * (1 - value / 100)
  end
end
