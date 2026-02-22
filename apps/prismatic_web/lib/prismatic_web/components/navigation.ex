defmodule PrismaticWeb.Components.Navigation do
  @moduledoc """
  Navigation components for the Prismatic Web interface.

  Provides a minimal top navbar (brand + user controls) and breadcrumb helpers.
  Detailed navigation is handled by the sidebar in `app.html.heex`.
  """

  use Phoenix.Component
  use Gettext, backend: PrismaticWeb.Gettext

  use Phoenix.VerifiedRoutes,
    endpoint: PrismaticWeb.Endpoint,
    router: PrismaticWeb.Router,
    statics: PrismaticWeb.static_paths()

  import Phoenix.HTML, only: [raw: 1]
  import PrismaticWeb.CoreComponents, only: [icon: 1]

  alias Prismatic.MCP.Blackboard
  alias PrismaticWeb.RoutingContext


  # ---------------------------------------------------------------------------
  # Main Navbar
  # ---------------------------------------------------------------------------

  @doc """
  Renders the main application navigation header.

  A minimal sticky top bar with brand logo, optional MCP status,
  and user profile controls. Detailed navigation lives in the sidebar.

  ## Examples

      <.main_navbar current_page={@current_page} />
  """
  attr :current_page, :atom, default: nil
  attr :class, :string, default: ""
  attr :current_user, :map, default: nil

  @topbar_link_base "flex items-center gap-1.5 px-2.5 py-2 text-sm font-medium rounded-md transition-colors"
  @topbar_link_active "text-white bg-indigo-600/20 ring-1 ring-indigo-500/30"
  @topbar_link_inactive "text-gray-400 hover:text-white hover:bg-white/5"

  @spec main_navbar(term()) :: term()
  def main_navbar(assigns) do
    ~H"""
    <header class={[
      "bg-gray-950/80 backdrop-blur-xl border-b border-white/5 sticky top-0 z-50",
      @class
    ]}>
      <nav
        class="flex h-16 w-full items-center justify-between px-4 lg:px-8"
        aria-label="Global"
      >
        <%!-- Left: Brand + Hamburger + Nav Links --%>
        <div class="flex items-center space-x-4">
          <%!-- Hamburger for sidebar toggle (visible on small screens) --%>
          <button
            data-drawer-target="sidebar-navigation"
            data-drawer-toggle="sidebar-navigation"
            aria-controls="sidebar-navigation"
            type="button"
            class="inline-flex items-center p-2 text-gray-400 rounded-lg sm:hidden hover:bg-white/5 focus:outline-none focus:ring-2 focus:ring-white/10"
          >
            <span class="sr-only">Open sidebar</span>
            <svg class="w-5 h-5" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
              <path
                clip-rule="evenodd"
                fill-rule="evenodd"
                d="M2 4.75A.75.75 0 012.75 4h14.5a.75.75 0 010 1.5H2.75A.75.75 0 012 4.75zm0 10.5a.75.75 0 01.75-.75h7.5a.75.75 0 010 1.5h-7.5a.75.75 0 01-.75-.75zM2 10a.75.75 0 01.75-.75h14.5a.75.75 0 010 1.5H2.75A.75.75 0 012 10z"
              />
            </svg>
          </button>

          <%!-- Brand --%>
          <.link navigate="/" class="flex items-center space-x-3 group">
            <div class="h-9 w-9 bg-gradient-to-br from-indigo-600 via-purple-600 to-blue-600 rounded-lg flex items-center justify-center shadow-lg group-hover:shadow-indigo-500/25 transition-shadow">
              <svg
                class="h-5 w-5 text-white"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="2"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M12 3l-1.5 4.5L7 9l3.5 2L12 21l1.5-10L17 9l-3.5-1.5L12 3z"
                />
              </svg>
            </div>
            <div class="hidden sm:block">
              <span class="text-lg font-bold text-white leading-none tracking-tight">
                Prismatic
              </span>
              <span class="block text-xs text-gray-500">
                Intelligence Platform
              </span>
            </div>
          </.link>

          <%!-- Primary Navigation Links - Desktop (lg+) --%>
          <div class="hidden lg:flex items-center space-x-0.5">
            <.link
              navigate="/dd"
              class={topbar_link_classes(assigns, "/dd", [:dd, :due_diligence])}
            >
              <.icon name="hero-document-magnifying-glass" class="w-4 h-4 text-indigo-400" />
              <span>DD</span>
            </.link>
            <.link
              navigate="/osint"
              class={topbar_link_classes(assigns, "/osint", [:osint])}
            >
              <.icon name="hero-eye" class="w-4 h-4 text-blue-400" />
              <span>OSINT</span>
            </.link>
            <.link
              navigate="/perimeter"
              class={topbar_link_classes(assigns, "/perimeter", [:perimeter, :perimeter_assets, :perimeter_compliance, :perimeter_easm])}
            >
              <.icon name="hero-shield-check" class="w-4 h-4 text-emerald-400" />
              <span>Perimeter</span>
            </.link>
            <.link
              navigate="/labs"
              class={topbar_link_classes(assigns, "/labs", [:labs])}
            >
              <.icon name="hero-beaker" class="w-4 h-4 text-purple-400" />
              <span>Labs</span>
            </.link>
            <.link
              navigate="/mcp"
              class={topbar_link_classes(assigns, "/mcp", [:mcp])}
            >
              <.icon name="hero-cpu-chip" class="w-4 h-4 text-cyan-400" />
              <span>MCP</span>
            </.link>
            <.link
              navigate="/ops/center"
              class={topbar_link_classes(assigns, "/ops/center", [:ops, :ops_center])}
            >
              <.icon name="hero-cog-6-tooth" class="w-4 h-4 text-amber-400" />
              <span>Ops</span>
            </.link>
            <.link
              navigate="/health-dashboard"
              class={topbar_link_classes(assigns, "/health-dashboard", [:health_dashboard])}
            >
              <.icon name="hero-heart" class="w-4 h-4 text-rose-400" />
              <span>Health</span>
            </.link>
            <.link
              navigate="/dashboard"
              class={topbar_link_classes(assigns, "/dashboard", [:dashboard])}
            >
              <.icon name="hero-squares-2x2" class="w-4 h-4 text-sky-400" />
              <span>Apps</span>
            </.link>
          </div>
          <%!-- Condensed nav for medium screens (md to lg) --%>
          <div class="hidden md:flex lg:hidden items-center space-x-0.5">
            <.link
              navigate="/dd"
              class={topbar_link_classes(assigns, "/dd", [:dd, :due_diligence])}
            >
              <.icon name="hero-document-magnifying-glass" class="w-4 h-4 text-indigo-400" />
              <span>DD</span>
            </.link>
            <.link
              navigate="/osint"
              class={topbar_link_classes(assigns, "/osint", [:osint])}
            >
              <.icon name="hero-eye" class="w-4 h-4 text-blue-400" />
              <span>OSINT</span>
            </.link>
            <.link
              navigate="/perimeter"
              class={topbar_link_classes(assigns, "/perimeter", [:perimeter, :perimeter_assets, :perimeter_compliance, :perimeter_easm])}
            >
              <.icon name="hero-shield-check" class="w-4 h-4 text-emerald-400" />
              <span>Perimeter</span>
            </.link>
            <.link
              navigate="/labs"
              class={topbar_link_classes(assigns, "/labs", [:labs])}
            >
              <.icon name="hero-beaker" class="w-4 h-4 text-purple-400" />
              <span>Labs</span>
            </.link>
            <.link
              navigate="/dashboard"
              class={topbar_link_classes(assigns, "/dashboard", [:dashboard])}
            >
              <.icon name="hero-squares-2x2" class="w-4 h-4 text-sky-400" />
              <span>Apps</span>
            </.link>
          </div>
          <%!-- Mobile nav - colored icon-only essential links --%>
          <div class="flex md:hidden items-center space-x-0.5">
            <.link
              navigate="/dd"
              class={topbar_link_classes(assigns, "/dd", [:dd, :due_diligence])}
            >
              <.icon name="hero-document-magnifying-glass" class="w-4 h-4 text-indigo-400" />
              <span class="sr-only">DD</span>
            </.link>
            <.link
              navigate="/osint"
              class={topbar_link_classes(assigns, "/osint", [:osint])}
            >
              <.icon name="hero-eye" class="w-4 h-4 text-blue-400" />
              <span class="sr-only">OSINT</span>
            </.link>
            <.link
              navigate="/labs"
              class={topbar_link_classes(assigns, "/labs", [:labs])}
            >
              <.icon name="hero-beaker" class="w-4 h-4 text-purple-400" />
              <span class="sr-only">Labs</span>
            </.link>
            <.link
              navigate="/dashboard"
              class={topbar_link_classes(assigns, "/dashboard", [:dashboard])}
            >
              <.icon name="hero-squares-2x2" class="w-4 h-4 text-sky-400" />
              <span class="sr-only">Apps</span>
            </.link>
          </div>
        </div>

        <%!-- Right side controls --%>
        <div class="flex items-center gap-x-3">
          <%!-- MCP Status --%>
          <.mcp_status_indicator />

          <%!-- GitHub + Version --%>
          <div class="flex items-center gap-x-2">
            <a
              href="https://github.com/korczis/prismatic-platform"
              target="_blank"
              rel="noopener noreferrer"
              class="inline-flex items-center gap-1.5 p-2 text-gray-400 hover:text-white rounded-lg hover:bg-white/5 transition-colors"
              title="View on GitHub"
            >
              <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20" aria-hidden="true">
                <path
                  fill-rule="evenodd"
                  d="M10 0C4.477 0 0 4.484 0 10.017c0 4.425 2.865 8.18 6.839 9.504.5.092.682-.217.682-.483 0-.237-.008-.868-.013-1.703-2.782.605-3.369-1.343-3.369-1.343-.454-1.158-1.11-1.466-1.11-1.466-.908-.62.069-.608.069-.608 1.003.07 1.531 1.032 1.531 1.032.892 1.53 2.341 1.088 2.91.832.092-.647.35-1.088.636-1.338-2.22-.253-4.555-1.113-4.555-4.951 0-1.093.39-1.988 1.029-2.688-.103-.253-.446-1.272.098-2.65 0 0 .84-.27 2.75 1.026A9.564 9.564 0 0110 4.844c.85.004 1.705.115 2.504.337 1.909-1.296 2.747-1.027 2.747-1.027.546 1.379.203 2.398.1 2.651.64.7 1.028 1.595 1.028 2.688 0 3.848-2.339 4.695-4.566 4.942.359.31.678.921.678 1.856 0 1.338-.012 2.419-.012 2.747 0 .268.18.58.688.482A10.019 10.019 0 0020 10.017C20 4.484 15.522 0 10 0z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="hidden sm:inline text-sm">GitHub</span>
            </a>
            <span class="hidden md:inline-flex items-center px-2.5 py-1 text-xs font-semibold text-emerald-400 bg-emerald-900/20 rounded-full border border-emerald-500/20">
              v8.0.0
            </span>
          </div>

          <%!-- User / Sign In --%>
          <%= if @current_user do %>
            <div class="flex items-center gap-x-2">
              <div class="h-8 w-8 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-full flex items-center justify-center ring-2 ring-gray-950">
                <span class="text-sm font-bold text-white">
                  {get_user_initials(@current_user)}
                </span>
              </div>
              <.link
                href="/logout"
                method="delete"
                class="text-sm text-gray-400 hover:text-white transition-colors"
              >
                Sign out
              </.link>
            </div>
          <% else %>
            <.link
              navigate="/login"
              class="inline-flex items-center px-3 py-1.5 text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 rounded-lg transition-colors"
            >
              Sign In
            </.link>
          <% end %>
        </div>
      </nav>
    </header>
    """
  end

  # ---------------------------------------------------------------------------
  # MCP Status Indicator
  # ---------------------------------------------------------------------------

  @doc """
  Renders MCP coordination status as a compact indicator.

  Shows active instances, agents, and alerts as colored badges.
  Links to the MCP dashboard.
  """
  @spec mcp_status_indicator(term()) :: term()
  def mcp_status_indicator(assigns) do
    assigns =
      assigns
      |> assign(:instance_count, count_mcp_instances())
      |> assign(:agent_count, count_active_agents())
      |> assign(:alert_count, count_mcp_alerts())

    ~H"""
    <.link
      navigate="/mcp"
      class="relative p-2 text-gray-400 hover:text-white rounded-lg hover:bg-white/5 transition-colors"
      title="MCP Dashboard"
    >
      <span class="sr-only">MCP Status</span>
      <svg class="w-5 h-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
        <path
          stroke-linecap="round"
          stroke-linejoin="round"
          stroke-width="2"
          d="M8 9l3 3-3 3m5 0h3M5 20h14a2 2 0 002-2V6a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z"
        />
      </svg>
      <%= if @instance_count > 0 || @agent_count > 0 || @alert_count > 0 do %>
        <span class="absolute -top-0.5 -right-0.5 w-2.5 h-2.5 bg-green-500 rounded-full border border-gray-950"></span>
      <% end %>
    </.link>
    """
  end

  defp count_mcp_instances do
    case :ets.whereis(:mcp_instances) do
      :undefined -> 0
      _ref -> :ets.info(:mcp_instances, :size) || 0
    end
  rescue
    _ -> 0
  end

  defp count_active_agents do
    case Blackboard.frame_stats("agents") do
      {:ok, stats} -> Map.get(stats, :total, 0)
      _ -> 0
    end
  rescue
    _ -> 0
  end

  defp count_mcp_alerts do
    case Blackboard.query("coordination", filter: %{"type" => "alert"}, limit: 100) do
      {:ok, entries} -> length(entries)
      _ -> 0
    end
  rescue
    _ -> 0
  end

  # ---------------------------------------------------------------------------
  # URL Helpers
  # ---------------------------------------------------------------------------

  @api_swagger_url Application.compile_env(:prismatic_web, :api_swagger_url, nil)

  @spec get_api_swagger_url() :: String.t()
  defp get_api_swagger_url do
    @api_swagger_url ||
      (fn ->
         base_url = PrismaticWeb.Endpoint.url()

         api_url =
           cond do
             String.contains?(base_url, ":4000") ->
               String.replace(base_url, ":4000", ":4004")

             String.ends_with?(base_url, ".com") or String.ends_with?(base_url, ".dev") ->
               "#{base_url}:4004"

             true ->
               "#{base_url}:4004"
           end

         "#{api_url}/api/v1/swagger"
       end).()
  end

  # ---------------------------------------------------------------------------
  # Breadcrumbs
  # ---------------------------------------------------------------------------

  @doc """
  Legacy auto_breadcrumb component (DEPRECATED).

  Use the unified `breadcrumb` component instead.
  """
  attr :current_page, :atom, required: true
  attr :current_path, :string, required: true
  attr :page_title, :string, required: true

  @spec auto_breadcrumb(term()) :: term()
  def auto_breadcrumb(assigns) do
    ~H"""
    <!-- DEPRECATED: Use <.breadcrumb current_page={@current_page} page_title={@page_title} /> instead -->
    <.breadcrumb current_page={@current_page} page_title={@page_title} current_path={@current_path} />
    """
  end

  @doc """
  UNIFIED breadcrumb navigation component - Flowbite LLM+MCP compliant.

  Supports both atom-based auto-generation and custom items with optional JSON-LD schema.
  Compatible with platform (dark) and promo (light) themes.

  ## Examples

      <!-- Auto-generation from page atom -->
      <.breadcrumb current_page={:dashboard} page_title="Dashboard" />

      <!-- Custom items with manual configuration -->
      <.breadcrumb items={[
        %{label: "OSINT", href: "/osint"},
        %{label: "EU Providers", href: "/osint/eu/providers", current: true}
      ]} />

      <!-- With JSON-LD schema for SEO -->
      <.breadcrumb
        items={@breadcrumb_items}
        schema={true}
        base_url="https://example.com"
      />
  """
  attr :current_page, :atom, doc: "Page atom for auto-generation (alternative to items)"
  attr :page_title, :string, doc: "Page title for auto-generation (required with current_page)"
  attr :current_path, :string, doc: "Current path for active state detection"
  attr :items, :list, doc: "Custom breadcrumb items (alternative to auto-generation)"
  attr :theme, :atom, default: :dark, values: [:light, :dark], doc: "Theme variant"
  attr :schema, :boolean, default: false, doc: "Generate JSON-LD schema"
  attr :base_url, :string, doc: "Base URL for schema generation (required with schema: true)"
  attr :class, :string, default: "", doc: "Additional CSS classes"
  attr :home_label, :string, default: "Home", doc: "Label for home link"
  attr :home_href, :string, default: "/", doc: "URL for home link"

  def breadcrumb(assigns) do
    # Determine breadcrumb items
    items =
      cond do
        Map.has_key?(assigns, :items) -> assigns.items
        Map.has_key?(assigns, :current_page) -> generate_auto_breadcrumb_items(assigns.current_page, assigns.page_title)
        true -> []
      end

    # Generate schema if requested
    schema_json =
      if assigns.schema && Map.has_key?(assigns, :base_url) do
        generate_breadcrumb_schema(items, assigns.base_url, assigns.home_label, assigns.home_href)
      end

    assigns =
      assigns
      |> assign(:computed_items, items)
      |> assign(:schema_json, schema_json)
      |> assign(:nav_classes, breadcrumb_nav_classes(assigns.theme, assigns.class))
      |> assign(:home_classes, breadcrumb_home_classes(assigns.theme))
      |> assign(:link_classes, breadcrumb_link_classes(assigns.theme))
      |> assign(:current_classes, breadcrumb_current_classes(assigns.theme))

    ~H"""
    <nav class={@nav_classes} aria-label="Breadcrumb">
      <ol class="inline-flex items-center space-x-1 md:space-x-3" itemscope itemtype="https://schema.org/BreadcrumbList">
        <!-- Home breadcrumb -->
        <li class="inline-flex items-center" itemprop="itemListElement" itemscope itemtype="https://schema.org/ListItem">
          <.link navigate={@home_href} class={@home_classes} itemprop="item">
            <svg class="w-3 h-3 mr-2.5" fill="currentColor" viewBox="0 0 20 20" xmlns="http://www.w3.org/2000/svg">
              <path d="m19.707 9.293-2-2-7-7a1 1 0 0 0-1.414 0l-7 7-2 2a1 1 0 0 0 1.414 1.414L2 10.414V18a2 2 0 0 0 2 2h3a1 1 0 0 0 1-1v-4a1 1 0 0 1 1-1h2a1 1 0 0 1 1 1v4a1 1 0 0 0 1 1h3a2 2 0 0 0 2-2v-7.586l.293.293a1 1 0 0 0 1.414-1.414Z" />
            </svg>
            <span itemprop="name">{@home_label}</span>
          </.link>
          <meta itemprop="position" content="1" />
        </li>
        
    <!-- Dynamic breadcrumb items -->
        <%= for {item, index} <- Enum.with_index(@computed_items, 2) do %>
          <li
            class={if Map.get(item, :current, false), do: "inline-flex items-center", else: ""}
            itemprop="itemListElement"
            itemscope
            itemtype="https://schema.org/ListItem"
            aria-current={if Map.get(item, :current, false), do: "page", else: nil}
          >
            <div class="flex items-center">
              <!-- Separator -->
              <svg class="w-3 h-3 text-gray-400 mx-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
              </svg>
              
    <!-- Item content -->
              <%= if Map.get(item, :current, false) do %>
                <span class={@current_classes} itemprop="name">
                  {item.label}
                </span>
              <% else %>
                <.link navigate={item.href} class={@link_classes} itemprop="item">
                  <span itemprop="name">{item.label}</span>
                </.link>
              <% end %>
            </div>
            <meta itemprop="position" content={index} />
          </li>
        <% end %>
      </ol>
    </nav>

    <!-- JSON-LD Schema (if enabled) -->
    <%= if @schema_json do %>
      <script type="application/ld+json">
        <%= raw @schema_json %>
      </script>
    <% end %>
    """
  end

  # Auto-generate breadcrumb items from page atom
  defp generate_auto_breadcrumb_items(current_page, page_title) do
    case current_page do
      :dashboard ->
        []

      :osint ->
        []

      :osint_sources ->
        [%{label: "OSINT", href: "/osint"}]

      :osint_eu_providers ->
        [
          %{label: "OSINT", href: "/osint"},
          %{label: "EU Providers", href: "/osint/eu/providers", current: true}
        ]

      :perimeter ->
        []

      :perimeter_assets ->
        [%{label: "Perimeter", href: "/perimeter"}]

      :perimeter_compliance ->
        [%{label: "Perimeter", href: "/perimeter"}]

      :perimeter_easm ->
        [%{label: "Perimeter", href: "/perimeter"}]

      :labs ->
        []

      :health_dashboard ->
        []

      :dd_dashboard ->
        []

      _ ->
        if page_title, do: [%{label: page_title, current: true}], else: []
    end
  end

  # Generate JSON-LD schema for breadcrumbs
  defp generate_breadcrumb_schema(items, base_url, home_label, home_href) do
    home_item = %{
      "@type" => "ListItem",
      "position" => 1,
      "name" => home_label,
      "item" => "#{base_url}#{home_href}"
    }

    breadcrumb_items =
      [home_item] ++
        (items
         |> Enum.with_index(2)
         |> Enum.map(fn {item, position} ->
           %{
             "@type" => "ListItem",
             "position" => position,
             "name" => item.label,
             "item" => "#{base_url}#{item.href || ""}"
           }
         end))

    schema = %{
      "@context" => "https://schema.org",
      "@type" => "BreadcrumbList",
      "itemListElement" => breadcrumb_items
    }

    Jason.encode!(schema, pretty: true)
  end

  # Theme-aware styling classes
  defp breadcrumb_nav_classes(:light, additional_classes), do: "flex mb-6 #{additional_classes}"
  defp breadcrumb_nav_classes(:dark, additional_classes), do: "flex mb-4 #{additional_classes}"

  defp breadcrumb_home_classes(:light),
    do:
      "inline-flex items-center text-sm font-medium text-gray-700 hover:text-gray-300 dark:text-gray-400 dark:hover:text-white"

  defp breadcrumb_home_classes(:dark), do: "inline-flex items-center text-sm font-medium text-gray-400 hover:text-white"

  defp breadcrumb_link_classes(:light),
    do: "ml-1 text-sm font-medium text-gray-700 hover:text-gray-300 md:ml-2 dark:text-gray-400 dark:hover:text-white"

  defp breadcrumb_link_classes(:dark), do: "ml-1 text-sm font-medium text-gray-400 hover:text-white md:ml-2"

  defp breadcrumb_current_classes(:light), do: "ml-1 text-sm font-medium text-gray-500 md:ml-2 dark:text-gray-400"
  defp breadcrumb_current_classes(:dark), do: "ml-1 text-sm font-medium text-gray-500 md:ml-2"

  @doc """
  Legacy nav_breadcrumb component (DEPRECATED).

  Use the unified `breadcrumb` component instead.
  """
  attr :items, :list, required: true

  @spec nav_breadcrumb(term()) :: term()
  def nav_breadcrumb(assigns) do
    ~H"""
    <!-- DEPRECATED: Use <.breadcrumb items={@items} /> instead -->
    <.breadcrumb items={@items} />
    """
  end

  # ---------------------------------------------------------------------------
  # UNIFIED SIDEBAR/DRAWER SYSTEM
  # ---------------------------------------------------------------------------

  @doc """
  Renders a Flowbite-compliant fixed sidebar for main navigation.

  Uses the standard Flowbite fixed sidebar pattern with proper data-drawer
  attributes for mobile toggle behavior. The sidebar is fixed on the left side
  with automatic mobile responsiveness.

  ## Options

    * `:id` - The sidebar ID (default: "main-sidebar")
    * `:width` - Width classes (default: "w-64")
    * `:top_offset` - Top positioning (default: "top-16" for navbar)
    * `:theme` - Color theme (default: :dark)
    * `:drawer_target` - Target for mobile hamburger (default: matches id)

  ## Examples

      <.fixed_sidebar id="main-nav" drawer_target="main-nav">
        <ul class="space-y-2 font-medium">
          <li><a href="/dashboard">Dashboard</a></li>
        </ul>
      </.fixed_sidebar>

      <!-- With custom theme -->
      <.fixed_sidebar theme={:light}>
        <nav>Navigation content</nav>
      </.fixed_sidebar>

  ## Mobile Behavior

  - Hidden on mobile (`-translate-x-full`)
  - Visible on desktop (`sm:translate-x-0`)
  - Toggle via data-drawer-target on hamburger button
  - Overlay backdrop on mobile when open

  """
  attr :id, :string, default: "main-sidebar"
  attr :width, :string, default: "w-64"
  attr :top_offset, :string, default: "top-16"
  attr :theme, :atom, default: :dark, values: [:dark, :light]
  attr :drawer_target, :string, default: nil
  attr :aria_label, :string, default: "Navigation sidebar"
  attr :class, :string, default: ""

  slot :inner_block, required: true

  def fixed_sidebar(assigns) do
    assigns = assign_new(assigns, :drawer_target, fn -> assigns.id end)

    ~H"""
    <aside
      id={@id}
      class={[
        "fixed z-40 h-[calc(100vh-#{String.replace(@top_offset, "top-", "")})] transition-transform -translate-x-full sm:translate-x-0",
        @top_offset,
        "left-0",
        @width,
        sidebar_theme_classes(@theme),
        @class
      ]}
      aria-label={@aria_label}
    >
      <div class="h-full px-3 py-4 overflow-y-auto">
        {@inner_block}
      </div>
    </aside>
    """
  end

  @doc """
  Renders a Flowbite-compliant drawer/off-canvas component.

  Ideal for secondary navigation, filters, or dialog-like content that slides
  in from the side. Includes backdrop overlay and proper ARIA attributes.

  ## Options

    * `:id` - The drawer ID (required)
    * `:position` - Side to slide from (default: :left, values: :left, :right, :top, :bottom)
    * `:size` - Drawer size (default: :medium)
    * `:backdrop` - Show backdrop overlay (default: true)
    * `:closable` - Show close button (default: true)
    * `:theme` - Color theme (default: :dark)

  ## Examples

      <.drawer id="filters-drawer" position={:right}>
        <:header>
          <h2>Filter Options</h2>
        </:header>
        <form>Filter form here</form>
      </.drawer>

      <!-- Left-side navigation drawer -->
      <.drawer id="mobile-nav" position={:left} size={:large}>
        <nav>Mobile navigation</nav>
      </.drawer>

  ## JavaScript Integration

  Requires Flowbite JavaScript for proper drawer functionality:
  - `data-drawer-target="drawer-id"`
  - `data-drawer-show="drawer-id"`
  - `data-drawer-hide="drawer-id"`

  """
  attr :id, :string, required: true
  attr :position, :atom, default: :left, values: [:left, :right, :top, :bottom]
  attr :size, :atom, default: :medium, values: [:small, :medium, :large, :extra_large]
  attr :backdrop, :boolean, default: true
  attr :closable, :boolean, default: true
  attr :theme, :atom, default: :dark, values: [:dark, :light]
  attr :class, :string, default: ""

  slot :header, doc: "Optional header content with title and close button area"
  slot :inner_block, required: true

  def drawer(assigns) do
    ~H"""
    <div
      id={@id}
      class={[
        "fixed z-40 p-4 overflow-y-auto transition-transform",
        drawer_position_classes(@position),
        drawer_size_classes(@size),
        drawer_theme_classes(@theme),
        drawer_transform_classes(@position),
        @class
      ]}
      tabindex="-1"
      aria-labelledby={"#{@id}-label"}
    >
      <%= if @header != [] do %>
        <div class="flex items-center justify-between mb-4">
          <div id={"#{@id}-label"} class="text-lg font-semibold">
            {render_slot(@header)}
          </div>
          <%= if @closable do %>
            <button
              type="button"
              data-drawer-hide={@id}
              aria-controls={@id}
              class={[
                "text-gray-400 bg-transparent hover:text-gray-900 hover:text-gray-300 rounded-lg text-sm w-8 h-8 flex items-center justify-center",
                "hover:bg-gray-200 hover:bg-gray-600"
              ]}
            >
              <svg class="w-3 h-3" aria-hidden="true" fill="none" viewBox="0 0 14 14">
                <path
                  stroke="currentColor"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="m1 1 6 6m0 0 6 6M7 7l6-6M7 7l-6 6"
                />
              </svg>
              <span class="sr-only">Close menu</span>
            </button>
          <% end %>
        </div>
      <% end %>

      <div class="overflow-y-auto">
        {@inner_block}
      </div>
    </div>

    <%= if @backdrop do %>
      <div
        id={"#{@id}-backdrop"}
        class="fixed inset-0 z-30 bg-gray-900/50 opacity-0 hidden"
        data-drawer-backdrop={@id}
      >
      </div>
    <% end %>
    """
  end

  @doc """
  Renders drawer/sidebar control buttons with proper Flowbite data attributes.

  Creates buttons that can show, hide, or toggle drawers and sidebars.
  Includes proper ARIA attributes and supports different button styles.

  ## Options

    * `:target_id` - ID of the drawer/sidebar to control (required)
    * `:action` - Action type (default: :toggle, values: :show, :hide, :toggle)
    * `:variant` - Button style variant (default: :ghost)
    * `:size` - Button size (default: :medium)
    * `:icon_only` - Show only icon, no text (default: false)

  ## Examples

      <!-- Hamburger menu button -->
      <.drawer_button target_id="main-sidebar" action={:toggle} icon_only={true}>
        <.icon name="hero-bars-3" class="w-5 h-5" />
      </.drawer_button>

      <!-- Close drawer button -->
      <.drawer_button target_id="filters-drawer" action={:hide} variant={:outline}>
        Close Filters
      </.drawer_button>

  """
  attr :target_id, :string, required: true
  attr :action, :atom, default: :toggle, values: [:show, :hide, :toggle]
  attr :variant, :atom, default: :ghost, values: [:primary, :outline, :ghost, :text]
  attr :size, :atom, default: :medium, values: [:small, :medium, :large]
  attr :icon_only, :boolean, default: false
  attr :class, :string, default: ""

  slot :inner_block, required: true

  def drawer_button(assigns) do
    ~H"""
    <button
      type="button"
      data-drawer-target={@target_id}
      data-drawer-show={if @action == :show, do: @target_id, else: nil}
      data-drawer-hide={if @action == :hide, do: @target_id, else: nil}
      data-drawer-toggle={if @action == :toggle, do: @target_id, else: nil}
      aria-controls={@target_id}
      class={[
        drawer_button_base_classes(),
        drawer_button_variant_classes(@variant),
        drawer_button_size_classes(@size),
        if(@icon_only, do: "p-2", else: "px-4 py-2"),
        @class
      ]}
    >
      {@inner_block}
    </button>
    """
  end

  @doc """
  Renders a content sidebar using CSS Grid layout.

  Perfect for page layouts with main content and sidebar widgets.
  Uses responsive grid system that collapses on mobile/tablet.

  ## Options

    * `:position` - Sidebar position (default: :right, values: :left, :right)
    * `:ratio` - Content to sidebar ratio (default: "3:1", values: "2:1", "3:1", "4:1")
    * `:gap` - Grid gap size (default: "gap-8")
    * `:breakpoint` - When to show sidebar (default: :lg)

  ## Examples

      <.content_sidebar ratio="2:1" position={:right}>
        <:main>
          <article>Main article content here</article>
        </:main>

        <:sidebar>
          <.sidebar_widget title="Related Articles">
            <ul>Related content</ul>
          </.sidebar_widget>
        </:sidebar>
      </.content_sidebar>

  """
  attr :position, :atom, default: :right, values: [:left, :right]
  attr :ratio, :string, default: "3:1", values: ["2:1", "3:1", "4:1"]
  attr :gap, :string, default: "gap-8"
  attr :breakpoint, :atom, default: :lg, values: [:md, :lg, :xl]
  attr :class, :string, default: ""

  slot :main, required: true, doc: "Main content area"
  slot :sidebar, required: true, doc: "Sidebar content with widgets"

  def content_sidebar(assigns) do
    grid_cols =
      case assigns.ratio do
        "2:1" -> "#{assigns.breakpoint}:grid-cols-3"
        "3:1" -> "#{assigns.breakpoint}:grid-cols-4"
        "4:1" -> "#{assigns.breakpoint}:grid-cols-5"
      end

    main_span =
      case assigns.ratio do
        "2:1" -> "#{assigns.breakpoint}:col-span-2"
        "3:1" -> "#{assigns.breakpoint}:col-span-3"
        "4:1" -> "#{assigns.breakpoint}:col-span-4"
      end

    assigns = assign(assigns, grid_cols: grid_cols, main_span: main_span)

    ~H"""
    <div class={[
      "grid",
      @gap,
      @grid_cols,
      @class
    ]}>
      <!-- Main Content -->
      <div class={@main_span}>
        {render_slot(@main)}
      </div>
      
    <!-- Sidebar - Hidden on mobile/tablet -->
      <div class={[
        "hidden #{@breakpoint}:block space-y-6",
        if(@position == :left, do: "order-first", else: "")
      ]}>
        {render_slot(@sidebar)}
      </div>
    </div>
    """
  end

  @doc """
  Renders a sidebar widget card with consistent styling.

  Perfect for use within content sidebars. Provides consistent
  spacing, borders, and interactive states.

  ## Examples

      <.sidebar_widget title="Quick Stats" collapsible={true}>
        <ul class="space-y-2">
          <li>Stat 1</li>
          <li>Stat 2</li>
        </ul>
      </.sidebar_widget>

  """
  attr :title, :string, default: nil
  attr :collapsible, :boolean, default: false
  attr :expanded, :boolean, default: true
  attr :theme, :atom, default: :dark, values: [:dark, :light]
  attr :class, :string, default: ""

  slot :inner_block, required: true

  def sidebar_widget(assigns) do
    ~H"""
    <div class={[
      if(@theme == :dark, do: "bg-gray-800 border-gray-700", else: "bg-white border-gray-200"),
      "rounded-xl border overflow-hidden",
      @class
    ]}>
      <%= if @title do %>
        <%= if @collapsible do %>
          <div x-data={"{expanded: #{@expanded}}"}>
            <button
              @click="expanded = !expanded"
              class={[
                "w-full flex items-center justify-between p-4 text-left transition-colors",
                if(@theme == :dark, do: "hover:bg-gray-750", else: "hover:bg-gray-50")
              ]}
            >
              <span class={[
                "font-semibold text-sm",
                if(@theme == :dark, do: "text-white", else: "text-gray-900")
              ]}>
                {@title}
              </span>
              <svg
                class="w-4 h-4 text-gray-400 transition-transform"
                x-bind:class="{'rotate-180': !expanded}"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
              </svg>
            </button>
            <div x-show="expanded" x-transition class="px-4 pb-4">
              {@inner_block}
            </div>
          </div>
        <% else %>
          <div class={[
            "p-4 border-b",
            if(@theme == :dark, do: "border-gray-700", else: "border-gray-200")
          ]}>
            <h3 class={[
              "font-semibold text-sm",
              if(@theme == :dark, do: "text-white", else: "text-gray-900")
            ]}>
              {@title}
            </h3>
          </div>
          <div class="p-4">
            {@inner_block}
          </div>
        <% end %>
      <% else %>
        <div class="p-4">
          {@inner_block}
        </div>
      <% end %>
    </div>
    """
  end

  # =============================================================================
  # PRIVATE HELPER FUNCTIONS FOR SIDEBAR/DRAWER SYSTEM
  # =============================================================================

  # Sidebar theme classes
  defp sidebar_theme_classes(:dark) do
    "bg-gray-950 border-r border-white/5"
  end

  defp sidebar_theme_classes(:light) do
    "bg-white border-r border-gray-200"
  end

  # Drawer position classes
  defp drawer_position_classes(:left), do: "top-0 left-0 h-screen"
  defp drawer_position_classes(:right), do: "top-0 right-0 h-screen"
  defp drawer_position_classes(:top), do: "top-0 left-0 right-0 w-full"
  defp drawer_position_classes(:bottom), do: "bottom-0 left-0 right-0 w-full"

  # Drawer size classes
  defp drawer_size_classes(:small), do: "w-64"
  defp drawer_size_classes(:medium), do: "w-80"
  defp drawer_size_classes(:large), do: "w-96"
  defp drawer_size_classes(:extra_large), do: "w-[28rem]"

  # Drawer theme classes
  defp drawer_theme_classes(:dark) do
    "bg-gray-800 border border-gray-700"
  end

  defp drawer_theme_classes(:light) do
    "bg-white border border-gray-200"
  end

  # Drawer transform classes (hidden state)
  defp drawer_transform_classes(:left), do: "-translate-x-full"
  defp drawer_transform_classes(:right), do: "translate-x-full"
  defp drawer_transform_classes(:top), do: "-translate-y-full"
  defp drawer_transform_classes(:bottom), do: "translate-y-full"

  # Drawer button base classes
  defp drawer_button_base_classes do
    "inline-flex items-center justify-center font-medium rounded-lg text-sm transition-colors focus:outline-none focus:ring-2 focus:ring-offset-2"
  end

  # Drawer button variant classes
  defp drawer_button_variant_classes(:primary) do
    "text-white bg-blue-600 hover:bg-blue-700 focus:ring-blue-500"
  end

  defp drawer_button_variant_classes(:outline) do
    "text-gray-700 dark:text-gray-300 bg-transparent border border-gray-300 dark:border-gray-600 hover:bg-gray-50 dark:hover:bg-gray-700 focus:ring-gray-500"
  end

  defp drawer_button_variant_classes(:ghost) do
    "text-gray-700 dark:text-gray-300 bg-transparent hover:bg-gray-50 dark:hover:bg-gray-700 focus:ring-gray-500"
  end

  defp drawer_button_variant_classes(:text) do
    "text-blue-600 dark:text-blue-400 bg-transparent hover:underline focus:ring-blue-500"
  end

  # Drawer button size classes
  defp drawer_button_size_classes(:small), do: "text-xs"
  defp drawer_button_size_classes(:medium), do: "text-sm"
  defp drawer_button_size_classes(:large), do: "text-base"

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  @doc """
  Returns CSS classes for a topbar navigation link based on active state.

  Delegates active state detection to `PrismaticWeb.RoutingContext.active?/3`.
  """
  @spec topbar_link_classes(map(), String.t(), list(atom())) :: String.t()
  def topbar_link_classes(assigns, href_prefix, page_atoms) do
    if RoutingContext.active?(assigns, href_prefix, page_atoms) do
      "#{@topbar_link_base} #{@topbar_link_active}"
    else
      "#{@topbar_link_base} #{@topbar_link_inactive}"
    end
  end

  @doc false
  @spec get_user_initials(map() | nil) :: String.t()
  @doc """
  Extracts user initials from user email for avatar display.

  Returns "?" for nil users, otherwise extracts first letter before @
  and first letter of domain for two-letter initials.

  ## Examples

      iex> get_user_initials(nil)
      "?"

      iex> get_user_initials(%{email: "john.doe@acme.com"})
      "JA"

      iex> get_user_initials(%{email: "user@x.co"})
      "UX"
  """
  @spec get_user_initials(nil | %{email: String.t()}) :: String.t()
  def get_user_initials(nil), do: "?"

  def get_user_initials(user) do
    user.email
    |> String.split("@")
    |> List.first()
    |> String.at(0)
    |> String.upcase()
  end

  # Unified Tab Navigation Component - Flowbite LLM+MCP Best Practices

  @doc """
  Unified tab navigation component following Flowbite patterns.

  Supports multiple styles with proper ARIA attributes and responsive design.

  ## Examples

      <.nav_tabs id="my-tabs" style={:underline} active_tab="tab1">
        <:tab key="tab1" label="Overview" />
        <:tab key="tab2" label="Settings" />
        <:tab key="tab3" label="Analytics" />
      </.nav_tabs>

      <.nav_tabs id="pill-tabs" style={:pills} active_tab={@selected_tab}>
        <:tab key="overview" label="Overview" icon="hero-home" />
        <:tab key="settings" label="Settings" icon="hero-cog-6-tooth" />
      </.nav_tabs>
  """
  attr :id, :string, required: true, doc: "Unique identifier for the tab group"
  attr :style, :atom, default: :underline, values: [:underline, :pills, :cards], doc: "Visual style of tabs"
  attr :active_tab, :string, required: true, doc: "Key of the currently active tab"
  attr :class, :string, default: "", doc: "Additional CSS classes"
  attr :size, :atom, default: :md, values: [:sm, :md, :lg], doc: "Size variant"
  attr :responsive, :boolean, default: true, doc: "Enable responsive horizontal scrolling"

  slot :tab, required: true do
    attr :key, :string, required: true, doc: "Unique tab identifier"
    attr :label, :string, required: true, doc: "Tab display text"
    attr :icon, :string, doc: "Optional icon name"
    attr :badge, :string, doc: "Optional badge text"
    attr :disabled, :boolean, doc: "Disable tab interaction"
  end

  def nav_tabs(assigns) do
    container_classes = tab_container_classes(assigns.style, assigns.size, assigns.responsive, assigns.class)

    assigns = assign(assigns, :container_classes, container_classes)

    ~H"""
    <div
      id={@id}
      class={@container_classes}
      role="tablist"
      aria-label="Tab navigation"
    >
      <%= for tab <- @tab do %>
        <button
          type="button"
          role="tab"
          id={"#{@id}-tab-#{tab[:key]}"}
          aria-controls={"#{@id}-panel-#{tab[:key]}"}
          aria-selected={to_string(@active_tab == tab[:key])}
          tabindex={if @active_tab == tab[:key], do: 0, else: -1}
          disabled={Map.get(tab, :disabled, false)}
          phx-click="tab_selected"
          phx-value-tab={tab[:key]}
          phx-value-tab-group={@id}
          class={tab_button_classes(@style, @size, @active_tab == tab[:key], Map.get(tab, :disabled, false))}
        >
          <div class="flex items-center gap-2">
            <%= if Map.has_key?(tab, :icon) && tab[:icon] do %>
              <.icon name={tab[:icon]} class={tab_icon_classes(@size)} />
            <% end %>

            <span class={tab_label_classes(@size)}>
              {tab[:label]}
            </span>

            <%= if Map.has_key?(tab, :badge) && tab[:badge] do %>
              <span class={tab_badge_classes(@style, @size)}>
                {tab[:badge]}
              </span>
            <% end %>
          </div>
        </button>
      <% end %>
    </div>
    """
  end

  # Tab container styling based on style variant
  defp tab_container_classes(:underline, size, responsive, additional_classes) do
    base = "flex border-b border-gray-200 dark:border-gray-700"
    responsive_class = if responsive, do: " overflow-x-auto scrollbar-thin", else: ""
    spacing = tab_spacing(size)
    "#{base}#{responsive_class} #{spacing} #{additional_classes}"
  end

  defp tab_container_classes(:pills, size, responsive, additional_classes) do
    base = "flex p-1 bg-gray-100 dark:bg-gray-800 rounded-lg"
    responsive_class = if responsive, do: " overflow-x-auto scrollbar-thin", else: ""
    spacing = tab_spacing(size)
    "#{base}#{responsive_class} #{spacing} #{additional_classes}"
  end

  defp tab_container_classes(:cards, size, responsive, additional_classes) do
    base = "flex border-b border-gray-200 dark:border-gray-700"
    responsive_class = if responsive, do: " overflow-x-auto scrollbar-thin", else: ""
    spacing = tab_spacing(size)
    "#{base}#{responsive_class} #{spacing} #{additional_classes}"
  end

  # Tab button styling based on style variant and state
  defp tab_button_classes(:underline, size, active, disabled) do
    base =
      "inline-flex items-center justify-center whitespace-nowrap transition-colors focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2"

    padding = tab_padding(size)

    state_classes =
      cond do
        disabled ->
          "text-gray-400 dark:text-gray-600 cursor-not-allowed"

        active ->
          "text-blue-600 dark:text-blue-400 border-b-2 border-blue-600 dark:border-blue-400"

        true ->
          "text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 border-b-2 border-transparent hover:border-gray-300 dark:hover:border-gray-600"
      end

    "#{base} #{padding} #{state_classes}"
  end

  defp tab_button_classes(:pills, size, active, disabled) do
    base =
      "inline-flex items-center justify-center whitespace-nowrap rounded-md transition-colors focus:outline-none focus:ring-2 focus:ring-blue-500"

    padding = tab_padding(size)

    state_classes =
      cond do
        disabled ->
          "text-gray-400 dark:text-gray-600 cursor-not-allowed"

        active ->
          "bg-white dark:bg-gray-700 text-blue-600 dark:text-blue-400 shadow-sm"

        true ->
          "text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:bg-white/50 dark:hover:bg-gray-700/50"
      end

    "#{base} #{padding} #{state_classes}"
  end

  defp tab_button_classes(:cards, size, active, disabled) do
    base =
      "inline-flex items-center justify-center whitespace-nowrap border-t border-l border-r rounded-t-lg transition-colors focus:outline-none focus:ring-2 focus:ring-blue-500"

    padding = tab_padding(size)

    state_classes =
      cond do
        disabled ->
          "text-gray-400 dark:text-gray-600 bg-gray-50 dark:bg-gray-800 border-gray-200 dark:border-gray-700 cursor-not-allowed"

        active ->
          "text-blue-600 dark:text-blue-400 bg-white dark:bg-gray-900 border-gray-300 dark:border-gray-600 border-b-transparent"

        true ->
          "text-gray-500 dark:text-gray-400 bg-gray-50 dark:bg-gray-800 border-gray-200 dark:border-gray-700 hover:text-gray-700 dark:hover:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700"
      end

    "#{base} #{padding} #{state_classes}"
  end

  # Size-based spacing and padding
  defp tab_spacing(:sm), do: "space-x-1"
  defp tab_spacing(:md), do: "space-x-2"
  defp tab_spacing(:lg), do: "space-x-3"

  defp tab_padding(:sm), do: "px-3 py-1.5"
  defp tab_padding(:md), do: "px-4 py-2.5"
  defp tab_padding(:lg), do: "px-6 py-3"

  defp tab_icon_classes(:sm), do: "w-4 h-4"
  defp tab_icon_classes(:md), do: "w-5 h-5"
  defp tab_icon_classes(:lg), do: "w-6 h-6"

  defp tab_label_classes(:sm), do: "text-sm font-medium"
  defp tab_label_classes(:md), do: "text-sm font-medium"
  defp tab_label_classes(:lg), do: "text-base font-medium"

  defp tab_badge_classes(:underline, :sm),
    do: "bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 text-xs px-1.5 py-0.5 rounded-full"

  defp tab_badge_classes(:underline, :md),
    do: "bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 text-xs px-2 py-0.5 rounded-full"

  defp tab_badge_classes(:underline, :lg),
    do: "bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 text-sm px-2 py-1 rounded-full"

  defp tab_badge_classes(:pills, size), do: tab_badge_classes(:underline, size)
  defp tab_badge_classes(:cards, size), do: tab_badge_classes(:underline, size)

  @doc """
  Tab content panel component to accompany nav_tabs.

  Use this to create accessible tab panels that work with the nav_tabs component.

  ## Example

      <.tab_panel id="my-tabs" tab_key="tab1" active_tab={@active_tab}>
        <p>Content for tab 1</p>
      </.tab_panel>
  """
  attr :id, :string, required: true, doc: "Must match the nav_tabs id"
  attr :tab_key, :string, required: true, doc: "Must match the tab key from nav_tabs"
  attr :active_tab, :string, required: true, doc: "Currently active tab key"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  slot :inner_block, required: true

  def tab_panel(assigns) do
    ~H"""
    <div
      id={"#{@id}-panel-#{@tab_key}"}
      role="tabpanel"
      aria-labelledby={"#{@id}-tab-#{@tab_key}"}
      class={[@class, if(@active_tab == @tab_key, do: "block", else: "hidden")]}
      tabindex={if @active_tab == @tab_key, do: 0, else: -1}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end
end
