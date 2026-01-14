defmodule SparklineWeb.DevUIHTML do
  @moduledoc """
  HTML templates for DevUIController

  Development-only templates with simplified UI components for layout testing.
  """
  use SparklineWeb, :html

  embed_templates "dev_ui_html/*"

  @doc """
  Simplified button component for dev UI playground.
  Mimics Prismatic UI button styling.
  """
  attr :variant, :atom,
    default: :primary,
    values: [:primary, :secondary, :success, :warning, :error, :outline, :ghost, :link]

  attr :size, :atom, default: :regular, values: [:small, :regular, :large]
  attr :full_width, :boolean, default: false
  attr :disabled, :boolean, default: false
  attr :class, :string, default: ""
  attr :rest, :global

  slot :inner_block, required: true

  def ui_button(assigns) do
    base_classes =
      "inline-flex items-center justify-center font-medium rounded-lg transition-all duration-200 focus:ring-4 focus:outline-none disabled:cursor-not-allowed"

    size_classes =
      case assigns.size do
        :small -> "px-3 py-1.5 text-sm"
        :large -> "px-6 py-3 text-base"
        _ -> "px-4 py-2 text-sm"
      end

    variant_classes =
      case assigns.variant do
        :primary ->
          "bg-indigo-600 text-white hover:bg-indigo-700 focus:ring-indigo-100 dark:focus:ring-indigo-900"

        :secondary ->
          "bg-gray-600 text-white hover:bg-gray-700 focus:ring-gray-100 dark:focus:ring-gray-900"

        :outline ->
          "border-2 border-gray-300 text-gray-700 hover:bg-gray-50 focus:ring-gray-100 dark:border-gray-600 dark:text-gray-300 dark:hover:bg-gray-700 dark:focus:ring-gray-900"

        :ghost ->
          "text-gray-700 hover:bg-gray-100 focus:ring-gray-100 dark:text-gray-300 dark:hover:bg-gray-800 dark:focus:ring-gray-900"

        _ ->
          "bg-indigo-600 text-white hover:bg-indigo-700 focus:ring-indigo-100"
      end

    full_width_class = if assigns.full_width, do: "w-full", else: ""
    disabled_class = if assigns.disabled, do: "opacity-50 cursor-not-allowed", else: ""

    final_classes =
      [
        base_classes,
        size_classes,
        variant_classes,
        full_width_class,
        disabled_class,
        assigns.class
      ]
      |> Enum.filter(&(&1 != ""))
      |> Enum.join(" ")

    assigns = assign(assigns, :computed_class, final_classes)

    ~H"""
    <button class={@computed_class} disabled={@disabled} {@rest}>
      {render_slot(@inner_block)}
    </button>
    """
  end

  @doc """
  Simplified card component for dev UI playground.
  """
  attr :shadow, :atom, default: :regular, values: [:none, :regular, :large]
  attr :padding, :atom, default: :regular, values: [:none, :small, :regular, :large]
  attr :class, :string, default: ""

  slot :title
  slot :subtitle
  slot :footer
  slot :inner_block, required: true

  def card(assigns) do
    shadow_classes =
      case assigns.shadow do
        :large -> "shadow-xl"
        :none -> ""
        _ -> "shadow-md"
      end

    padding_classes =
      case assigns.padding do
        :large -> "p-6"
        :small -> "p-3"
        :none -> ""
        _ -> "p-4"
      end

    card_classes =
      [
        "bg-white dark:bg-gray-800 rounded-lg",
        shadow_classes,
        padding_classes,
        assigns.class
      ]
      |> Enum.filter(&(&1 != ""))
      |> Enum.join(" ")

    assigns = assign(assigns, :card_classes, card_classes)

    ~H"""
    <div class={@card_classes}>
      <%= if @title != [] do %>
        <div class="mb-4">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            {render_slot(@title)}
          </h3>
          <%= if @subtitle != [] do %>
            <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
              {render_slot(@subtitle)}
            </p>
          <% end %>
        </div>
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
  Simplified form input component for dev UI playground.
  """
  attr :type, :string, default: "text"
  attr :name, :string, required: true
  attr :label, :string, default: nil
  attr :placeholder, :string, default: nil
  attr :help_text, :string, default: nil
  attr :required, :boolean, default: false
  attr :disabled, :boolean, default: false
  attr :value, :string, default: nil
  attr :class, :string, default: ""
  attr :errors, :list, default: []

  def form_input(assigns) do
    has_errors = assigns.errors != []

    input_classes =
      [
        "block w-full rounded-lg border text-sm transition-colors duration-200",
        "focus:ring-4 focus:outline-none p-2.5",
        if(has_errors,
          do:
            "border-red-500 bg-red-50 text-red-900 placeholder-red-700 focus:ring-red-100 focus:border-red-500",
          else:
            "border-gray-300 bg-gray-50 text-gray-900 focus:ring-indigo-100 focus:border-indigo-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
        ),
        if(assigns.disabled, do: "opacity-50 cursor-not-allowed", else: ""),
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
      />

      <%= if @help_text && @errors == [] do %>
        <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
          {@help_text}
        </p>
      <% end %>

      <%= if @errors != [] do %>
        <%= for error <- @errors do %>
          <p class="mt-1 text-xs text-red-600 dark:text-red-400">
            {error}
          </p>
        <% end %>
      <% end %>
    </div>
    """
  end

  @doc """
  Simplified alert component for dev UI playground.
  """
  attr :type, :atom, default: :info, values: [:success, :warning, :error, :info]
  attr :class, :string, default: ""

  slot :inner_block, required: true

  def alert(assigns) do
    type_classes =
      case assigns.type do
        :success ->
          "border-green-300 text-green-800 bg-green-50 dark:bg-green-900 dark:text-green-300 dark:border-green-800"

        :warning ->
          "border-yellow-300 text-yellow-800 bg-yellow-50 dark:bg-yellow-900 dark:text-yellow-300 dark:border-yellow-800"

        :error ->
          "border-red-300 text-red-800 bg-red-50 dark:bg-red-900 dark:text-red-300 dark:border-red-800"

        _ ->
          "border-indigo-300 text-indigo-800 bg-indigo-50 dark:bg-indigo-900 dark:text-indigo-300 dark:border-indigo-800"
      end

    alert_classes =
      [
        "p-4 mb-4 border rounded-lg",
        type_classes,
        assigns.class
      ]
      |> Enum.filter(&(&1 != ""))
      |> Enum.join(" ")

    assigns = assign(assigns, :alert_classes, alert_classes)

    ~H"""
    <div class={@alert_classes}>
      {render_slot(@inner_block)}
    </div>
    """
  end
end
