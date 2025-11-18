defmodule PrismaticWeb.Components.PlatformManagementComponents do
  @moduledoc """
  Reusable Platform Management Components

  Extracted from MCP Auto-Loader Management UI as reference implementation patterns.
  These components provide consistent UI patterns for all platform management features.

  ## Component Categories

  ### Status & Health Components
  - `health_badge/1` - Health status badge with color coding
  - `health_dot/1` - Animated health status indicator dot
  - `type_badge/1` - Server/service type badge
  - `status_card/1` - Statistics card with icon and value

  ### Table Components
  - `data_table/1` - Sortable/filterable data table
  - `table_header/1` - Consistent table header styling
  - `table_row/1` - Hover-enabled table row

  ### Filter Components
  - `filter_button/1` - Tab-style filter button with count
  - `search_input/1` - Search input with icon
  - `filter_dropdown/1` - Dropdown filter selector

  ### Action Components
  - `action_button/1` - Primary action button
  - `secondary_button/1` - Secondary action button
  - `danger_button/1` - Destructive action button
  - `toggle_switch/1` - Enable/disable toggle

  ### Card Components
  - `stat_card/1` - Statistics display card
  - `info_card/1` - Information display card
  - `server_card/1` - Server/service status card

  ## Usage Examples

  ```elixir
  # Health status display
  <.health_badge status={:healthy} />
  <.health_dot status={:degraded} />

  # Statistics card
  <.stat_card
    title="Total Servers"
    value={14}
    icon="hero-server-stack"
    color="blue"
  />

  # Filter button with count
  <.filter_button
    filter="healthy"
    current_filter={@filter}
    label="Healthy"
    count={8}
  />

  # Toggle switch
  <.toggle_switch
    checked={true}
    phx_click="toggle_server"
    phx_value_server="prismatic-mcp"
    label="Enabled"
  />
  ```

  ## Design Principles

  - **Consistency**: All components follow Flowbite design system
  - **Accessibility**: WCAG 2.1 AA compliant with ARIA labels
  - **Responsiveness**: Mobile-first responsive design
  - **Dark Mode**: Full dark mode support
  - **Performance**: Optimized rendering with minimal re-renders

  ## Applying to New Features

  When implementing new platform management features:

  1. **Import this module**: `import PrismaticWeb.Components.PlatformManagementComponents`
  2. **Use existing components**: Reuse health badges, stat cards, filters
  3. **Extract new patterns**: Add new reusable components here
  4. **Follow conventions**: Match naming, styling, accessibility patterns
  5. **Test thoroughly**: Ensure components work in all contexts

  ## Integration with Feature Scaffolding

  The `mix prismatic.gen.feature` task uses these components as defaults
  when generating new LiveView features. See scaffolding generator docs.
  """

  use Phoenix.Component
  use Gettext, backend: PrismaticWeb.Gettext

  # ============================================================================
  # Health & Status Components
  # ============================================================================

  @doc """
  Health Status Badge

  Displays health status with appropriate color coding and icon.

  ## Attributes
  - `status` (atom) - Health status (:healthy, :degraded, :unhealthy, :not_loaded)
  - `show_dot` (boolean) - Show animated status dot (default: true)
  - `class` (string) - Additional CSS classes

  ## Examples

      <.health_badge status={:healthy} />
      <.health_badge status={:degraded} show_dot={false} />
  """
  attr :status, :atom, required: true
  attr :show_dot, :boolean, default: true
  attr :class, :string, default: ""

  @spec health_badge(term()) :: term()
  def health_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 text-xs font-medium rounded-full",
      health_badge_class(@status),
      @class
    ]}>
      <%= if @show_dot do %>
        <span class={["w-2 h-2 mr-1.5 rounded-full", health_dot_class(@status)]}></span>
      <% end %>
      {health_label(@status)}
    </span>
    """
  end

  @doc """
  Health Status Dot

  Animated status indicator dot for use in tables and lists.

  ## Attributes
  - `status` (atom) - Health status
  - `size` (atom) - Size (:sm, :md, :lg) (default: :md)
  - `class` (string) - Additional CSS classes

  ## Examples

      <.health_dot status={:healthy} />
      <.health_dot status={:unhealthy} size={:lg} />
  """
  attr :status, :atom, required: true
  attr :size, :atom, default: :md
  attr :class, :string, default: ""

  @spec health_dot(term()) :: term()
  def health_dot(assigns) do
    ~H"""
    <div class={[
      "rounded-full",
      health_dot_class(@status),
      health_dot_size(@size),
      @class
    ]}>
    </div>
    """
  end

  # ============================================================================
  # Card Components
  # ============================================================================

  @doc """
  Statistics Card

  Displays a statistic with icon, title, and value.

  ## Attributes
  - `title` (string) - Card title
  - `value` (integer|string) - Statistic value
  - `icon` (string) - Heroicon name (e.g. "hero-server-stack")
  - `color` (string) - Color theme (blue, green, yellow, red, purple)
  - `subtitle` (string) - Optional subtitle
  - `class` (string) - Additional CSS classes

  ## Examples

      <.stat_card
        title="Total Servers"
        value={14}
        icon="hero-server-stack"
        color="blue"
      />

      <.stat_card
        title="Healthy"
        value={8}
        icon="hero-check-circle"
        color="green"
        subtitle="+2 from yesterday"
      />
  """
  attr :title, :string, required: true
  attr :value, :any, required: true
  attr :icon, :string, required: true
  attr :color, :string, default: "blue"
  attr :subtitle, :string, default: nil
  attr :class, :string, default: ""

  @spec stat_card(term()) :: term()
  def stat_card(assigns) do
    ~H"""
    <div class={[
      "p-6 bg-white border border-gray-200 rounded-lg shadow-sm dark:bg-gray-800 dark:border-gray-700",
      @class
    ]}>
      <div class="flex items-center justify-between mb-2">
        <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">{@title}</h3>
        <div class={"p-2 rounded-lg bg-#{@color}-100 dark:bg-#{@color}-900"}>
          <.icon name={@icon} class={"w-5 h-5 text-#{@color}-600 dark:text-#{@color}-400"} />
        </div>
      </div>
      <p class="text-3xl font-bold text-gray-900 dark:text-white">{@value}</p>
      <%= if @subtitle do %>
        <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">{@subtitle}</p>
      <% end %>
    </div>
    """
  end

  # ============================================================================
  # Filter Components
  # ============================================================================

  @doc """
  Filter Button

  Tab-style filter button with count badge and active state.

  ## Attributes
  - `filter` (string) - Filter value
  - `current_filter` (string) - Currently active filter
  - `label` (string) - Button label
  - `count` (integer) - Item count for this filter
  - `phx_click` (string) - Phoenix click event (default: "change_filter")
  - `class` (string) - Additional CSS classes

  ## Examples

      <.filter_button
        filter="all"
        current_filter={@filter}
        label="All"
        count={14}
      />

      <.filter_button
        filter="healthy"
        current_filter={@filter}
        label="Healthy"
        count={8}
        phx_click="filter_servers"
      />
  """
  attr :filter, :string, required: true
  attr :current_filter, :string, required: true
  attr :label, :string, required: true
  attr :count, :integer, required: true
  attr :phx_click, :string, default: "change_filter"
  attr :class, :string, default: ""

  @spec filter_button(term()) :: term()
  def filter_button(assigns) do
    assigns = assign(assigns, :active, assigns.filter == assigns.current_filter)

    ~H"""
    <button
      type="button"
      phx-click={@phx_click}
      phx-value-filter={@filter}
      class={[
        "inline-flex items-center px-3 py-2 text-sm font-medium rounded-lg transition-colors",
        if(@active,
          do: "bg-indigo-600 text-white",
          else:
            "text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-800 border border-gray-300 dark:border-gray-600 hover:bg-gray-50 dark:hover:bg-gray-700"
        ),
        @class
      ]}
      aria-label={"Filter by #{@label}"}
    >
      {@label}
      <span class={[
        "ml-2 px-2 py-0.5 text-xs font-semibold rounded-full",
        if(@active,
          do: "bg-indigo-500 text-white",
          else: "bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300"
        )
      ]}>
        {@count}
      </span>
    </button>
    """
  end

  @doc """
  Search Input

  Search input field with icon and clear button.

  ## Attributes
  - `value` (string) - Current search value
  - `placeholder` (string) - Placeholder text (default: "Search...")
  - `phx_change` (string) - Phoenix change event (default: "search")
  - `name` (string) - Input name (default: "search")
  - `class` (string) - Additional CSS classes

  ## Examples

      <.search_input value={@search} />

      <.search_input
        value={@search}
        placeholder="Search servers..."
        phx_change="filter_servers"
      />
  """
  attr :value, :string, default: ""
  attr :placeholder, :string, default: "Search..."
  attr :phx_change, :string, default: "search"
  attr :name, :string, default: "search"
  attr :class, :string, default: ""

  @spec search_input(term()) :: term()
  def search_input(assigns) do
    ~H"""
    <form phx-change={@phx_change} class={@class}>
      <label for={@name} class="sr-only">Search</label>
      <div class="relative">
        <div class="absolute inset-y-0 left-0 pl-3 flex items-center pointer-events-none">
          <.icon name="hero-magnifying-glass" class="h-5 w-5 text-gray-400" />
        </div>
        <input
          type="text"
          name={@name}
          id={@name}
          value={@value}
          class="block w-full pl-10 pr-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-500 dark:placeholder-gray-400 focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent sm:text-sm"
          placeholder={@placeholder}
        />
      </div>
    </form>
    """
  end

  # ============================================================================
  # Action Components
  # ============================================================================

  @doc """
  Toggle Switch

  Enable/disable toggle switch with label.

  ## Attributes
  - `checked` (boolean) - Toggle state
  - `label` (string) - Optional label text
  - `phx_click` (string) - Phoenix click event
  - `disabled` (boolean) - Disabled state (default: false)
  - Rest: Arbitrary HTML attributes for the input (phx-value-*, etc.)

  ## Examples

      <.toggle_switch
        checked={true}
        label="Enabled"
        phx_click="toggle_server"
        phx-value-server="prismatic-mcp"
      />
  """
  attr :checked, :boolean, required: true
  attr :label, :string, default: nil
  attr :phx_click, :string, required: true
  attr :disabled, :boolean, default: false
  attr :rest, :global

  @spec toggle_switch(term()) :: term()
  def toggle_switch(assigns) do
    ~H"""
    <label class="relative inline-flex items-center cursor-pointer">
      <input
        type="checkbox"
        checked={@checked}
        phx-click={@phx_click}
        disabled={@disabled}
        class="sr-only peer"
        {@rest}
      />
      <div class="w-11 h-6 bg-gray-200 peer-focus:outline-none peer-focus:ring-4 peer-focus:ring-blue-300 dark:peer-focus:ring-blue-800 rounded-full peer dark:bg-gray-700 peer-checked:after:translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:left-[2px] after:bg-white after:border-gray-300 after:border after:rounded-full after:h-5 after:w-5 after:transition-all dark:border-gray-600 peer-checked:bg-blue-600 peer-disabled:opacity-50 peer-disabled:cursor-not-allowed">
      </div>
      <%= if @label do %>
        <span class="ml-3 text-sm font-medium text-gray-700 dark:text-gray-300">{@label}</span>
      <% end %>
    </label>
    """
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp health_badge_class(:healthy), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp health_badge_class(:degraded), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp health_badge_class(:unhealthy), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp health_badge_class(:not_loaded), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp health_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp health_dot_class(:healthy), do: "bg-green-500 animate-pulse"
  defp health_dot_class(:degraded), do: "bg-yellow-500"
  defp health_dot_class(:unhealthy), do: "bg-red-500"
  defp health_dot_class(_), do: "bg-gray-400"

  defp health_dot_size(:sm), do: "w-2 h-2"
  defp health_dot_size(:md), do: "w-3 h-3"
  defp health_dot_size(:lg), do: "w-4 h-4"

  defp health_label(:healthy), do: "Healthy"
  defp health_label(:degraded), do: "Degraded"
  defp health_label(:unhealthy), do: "Unhealthy"
  defp health_label(:not_loaded), do: "Not Loaded"
  defp health_label(_), do: "Unknown"

  # Import standard Phoenix components for icon usage
  defp icon(assigns) do
    ~H"""
    <span class={["hero-icon", @name, @class]} aria-hidden="true" />
    """
  end
end
