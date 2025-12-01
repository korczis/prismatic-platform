defmodule PrismaticWeb.Components.UIComponents do
  @moduledoc """
  Standardized UI Components for Prismatic Platform.

  This module provides consistent UI elements following Flowbite design system
  with proper accessibility, states management, and user interaction patterns.

  Key Features:
  - Flowbite-compliant button variants and states
  - Consistent form input styling with validation states
  - Accessible modal and dropdown components
  - Professional card layouts with proper spacing
  - Interactive state management (hover, focus, active, disabled)
  """

  use Phoenix.Component

  import PrismaticWeb.Components.TypographyComponents
  import PrismaticWeb.CoreComponents, only: [icon: 1]

  alias Phoenix.LiveView.JS

  @doc """
  Standardized button component with Flowbite styling and consistent states.

  Provides proper button hierarchy, interaction states, and accessibility.

  ## Examples

      <.ui_button variant={:primary} size={:regular} phx-click="save">
        Save Changes
      </.ui_button>

      <.ui_button variant={:secondary} size={:large} disabled>
        Processing...
      </.ui_button>

      <.ui_button variant={:outline} size={:small} icon="plus">
        Add Item
      </.ui_button>

  ## Attributes

    * `variant` (atom) - Button style variant
    * `size` (atom) - Button size
    * `icon` (string) - Optional Heroicon name (appears before text)
    * `icon_position` (atom) - Icon position relative to text
    * `disabled` (boolean) - Disabled state
    * `loading` (boolean) - Loading state with spinner
    * `full_width` (boolean) - Full width button
    * `class` (string) - Additional CSS classes
  """
  attr :variant, :atom,
    default: :primary,
    values: [:primary, :secondary, :success, :warning, :error, :outline, :ghost, :link]

  attr :size, :atom, default: :regular, values: [:small, :regular, :large]
  attr :icon, :string, default: nil
  attr :icon_position, :atom, default: :left, values: [:left, :right]
  attr :disabled, :boolean, default: false
  attr :loading, :boolean, default: false
  attr :full_width, :boolean, default: false
  attr :class, :string, default: ""
  attr :rest, :global, include: ~w(phx-click phx-target phx-value-*)

  slot :inner_block, required: true

  @spec ui_button(term()) :: term()
  def ui_button(assigns) do
    base_classes =
      [
        "inline-flex items-center justify-center font-medium rounded-lg transition-all duration-200 focus:ring-4 focus:outline-none disabled:cursor-not-allowed",
        size_classes(assigns.size),
        variant_classes(assigns.variant),
        if(assigns.full_width, do: "w-full", else: ""),
        if(assigns.disabled || assigns.loading, do: "opacity-50 cursor-not-allowed", else: ""),
        assigns.class
      ]
      |> Enum.filter(&(&1 != ""))
      |> Enum.join(" ")

    assigns = assign(assigns, :computed_class, base_classes)

    ~H"""
    <button class={@computed_class} disabled={@disabled || @loading} {@rest}>
      <%= if @loading do %>
        <svg
          class="animate-spin -ml-1 mr-2 h-4 w-4 text-current"
          xmlns="http://www.w3.org/2000/svg"
          fill="none"
          viewBox="0 0 24 24"
        >
          <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
          <path
            class="opacity-75"
            fill="currentColor"
            d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
          >
          </path>
        </svg>
      <% else %>
        <%= if @icon && @icon_position == :left do %>
          <.icon name={@icon} class="-ml-1 mr-2 h-4 w-4" />
        <% end %>
      <% end %>

      {render_slot(@inner_block)}

      <%= if @icon && @icon_position == :right && !@loading do %>
        <.icon name={@icon} class="ml-2 -mr-1 h-4 w-4" />
      <% end %>
    </button>
    """
  end

  @doc """
  Standardized card component with consistent spacing and styling.

  ## Examples

      <.card title="User Profile" subtitle="Manage your account settings">
        <p>Card content goes here</p>
      </.card>

      <.card padding="large" shadow="large" class="mb-6">
        <:header>
          <.heading level={3}>Custom Header</.heading>
        </:header>

        Content with custom header
      </.card>

  ## Attributes

    * `title` (string) - Card title
    * `subtitle` (string) - Card subtitle
    * `padding` (atom) - Internal padding size
    * `shadow` (atom) - Shadow intensity
    * `border` (boolean) - Show border
    * `class` (string) - Additional CSS classes
  """
  attr :title, :string, default: nil
  attr :subtitle, :string, default: nil
  attr :padding, :atom, default: :regular, values: [:small, :regular, :large]
  attr :shadow, :atom, default: :regular, values: [:none, :small, :regular, :large]
  attr :border, :boolean, default: true
  attr :class, :string, default: ""
  attr :rest, :global

  slot :header, required: false
  slot :inner_block, required: true
  slot :footer, required: false

  @spec card(term()) :: term()
  def card(assigns) do
    padding_classes =
      case assigns.padding do
        :small -> "p-4"
        :regular -> "p-6"
        :large -> "p-8"
      end

    shadow_classes =
      case assigns.shadow do
        :none -> ""
        :small -> "shadow-sm"
        :regular -> "shadow-lg"
        :large -> "shadow-xl"
      end

    border_classes =
      if assigns.border, do: "border border-gray-200 dark:border-gray-700", else: ""

    card_classes =
      [
        "bg-white dark:bg-gray-800 rounded-lg",
        padding_classes,
        shadow_classes,
        border_classes,
        assigns.class
      ]
      |> Enum.filter(&(&1 != ""))
      |> Enum.join(" ")

    assigns = assign(assigns, :card_classes, card_classes)

    ~H"""
    <div class={@card_classes} {@rest}>
      <%= if @header != [] do %>
        <div class="mb-4">
          {render_slot(@header)}
        </div>
      <% else %>
        <%= if @title do %>
          <div class="mb-4">
            <.heading level={3} class="mb-1">
              {@title}
            </.heading>
            <.body_text :if={@subtitle} size={:small} color={:secondary} class="mt-0">
              {@subtitle}
            </.body_text>
          </div>
        <% end %>
      <% end %>

      <div>
        {render_slot(@inner_block)}
      </div>

      <%= if @footer != [] do %>
        <div class="mt-4 pt-4 border-t border-gray-200 dark:border-gray-700">
          {render_slot(@footer)}
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Standardized form input component with validation states.

  ## Examples

      <.form_input
        type="text"
        name="email"
        label="Email Address"
        placeholder="Enter your email"
        required
      />

      <.form_input
        type="password"
        name="password"
        label="Password"
        help_text="Must be at least 8 characters"
        errors={Map.get(@form.errors, :password, [])}
      />

  ## Attributes

    * `type` (string) - Input type
    * `name` (string) - Input name attribute
    * `label` (string) - Input label
    * `placeholder` (string) - Placeholder text
    * `help_text` (string) - Help text below input
    * `errors` (list) - Validation errors
    * `required` (boolean) - Required field indicator
    * `disabled` (boolean) - Disabled state
    * `class` (string) - Additional CSS classes
  """
  attr :type, :string, default: "text"
  attr :name, :string, required: true
  attr :label, :string, default: nil
  attr :placeholder, :string, default: nil
  attr :help_text, :string, default: nil
  attr :errors, :list, default: []
  attr :required, :boolean, default: false
  attr :disabled, :boolean, default: false
  attr :value, :string, default: nil
  attr :class, :string, default: ""
  attr :rest, :global

  @spec form_input(term()) :: term()
  def form_input(assigns) do
    has_errors = assigns.errors != []

    input_classes =
      [
        "block w-full rounded-lg border text-sm transition-colors duration-200",
        "focus:ring-4 focus:outline-none",
        if(has_errors,
          do:
            "border-red-500 bg-red-50 text-red-900 placeholder-red-700 focus:ring-red-100 focus:border-red-500 dark:bg-red-100 dark:border-red-400",
          else:
            "border-gray-300 bg-gray-50 text-gray-900 focus:ring-indigo-100 focus:border-indigo-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-indigo-900 dark:focus:border-indigo-500"
        ),
        if(assigns.disabled, do: "opacity-50 cursor-not-allowed", else: ""),
        "p-2.5",
        assigns.class
      ]
      |> Enum.filter(&(&1 != ""))
      |> Enum.join(" ")

    assigns = assign(assigns, :input_classes, input_classes)

    ~H"""
    <div class="mb-4">
      <%= if @label do %>
        <label for={@name} class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
          {@label}
          <%= if @required do %>
            <span class="text-red-500 ml-1">*</span>
          <% end %>
        </label>
      <% end %>

      <input
        type={@type}
        id={@name}
        name={@name}
        placeholder={@placeholder}
        value={@value}
        disabled={@disabled}
        class={@input_classes}
        {@rest}
      />

      <%= if @help_text && @errors == [] do %>
        <.caption color={:muted} class="mt-1">
          {@help_text}
        </.caption>
      <% end %>

      <%= if @errors != [] do %>
        <%= for error <- @errors do %>
          <.caption color={:accent} class="mt-1 text-red-600 dark:text-red-400">
            {error}
          </.caption>
        <% end %>
      <% end %>
    </div>
    """
  end

  @doc """
  Standardized alert/notification component.

  ## Examples

      <.alert type="success" title="Success!" dismissible>
        Your changes have been saved successfully.
      </.alert>

      <.alert type="warning" icon="exclamation-triangle">
        Please check your input and try again.
      </.alert>

  ## Attributes

    * `type` (atom) - Alert type for styling
    * `title` (string) - Alert title
    * `icon` (string) - Optional icon name
    * `dismissible` (boolean) - Show dismiss button
    * `class` (string) - Additional CSS classes
  """
  attr :type, :atom, default: :info, values: [:success, :warning, :error, :info]
  attr :title, :string, default: nil
  attr :icon, :string, default: nil
  attr :dismissible, :boolean, default: false
  attr :class, :string, default: ""
  attr :rest, :global

  slot :inner_block, required: true

  @spec alert(term()) :: term()
  def alert(assigns) do
    type_classes =
      case assigns.type do
        :success ->
          "border-green-300 text-green-800 bg-green-50 dark:bg-green-900 dark:text-green-300 dark:border-green-800"

        :warning ->
          "border-yellow-300 text-yellow-800 bg-yellow-50 dark:bg-yellow-900 dark:text-yellow-300 dark:border-yellow-800"

        :error ->
          "border-red-300 text-red-800 bg-red-50 dark:bg-red-900 dark:text-red-300 dark:border-red-800"

        :info ->
          "border-indigo-300 text-indigo-800 bg-indigo-50 dark:bg-indigo-900 dark:text-indigo-300 dark:border-indigo-800"
      end

    default_icon =
      case assigns.type do
        :success -> "check-circle"
        :warning -> "exclamation-triangle"
        :error -> "x-circle"
        :info -> "information-circle"
      end

    icon_name = assigns.icon || default_icon

    alert_classes =
      [
        "flex items-start p-4 mb-4 border rounded-lg",
        type_classes,
        assigns.class
      ]
      |> Enum.filter(&(&1 != ""))
      |> Enum.join(" ")

    assigns =
      assigns
      |> assign(:alert_classes, alert_classes)
      |> assign(:icon_name, icon_name)

    ~H"""
    <div class={@alert_classes} {@rest}>
      <.icon name={@icon_name} class="flex-shrink-0 w-4 h-4 mt-0.5" />
      <div class="ml-3 flex-1">
        <%= if @title do %>
          <.heading level={6} class="mb-1">
            {@title}
          </.heading>
        <% end %>
        <div class="text-sm">
          {render_slot(@inner_block)}
        </div>
      </div>
      <%= if @dismissible do %>
        <button
          type="button"
          class="ml-auto -mx-1.5 -my-1.5 rounded-lg focus:ring-2 p-1.5 inline-flex h-8 w-8 hover:bg-gray-200 dark:hover:bg-gray-700"
          phx-click={JS.hide(to: "[data-dismissible]")}
          data-dismissible
        >
          <.icon name="x-mark" class="w-3 h-3" />
        </button>
      <% end %>
    </div>
    """
  end

  # Helper functions for button styling
  defp size_classes(:small), do: "px-3 py-2 text-xs"
  defp size_classes(:regular), do: "px-5 py-2.5 text-sm"
  defp size_classes(:large), do: "px-6 py-3 text-base"

  defp variant_classes(:primary),
    do: "text-white bg-indigo-600 hover:bg-indigo-700 focus:ring-indigo-100 dark:focus:ring-indigo-900"

  defp variant_classes(:secondary),
    do:
      "text-gray-900 bg-white border border-gray-300 hover:bg-gray-100 focus:ring-gray-100 dark:bg-gray-800 dark:text-white dark:border-gray-600 dark:hover:bg-gray-700 dark:focus:ring-gray-700"

  defp variant_classes(:success),
    do: "text-white bg-green-600 hover:bg-green-700 focus:ring-green-100 dark:focus:ring-green-900"

  defp variant_classes(:warning),
    do: "text-white bg-yellow-600 hover:bg-yellow-700 focus:ring-yellow-100 dark:focus:ring-yellow-900"

  defp variant_classes(:error), do: "text-white bg-red-600 hover:bg-red-700 focus:ring-red-100 dark:focus:ring-red-900"

  defp variant_classes(:outline),
    do:
      "text-indigo-600 border border-indigo-600 hover:bg-indigo-50 focus:ring-indigo-100 dark:text-indigo-400 dark:border-indigo-400 dark:hover:bg-indigo-900 dark:focus:ring-indigo-900"

  defp variant_classes(:ghost),
    do:
      "text-indigo-600 hover:bg-indigo-50 focus:ring-indigo-100 dark:text-indigo-400 dark:hover:bg-indigo-900 dark:focus:ring-indigo-900"

  defp variant_classes(:link),
    do:
      "text-indigo-600 underline hover:text-indigo-500 focus:ring-indigo-100 dark:text-indigo-400 dark:hover:text-indigo-300"
end
