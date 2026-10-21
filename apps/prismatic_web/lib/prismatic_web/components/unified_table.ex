defmodule PrismaticWeb.Components.UnifiedTable do
  @moduledoc """
  Unified Table Component Library for the Prismatic Platform.

  Provides a consistent, Flowbite-based table UI across ALL pages.
  This is the SINGLE SOURCE OF TRUTH for table-based page layouts.

  ## Features (Flowbite Advanced Table)

  - Search with debounce
  - Multi-filter dropdowns
  - Sortable columns with visual indicators
  - 3 view modes: table, grid, list
  - Per-page selector (10, 20, 50, 100)
  - Pagination with ellipsis
  - Striped rows, hover effects
  - Row selection with checkboxes
  - Export dropdown (CSV/JSON)
  - Stats header with pills
  - Right sidebar layout
  - Empty state with context
  - Responsive + mobile-friendly

  ## Usage

      # In your LiveView:
      import PrismaticWeb.Components.UnifiedTable

      # In render/1:
      <.unified_page_header
        title="Agent Registry"
        subtitle="Comprehensive directory of all agents"
        count={length(@agents)}
        count_label="agents"
        stats={[
          %{label: "Active", value: @active_count, icon: "hero-check-circle"},
          %{label: "Classifications", value: @classification_count, icon: "hero-tag"}
        ]}
      />

      <.unified_toolbar
        search_value={@search}
        search_placeholder="Search agents..."
        search_event="search"
        filters={[
          %{name: "classification", label: "All Classifications", event: "filter_classification", options: @classifications, selected: @selected},
          %{name: "status", label: "All Statuses", event: "filter_status", options: ["ACTIVE", "INACTIVE"], selected: @status}
        ]}
        view_mode={@view_mode}
        view_mode_event="set_view_mode"
        sort_fields={[%{value: "name", label: "Name"}, %{value: "status", label: "Status"}]}
        sort_field={@sort_field}
        sort_direction={@sort_direction}
        sort_field_event="change_sort_field"
        sort_direction_event="toggle_sort_direction"
        per_page={@per_page}
        per_page_event="change_per_page"
      />

  ## Enforcement

  All LiveView pages with tables MUST use these components.
  Validated by `scripts/validate-unified-tables.sh`.
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  # ---------------------------------------------------------------------------
  # Page Header
  # ---------------------------------------------------------------------------

  alias Phoenix.LiveView.Rendered

  @doc """
  Renders a unified page header with title, count badge, description, and stats pills.

  Consistent across all registry/table pages in the platform.
  """
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :count, :integer, default: nil
  attr :count_label, :string, default: "items"
  attr :stats, :list, default: []

  @spec unified_page_header(map()) :: Rendered.t()
  def unified_page_header(assigns) do
    ~H"""
    <div class="mb-8">
      <div class="flex items-center gap-3 mb-2">
        <h1 class="text-3xl font-bold text-white">{@title}</h1>
        <%= if @count do %>
          <span class="px-2.5 py-0.5 text-sm font-medium bg-indigo-500/20 text-indigo-300 rounded-full">
            {@count} {@count_label}
          </span>
        <% end %>
      </div>
      <%= if @subtitle do %>
        <p class="text-gray-400 max-w-2xl">{@subtitle}</p>
      <% end %>
      <%= if @stats != [] do %>
        <div class="mt-4 flex flex-wrap gap-3">
          <%= for stat <- @stats do %>
            <div class="px-3 py-1.5 bg-white/5 rounded-lg border border-white/10 flex items-center gap-2">
              <%= if Map.has_key?(stat, :icon) do %>
                <.icon name={stat.icon} class="w-4 h-4 text-gray-500" />
              <% end %>
              <span class="text-sm text-gray-400">{stat.label}</span>
              <span class="text-sm font-semibold text-white">{stat.value}</span>
            </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Toolbar
  # ---------------------------------------------------------------------------

  @doc """
  Renders a unified toolbar with search, filters, view modes, sort controls, and per-page selector.

  This is the standard toolbar used by ALL table pages.
  """
  attr :search_value, :string, default: ""
  attr :search_placeholder, :string, default: "Search..."
  attr :search_event, :string, default: "search"
  attr :filters, :list, default: []
  attr :view_mode, :string, default: "table"
  attr :view_mode_event, :string, default: "set_view_mode"
  attr :view_modes, :list, default: ["table", "grid", "list"]
  attr :sort_fields, :list, default: []
  attr :sort_field, :any, default: nil
  attr :sort_direction, :any, default: :asc
  attr :sort_field_event, :string, default: "change_sort_field"
  attr :sort_direction_event, :string, default: "toggle_sort_direction"
  attr :per_page, :integer, default: 20
  attr :per_page_event, :string, default: "change_per_page"
  attr :show_export, :boolean, default: false
  attr :export_event, :string, default: "export"
  attr :clear_event, :string, default: "clear_filters"
  attr :has_active_filters, :boolean, default: false
  attr :total_count, :integer, default: 0
  attr :page, :integer, default: 1

  @spec unified_toolbar(map()) :: Rendered.t()
  def unified_toolbar(assigns) do
    ~H"""
    <div class="mb-6 space-y-4">
      <%!-- Row 1: Search + Filters --%>
      <div class="flex flex-col lg:flex-row gap-3">
        <%!-- Search --%>
        <div class="flex-1 min-w-0">
          <div class="relative">
            <div class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none">
              <.icon name="hero-magnifying-glass" class="w-4 h-4 text-gray-500" />
            </div>
            <input
              type="text"
              name="search"
              value={@search_value}
              phx-keyup={@search_event}
              phx-debounce="300"
              placeholder={@search_placeholder}
              class="block w-full p-2.5 pl-10 text-sm text-white bg-white/5 border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500 placeholder-gray-500"
            />
          </div>
        </div>

        <%!-- Filter Dropdowns --%>
        <%= for filter <- @filters do %>
          <div class="w-full lg:w-44">
            <select
              name={filter.name}
              phx-change={filter.event}
              class="block w-full p-2.5 text-sm text-white bg-white/5 border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500"
            >
              <option value="" selected={filter.selected == "" || filter.selected == nil || filter.selected == "all"}>
                {filter.label}
              </option>
              <%= for opt <- filter.options do %>
                <option value={opt} selected={to_string(filter.selected) == to_string(opt)}>
                  {humanize(opt)}
                </option>
              <% end %>
            </select>
          </div>
        <% end %>
      </div>

      <%!-- Row 2: View Modes + Sort + Per Page + Export --%>
      <div class="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3">
        <div class="flex items-center gap-3 flex-wrap">
          <%!-- View Mode Toggle --%>
          <%= if length(@view_modes) > 1 do %>
            <div class="flex rounded-lg border border-white/10 overflow-hidden">
              <%= for mode <- @view_modes do %>
                <button
                  phx-click={@view_mode_event}
                  phx-value-mode={mode}
                  class={[
                    "px-3 py-2 text-sm flex items-center gap-1.5 transition-colors",
                    if(mode != List.first(@view_modes), do: "border-l border-white/10", else: ""),
                    if(@view_mode == mode,
                      do: "bg-indigo-500/20 text-indigo-300",
                      else: "bg-white/5 text-gray-400 hover:text-white"
                    )
                  ]}
                >
                  <.icon name={view_mode_icon(mode)} class="w-4 h-4" />
                  <span class="hidden sm:inline">{String.capitalize(mode)}</span>
                </button>
              <% end %>
            </div>
          <% end %>

          <%!-- Sort Controls --%>
          <%= if @sort_fields != [] do %>
            <div class="flex rounded-lg border border-white/10 overflow-hidden">
              <select
                name="sort_field"
                phx-change={@sort_field_event}
                class="px-3 py-2 text-sm text-white bg-white/5 border-0 focus:ring-indigo-500 focus:ring-0"
              >
                <%= for field <- @sort_fields do %>
                  <option value={field.value} selected={to_string(@sort_field) == to_string(field.value)}>
                    {field.label}
                  </option>
                <% end %>
              </select>
              <button
                phx-click={@sort_direction_event}
                class="px-2 py-2 text-gray-400 hover:text-white bg-white/5 border-l border-white/10 transition-colors"
                title={if @sort_direction in [:asc, "asc"], do: "Ascending", else: "Descending"}
              >
                <%= if @sort_direction in [:asc, "asc"] do %>
                  <.icon name="hero-bars-arrow-up" class="w-4 h-4" />
                <% else %>
                  <.icon name="hero-bars-arrow-down" class="w-4 h-4" />
                <% end %>
              </button>
            </div>
          <% end %>

          <%!-- Per Page Selector --%>
          <div class="flex rounded-lg border border-white/10 overflow-hidden">
            <select
              name="per_page"
              phx-change={@per_page_event}
              class="px-3 py-2 text-sm text-white bg-white/5 border-0 focus:ring-indigo-500 focus:ring-0"
            >
              <option value="10" selected={@per_page == 10}>10 / page</option>
              <option value="20" selected={@per_page == 20}>20 / page</option>
              <option value="50" selected={@per_page == 50}>50 / page</option>
              <option value="100" selected={@per_page == 100}>100 / page</option>
            </select>
          </div>

          <%!-- Export --%>
          <%= if @show_export do %>
            <button
              phx-click={@export_event}
              class="px-3 py-2 text-sm text-gray-400 hover:text-white bg-white/5 border border-white/10 rounded-lg transition-colors flex items-center gap-1.5"
            >
              <.icon name="hero-arrow-down-tray" class="w-4 h-4" />
              <span class="hidden sm:inline">Export</span>
            </button>
          <% end %>
        </div>

        <%!-- Results Info + Clear --%>
        <div class="flex items-center gap-4">
          <p class="text-sm text-gray-500">
            <%= if @total_count > 0 do %>
              {(@page - 1) * @per_page + 1}-{min(@page * @per_page, @total_count)} of {@total_count}
            <% else %>
              No results
            <% end %>
          </p>
          <%= if @has_active_filters do %>
            <button
              phx-click={@clear_event}
              class="text-sm text-indigo-400 hover:text-indigo-300 flex items-center gap-1 transition-colors"
            >
              <.icon name="hero-x-mark" class="w-3.5 h-3.5" /> Clear
            </button>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Table Wrapper (standard table styling)
  # ---------------------------------------------------------------------------

  @doc """
  Renders a standard Flowbite-styled table wrapper with sortable headers.

  Pass column definitions and use the inner_block slot for table body rows.
  """
  attr :id, :string, default: "unified-table"
  attr :columns, :list, required: true
  attr :sort_field, :any, default: nil
  attr :sort_direction, :any, default: :asc
  attr :sort_event, :string, default: "sort"
  attr :selectable, :boolean, default: false
  attr :striped, :boolean, default: true

  slot :inner_block, required: true

  @spec unified_table_wrapper(map()) :: Rendered.t()
  def unified_table_wrapper(assigns) do
    ~H"""
    <div class="overflow-x-auto rounded-lg border border-white/5">
      <table class="w-full text-sm text-left">
        <thead class="text-xs text-gray-400 uppercase bg-white/5 border-b border-white/5">
          <tr>
            <%= if @selectable do %>
              <th scope="col" class="p-4 w-4">
                <input
                  type="checkbox"
                  class="w-4 h-4 text-indigo-600 bg-white/5 border-white/10 rounded focus:ring-indigo-500 ring-offset-gray-950 focus:ring-4"
                />
              </th>
            <% end %>
            <%= for col <- @columns do %>
              <th scope="col" class={["px-4 py-3", Map.get(col, :class, "")]}>
                <%= if Map.get(col, :sortable, false) do %>
                  <button
                    phx-click={@sort_event}
                    phx-value-field={col.field}
                    class="flex items-center gap-1 hover:text-white transition-colors"
                  >
                    {col.label}
                    <.sort_indicator
                      field={col.field}
                      sort_field={@sort_field}
                      sort_direction={@sort_direction}
                    />
                  </button>
                <% else %>
                  {col.label}
                <% end %>
              </th>
            <% end %>
          </tr>
        </thead>
        <tbody>
          {render_slot(@inner_block)}
        </tbody>
      </table>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Pagination
  # ---------------------------------------------------------------------------

  @doc """
  Renders unified pagination controls.
  """
  attr :page, :integer, required: true
  attr :total_pages, :integer, required: true
  attr :page_event, :string, default: "change_page"

  @spec unified_pagination(map()) :: Rendered.t()
  def unified_pagination(assigns) do
    pages = build_page_list(assigns.page, assigns.total_pages)
    assigns = Map.put(assigns, :pages, pages)

    ~H"""
    <%= if @total_pages > 1 do %>
      <nav class="mt-6 flex items-center justify-center gap-1">
        <button
          phx-click={@page_event}
          phx-value-page={@page - 1}
          disabled={@page <= 1}
          class={[
            "px-3 py-2 text-sm rounded-lg transition-colors",
            if(@page <= 1,
              do: "text-gray-700 cursor-not-allowed",
              else: "text-gray-400 hover:text-white hover:bg-white/5"
            )
          ]}
        >
          Previous
        </button>
        <%= for page_item <- @pages do %>
          <%= case page_item do %>
            <% :ellipsis -> %>
              <span class="px-2 py-2 text-gray-600 text-sm">...</span>
            <% num -> %>
              <button
                phx-click={@page_event}
                phx-value-page={num}
                class={[
                  "px-3 py-2 text-sm rounded-lg transition-colors",
                  if(num == @page,
                    do: "bg-indigo-500/20 text-indigo-300 font-medium",
                    else: "text-gray-400 hover:text-white hover:bg-white/5"
                  )
                ]}
              >
                {num}
              </button>
          <% end %>
        <% end %>
        <button
          phx-click={@page_event}
          phx-value-page={@page + 1}
          disabled={@page >= @total_pages}
          class={[
            "px-3 py-2 text-sm rounded-lg transition-colors",
            if(@page >= @total_pages,
              do: "text-gray-700 cursor-not-allowed",
              else: "text-gray-400 hover:text-white hover:bg-white/5"
            )
          ]}
        >
          Next
        </button>
      </nav>
    <% end %>
    """
  end

  # ---------------------------------------------------------------------------
  # Empty State
  # ---------------------------------------------------------------------------

  @doc """
  Renders a unified empty state.
  """
  attr :icon, :string, default: "hero-magnifying-glass"
  attr :title, :string, default: "No results found"
  attr :description, :string, default: "Try adjusting your search or filters."
  attr :show_clear, :boolean, default: false
  attr :clear_event, :string, default: "clear_filters"

  @spec unified_empty_state(map()) :: Rendered.t()
  def unified_empty_state(assigns) do
    ~H"""
    <div class="text-center py-16">
      <div class="mx-auto w-16 h-16 rounded-full bg-white/5 flex items-center justify-center mb-4">
        <.icon name={@icon} class="w-8 h-8 text-gray-600" />
      </div>
      <h3 class="text-lg font-medium text-gray-300 mb-2">{@title}</h3>
      <p class="text-sm text-gray-500 max-w-md mx-auto mb-4">{@description}</p>
      <%= if @show_clear do %>
        <button
          phx-click={@clear_event}
          class="inline-flex items-center px-4 py-2 text-sm font-medium text-indigo-400 hover:text-indigo-300 bg-indigo-500/10 rounded-lg transition-colors"
        >
          <.icon name="hero-x-mark" class="w-4 h-4 mr-1.5" /> Clear all filters
        </button>
      <% end %>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Sidebar Layout
  # ---------------------------------------------------------------------------

  @doc """
  Renders a grid layout with main content (3/4) and right sidebar (1/4).
  """
  slot :main, required: true
  slot :sidebar

  @spec unified_sidebar_layout(map()) :: Rendered.t()
  def unified_sidebar_layout(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
      <div class="lg:col-span-3">
        {render_slot(@main)}
      </div>
      <%= if @sidebar != [] do %>
        <%!--
          Alpine x-data MUST be on the wrapper div, not the button — Alpine's
          reactive scope is the element + descendants, so a sibling
          `<div x-show="sidebarOpen ...">` cannot see state declared on a peer
          `<button x-data="...">`. Co-locating breaks the toggle AND throws
          "sidebarOpen is not defined" on every page using this layout, which
          aborts Alpine init and (transitively) any LiveSocket interaction
          inside the sidebar slot.
        --%>
        <div class="space-y-4" x-data="{ sidebarOpen: false }">
          <button
            @click="sidebarOpen = !sidebarOpen"
            class="lg:hidden w-full flex items-center justify-between px-4 py-3 min-h-[44px] bg-gray-800 hover:bg-gray-700 rounded-lg border border-gray-600 transition-colors"
            type="button"
            x-bind:aria-expanded="sidebarOpen"
            aria-controls="unified-sidebar-content"
          >
            <span class="text-white font-medium">Filters & Navigation</span>
            <svg
              class="w-5 h-5 text-gray-400 transition-transform"
              x-bind:class="{ 'transform rotate-180': sidebarOpen }"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
              aria-hidden="true"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7"></path>
            </svg>
          </button>
          <div
            id="unified-sidebar-content"
            x-show="sidebarOpen || window.innerWidth >= 1024"
            x-transition:enter="transition ease-out duration-200"
            x-transition:enter-start="opacity-0 transform -translate-y-2"
            x-transition:enter-end="opacity-100 transform translate-y-0"
            x-transition:leave="transition ease-in duration-150"
            x-transition:leave-start="opacity-100 transform translate-y-0"
            x-transition:leave-end="opacity-0 transform -translate-y-2"
            class="space-y-4"
            x-cloak
          >
            {render_slot(@sidebar)}
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Sidebar Card
  # ---------------------------------------------------------------------------

  @doc """
  Renders a sidebar card widget.
  """
  attr :title, :string, required: true
  attr :icon, :string, default: nil

  slot :inner_block, required: true

  @spec sidebar_card(map()) :: Rendered.t()
  def sidebar_card(assigns) do
    ~H"""
    <div class="bg-white/5 rounded-lg p-4 border border-white/5">
      <div class="flex items-center gap-2 mb-3">
        <%= if @icon do %>
          <.icon name={@icon} class="w-4 h-4 text-gray-500" />
        <% end %>
        <h3 class="text-sm font-semibold text-white">{@title}</h3>
      </div>
      {render_slot(@inner_block)}
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Sidebar Link
  # ---------------------------------------------------------------------------

  @doc """
  Renders a sidebar navigation link.
  """
  attr :navigate, :string, required: true
  attr :icon, :string, default: nil
  attr :label, :string, required: true

  @spec sidebar_link(map()) :: Rendered.t()
  def sidebar_link(assigns) do
    ~H"""
    <.link
      navigate={@navigate}
      class="flex items-center gap-2 px-2 py-1.5 text-sm text-gray-400 hover:text-indigo-300 hover:bg-white/5 rounded transition-colors"
    >
      <%= if @icon do %>
        <.icon name={@icon} class="w-4 h-4" />
      <% end %>
      {@label}
    </.link>
    """
  end

  # ---------------------------------------------------------------------------
  # Sort Indicator (for table headers)
  # ---------------------------------------------------------------------------

  @doc """
  Renders a sort direction indicator for table column headers.
  """
  attr :field, :any, required: true
  attr :sort_field, :any, required: true
  attr :sort_direction, :any, required: true

  @spec sort_indicator(map()) :: Rendered.t()
  def sort_indicator(assigns) do
    ~H"""
    <%= if to_string(@field) == to_string(@sort_field) do %>
      <%= if @sort_direction in [:asc, "asc"] do %>
        <.icon name="hero-chevron-up" class="w-3 h-3 text-indigo-400" />
      <% else %>
        <.icon name="hero-chevron-down" class="w-3 h-3 text-indigo-400" />
      <% end %>
    <% else %>
      <.icon name="hero-chevron-up-down" class="w-3 h-3 text-gray-600" />
    <% end %>
    """
  end

  # ---------------------------------------------------------------------------
  # Status Badge
  # ---------------------------------------------------------------------------

  @doc """
  Renders a consistent status badge.
  """
  attr :status, :string, required: true
  attr :class, :string, default: ""

  @spec status_badge(map()) :: Rendered.t()
  def status_badge(assigns) do
    ~H"""
    <span class={[
      "px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap",
      status_color(@status),
      @class
    ]}>
      {humanize(@status)}
    </span>
    """
  end

  # ---------------------------------------------------------------------------
  # Tag Pills
  # ---------------------------------------------------------------------------

  @doc """
  Renders a set of tag pills with overflow indicator.
  """
  attr :tags, :list, default: []
  attr :max, :integer, default: 3

  @spec tag_pills(map()) :: Rendered.t()
  def tag_pills(assigns) do
    visible = Enum.take(assigns.tags, assigns.max)
    remaining = length(assigns.tags) - assigns.max
    assigns = assigns |> Map.put(:visible, visible) |> Map.put(:remaining, remaining)

    ~H"""
    <div class="flex flex-wrap gap-1">
      <%= for tag <- @visible do %>
        <span class="px-1.5 py-0.5 text-xs bg-gray-500/10 text-gray-500 rounded">
          {tag}
        </span>
      <% end %>
      <%= if @remaining > 0 do %>
        <span class="px-1.5 py-0.5 text-xs text-gray-600">+{@remaining}</span>
      <% end %>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Active Filter Chips
  # ---------------------------------------------------------------------------

  @doc """
  Renders active filter chips showing currently applied filters with remove buttons.
  Provides visual feedback for active filters (Flowbite badge pattern).
  """
  attr :filters, :list, default: []
  attr :clear_event, :string, default: "clear_filters"
  attr :remove_filter_event, :string, default: "remove_filter"

  @spec active_filter_chips(map()) :: Rendered.t()
  def active_filter_chips(assigns) do
    active = Enum.filter(assigns.filters, fn f -> f.value != nil and f.value != "" and f.value != "all" end)
    assigns = Map.put(assigns, :active_filters, active)

    ~H"""
    <%= if @active_filters != [] do %>
      <div class="flex flex-wrap items-center gap-2 mb-4">
        <span class="text-xs text-gray-500 uppercase tracking-wider font-medium">Active filters:</span>
        <%= for filter <- @active_filters do %>
          <span class="inline-flex items-center gap-1 px-2.5 py-1 text-xs font-medium bg-indigo-500/15 text-indigo-300 rounded-full border border-indigo-500/20">
            <span class="text-gray-500">{filter.label}:</span>
            {humanize(filter.value)}
            <button
              phx-click={@remove_filter_event}
              phx-value-filter={filter.name}
              class="ml-0.5 hover:text-white transition-colors"
              title={"Remove #{filter.label} filter"}
            >
              <.icon name="hero-x-mark" class="w-3 h-3" />
            </button>
          </span>
        <% end %>
        <button
          phx-click={@clear_event}
          class="text-xs text-gray-500 hover:text-indigo-300 transition-colors underline decoration-dotted"
        >
          Clear all
        </button>
      </div>
    <% end %>
    """
  end

  # ---------------------------------------------------------------------------
  # Page Wrapper (full page with bg-gray-950)
  # ---------------------------------------------------------------------------

  @doc """
  Renders the standard page wrapper with dark background and padding.
  All unified table pages MUST use this wrapper.
  """
  slot :inner_block, required: true

  @spec unified_page_wrapper(map()) :: Rendered.t()
  def unified_page_wrapper(assigns) do
    ~H"""
    <div class="p-3 sm:p-4 lg:p-6 bg-gray-950 min-h-screen">
      {render_slot(@inner_block)}
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Results Info Bar
  # ---------------------------------------------------------------------------

  @doc """
  Renders a results information bar showing current range and clear filters button.
  """
  attr :page, :integer, required: true
  attr :per_page, :integer, required: true
  attr :total_count, :integer, required: true
  attr :has_active_filters, :boolean, default: false
  attr :clear_event, :string, default: "clear_filters"

  @spec results_info_bar(map()) :: Rendered.t()
  def results_info_bar(assigns) do
    ~H"""
    <div class="mb-4 flex items-center justify-between">
      <p class="text-sm text-gray-500">
        <%= if @total_count > 0 do %>
          Showing {(@page - 1) * @per_page + 1}-{min(@page * @per_page, @total_count)} of {@total_count} results
        <% else %>
          No results
        <% end %>
      </p>
      <%= if @has_active_filters do %>
        <button
          phx-click={@clear_event}
          class="text-sm text-indigo-400 hover:text-indigo-300 flex items-center gap-1 transition-colors"
        >
          <.icon name="hero-x-mark" class="w-3.5 h-3.5" /> Clear filters
        </button>
      <% end %>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Keyboard Shortcuts Hint
  # ---------------------------------------------------------------------------

  @doc """
  Renders a keyboard shortcuts hint bar for power users.
  """
  attr :shortcuts, :list, default: []

  @spec keyboard_hints(map()) :: Rendered.t()
  def keyboard_hints(assigns) do
    ~H"""
    <%= if @shortcuts != [] do %>
      <div class="mt-4 flex items-center gap-4 text-xs text-gray-600">
        <span class="uppercase tracking-wider font-medium">Keyboard:</span>
        <%= for shortcut <- @shortcuts do %>
          <span class="flex items-center gap-1">
            <kbd class="px-1.5 py-0.5 bg-white/5 border border-white/10 rounded text-gray-400 font-mono text-[10px]">
              {shortcut.key}
            </kbd>
            <span>{shortcut.label}</span>
          </span>
        <% end %>
      </div>
    <% end %>
    """
  end

  # ---------------------------------------------------------------------------
  # Per Page Selector (standalone)
  # ---------------------------------------------------------------------------

  @doc """
  Renders a standalone per-page selector.
  """
  attr :per_page, :integer, required: true
  attr :per_page_event, :string, default: "change_per_page"
  attr :options, :list, default: [10, 20, 50, 100]

  @spec per_page_selector(map()) :: Rendered.t()
  def per_page_selector(assigns) do
    ~H"""
    <div class="flex items-center gap-2">
      <label class="text-xs text-gray-500">Show</label>
      <select
        name="per_page"
        phx-change={@per_page_event}
        class="px-2 py-1.5 text-xs text-white bg-white/5 border border-white/10 rounded-lg focus:ring-indigo-500 focus:ring-0"
      >
        <%= for opt <- @options do %>
          <option value={opt} selected={@per_page == opt}>{opt}</option>
        <% end %>
      </select>
      <label class="text-xs text-gray-500">per page</label>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private Helpers
  # ---------------------------------------------------------------------------

  @spec build_page_list(pos_integer(), pos_integer()) :: [pos_integer() | :ellipsis]
  defp build_page_list(_current, total) when total <= 7 do
    Enum.to_list(1..total)
  end

  defp build_page_list(current, total) do
    cond do
      current <= 3 -> Enum.to_list(1..4) ++ [:ellipsis, total]
      current >= total - 2 -> [1, :ellipsis] ++ Enum.to_list((total - 3)..total)
      true -> [1, :ellipsis, current - 1, current, current + 1, :ellipsis, total]
    end
  end

  @spec view_mode_icon(String.t()) :: String.t()
  defp view_mode_icon("table"), do: "hero-table-cells"
  defp view_mode_icon("grid"), do: "hero-squares-2x2"
  defp view_mode_icon("list"), do: "hero-bars-3"
  defp view_mode_icon("timeline"), do: "hero-clock"
  defp view_mode_icon(_), do: "hero-squares-2x2"

  @spec status_color(String.t()) :: String.t()
  defp status_color(status) do
    case String.downcase(to_string(status)) do
      s when s in ~w(active online healthy running completed success) -> "bg-green-500/20 text-green-300"
      s when s in ~w(pending pending_creation queued waiting) -> "bg-yellow-500/20 text-yellow-300"
      s when s in ~w(inactive offline stopped disabled) -> "bg-gray-500/20 text-gray-300"
      s when s in ~w(error failed critical danger) -> "bg-red-500/20 text-red-300"
      s when s in ~w(warning degraded) -> "bg-orange-500/20 text-orange-300"
      s when s in ~w(info processing in_progress) -> "bg-blue-500/20 text-blue-300"
      _ -> "bg-indigo-500/20 text-indigo-300"
    end
  end

  @spec humanize(term()) :: String.t()
  def humanize(nil), do: "Unknown"
  def humanize(value) when is_atom(value), do: humanize(Atom.to_string(value))

  def humanize(value) when is_binary(value) do
    value
    |> String.replace(~r/[_-]/, " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  def humanize(value), do: to_string(value)

  # ---------------------------------------------------------------------------
  # Unified SEO Helper
  # ---------------------------------------------------------------------------

  @doc """
  Builds SEO assigns for `root.html.heex` social-meta block.

  Returns a keyword list usable with `Phoenix.Component.assign/2` so a
  LiveView's `mount/3` can register `page_title`, `social_meta`, and
  `current_url` in one call. Mirrors the promo's
  `sites/promo/templates/base.html` OG/Twitter meta fallback chain.

  Emits BOTH the `social_meta` map (read by `root.html.heex`) AND the
  individual `:og_*` / `:meta_description` assigns (read by
  `landing.html.heex`) so a single call works regardless of which root
  layout the live_session uses. Unused assigns are harmless — Phoenix
  ignores them — and the dual emission removes per-route layout-API
  bookkeeping.

  ## Required keys

  - `:page_title` — used as `<title>` and OG title
  - `:description` — used as `<meta name=description>` + OG description

  ## Optional keys

  - `:image` — OG/Twitter image. Both layouts emit it as-is, so pass an absolute URL
    (`PrismaticWeb.Endpoint.url() <> path`); an explicit value is not rewritten.
    Default: the absolute URL of `/images/og/prismatic-early-access.png`, the only
    image tracked under `assets/static/images/og/` (copying it into the served
    `priv/static` in a release build is tracked in #2147)
  - `:type` — OG type (`"website"` default, `"article"` for content pages)
  - `:current_url` — canonical URL (sets `<link rel=canonical>` + `og:url`)
  - `:twitter_card` — `"summary_large_image"` default
  - `:twitter_site` — `"@PrismaticPlatform"` default

  ## Example

      socket
      |> assign(UnifiedTable.unified_seo(
        page_title: "Breach Intelligence",
        description: "Data breach monitoring across 12 sources.",
        image: PrismaticWeb.Endpoint.url() <> "/images/og/prismatic-early-access.png",
        type: "website",
        current_url: url(~p"/hub/osint/breach")
      ))
  """
  @spec unified_seo(keyword()) :: keyword()
  def unified_seo(opts) when is_list(opts) do
    page_title = Keyword.fetch!(opts, :page_title)
    description = Keyword.fetch!(opts, :description)
    image = Keyword.get_lazy(opts, :image, &default_og_image/0)
    type = Keyword.get(opts, :type, "website")
    current_url = Keyword.get(opts, :current_url)
    twitter_card = Keyword.get(opts, :twitter_card, "summary_large_image")
    twitter_site = Keyword.get(opts, :twitter_site, "@PrismaticPlatform")

    social_meta = %{
      title: page_title,
      description: description,
      image: image,
      type: type,
      twitter_card: twitter_card,
      twitter_site: twitter_site
    }

    [
      page_title: page_title,
      social_meta: social_meta,
      current_url: current_url,
      meta_description: description,
      og_title: page_title,
      og_description: description,
      og_url: current_url,
      og_image: image
    ]
  end

  # og:image must be an absolute URL (Open Graph protocol), and both the root and
  # landing layouts emit the assign verbatim, so the default carries the endpoint URL.
  @spec default_og_image() :: String.t()
  defp default_og_image do
    PrismaticWeb.Endpoint.url() <> "/images/og/prismatic-early-access.png"
  end
end
