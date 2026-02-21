defmodule PrismaticHawkeyeWeb.CoreComponents do
  @moduledoc """
  Core UI components for the Hawkeye Web application.

  Provides reusable Phoenix.Component functions for consistent
  Hawkeye dashboard rendering including buttons, inputs, flash messages,
  headers, tables, and status indicators.
  """

  use Phoenix.Component

  @doc """
  Renders a button with consistent Hawkeye styling.

  ## Attributes

  - `type` - Button type: "button", "submit", "reset". Defaults to "button".
  - `variant` - Visual variant: "primary", "secondary", "danger". Defaults to "primary".
  - `class` - Additional CSS classes.
  - `rest` - Any additional HTML attributes.
  """
  attr :type, :string, default: "button"
  attr :variant, :string, default: "primary"
  attr :class, :string, default: ""
  attr :rest, :global

  slot :inner_block, required: true

  def button(assigns) do
    ~H"""
    <button
      type={@type}
      class={[
        "inline-flex items-center px-4 py-2 text-sm font-medium rounded-md transition-colors",
        variant_classes(@variant),
        @class
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  @doc """
  Renders a flash message with appropriate styling.

  ## Attributes

  - `kind` - Flash type: :info, :error, :warning. Required.
  - `flash` - The flash map from the connection/socket.
  """
  attr :kind, :atom, required: true
  attr :flash, :map, required: true

  def flash_message(assigns) do
    ~H"""
    <div :if={msg = Phoenix.Flash.get(@flash, @kind)} class={[
      "rounded-md p-4 mb-4",
      flash_classes(@kind)
    ]}>
      <p class="text-sm font-medium">{msg}</p>
    </div>
    """
  end

  @doc """
  Renders a section header with title and optional subtitle.
  """
  attr :class, :string, default: ""
  slot :inner_block, required: true
  slot :subtitle

  def header(assigns) do
    ~H"""
    <div class={["mb-6", @class]}>
      <h2 class="text-xl font-semibold text-white">
        {render_slot(@inner_block)}
      </h2>
      <p :for={subtitle <- @subtitle} class="mt-1 text-sm text-gray-400">
        {render_slot(subtitle)}
      </p>
    </div>
    """
  end

  @doc """
  Renders a status badge for visitor intelligence states.

  ## Attributes

  - `status` - The status atom: :healthy, :degraded, :unhealthy, :unknown.
  """
  attr :status, :atom, required: true

  def status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      status_classes(@status)
    ]}>
      {@status |> to_string() |> String.capitalize()}
    </span>
    """
  end

  @doc """
  Returns component metadata for introspection.
  """
  @spec component_info() :: map()
  def component_info do
    %{
      status: :production,
      components: [
        "button",
        "flash_message",
        "header",
        "status_badge"
      ],
      version: "1.0.0"
    }
  end

  # Private helpers

  defp variant_classes("primary"), do: "bg-blue-600 text-white hover:bg-blue-700"
  defp variant_classes("secondary"), do: "bg-gray-700 text-gray-200 hover:bg-gray-600"
  defp variant_classes("danger"), do: "bg-red-600 text-white hover:bg-red-700"
  defp variant_classes(_), do: "bg-gray-700 text-gray-200 hover:bg-gray-600"

  defp flash_classes(:info), do: "bg-blue-900/50 text-blue-200"
  defp flash_classes(:error), do: "bg-red-900/50 text-red-200"
  defp flash_classes(:warning), do: "bg-yellow-900/50 text-yellow-200"
  defp flash_classes(_), do: "bg-gray-900/50 text-gray-200"

  defp status_classes(:healthy), do: "bg-green-900/50 text-green-300"
  defp status_classes(:degraded), do: "bg-yellow-900/50 text-yellow-300"
  defp status_classes(:unhealthy), do: "bg-red-900/50 text-red-300"
  defp status_classes(_), do: "bg-gray-900/50 text-gray-300"
end
