defmodule PrismaticWeb.Components.ParameterControl do
  @moduledoc """
  Interactive Parameter Control Component

  Renders dynamic form controls based on parameter specifications:
  - Range sliders with real-time feedback
  - Toggle switches
  - Multi-select checkboxes
  - Text inputs with validation
  - Select dropdowns
  """
  use PrismaticWeb, :live_component

  @impl true
  def update(%{name: name, spec: spec, value: value}, socket) do
    {:ok,
     socket
     |> assign(:name, name)
     |> assign(:spec, spec)
     |> assign(:value, value)}
  end

  @impl true
  def handle_event("parameter_change", %{"value" => value}, socket) do
    send(self(), {:parameter_updated, socket.assigns.name, value})
    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_multi_select", %{"parameter" => param_name, "option" => option}, socket) do
    current_value = socket.assigns.value || []

    new_value =
      if option in current_value do
        List.delete(current_value, option)
      else
        [option | current_value]
      end

    send(self(), {:parameter_updated, param_name, new_value})
    {:noreply, assign(socket, :value, new_value)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="parameter-control">
      <!-- Parameter Label -->
      <div class="mb-3">
        <label class="block text-sm font-medium text-white mb-1">
          {@spec.label}
        </label>
        <%= if Map.has_key?(@spec, :description) do %>
          <p class="text-xs text-gray-400">{@spec.description}</p>
        <% end %>
      </div>
      
    <!-- Control Based on Type -->
      <%= case @spec.type do %>
        <% :range -> %>
          <.range_control name={@name} spec={@spec} value={@value} />
        <% :toggle -> %>
          <.toggle_control name={@name} spec={@spec} value={@value} />
        <% :select -> %>
          <.select_control name={@name} spec={@spec} value={@value} />
        <% :multi_select -> %>
          <.multi_select_control name={@name} spec={@spec} value={@value} />
        <% :text -> %>
          <.text_control name={@name} spec={@spec} value={@value} />
        <% _ -> %>
          <.text_control name={@name} spec={@spec} value={@value} />
      <% end %>
    </div>
    """
  end

  # Range slider control
  defp range_control(assigns) do
    ~H"""
    <div class="space-y-2">
      <div class="flex items-center justify-between">
        <span class="text-xs text-gray-400">{@spec.min}</span>
        <span class="text-sm font-medium text-blue-300">{@value}</span>
        <span class="text-xs text-gray-400">{@spec.max}</span>
      </div>
      <input
        type="range"
        name={@name}
        min={@spec.min}
        max={@spec.max}
        step={Map.get(@spec, :step, 1)}
        value={@value}
        phx-change="update_parameter"
        phx-value-parameter={@name}
        class="w-full h-2 bg-gray-700 rounded-lg appearance-none cursor-pointer slider"
      />
    </div>
    """
  end

  # Toggle switch control
  defp toggle_control(assigns) do
    ~H"""
    <div class="flex items-center">
      <button
        type="button"
        phx-click="update_parameter"
        phx-value-parameter={@name}
        phx-value-value={!@value}
        class={"relative inline-flex h-6 w-11 items-center rounded-full transition-colors #{if @value, do: "bg-blue-600", else: "bg-gray-600"}"}
      >
        <span class={"inline-block h-4 w-4 transform rounded-full bg-white transition-transform #{if @value, do: "translate-x-6", else: "translate-x-1"}"}>
        </span>
      </button>
      <span class={"ml-3 text-sm #{if @value, do: "text-blue-300", else: "text-gray-400"}"}>
        {if @value, do: "Enabled", else: "Disabled"}
      </span>
    </div>
    """
  end

  # Select dropdown control
  defp select_control(assigns) do
    ~H"""
    <select
      name={@name}
      phx-change="update_parameter"
      phx-value-parameter={@name}
      class="w-full px-3 py-2 bg-gray-800 border border-gray-600 rounded-lg text-white focus:ring-4 focus:ring-blue-500 focus:border-transparent"
    >
      <%= for option <- @spec.options do %>
        <option value={option} selected={option == @value}>{option}</option>
      <% end %>
    </select>
    """
  end

  # Multi-select checkbox control
  defp multi_select_control(assigns) do
    ~H"""
    <div class="space-y-2 max-h-40 overflow-y-auto">
      <%= for option <- @spec.options do %>
        <label class="flex items-center">
          <input
            type="checkbox"
            value={option}
            checked={option in (@value || [])}
            phx-click="toggle_multi_select"
            phx-value-parameter={@name}
            phx-value-option={option}
            class="w-4 h-4 text-blue-600 bg-gray-800 border-gray-600 rounded focus:ring-blue-500 focus:ring-4"
          />
          <span class="ml-2 text-sm text-gray-300">{option}</span>
        </label>
      <% end %>
    </div>
    """
  end

  # Text input control
  defp text_control(assigns) do
    ~H"""
    <input
      type="text"
      name={@name}
      value={@value}
      maxlength={Map.get(@spec, :max_length, 1000)}
      phx-change="update_parameter"
      phx-value-parameter={@name}
      phx-debounce="300"
      class="w-full px-3 py-2 bg-gray-800 border border-gray-600 rounded-lg text-white placeholder-gray-400 focus:ring-4 focus:ring-blue-500 focus:border-transparent"
      placeholder={Map.get(@spec, :placeholder, "")}
    />
    """
  end
end
