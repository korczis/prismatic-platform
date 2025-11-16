defmodule PrismaticWeb.Components.TypographyComponents do
  @moduledoc """
  Standardized Typography Components for Prismatic Platform.

  This module enforces consistent typography patterns following Flowbite design system
  with strict adherence to typography scale, spacing, and accessibility standards.

  Typography Scale (NEVER DEVIATE):
  - H1: text-4xl md:text-5xl lg:text-6xl font-extrabold tracking-tight
  - H2: text-3xl md:text-4xl font-bold tracking-tight
  - H3: text-2xl md:text-3xl font-semibold
  - H4: text-xl md:text-2xl font-semibold
  - H5: text-lg md:text-xl font-medium
  - H6: text-base md:text-lg font-medium

  Body Text Scale:
  - Body Large: text-lg md:text-xl font-normal
  - Body Regular: text-base font-normal
  - Body Small: text-sm font-normal
  - Caption: text-xs font-medium

  Color System (Flowbite Blue Scale):
  - Primary Text: text-gray-900 dark:text-white
  - Secondary Text: text-gray-600 dark:text-gray-400
  - Muted Text: text-gray-500 dark:text-gray-500
  """

  use Phoenix.Component

  @doc """
  Standardized heading component with consistent typography scale.

  Enforces strict typography hierarchy and responsive scaling.

  ## Examples

      <.heading level={1} class="mb-6">Dashboard Overview</.heading>
      <.heading level={2} color={:secondary}>Performance Metrics</.heading>
      <.heading level={3} tracking="normal">System Health</.heading>

  ## Attributes

    * `level` (integer) - Heading level 1-6, required
    * `color` (atom) - Text color variant: :primary, :secondary, :muted
    * `tracking` (atom) - Letter spacing: :tight, :normal, :wide
    * `weight` (atom) - Font weight override: :normal, :medium, :semibold, :bold, :extrabold
    * `class` (string) - Additional CSS classes
  """
  attr :level, :integer, required: true, values: [1, 2, 3, 4, 5, 6]
  attr :color, :any, default: :primary
  attr :tracking, :atom, default: nil, values: [:tight, :normal, :wide, nil]
  attr :weight, :atom, default: nil, values: [:normal, :medium, :semibold, :bold, :extrabold, nil]
  attr :class, :string, default: ""
  attr :rest, :global

  slot :inner_block, required: true

  @spec heading(term()) :: term()
  def heading(assigns) do
    base_classes =
      case assigns.level do
        1 -> "text-4xl md:text-5xl lg:text-6xl font-extrabold tracking-tight leading-tight"
        2 -> "text-3xl md:text-4xl font-bold tracking-tight leading-tight"
        3 -> "text-2xl md:text-3xl font-semibold leading-tight"
        4 -> "text-xl md:text-2xl font-semibold leading-tight"
        5 -> "text-lg md:text-xl font-medium leading-tight"
        6 -> "text-base md:text-lg font-medium leading-tight"
      end

    color_classes =
      case assigns.color do
        :primary -> "text-gray-900 dark:text-white"
        :secondary -> "text-gray-700 dark:text-gray-300"
        :muted -> "text-gray-600 dark:text-gray-400"
        :accent -> "text-indigo-600 dark:text-indigo-400"
      end

    tracking_classes =
      case assigns.tracking do
        :tight -> "tracking-tight"
        :normal -> "tracking-normal"
        :wide -> "tracking-wide"
        nil -> ""
      end

    weight_classes =
      case assigns.weight do
        :normal -> "font-normal"
        :medium -> "font-medium"
        :semibold -> "font-semibold"
        :bold -> "font-bold"
        :extrabold -> "font-extrabold"
        nil -> ""
      end

    # Use base classes with optional overrides
    final_classes =
      if assigns.tracking || assigns.weight do
        # Remove default font weight and tracking from base classes if overriding
        base_without_defaults =
          base_classes
          |> String.replace(~r/font-\w+/, "")
          |> String.replace(~r/tracking-\w+/, "")
          |> String.trim()

        [
          base_without_defaults,
          color_classes,
          if(assigns.tracking, do: tracking_classes, else: ""),
          if(assigns.weight, do: weight_classes, else: ""),
          assigns.class
        ]
        |> Enum.filter(&(&1 != ""))
        |> Enum.join(" ")
        |> String.trim()
      else
        [
          base_classes,
          color_classes,
          assigns.class
        ]
        |> Enum.join(" ")
        |> String.trim()
      end

    assigns = assign(assigns, :computed_class, final_classes)

    ~H"""
    <%= case @level do %>
      <% 1 -> %>
        <h1 class={@computed_class} {@rest}>{render_slot(@inner_block)}</h1>
      <% 2 -> %>
        <h2 class={@computed_class} {@rest}>{render_slot(@inner_block)}</h2>
      <% 3 -> %>
        <h3 class={@computed_class} {@rest}>{render_slot(@inner_block)}</h3>
      <% 4 -> %>
        <h4 class={@computed_class} {@rest}>{render_slot(@inner_block)}</h4>
      <% 5 -> %>
        <h5 class={@computed_class} {@rest}>{render_slot(@inner_block)}</h5>
      <% 6 -> %>
        <h6 class={@computed_class} {@rest}>{render_slot(@inner_block)}</h6>
    <% end %>
    """
  end

  @doc """
  Standardized body text component with consistent typography.

  ## Examples

      <.body_text>Regular paragraph text with proper styling</.body_text>
      <.body_text size={:large} color={:secondary}>Large secondary text</.body_text>
      <.body_text size={:small} class="mb-4">Small caption text</.body_text>

  ## Attributes

    * `size` (atom) - Text size: :small, :regular, :large
    * `color` (atom) - Text color variant
    * `weight` (atom) - Font weight
    * `class` (string) - Additional CSS classes
  """
  attr :size, :atom, default: :regular, values: [:small, :regular, :large]
  attr :color, :any, default: :primary
  attr :weight, :atom, default: :normal, values: [:normal, :medium, :semibold, :bold]
  attr :class, :string, default: ""
  attr :rest, :global

  slot :inner_block, required: true

  @spec body_text(term()) :: term()
  def body_text(assigns) do
    size_classes =
      case assigns.size do
        :small -> "text-sm"
        :regular -> "text-base"
        :large -> "text-lg md:text-xl"
      end

    color_classes =
      case assigns.color do
        :primary -> "text-gray-900 dark:text-white"
        :secondary -> "text-gray-600 dark:text-gray-400"
        :muted -> "text-gray-500 dark:text-gray-500"
        :accent -> "text-indigo-600 dark:text-indigo-400"
        # Handle string values for backward compatibility
        "primary" -> "text-gray-900 dark:text-white"
        "secondary" -> "text-gray-600 dark:text-gray-400"
        "muted" -> "text-gray-500 dark:text-gray-500"
        "accent" -> "text-indigo-600 dark:text-indigo-400"
        # default fallback
        _ -> "text-gray-900 dark:text-white"
      end

    weight_classes =
      case assigns.weight do
        :normal -> "font-normal"
        :medium -> "font-medium"
        :semibold -> "font-semibold"
        :bold -> "font-bold"
      end

    final_classes =
      [
        size_classes,
        color_classes,
        weight_classes,
        "leading-relaxed",
        assigns.class
      ]
      |> Enum.join(" ")
      |> String.trim()

    assigns = assign(assigns, :computed_class, final_classes)

    ~H"""
    <p class={@computed_class} {@rest}>
      {render_slot(@inner_block)}
    </p>
    """
  end

  @doc """
  Standardized caption text for small labels and metadata.

  ## Examples

      <.caption>Last updated: <%= @timestamp %></.caption>
      <.caption color="muted" weight="medium">Status: Active</.caption>
  """
  attr :color, :atom, default: :muted, values: [:primary, :secondary, :muted, :accent]
  attr :weight, :atom, default: :medium, values: [:normal, :medium, :semibold, :bold]
  attr :class, :string, default: ""
  attr :rest, :global

  slot :inner_block, required: true

  @spec caption(term()) :: term()
  def caption(assigns) do
    color_classes =
      case assigns.color do
        :primary -> "text-gray-900 dark:text-white"
        :secondary -> "text-gray-600 dark:text-gray-400"
        :muted -> "text-gray-500 dark:text-gray-500"
        :accent -> "text-indigo-600 dark:text-indigo-400"
        # Handle string values for backward compatibility
        "primary" -> "text-gray-900 dark:text-white"
        "secondary" -> "text-gray-600 dark:text-gray-400"
        "muted" -> "text-gray-500 dark:text-gray-500"
        "accent" -> "text-indigo-600 dark:text-indigo-400"
        # default fallback
        _ -> "text-gray-900 dark:text-white"
      end

    weight_classes =
      case assigns.weight do
        :normal -> "font-normal"
        :medium -> "font-medium"
        :semibold -> "font-semibold"
        :bold -> "font-bold"
      end

    final_classes =
      [
        "text-xs",
        color_classes,
        weight_classes,
        "leading-tight",
        assigns.class
      ]
      |> Enum.join(" ")
      |> String.trim()

    assigns = assign(assigns, :computed_class, final_classes)

    ~H"""
    <span class={@computed_class} {@rest}>
      {render_slot(@inner_block)}
    </span>
    """
  end

  @doc """
  Standardized section heading with consistent spacing and typography.

  ## Examples

      <.section_heading title="Performance Metrics" subtitle="Real-time system analytics" />
      <.section_heading title="User Management" description="Manage users and permissions" spacing="large" />
  """
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :description, :string, default: nil
  attr :level, :integer, default: 2, values: [1, 2, 3, 4, 5, 6]
  attr :spacing, :atom, default: :medium, values: [:small, :medium, :large]
  attr :class, :string, default: ""
  attr :rest, :global

  @spec section_heading(term()) :: term()
  def section_heading(assigns) do
    spacing_classes =
      case assigns.spacing do
        :small -> "mb-4"
        :medium -> "mb-6"
        :large -> "mb-8"
      end

    assigns = assign(assigns, :spacing_class, spacing_classes)

    ~H"""
    <div class={[@spacing_class, @class]} {@rest}>
      <.heading level={@level} class="mb-2">{@title}</.heading>

      <%= if @subtitle do %>
        <.body_text color={:secondary} class="mb-1">{@subtitle}</.body_text>
      <% end %>

      <%= if @description do %>
        <.caption color={:muted}>{@description}</.caption>
      <% end %>
    </div>
    """
  end

  @doc """
  Metric display component with standardized typography for dashboard cards.

  ## Examples

      <.metric_display value="2.4M" label="Total Users" trend="up" change="+12.5%" />
      <.metric_display value="99.9%" label="Uptime" status="success" />
  """
  attr :value, :string, required: true
  attr :label, :string, required: true
  attr :trend, :atom, default: nil, values: [:up, :down, :neutral, nil]
  attr :change, :string, default: nil
  attr :status, :atom, default: nil, values: [:success, :warning, :error, :info, nil]
  attr :size, :atom, default: :regular, values: [:small, :regular, :large]
  attr :class, :string, default: ""
  attr :rest, :global

  @spec metric_display(term()) :: term()
  def metric_display(assigns) do
    value_classes =
      case assigns.size do
        :small -> "text-2xl font-bold"
        :regular -> "text-3xl font-bold"
        :large -> "text-4xl font-extrabold"
      end

    status_classes =
      case assigns.status do
        :success -> "text-green-600 dark:text-green-400"
        :warning -> "text-yellow-600 dark:text-yellow-400"
        :error -> "text-red-600 dark:text-red-400"
        :info -> "text-indigo-600 dark:text-indigo-400"
        nil -> "text-gray-900 dark:text-white"
      end

    trend_classes =
      case assigns.trend do
        :up -> "text-green-600 dark:text-green-400"
        :down -> "text-red-600 dark:text-red-400"
        :neutral -> "text-gray-600 dark:text-gray-400"
        nil -> ""
      end

    assigns =
      assigns
      |> assign(:value_classes, Enum.join([value_classes, status_classes], " "))
      |> assign(:trend_classes, trend_classes)

    ~H"""
    <div class={["text-center", @class]} {@rest}>
      <div class={@value_classes}>
        {@value}
      </div>
      <.caption color={:secondary} class="mt-1">
        {@label}
      </.caption>

      <%= if @change && @trend do %>
        <.caption
          color={
            case @trend do
              :up -> :accent
              :down -> :muted
              :neutral -> :muted
            end
          }
          weight={:medium}
          class="mt-1"
        >
          {if @trend == :up, do: "↗", else: if(@trend == :down, do: "↘", else: "→")} {@change}
        </.caption>
      <% end %>
    </div>
    """
  end

  @doc """
  Status badge component with consistent typography and colors.

  ## Examples

      <.status_badge status="active">Online</.status_badge>
      <.status_badge status={:warning} size={:large}>Maintenance</.status_badge>
  """
  attr :status, :atom, default: :info, values: [:success, :warning, :error, :info, :neutral]
  attr :size, :atom, default: :regular, values: [:small, :regular, :large]
  attr :class, :string, default: ""
  attr :rest, :global

  slot :inner_block, required: true

  @spec status_badge(term()) :: term()
  def status_badge(assigns) do
    size_classes =
      case assigns.size do
        :small -> "px-2 py-1 text-xs"
        :regular -> "px-3 py-1.5 text-sm"
        :large -> "px-4 py-2 text-base"
      end

    status_classes =
      case assigns.status do
        :success -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
        :warning -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
        :error -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
        :info -> "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-300"
        :neutral -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
      end

    final_classes =
      [
        "inline-flex items-center font-medium rounded-full",
        size_classes,
        status_classes,
        assigns.class
      ]
      |> Enum.join(" ")
      |> String.trim()

    assigns = assign(assigns, :computed_class, final_classes)

    ~H"""
    <span class={@computed_class} {@rest}>
      {render_slot(@inner_block)}
    </span>
    """
  end
end
