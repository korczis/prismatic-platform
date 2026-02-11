defmodule AppIdeWeb.CoreComponents do
  @moduledoc """
  Provides core UI components for the AppIde interface.

  Components follow TailwindCSS-first design with Flowbite patterns.
  All components are responsive and mobile-ready.
  """

  use Phoenix.Component

  alias Phoenix.LiveView.JS

  @doc """
  Renders an IDE panel container with header and content areas.

  ## Attributes

  - `title` - Panel header title
  - `class` - Additional CSS classes

  ## Slots

  - `inner_block` - Panel content
  - `actions` - Optional header action buttons
  """
  attr :title, :string, required: true
  attr :class, :string, default: ""
  slot :inner_block, required: true
  slot :actions

  def panel(assigns) do
    ~H"""
    <div class={"bg-gray-800 border border-gray-700 rounded-lg overflow-hidden #{@class}"}>
      <div class="flex items-center justify-between px-4 py-2 bg-gray-900 border-b border-gray-700">
        <h3 class="text-sm font-medium text-gray-300">{@title}</h3>
        <div class="flex items-center gap-2">
          {render_slot(@actions)}
        </div>
      </div>
      <div class="p-0">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  @doc """
  Renders a file tree node.

  ## Attributes

  - `name` - File or directory name
  - `type` - `:file` or `:directory`
  - `depth` - Nesting depth for indentation
  - `expanded` - Whether directory is expanded
  """
  attr :name, :string, required: true
  attr :type, :atom, default: :file
  attr :depth, :integer, default: 0
  attr :expanded, :boolean, default: false
  attr :selected, :boolean, default: false

  def file_tree_node(assigns) do
    ~H"""
    <div
      class={"flex items-center px-2 py-1 cursor-pointer text-sm hover:bg-gray-700 #{if @selected, do: "bg-gray-700 text-white", else: "text-gray-400"}"}
      style={"padding-left: #{@depth * 16 + 8}px"}
    >
      <span :if={@type == :directory} class="mr-1 text-gray-500">
        {if @expanded, do: "v ", else: "> "}
      </span>
      <span :if={@type == :file} class="mr-1 text-gray-600">
        &nbsp;&nbsp;
      </span>
      <span class={if @type == :directory, do: "text-blue-400", else: "text-gray-300"}>
        {@name}
      </span>
    </div>
    """
  end

  @doc """
  Renders a status badge for job states.

  ## Attributes

  - `status` - One of `:pending`, `:running`, `:completed`, `:failed`, `:cancelled`
  """
  attr :status, :atom, required: true

  def job_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2 py-0.5 rounded text-xs font-medium",
      status_color(@status)
    ]}>
      {@status |> Atom.to_string() |> String.capitalize()}
    </span>
    """
  end

  defp status_color(:pending), do: "bg-yellow-900 text-yellow-300"
  defp status_color(:running), do: "bg-blue-900 text-blue-300"
  defp status_color(:completed), do: "bg-green-900 text-green-300"
  defp status_color(:failed), do: "bg-red-900 text-red-300"
  defp status_color(:cancelled), do: "bg-gray-900 text-gray-400"
  defp status_color(_), do: "bg-gray-900 text-gray-400"

  @doc """
  Renders a terminal-style output area.

  ## Attributes

  - `lines` - List of output lines to display
  - `class` - Additional CSS classes
  """
  attr :lines, :list, default: []
  attr :class, :string, default: ""

  def terminal_output(assigns) do
    ~H"""
    <div class={"bg-gray-950 font-mono text-xs text-gray-300 p-3 overflow-auto #{@class}"}>
      <div :for={line <- @lines} class="whitespace-pre-wrap leading-5">
        {line}
      </div>
      <div :if={@lines == []} class="text-gray-600 italic">
        No output yet.
      </div>
    </div>
    """
  end

  @doc """
  Renders a button with IDE styling.

  ## Attributes

  - `type` - Button type (button, submit)
  - `variant` - Visual variant (:primary, :secondary, :danger)
  - `size` - Size (:sm, :md)
  - `disabled` - Whether the button is disabled
  """
  attr :type, :string, default: "button"
  attr :variant, :atom, default: :secondary
  attr :size, :atom, default: :sm
  attr :disabled, :boolean, default: false
  attr :rest, :global
  slot :inner_block, required: true

  def ide_button(assigns) do
    ~H"""
    <button
      type={@type}
      disabled={@disabled}
      class={[
        "inline-flex items-center justify-center rounded font-medium transition-colors",
        "focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-offset-gray-900",
        "disabled:opacity-50 disabled:cursor-not-allowed",
        button_variant(@variant),
        button_size(@size)
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  defp button_variant(:primary), do: "bg-blue-600 hover:bg-blue-700 text-white focus:ring-blue-500"
  defp button_variant(:secondary), do: "bg-gray-700 hover:bg-gray-600 text-gray-300 focus:ring-gray-500"
  defp button_variant(:danger), do: "bg-red-600 hover:bg-red-700 text-white focus:ring-red-500"

  defp button_size(:sm), do: "px-2 py-1 text-xs"
  defp button_size(:md), do: "px-3 py-1.5 text-sm"

  @doc """
  Renders a flash message container.
  """
  attr :flash, :map, required: true
  attr :kind, :atom, required: true

  def ide_flash(assigns) do
    ~H"""
    <div
      :if={msg = Phoenix.Flash.get(@flash, @kind)}
      class={[
        "fixed top-4 right-4 z-50 rounded-lg px-4 py-3 text-sm shadow-lg",
        flash_color(@kind)
      ]}
      phx-click={JS.push("lv:clear-flash", value: %{key: @kind}) |> JS.hide()}
    >
      {msg}
    </div>
    """
  end

  defp flash_color(:info), do: "bg-blue-900 text-blue-200 border border-blue-700"
  defp flash_color(:error), do: "bg-red-900 text-red-200 border border-red-700"
end
