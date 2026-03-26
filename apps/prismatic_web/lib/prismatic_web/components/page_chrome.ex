# TACH:EXEMPT - Pure UI presentation component, tested via dedicated test file
# DOCS:NO_DOC_OK - @doc exists but attrs push it >3 lines from def (Phoenix pattern)
# KNOW:INTERNAL - Internal UI composition component, not a domain concept
defmodule PrismaticWeb.Components.PageChrome do
  @moduledoc """
  Unified page chrome component providing consistent breadcrumb, header,
  tab navigation, and sidebar layout across all LiveView pages.

  Replaces ad-hoc page chrome composition with a single declarative interface.
  Delegates to existing shared components (`breadcrumb/1`, `tab_nav/1`) for rendering.

  ## Variants

  - `:standard` - breadcrumb + header + content (most pages)
  - `:tabbed` - breadcrumb + header + tabs + content
  - `:sidebar` - breadcrumb + header + content + right sidebar
  - `:full` - breadcrumb + header + tabs + content + right sidebar

  The variant is automatically inferred from the provided assigns: if `tabs` are
  given the component includes tab navigation; if the `:sidebar_content` slot is
  populated the sidebar column is rendered.

  ## Header Styles

  - `:card` (default) - rounded card header with `bg-gray-950` background
  - `:translucent` - full-width translucent band with `bg-white/[0.03]`, used
    by domain layouts (DD, Kernel) for a top-bar navigation pattern with
    breadcrumbs + title + custom tab bar inside the band, and constrained
    `max-w-7xl` main content below.

  ## Usage

      # Standard page (breadcrumb + header + content)
      <.page_chrome title="Dashboard" breadcrumbs={@breadcrumbs}>
        Dashboard content...
      </.page_chrome>

      # Tabbed page
      <.page_chrome
        title="OSINT Sources"
        breadcrumbs={@breadcrumbs}
        tabs={@tabs}
        active_tab={@active_tab}
      >
        Tab content...
      </.page_chrome>

      # Page with sidebar
      <.page_chrome title="Glossary" breadcrumbs={@breadcrumbs}>
        <:sidebar_content>
          <.sidebar_card title="Quick Links">
            Sidebar links...
          </.sidebar_card>
        </:sidebar_content>
        Main content...
      </.page_chrome>

      # Full page (tabs + sidebar + actions)
      <.page_chrome
        title="Investigation"
        subtitle="Case #1234"
        breadcrumbs={@breadcrumbs}
        tabs={@tabs}
        active_tab={@active_tab}
      >
        <:actions>
          <button class="btn">Export</button>
        </:actions>
        <:sidebar_content>
          Context panel...
        </:sidebar_content>
        Main content...
      </.page_chrome>

      # Translucent header with custom tab bar (DD/Kernel style)
      <.page_chrome
        title="Due Diligence"
        subtitle="Entity-centric investigations"
        breadcrumbs={@breadcrumbs}
        header_style={:translucent}
      >
        <:tab_bar>
          <.tab_nav_links tabs={@tabs} active_tab={@current_tab} />
        </:tab_bar>
        Main content...
      </.page_chrome>
  """

  use Phoenix.Component

  import PrismaticWeb.Components.Navigation, only: [breadcrumb: 1]
  import PrismaticWeb.Components.Tabs, only: [tab_nav: 1]

  # ---------------------------------------------------------------------------
  # page_chrome/1 - Unified page layout composition
  # ---------------------------------------------------------------------------

  @doc """
  Renders a complete page chrome with optional breadcrumbs, header, tabs,
  sidebar, and main content area.

  ## Attributes

  - `title` (required) -- page title displayed in the header.
  - `subtitle` -- optional descriptive text below the title.
  - `breadcrumbs` -- list of `%{label: String, href: String}` maps. The last
    item is automatically marked as the current page.
  - `tabs` -- list of `%{id: String, label: String}` maps (with optional `:icon`).
  - `active_tab` -- the `id` of the currently selected tab.
  - `tab_event` -- phx-click event name for tab switching (default `"switch_tab"`).
  - `header_style` -- `:card` (default) for rounded card header, `:translucent`
    for full-width translucent band (DD/Kernel pattern).
  - `sidebar_title` -- optional heading rendered above sidebar content.
  - `class` -- additional CSS classes on the outermost wrapper.
  - `flush` -- when `true`, renders content full-width without horizontal padding.

  ## Slots

  - `:actions` -- buttons/links rendered in the header's right-hand side.
  - `:tab_bar` -- custom tab bar rendered inside header band (`:translucent` style).
  - `:sidebar_content` -- blocks rendered in the right sidebar column.
  - `:inner_block` (required) -- main page content.

  ## Examples

      <.page_chrome title="Dashboard" breadcrumbs={[%{label: "Home", href: "/"}]}>
        Content...
      </.page_chrome>
  """
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :breadcrumbs, :list, default: nil
  attr :tabs, :list, default: nil
  attr :active_tab, :string, default: nil
  attr :tab_event, :string, default: "switch_tab"
  attr :header_style, :atom, default: :card, values: [:card, :translucent]
  attr :sidebar_title, :string, default: nil
  attr :class, :string, default: nil
  attr :flush, :boolean, default: false

  slot :actions, doc: "Buttons/links rendered in the header area"
  slot :tab_bar, doc: "Custom tab bar (rendered inside header band for :translucent style)"
  slot :sidebar_content, doc: "Right sidebar content blocks"
  slot :inner_block, required: true, doc: "Main page content"

  @spec page_chrome(map()) :: Phoenix.LiveView.Rendered.t()
  def page_chrome(assigns) do
    breadcrumb_items = prepare_breadcrumb_items(assigns.breadcrumbs)
    has_tabs = is_list(assigns.tabs) and assigns.tabs != []
    has_sidebar = assigns.sidebar_content != []
    has_tab_bar = assigns.tab_bar != []

    assigns =
      assigns
      |> assign(:breadcrumb_items, breadcrumb_items)
      |> assign(:has_tabs, has_tabs)
      |> assign(:has_sidebar, has_sidebar)
      |> assign(:has_tab_bar, has_tab_bar)

    case assigns.header_style do
      :translucent -> page_chrome_translucent(assigns)
      _card -> page_chrome_card(assigns)
    end
  end

  @spec page_chrome_card(map()) :: Phoenix.LiveView.Rendered.t()
  defp page_chrome_card(assigns) do
    ~H"""
    <div class={["min-h-screen", @class]}>
      <%!-- Breadcrumb --%>
      <.breadcrumb
        :if={@breadcrumb_items != nil}
        items={@breadcrumb_items}
        class="mb-4"
      />

      <%!-- Header --%>
      <div class="bg-gray-950 shadow-lg rounded-lg border border-white/5 p-6 mb-6">
        <div class="flex items-start justify-between">
          <div class="flex-1">
            <h1 class="text-2xl font-bold text-white mb-1">{@title}</h1>
            <p :if={@subtitle} class="text-sm text-gray-400 mt-0">{@subtitle}</p>
          </div>
          <div :if={@actions != []} class="flex items-center gap-2">
            {render_slot(@actions)}
          </div>
        </div>
      </div>

      <%!-- Tabs --%>
      <div :if={@has_tabs} class="mb-6">
        <.tab_nav
          tabs={@tabs}
          active_tab={@active_tab || ""}
          event={@tab_event}
        />
      </div>

      <%!-- Content area: with or without sidebar --%>
      <%= if @has_sidebar do %>
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
          <div class={[
            "lg:col-span-3",
            if(@flush, do: "", else: "")
          ]}>
            {render_slot(@inner_block)}
          </div>
          <div class="space-y-4">
            <h3 :if={@sidebar_title} class="text-sm font-semibold text-gray-300 mb-3">
              {@sidebar_title}
            </h3>
            {render_slot(@sidebar_content)}
          </div>
        </div>
      <% else %>
        <div class={if(@flush, do: "", else: "")}>
          {render_slot(@inner_block)}
        </div>
      <% end %>
    </div>
    """
  end

  @spec page_chrome_translucent(map()) :: Phoenix.LiveView.Rendered.t()
  defp page_chrome_translucent(assigns) do
    ~H"""
    <div class={["min-h-screen bg-gray-950", @class]}>
      <%!-- Translucent header band --%>
      <div class="bg-white/[0.03] shadow-sm border-b border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <%!-- Breadcrumb inside the band --%>
          <.breadcrumb
            :if={@breadcrumb_items != nil}
            items={@breadcrumb_items}
            class="py-4"
          />

          <%!-- Header --%>
          <div class="pb-4">
            <div class="flex items-start justify-between">
              <div class="flex-1">
                <h1 class="text-2xl font-bold text-white mb-1">{@title}</h1>
                <p :if={@subtitle} class="text-sm text-gray-400 mt-0">{@subtitle}</p>
              </div>
              <div :if={@actions != []} class="flex items-center gap-2">
                {render_slot(@actions)}
              </div>
            </div>
          </div>

          <%!-- Built-in tabs --%>
          <.tab_nav
            :if={@has_tabs}
            tabs={@tabs}
            active_tab={@active_tab || ""}
            event={@tab_event}
          />

          <%!-- Custom tab bar slot --%>
          {render_slot(@tab_bar)}
        </div>
      </div>

      <%!-- Main content with max-w constraint --%>
      <main class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= if @has_sidebar do %>
          <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
            <div class={[
              "lg:col-span-3",
              if(@flush, do: "", else: "")
            ]}>
              {render_slot(@inner_block)}
            </div>
            <div class="space-y-4">
              <h3 :if={@sidebar_title} class="text-sm font-semibold text-gray-300 mb-3">
                {@sidebar_title}
              </h3>
              {render_slot(@sidebar_content)}
            </div>
          </div>
        <% else %>
          {render_slot(@inner_block)}
        <% end %>
      </main>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # sidebar_card/1 - Reusable sidebar card widget
  # ---------------------------------------------------------------------------

  @doc """
  Renders a styled card for use inside the `:sidebar_content` slot of `page_chrome/1`.

  ## Attributes

  - `title` (required) -- card heading text.
  - `class` -- additional CSS classes.

  ## Examples

      <.sidebar_card title="Quick Links">
        <a href="/docs">Documentation</a>
      </.sidebar_card>
  """
  attr :title, :string, required: true
  attr :class, :string, default: nil

  slot :inner_block, required: true

  @spec sidebar_card(map()) :: Phoenix.LiveView.Rendered.t()
  def sidebar_card(assigns) do
    ~H"""
    <div class={["bg-gray-900/50 border border-white/5 rounded-lg p-4", @class]}>
      <h3 class="text-sm font-semibold text-gray-300 mb-3">{@title}</h3>
      {render_slot(@inner_block)}
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  @spec prepare_breadcrumb_items(list() | nil) :: list() | nil
  defp prepare_breadcrumb_items(nil), do: nil
  defp prepare_breadcrumb_items([]), do: nil

  defp prepare_breadcrumb_items(items) when is_list(items) do
    last_index = length(items) - 1

    items
    |> Enum.with_index()
    |> Enum.map(fn {item, index} ->
      if index == last_index do
        Map.put(item, :current, true)
      else
        Map.put(item, :current, false)
      end
    end)
  end
end
