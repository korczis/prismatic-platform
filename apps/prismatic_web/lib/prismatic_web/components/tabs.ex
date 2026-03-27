# TACH:EXEMPT - UI component, tested via LiveView integration
# DOCS:EXEMPT - @doc present but >5 lines before def due to attr declarations
# KNOW:INTERNAL - Internal UI component, no external knowledge coverage needed
defmodule PrismaticWeb.Components.Tabs do
  @moduledoc """
  Shared Flowbite-compliant tab navigation component.

  Provides a reusable, accessible tab bar with consistent dark-theme
  styling across the platform. Replaces the 14+ hand-rolled
  `role="tablist"` implementations with a single source of truth.

  Two variants are available:

  - `tab_nav/1` -- emits `phx-click="switch_tab"` buttons (in-page tab
    switching without URL changes).
  - `tab_nav_links/1` -- emits `<.link navigate={...}>` anchors (URL-based
    navigation like the Kernel layout).

  ## Usage (button variant)

      <.tab_nav
        tabs={[
          %{id: "overview", label: "Overview"},
          %{id: "details", label: "Details", icon: "hero-information-circle"},
          %{id: "settings", label: "Settings", icon: "hero-cog-6-tooth"}
        ]}
        active_tab={@active_tab}
      />

  Then handle the event in your LiveView:

      def handle_event("switch_tab", %{"tab" => tab}, socket) do
        {:noreply, assign(socket, :active_tab, tab)}
      end

  ## Usage (link variant)

      <.tab_nav_links
        tabs={[
          %{id: "overview", label: "Overview", path: "/kernel/overview"},
          %{id: "agents",   label: "Agents",   path: "/kernel/agents", icon: "hero-users"}
        ]}
        active_tab={@current_tab}
      />
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  # ---------------------------------------------------------------------------
  # Button-based tab navigation (phx-click)
  # ---------------------------------------------------------------------------

  alias Phoenix.LiveView.Rendered

  @doc """
  Renders an accessible, Flowbite dark-theme tab bar using buttons.

  Each tab emits a `"switch_tab"` event with `phx-value-tab` set to
  the tab's `id`. Override the event name via the `event` attribute.

  ## Attributes

  - `tabs` (required) -- list of maps with `:id`, `:label`, and
    optional `:icon` (Heroicon name, e.g. `"hero-chart-bar"`).
  - `active_tab` (required) -- the `id` (string) of the currently
    selected tab.
  - `event` -- the phx-click event name. Defaults to `"switch_tab"`.
  - `label` -- accessible label for the `<nav>`. Defaults to `"Tabs"`.
  - `class` -- additional CSS classes for the outer `<nav>`.

  ## Examples

      <.tab_nav
        tabs={[%{id: "overview", label: "Overview"}]}
        active_tab="overview"
      />
  """
  attr :tabs, :list, required: true
  attr :active_tab, :string, required: true
  attr :event, :string, default: "switch_tab"
  attr :label, :string, default: "Tabs"
  attr :class, :string, default: ""

  @spec tab_nav(map()) :: Rendered.t()
  def tab_nav(assigns) do
    ~H"""
    <div class="border-b border-white/5">
      <nav
        class={[
          "-mb-px flex space-x-4 sm:space-x-8 overflow-x-auto",
          @class
        ]}
        role="tablist"
        aria-label={@label}
      >
        <button
          :for={tab <- @tabs}
          type="button"
          role="tab"
          phx-click={@event}
          phx-value-tab={tab.id}
          aria-selected={to_string(tab.id == @active_tab)}
          aria-controls={"#{tab.id}-panel"}
          class={tab_button_classes(tab.id == @active_tab)}
        >
          <.icon
            :if={Map.has_key?(tab, :icon) and tab.icon != nil}
            name={tab.icon}
            class={tab_icon_classes(tab.id == @active_tab)}
          />
          {tab.label}
        </button>
      </nav>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Link-based tab navigation (navigate)
  # ---------------------------------------------------------------------------

  @doc """
  Renders an accessible, Flowbite dark-theme tab bar using navigation links.

  Each tab is a `<.link navigate={path}>`, which triggers a LiveView
  navigation (no full page reload).  Use this when each tab maps to a
  distinct URL.

  ## Attributes

  - `tabs` (required) -- list of maps with `:id`, `:label`, `:path`,
    and optional `:icon`.
  - `active_tab` (required) -- the `id` (string) of the currently
    selected tab.
  - `label` -- accessible label for the `<nav>`. Defaults to `"Tabs"`.
  - `class` -- additional CSS classes for the outer `<nav>`.

  ## Examples

      <.tab_nav_links
        tabs={[%{id: "overview", label: "Overview", path: "/kernel/overview"}]}
        active_tab="overview"
      />
  """
  attr :tabs, :list, required: true
  attr :active_tab, :string, required: true
  attr :label, :string, default: "Tabs"
  attr :class, :string, default: ""

  @spec tab_nav_links(map()) :: Rendered.t()
  def tab_nav_links(assigns) do
    ~H"""
    <div class="border-b border-white/5">
      <nav
        class={[
          "-mb-px flex space-x-4 sm:space-x-8 overflow-x-auto",
          @class
        ]}
        aria-label={@label}
      >
        <.link
          :for={tab <- @tabs}
          navigate={tab.path}
          role="tab"
          aria-selected={to_string(tab.id == @active_tab)}
          aria-current={if(tab.id == @active_tab, do: "page", else: "false")}
          class={tab_button_classes(tab.id == @active_tab)}
        >
          <.icon
            :if={Map.has_key?(tab, :icon) and tab.icon != nil}
            name={tab.icon}
            class={tab_icon_classes(tab.id == @active_tab)}
          />
          {tab.label}
        </.link>
      </nav>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  @spec tab_button_classes(boolean()) :: list()
  defp tab_button_classes(true) do
    [
      "group inline-flex items-center gap-2 px-1 py-3 border-b-2",
      "text-sm font-medium whitespace-nowrap transition-colors duration-200",
      "border-blue-500 text-blue-400"
    ]
  end

  defp tab_button_classes(false) do
    [
      "group inline-flex items-center gap-2 px-1 py-3 border-b-2",
      "text-sm font-medium whitespace-nowrap transition-colors duration-200",
      "border-transparent text-gray-400",
      "hover:text-gray-300 hover:border-white/10"
    ]
  end

  @spec tab_icon_classes(boolean()) :: String.t()
  defp tab_icon_classes(true) do
    "w-5 h-5 text-blue-400 transition-colors duration-200"
  end

  defp tab_icon_classes(false) do
    "w-5 h-5 text-gray-500 group-hover:text-gray-400 transition-colors duration-200"
  end
end
