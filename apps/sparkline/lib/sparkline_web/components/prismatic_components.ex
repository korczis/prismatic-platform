defmodule SparklineWeb.PrismaticComponents do
  @moduledoc """
  Provides Prismatic UI components for consistent design patterns.

  These components implement the Prismatic design system using clean Tailwind CSS
  utilities without DaisyUI dependencies. All components follow the established
  patterns from the UI refactor:

  - Brand color: red-600 primary
  - Semantic colors: green (success), red (error), yellow (warning), blue (info)
  - Consistent spacing, typography, and interaction states
  - Responsive design with mobile-first approach
  """
  use Phoenix.Component

  @doc """
  Renders a Prismatic button with consistent styling and variants.

  ## Examples

      <.prismatic_button>Click me</.prismatic_button>
      <.prismatic_button variant="secondary">Secondary</.prismatic_button>
      <.prismatic_button variant="outline" size="lg">Large Outline</.prismatic_button>
  """
  attr :variant, :string, default: "primary", values: ~w(primary secondary outline danger)
  attr :size, :string, default: "md", values: ~w(xs sm md lg xl)
  attr :class, :string, default: ""
  attr :full_width, :boolean, default: false

  attr :rest, :global,
    include: ~w(href navigate patch method download name value disabled type onclick phx-click)

  slot :inner_block, required: true

  def prismatic_button(assigns) do
    base_classes =
      "font-medium rounded-lg transition-colors focus:outline-none focus:ring-2 focus:ring-offset-2"

    variant_classes = %{
      "primary" => "bg-red-600 text-white hover:bg-red-700 focus:ring-red-500",
      "secondary" => "bg-gray-600 text-white hover:bg-gray-700 focus:ring-gray-500",
      "outline" =>
        "border border-gray-300 bg-white text-gray-700 hover:bg-gray-50 focus:ring-red-500",
      "danger" => "bg-red-600 text-white hover:bg-red-700 focus:ring-red-500"
    }

    size_classes = %{
      "xs" => "px-2.5 py-1.5 text-xs",
      "sm" => "px-3 py-2 text-sm",
      "md" => "px-4 py-2.5 text-sm",
      "lg" => "px-6 py-3 text-base",
      "xl" => "px-8 py-4 text-lg"
    }

    width_class = if assigns.full_width, do: "w-full", else: ""

    classes =
      [
        base_classes,
        Map.get(variant_classes, assigns.variant, variant_classes["primary"]),
        Map.get(size_classes, assigns.size, size_classes["md"]),
        width_class,
        assigns.class
      ]
      |> Enum.filter(&(&1 != ""))
      |> Enum.join(" ")

    assigns = assign(assigns, :computed_classes, classes)

    if assigns.rest[:href] || assigns.rest[:navigate] || assigns.rest[:patch] do
      ~H"""
      <.link class={@computed_classes} {@rest}>
        {render_slot(@inner_block)}
      </.link>
      """
    else
      ~H"""
      <button class={@computed_classes} {@rest}>
        {render_slot(@inner_block)}
      </button>
      """
    end
  end

  @doc """
  Renders a Prismatic card component with consistent styling.

  ## Examples

      <.prismatic_card>
        <:header>Card Title</:header>
        Content goes here
      </.prismatic_card>
  """
  attr :class, :string, default: ""
  attr :padding, :string, default: "p-6"
  attr :shadow, :string, default: "sm"

  slot :header
  slot :inner_block, required: true
  slot :footer

  def prismatic_card(assigns) do
    shadow_class =
      case assigns.shadow do
        "regular" -> "shadow"
        "large" -> "shadow-lg"
        "xl" -> "shadow-xl"
        "none" -> ""
        _ -> "shadow-sm"
      end

    classes =
      [
        "bg-white rounded-xl border border-gray-200",
        shadow_class,
        assigns.padding,
        assigns.class
      ]
      |> Enum.join(" ")

    assigns = assign(assigns, :computed_classes, classes)

    ~H"""
    <div class={@computed_classes}>
      <div :if={@header != []} class="mb-6">
        <h2 class="text-xl font-semibold text-gray-900">
          {render_slot(@header)}
        </h2>
      </div>

      <div class="space-y-6">
        {render_slot(@inner_block)}
      </div>

      <div :if={@footer != []} class="mt-6 pt-6 border-t border-gray-200">
        {render_slot(@footer)}
      </div>
    </div>
    """
  end

  @doc """
  Renders a Prismatic alert component with semantic styling.

  ## Examples

      <.prismatic_alert type="success">Operation completed successfully!</.prismatic_alert>
      <.prismatic_alert type="error">Something went wrong</.prismatic_alert>
  """
  attr :type, :string, default: "info", values: ~w(info success warning error)
  attr :title, :string, default: nil
  attr :class, :string, default: ""
  attr :dismissible, :boolean, default: false

  slot :inner_block, required: true

  def prismatic_alert(assigns) do
    type_configs = %{
      "info" => %{
        bg: "bg-blue-50",
        border: "border-blue-200",
        text: "text-blue-800",
        icon: "hero-information-circle",
        icon_color: "text-blue-500"
      },
      "success" => %{
        bg: "bg-green-50",
        border: "border-green-200",
        text: "text-green-800",
        icon: "hero-check-circle",
        icon_color: "text-green-500"
      },
      "warning" => %{
        bg: "bg-yellow-50",
        border: "border-yellow-200",
        text: "text-yellow-800",
        icon: "hero-exclamation-triangle",
        icon_color: "text-yellow-500"
      },
      "error" => %{
        bg: "bg-red-50",
        border: "border-red-200",
        text: "text-red-800",
        icon: "hero-x-circle",
        icon_color: "text-red-500"
      }
    }

    config = Map.get(type_configs, assigns.type, type_configs["info"])

    classes =
      [
        config.bg,
        config.border,
        "border rounded-lg p-4",
        assigns.class
      ]
      |> Enum.join(" ")

    assigns = assign(assigns, :config, config) |> assign(:computed_classes, classes)

    ~H"""
    <div class={@computed_classes}>
      <div class="flex items-start">
        <svg
          class={"w-5 h-5 #{@config.icon_color} mt-0.5 mr-3 flex-shrink-0"}
          fill="none"
          stroke="currentColor"
          viewBox="0 0 24 24"
        >
          <%= case @config.icon do %>
            <% "hero-information-circle" -> %>
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            <% "hero-check-circle" -> %>
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            <% "hero-exclamation-triangle" -> %>
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
              />
            <% "hero-x-circle" -> %>
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M10 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2m7-2a9 9 0 11-18 0 9 9 0 0118 0z"
              />
          <% end %>
        </svg>
        <div class="flex-1">
          <h3 :if={@title} class={"#{@config.text} font-semibold mb-1"}>{@title}</h3>
          <p class={"#{@config.text} text-sm"}>
            {render_slot(@inner_block)}
          </p>
        </div>
        <button
          :if={@dismissible}
          type="button"
          class="ml-4 p-1 text-gray-400 hover:text-gray-600 rounded-lg"
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M6 18L18 6M6 6l12 12"
            />
          </svg>
        </button>
      </div>
    </div>
    """
  end

  @doc """
  Renders a Prismatic metric card with gradient background.

  ## Examples

      <.prismatic_metric_card
        title="Total Users"
        value="1,234"
        icon="hero-users"
        color="blue">
      </.prismatic_metric_card>
  """
  attr :title, :string, required: true
  attr :value, :string, required: true
  attr :subtitle, :string, default: nil
  attr :icon, :string, required: true
  attr :color, :string, default: "blue", values: ~w(blue red green yellow purple)
  attr :class, :string, default: ""

  def prismatic_metric_card(assigns) do
    color_configs = %{
      "blue" => %{
        gradient: "bg-gradient-to-br from-blue-50 to-blue-100",
        border: "border-blue-200",
        icon_bg: "bg-blue-600",
        title_color: "text-blue-600"
      },
      "red" => %{
        gradient: "bg-gradient-to-br from-red-50 to-red-100",
        border: "border-red-200",
        icon_bg: "bg-red-600",
        title_color: "text-red-600"
      },
      "green" => %{
        gradient: "bg-gradient-to-br from-green-50 to-green-100",
        border: "border-green-200",
        icon_bg: "bg-green-600",
        title_color: "text-green-600"
      },
      "yellow" => %{
        gradient: "bg-gradient-to-br from-yellow-50 to-yellow-100",
        border: "border-yellow-200",
        icon_bg: "bg-yellow-600",
        title_color: "text-yellow-600"
      },
      "purple" => %{
        gradient: "bg-gradient-to-br from-purple-50 to-purple-100",
        border: "border-purple-200",
        icon_bg: "bg-purple-600",
        title_color: "text-purple-600"
      }
    }

    config = Map.get(color_configs, assigns.color, color_configs["blue"])

    classes =
      [
        config.gradient,
        config.border,
        "rounded-lg p-6 border",
        assigns.class
      ]
      |> Enum.join(" ")

    assigns = assign(assigns, :config, config) |> assign(:computed_classes, classes)

    ~H"""
    <div class={@computed_classes}>
      <div class="flex items-center">
        <div class={"p-3 #{@config.icon_bg} rounded-lg"}>
          <svg class="w-6 h-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <%= case @icon do %>
              <% "hero-users" -> %>
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197m13.5-9a2.5 2.5 0 11-5 0 2.5 2.5 0 015 0z"
                />
              <% "hero-chart-bar" -> %>
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                />
              <% "hero-credit-card" -> %>
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M3 10h18M7 15h1m4 0h1m-7 4h12a3 3 0 003-3V8a3 3 0 00-3-3H6a3 3 0 00-3 3v8a3 3 0 003 3z"
                />
              <% "hero-trending-up" -> %>
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
                />
              <% _ -> %>
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                />
            <% end %>
          </svg>
        </div>
        <div class="ml-4">
          <p class={"text-sm font-medium #{@config.title_color}"}>{@title}</p>
          <p class="text-3xl font-bold text-gray-900">{@value}</p>
          <p :if={@subtitle} class="text-xs text-gray-600 mt-1">{@subtitle}</p>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a Prismatic badge component with semantic styling.

  ## Examples

      <.prismatic_badge type="success">Active</.prismatic_badge>
      <.prismatic_badge type="warning">Pending</.prismatic_badge>
  """
  attr :type, :string, default: "default", values: ~w(default success warning error info)
  attr :size, :string, default: "sm", values: ~w(xs sm md lg)
  attr :class, :string, default: ""

  slot :inner_block, required: true

  def prismatic_badge(assigns) do
    type_configs = %{
      "default" => "bg-gray-100 text-gray-800",
      "success" => "bg-green-100 text-green-800",
      "warning" => "bg-yellow-100 text-yellow-800",
      "error" => "bg-red-100 text-red-800",
      "info" => "bg-blue-100 text-blue-800"
    }

    size_configs = %{
      "xs" => "px-2 py-0.5 text-xs",
      "sm" => "px-2.5 py-0.5 text-xs",
      "md" => "px-3 py-1 text-sm",
      "lg" => "px-4 py-1.5 text-base"
    }

    classes =
      [
        "rounded-full font-medium",
        Map.get(type_configs, assigns.type, type_configs["default"]),
        Map.get(size_configs, assigns.size, size_configs["sm"]),
        assigns.class
      ]
      |> Enum.join(" ")

    assigns = assign(assigns, :computed_classes, classes)

    ~H"""
    <span class={@computed_classes}>
      {render_slot(@inner_block)}
    </span>
    """
  end

  @doc """
  Renders a Prismatic table with professional styling.

  ## Examples

      <.prismatic_table id="users" rows={@users}>
        <:col :let={user} label="Name">{user.name}</:col>
        <:col :let={user} label="Email">{user.email}</:col>
      </.prismatic_table>
  """
  attr :id, :string, required: true
  attr :rows, :list, required: true
  attr :row_id, :any, default: nil
  attr :row_click, :any, default: nil
  attr :class, :string, default: ""
  attr :row_item, :any, default: &Function.identity/1

  slot :col, required: true do
    attr :label, :string
  end

  slot :action, doc: "the slot for showing user actions in the last table column"

  def prismatic_table(assigns) do
    assigns =
      with %{rows: %Phoenix.LiveView.LiveStream{}} <- assigns do
        assign(assigns, row_id: assigns.row_id || fn {id, _item} -> id end)
      end

    classes =
      [
        "overflow-hidden rounded-lg border border-gray-200",
        assigns.class
      ]
      |> Enum.join(" ")

    assigns = assign(assigns, :computed_classes, classes)

    ~H"""
    <div class={@computed_classes}>
      <table class="min-w-full divide-y divide-gray-200">
        <thead class="bg-gray-50">
          <tr>
            <th
              :for={col <- @col}
              class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider"
            >
              {Map.get(col, :label)}
            </th>
            <th
              :if={@action != []}
              class="px-6 py-3 text-right text-xs font-medium text-gray-500 uppercase tracking-wider"
            >
              Actions
            </th>
          </tr>
        </thead>
        <tbody
          id={@id}
          class="bg-white divide-y divide-gray-200"
          phx-update={is_struct(@rows, Phoenix.LiveView.LiveStream) && "stream"}
        >
          <tr :for={row <- @rows} id={@row_id && @row_id.(row)} class="hover:bg-gray-50">
            <td
              :for={col <- @col}
              phx-click={@row_click && @row_click.(row)}
              class={[
                "px-6 py-4 whitespace-nowrap text-sm text-gray-900",
                @row_click && "hover:cursor-pointer"
              ]}
            >
              {render_slot(col, @row_item.(row))}
            </td>
            <td :if={@action != []} class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
              <div class="flex justify-end gap-2">
                <%= for action <- @action do %>
                  {render_slot(action, @row_item.(row))}
                <% end %>
              </div>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  @doc """
  Renders a Prismatic input with consistent styling.

  ## Examples

      <.prismatic_input label="Email" type="email" name="email" />
      <.prismatic_input label="Password" type="password" name="password" required />
  """
  attr :label, :string, default: nil
  attr :name, :string, required: true
  attr :type, :string, default: "text"
  attr :value, :string, default: ""
  attr :placeholder, :string, default: ""
  attr :required, :boolean, default: false
  attr :disabled, :boolean, default: false
  attr :errors, :list, default: []
  attr :class, :string, default: ""
  attr :rest, :global

  def prismatic_input(assigns) do
    input_classes =
      [
        "w-full px-3 py-2 border rounded-lg transition-colors",
        if(assigns.errors != [],
          do: "border-red-300 focus:ring-red-500 focus:border-red-500",
          else: "border-gray-300 focus:ring-red-500 focus:border-red-500"
        ),
        "focus:ring-2 focus:outline-none",
        assigns.class
      ]
      |> Enum.join(" ")

    assigns = assign(assigns, :input_classes, input_classes)

    ~H"""
    <div class="space-y-1">
      <label :if={@label} class="block text-sm font-medium text-gray-700">
        {@label}
        <span :if={@required} class="text-red-500">*</span>
      </label>

      <input
        type={@type}
        name={@name}
        value={@value}
        placeholder={@placeholder}
        required={@required}
        disabled={@disabled}
        class={@input_classes}
        {@rest}
      />

      <div :if={@errors != []} class="mt-1">
        <p :for={error <- @errors} class="text-sm text-red-600">{error}</p>
      </div>
    </div>
    """
  end

  @doc """
  Renders a Prismatic form section with consistent styling.

  ## Examples

      <.prismatic_form_section title="Account Information">
        <!-- form fields here -->
      </.prismatic_form_section>
  """
  attr :title, :string, default: nil
  attr :description, :string, default: nil
  attr :class, :string, default: ""

  slot :inner_block, required: true

  def prismatic_form_section(assigns) do
    classes =
      [
        "space-y-6",
        assigns.class
      ]
      |> Enum.join(" ")

    assigns = assign(assigns, :computed_classes, classes)

    ~H"""
    <div class={@computed_classes}>
      <div :if={@title || @description} class="mb-6">
        <h3 :if={@title} class="text-lg font-medium text-gray-900">{@title}</h3>
        <p :if={@description} class="mt-1 text-sm text-gray-600">{@description}</p>
      </div>

      {render_slot(@inner_block)}
    </div>
    """
  end
end
