defmodule PrismaticWeb.Components.Navigation do
  @moduledoc """
  Improved Navigation components for the Prismatic Web interface.

  This module provides consistent navigation components that follow Flowbite
  design patterns and ensure uniform user experience across all pages.

  Key improvements in this version:
  - Fixed vertical alignment and centering with proper height constraints
  - Professional square logo with prismatic crystal icon and glow effect
  - Enhanced dropdown styling with better shadows and spacing
  - Improved background compatibility (removed backdrop blur)
  - Unified design system with consistent spacing and typography
  - Better visual hierarchy and professional appearance
  """

  use PrismaticWeb, :html

  @doc """
  Renders the main application navigation header.

  This component provides a sticky top navigation bar with:
  - Professional brand logo with crystal icon
  - Vertically centered navigation items
  - Enhanced dropdown menus
  - Proper spacing and alignment
  - Mobile-responsive drawer navigation

  ## Examples

      <.main_navbar current_page={@current_page} />

  ## Attributes

    * `current_page` (atom) - The current page for highlighting active nav items
    * `class` (string) - Additional CSS classes for customization
  """
  attr :current_page, :atom, default: nil
  attr :class, :string, default: ""

  def main_navbar(assigns) do
    ~H"""
    <header class={["bg-white dark:bg-gray-900 shadow-lg border-b border-gray-200 dark:border-gray-700 sticky top-0 z-50", @class]}>
      <nav class="mx-auto flex h-16 max-w-7xl items-center justify-between px-4 lg:px-8" aria-label="Global">
        <!-- Logo and Brand -->
        <div class="flex lg:flex-1">
          <.link navigate="/" class="flex items-center space-x-3 group">
            <!-- Professional square logo with Prismatic crystal icon -->
            <div class="relative h-10 w-10 bg-gradient-to-br from-indigo-600 via-purple-600 to-blue-600 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 group-hover:scale-105">
              <div class="absolute inset-0 bg-white/10 rounded-lg"></div>
              <div class="relative h-full w-full flex items-center justify-center">
                <!-- Prismatic Crystal Icon -->
                <svg class="h-6 w-6 text-white" fill="none" viewBox="0 0 24 24" stroke-width="2" stroke="currentColor">
                  <path stroke-linecap="round" stroke-linejoin="round" d="M12 3l-1.5 4.5L7 9l3.5 2L12 21l1.5-10L17 9l-3.5-1.5L12 3z"/>
                  <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 9L12 13.5L16.5 9"/>
                </svg>
              </div>
              <!-- Subtle glow effect -->
              <div class="absolute -inset-0.5 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-lg opacity-30 group-hover:opacity-50 transition-opacity duration-200 blur-sm -z-10"></div>
            </div>
            <div class="hidden sm:block">
              <div class="flex flex-col justify-center">
                <span class="text-xl font-bold text-gray-900 dark:text-white leading-none tracking-tight">PRISMATIC</span>
              </div>
            </div>
          </.link>
        </div>

        <!-- Mobile menu button -->
        <div class="flex lg:hidden">
          <button type="button"
                  data-drawer-target="drawer-navigation"
                  data-drawer-show="drawer-navigation"
                  class="p-2.5 text-gray-400 hover:text-gray-500 dark:hover:text-gray-300 focus:outline-none focus:ring-2 focus:ring-indigo-500 dark:focus:ring-indigo-400 focus:ring-offset-2 dark:focus:ring-offset-gray-900 transition-all duration-200 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-800">
            <span class="sr-only">Open main menu</span>
            <svg class="h-6 w-6" fill="none" viewBox="0 0 24 24" stroke-width="1.5" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" d="M3.75 6.75h16.5M3.75 12h16.5m-16.5 5.25h16.5" />
            </svg>
          </button>
        </div>

        <!-- Desktop Navigation with Dropdown Categories -->
        <div class="hidden lg:flex lg:items-center lg:gap-x-1">
          <!-- Dashboard Link -->
          <.nav_link href={~p"/dashboard"} current_page={@current_page} page={:dashboard}>
            <svg class="w-4 h-4 mr-1.5 text-indigo-500 dark:text-indigo-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"/>
            </svg>
            Dashboard
          </.nav_link>

          <!-- Storage Systems Dropdown -->
          <.nav_dropdown
            id="storage-dropdown"
            label="Storage Systems"
            icon="database"
            current_page={@current_page}
            items={[
              %{label: "ETS In-Memory", href: "/adapters/ets", description: "High-performance caching"},
              %{label: "PostgreSQL", href: "/adapters/postgresql", description: "Relational database"},
              %{label: "MeiliSearch", href: "/adapters/meilisearch", description: "Full-text search"},
              %{label: "KuzuDB", href: "/adapters/kuzudb", description: "Graph database"},
              %{label: "Redis", href: "/adapters/redis", description: "Distributed cache"}
            ]}
          />

          <!-- Adapters Dropdown -->
          <.nav_dropdown
            id="adapters-dropdown"
            label="Adapters"
            icon="adjustments"
            current_page={@current_page}
            items={[
              %{label: "Management", href: "/adapters", description: "Manage all adapters"},
              %{label: "Creation", href: "/adapters/new", description: "Create new adapters"},
              %{label: "Health Status", href: "/adapters/health", description: "Monitor adapter health"},
              %{label: "Performance", href: "/adapters/status", description: "Performance metrics"},
              %{label: "Testing", href: "/adapters/test", description: "Adapter testing suite"},
              %{label: "Deployment", href: "/adapters/deploy", description: "Deploy configurations"}
            ]}
          />

          <!-- Nabla Analytics Dropdown -->
          <.nav_dropdown
            id="analytics-dropdown"
            label="Nabla Analytics"
            icon="chart-bar"
            current_page={@current_page}
            items={[
              %{label: "Operations Analytics", href: "/analytics/operations", description: "Throughput & performance"},
              %{label: "Latency Analysis", href: "/analytics/latency", description: "Response time metrics"},
              %{label: "ML Insights", href: "/analytics/ml", description: "Machine learning analytics"},
              %{label: "Data Science", href: "/analytics/datascience", description: "Advanced data analysis"},
              %{label: "Predictive Analytics", href: "/analytics/predictive", description: "Forecasting & trends"},
              %{label: "Business Intelligence", href: "/analytics/bi", description: "Executive dashboards"}
            ]}
          />

          <!-- OSINT Intelligence Dropdown -->
          <.nav_dropdown
            id="osint-dropdown"
            label="OSINT Intelligence"
            icon="search-circle"
            current_page={@current_page}
            items={[
              %{label: "Analysis Hub", href: "/osint/analyze", description: "Intelligence analysis tools"},
              %{label: "Reports Center", href: "/osint/reports", description: "Comprehensive reports"},
              %{label: "Breach Detection", href: "/osint/breach", description: "Security breach analysis"},
              %{label: "Social Intelligence", href: "/osint/social", description: "Social media OSINT"},
              %{label: "Email Investigation", href: "/osint/email", description: "Email-to-profile analysis"},
              %{label: "Dark Web Monitoring", href: "/osint/darkweb", description: "Dark web intelligence"}
            ]}
          />

          <!-- Enterprise Consolidation Dropdown -->
          <.nav_dropdown
            id="enterprise-dropdown"
            label="Enterprise Consolidation"
            icon="puzzle-piece"
            current_page={@current_page}
            items={[
              %{label: "Consolidation Dashboard", href: "/enterprise/consolidation", description: "Enterprise system streamlining"},
              %{label: "KONOVO Enterprise Intelligence", href: "/konovo-enterprise", description: "Multi-domain Czech business intelligence"},
              %{label: "Vít Kalvoda Intelligence", href: "/enterprise/vit-kalvoda", description: "Multi-domain intelligence consolidation"},
              %{label: "Czech Legal OSINT", href: "/osint/czech-legal", description: "ARCHER Supreme intelligence"},
              %{label: "Dependency Mapping", href: "/enterprise/dependencies", description: "Cross-system dependency analysis"}
            ]}
          />

          <!-- Financial Intelligence Dropdown -->
          <.nav_dropdown
            id="financial-dropdown"
            label="Financial Intelligence"
            icon="chart-bar"
            current_page={@current_page}
            items={[
              %{label: "KONOVO s.r.o. Analytics", href: "/konovo-financial", description: "Comprehensive business intelligence"},
              %{label: "Revenue Analysis", href: "/konovo-financial/revenue", description: "Pivnice U Tygra revenue modeling"},
              %{label: "Risk Assessment", href: "/konovo-financial/risk", description: "Multi-dimensional risk analysis"},
              %{label: "Market Position", href: "/konovo-financial/market", description: "Competitive market analysis"}
            ]}
          />

          <!-- Operations Dropdown -->
          <.nav_dropdown
            id="operations-dropdown"
            label="Operations"
            icon="cog"
            current_page={@current_page}
            items={[
              %{label: "DevOps Console", href: "/operations/devops", description: "Development operations"},
              %{label: "System Health", href: "/system/cpu", description: "System monitoring"},
              %{label: "Performance Monitoring", href: "/operations/performance", description: "Performance metrics"},
              %{label: "Migrations", href: "/migrations", description: "Data migrations"},
              %{label: "Health Checks", href: "/operations/health", description: "Infrastructure health"},
              %{label: "AI Assistant", href: "/flowbite-ai", description: "Intelligent assistance"}
            ]}
          />
        </div>

        <!-- Right side actions -->
        <div class="hidden lg:flex lg:flex-1 lg:justify-end lg:items-center lg:gap-x-2">
          <!-- Dark Mode Toggle -->
          <.dark_mode_toggle id_prefix="main-nav" />

          <!-- Notifications -->
          <.notification_button id_prefix="main-nav" />

          <!-- Profile Dropdown -->
          <.profile_dropdown id_prefix="main-nav" />
        </div>
      </nav>

      <!-- Mobile Drawer Navigation -->
      <.mobile_drawer current_page={@current_page} />
    </header>
    """
  end

  attr :href, :string, required: true
  attr :current_page, :atom, default: nil
  attr :page, :atom, required: true
  slot :inner_block, required: true

  defp nav_link(assigns) do
    ~H"""
    <.link navigate={@href} class={[
      "flex items-center text-sm font-medium px-3 py-2.5 rounded-lg transition-all duration-200",
      if(is_active_page?(@current_page, @page),
         do: "text-indigo-600 dark:text-indigo-400 bg-indigo-50 dark:bg-indigo-900/50 border border-indigo-200 dark:border-indigo-700 shadow-sm",
         else: "text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-50 dark:hover:bg-gray-800")
    ]}>
      <%= render_slot(@inner_block) %>
    </.link>
    """
  end

  @doc """
  Renders a dropdown navigation menu with multiple items.

  This component provides a professional dropdown menu with icons, descriptions,
  and proper accessibility features following Flowbite design patterns.

  ## Examples

      <.nav_dropdown
        id="storage-dropdown"
        label="Storage Systems"
        icon="database"
        current_page={@current_page}
        items={[
          %{label: "ETS", href: "/adapters/ets", description: "In-memory cache"},
          %{label: "PostgreSQL", href: "/adapters/postgresql", description: "Database"}
        ]}
      />

  ## Attributes

    * `id` (string) - Unique identifier for the dropdown
    * `label` (string) - Display label for the dropdown button
    * `icon` (string) - Heroicon name for the dropdown button
    * `current_page` (atom) - Current page for highlighting active items
    * `items` (list) - List of dropdown items with label, href, and description
  """
  attr :id, :string, required: true
  attr :label, :string, required: true
  attr :icon, :string, required: true
  attr :current_page, :atom, default: nil
  attr :items, :list, required: true

  def nav_dropdown(assigns) do
    ~H"""
    <div class="relative">
      <button
        type="button"
        id={"#{@id}-button"}
        data-dropdown-toggle={@id}
        data-dropdown-placement="bottom-start"
        class="flex items-center text-sm font-medium px-3 py-2.5 rounded-lg transition-all duration-200 text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-50 dark:hover:bg-gray-800 focus:outline-none focus:ring-2 focus:ring-indigo-500 dark:focus:ring-indigo-400 focus:ring-offset-2 dark:focus:ring-offset-gray-900"
      >
        <span class="flex items-center">
          <.dropdown_icon icon={@icon} />
          <%= @label %>
        </span>
        <svg class="w-4 h-4 ml-1 text-gray-400 dark:text-gray-500" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7"/>
        </svg>
      </button>

      <!-- Enhanced Dropdown menu -->
      <div
        id={@id}
        class="z-20 hidden bg-white divide-y divide-gray-100 rounded-xl shadow-xl w-80 dark:bg-gray-800 dark:divide-gray-600 border border-gray-200 dark:border-gray-600 mt-2"
        data-popper-placement="bottom-start"
      >
        <div class="py-2 text-sm text-gray-700 dark:text-gray-200">
          <%= for item <- @items do %>
            <.link
              navigate={item.href}
              class="block px-4 py-3 hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors duration-200 group rounded-lg mx-2 first:mt-0 last:mb-0"
            >
              <div class="flex flex-col">
                <span class="font-semibold text-gray-900 dark:text-white group-hover:text-indigo-600 dark:group-hover:text-indigo-400 transition-colors duration-200">
                  <%= item.label %>
                </span>
                <span class="text-xs text-gray-500 dark:text-gray-400 mt-1 group-hover:text-gray-600 dark:group-hover:text-gray-300">
                  <%= item.description %>
                </span>
              </div>
            </.link>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp dropdown_icon(%{icon: "database"} = assigns) do
    ~H"""
    <svg class="w-4 h-4 mr-2 text-blue-500 dark:text-blue-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4"/>
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "adjustments"} = assigns) do
    ~H"""
    <svg class="w-4 h-4 mr-2 text-green-500 dark:text-green-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6V4m0 2a2 2 0 100 4m0-4a2 2 0 110 4m-6 8a2 2 0 100-4m0 4a2 2 0 100 4m0-4v2m0-6V4m6 6v10m6-2a2 2 0 100-4m0 4a2 2 0 100 4m0-4v2m0-6V4"/>
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "chart-bar"} = assigns) do
    ~H"""
    <svg class="w-4 h-4 mr-2 text-purple-500 dark:text-purple-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"/>
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "search-circle"} = assigns) do
    ~H"""
    <svg class="w-4 h-4 mr-2 text-red-500 dark:text-red-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 16l2.879-2.879m0 0a3 3 0 104.243-4.242 3 3 0 00-4.243 4.242zM21 12a9 9 0 11-18 0 9 9 0 0118 0z"/>
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "cog"} = assigns) do
    ~H"""
    <svg class="w-4 h-4 mr-2 text-gray-500 dark:text-gray-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.065 2.572c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.572 1.065c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.065-2.572c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z"/>
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"/>
    </svg>
    """
  end

  defp dropdown_icon(assigns) do
    ~H"""
    <svg class="w-4 h-4 mr-2 text-gray-500 dark:text-gray-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6"/>
    </svg>
    """
  end

  @doc """
  Renders the notification button with dropdown toggle.
  """
  attr :id_prefix, :string, default: ""

  def notification_button(assigns) do
    assigns = assign(assigns, :unique_id, generate_unique_id(assigns[:id_prefix] || "notification-dropdown"))

    ~H"""
    <button type="button"
            data-dropdown-toggle={@unique_id}
            class="relative p-2.5 text-gray-400 hover:text-gray-500 dark:hover:text-gray-300 focus:outline-none focus:ring-2 focus:ring-indigo-500 dark:focus:ring-indigo-400 focus:ring-offset-2 dark:focus:ring-offset-gray-900 transition-all duration-200 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-800">
      <span class="sr-only">View notifications</span>
      <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
        <path d="M10 2a6 6 0 00-6 6v3.586l-.707.707A1 1 0 004 14h12a1 1 0 00.707-1.707L16 11.586V8a6 6 0 00-6-6zM10 18a3 3 0 01-3-3h6a3 3 0 01-3 3z"></path>
      </svg>
      <!-- Notification badge -->
      <span class="absolute top-1.5 right-1.5 inline-flex items-center justify-center px-1.5 py-0.5 text-xs font-bold leading-none text-red-100 bg-red-600 rounded-full">3</span>
    </button>
    """
  end

  attr :id_prefix, :string, default: ""

  def profile_dropdown(assigns) do
    assigns = assign(assigns, :unique_id, generate_unique_id(assigns[:id_prefix] || "user-dropdown"))

    ~H"""
    <div class="relative">
      <button type="button"
              data-dropdown-toggle={@unique_id}
              data-dropdown-placement="bottom-end"
              class="flex text-sm rounded-full focus:ring-4 focus:ring-indigo-300 dark:focus:ring-indigo-600 hover:bg-gray-50 dark:hover:bg-gray-800 p-1 transition-all duration-200">
        <span class="sr-only">Open user menu</span>
        <div class="w-8 h-8 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-full flex items-center justify-center ring-2 ring-white dark:ring-gray-800">
          <span class="text-sm font-bold text-white">A</span>
        </div>
      </button>

      <!-- Enhanced Dropdown menu -->
      <div id={@unique_id} class="z-50 hidden my-4 text-base list-none bg-white divide-y divide-gray-100 rounded-xl shadow-xl dark:bg-gray-800 dark:divide-gray-600 border border-gray-200 dark:border-gray-600" data-popper-placement="bottom">
        <div class="px-4 py-3">
          <span class="block text-sm text-gray-900 dark:text-white font-semibold">Admin User</span>
          <span class="block text-sm text-gray-500 dark:text-gray-400 truncate">admin@prismatic.storage</span>
        </div>
        <ul class="py-2" aria-labelledby="user-menu-button">
          <li>
            <a href="#" class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200">
              <div class="flex items-center">
                <svg class="w-4 h-4 mr-2 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z" clip-rule="evenodd"></path>
                </svg>
                Profile Settings
              </div>
            </a>
          </li>
          <li>
            <a href="#" class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200">
              <div class="flex items-center">
                <svg class="w-4 h-4 mr-2 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M11.49 3.17c-.38-1.56-2.6-1.56-2.98 0a1.532 1.532 0 01-2.286.948c-1.372-.836-2.942.734-2.106 2.106.54.886.061 2.042-.947 2.287-1.561.379-1.561 2.6 0 2.978a1.532 1.532 0 01.947 2.287c-.836 1.372.734 2.942 2.106 2.106a1.532 1.532 0 012.287.947c.379 1.561 2.6 1.561 2.978 0a1.533 1.533 0 012.287-.947c1.372.836 2.942-.734 2.106-2.106a1.533 1.533 0 01.947-2.287c1.561-.379 1.561-2.6 0-2.978a1.532 1.532 0 01-.947-2.287c.836-1.372-.734-2.942-2.106-2.106a1.532 1.532 0 01-2.287-.947zM10 13a3 3 0 100-6 3 3 0 000 6z" clip-rule="evenodd"></path>
                </svg>
                Preferences
              </div>
            </a>
          </li>
          <li>
            <a href="#" class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200">
              <div class="flex items-center">
                <svg class="w-4 h-4 mr-2 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M3 3a1 1 0 000 2v8a2 2 0 002 2h2.586l-1.293 1.293a1 1 0 101.414 1.414L10 15.414l2.293 2.293a1 1 0 001.414-1.414L12.414 15H15a2 2 0 002-2V5a1 1 0 100-2H3zm11.707 4.707a1 1 0 00-1.414-1.414L10 9.586 8.707 8.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd"></path>
                </svg>
                Activity Log
              </div>
            </a>
          </li>
        </ul>
        <div class="py-1">
          <a href="#" class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200">
            <div class="flex items-center">
              <svg class="w-4 h-4 mr-2 text-red-400" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M3 3a1 1 0 00-1 1v12a1 1 0 102 0V4a1 1 0 00-1-1zm10.293 9.293a1 1 0 001.414 1.414l3-3a1 1 0 000-1.414l-3-3a1 1 0 10-1.414 1.414L14.586 9H7a1 1 0 100 2h7.586l-1.293 1.293z" clip-rule="evenodd"></path>
              </svg>
              Sign out
            </div>
          </a>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders the dark mode toggle button with proper Flowbite styling.
  """
  attr :id_prefix, :string, default: ""

  def dark_mode_toggle(assigns) do
    assigns = assign(assigns, :unique_id, generate_unique_id(assigns[:id_prefix] || "theme-toggle"))

    ~H"""
    <button
      id={@unique_id}
      type="button"
      class="text-gray-500 dark:text-gray-400 hover:bg-gray-100 dark:hover:bg-gray-700 focus:outline-none focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-700 rounded-lg text-sm p-2.5 transition-all duration-200"
    >
      <svg
        id={"#{@unique_id}-dark-icon"}
        class="hidden w-5 h-5"
        fill="currentColor"
        viewBox="0 0 20 20"
        xmlns="http://www.w3.org/2000/svg"
      >
        <path d="M17.293 13.293A8 8 0 016.707 2.707a8.001 8.001 0 1010.586 10.586z"></path>
      </svg>
      <svg
        id={"#{@unique_id}-light-icon"}
        class="hidden w-5 h-5"
        fill="currentColor"
        viewBox="0 0 20 20"
        xmlns="http://www.w3.org/2000/svg"
      >
        <path
          d="M10 2a1 1 0 011 1v1a1 1 0 11-2 0V3a1 1 0 011-1zm4 8a4 4 0 11-8 0 4 4 0 018 0zm-.464 4.95l.707.707a1 1 0 001.414-1.414l-.707-.707a1 1 0 00-1.414 1.414zm2.12-10.607a1 1 0 010 1.414l-.706.707a1 1 0 11-1.414-1.414l.707-.707a1 1 0 011.414 0zM17 11a1 1 0 100-2h-1a1 1 0 100 2h1zm-7 4a1 1 0 011 1v1a1 1 0 11-2 0v-1a1 1 0 011-1zM5.05 6.464A1 1 0 106.465 5.05l-.708-.707a1 1 0 00-1.414 1.414l.707.707zm1.414 8.486l-.707.707a1 1 0 01-1.414-1.414l.707-.707a1 1 0 011.414 1.414zM4 11a1 1 0 100-2H3a1 1 0 000 2h1z"
          fill-rule="evenodd"
          clip-rule="evenodd"
        ></path>
      </svg>
    </button>
    """
  end

  attr :current_page, :atom, default: nil

  defp mobile_drawer(assigns) do
    ~H"""
    <div id="drawer-navigation"
         class="fixed top-0 left-0 z-40 w-64 h-screen p-4 overflow-y-auto transition-transform -translate-x-full bg-white dark:bg-gray-900 border-r border-gray-200 dark:border-gray-700"
         tabindex="-1">
      <div class="flex items-center justify-between mb-5">
        <div class="flex items-center space-x-3">
          <div class="h-9 w-9 bg-gradient-to-br from-indigo-600 via-purple-600 to-blue-600 rounded-lg flex items-center justify-center shadow-lg">
            <svg class="h-5 w-5 text-white" fill="none" viewBox="0 0 24 24" stroke-width="2" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" d="M12 3l-1.5 4.5L7 9l3.5 2L12 21l1.5-10L17 9l-3.5-1.5L12 3z"/>
              <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 9L12 13.5L16.5 9"/>
            </svg>
          </div>
          <div class="flex flex-col">
            <span class="text-lg font-bold text-gray-900 dark:text-white leading-tight tracking-tight">Prismatic</span>
            <span class="text-xs font-medium text-gray-500 dark:text-gray-400 leading-tight uppercase tracking-wide">Storage Platform</span>
          </div>
        </div>
        <button type="button"
                data-drawer-hide="drawer-navigation"
                class="text-gray-400 bg-transparent hover:bg-gray-200 hover:text-gray-900 rounded-lg text-sm p-1.5 ml-auto inline-flex items-center dark:hover:bg-gray-600 dark:hover:text-white">
          <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z" clip-rule="evenodd"></path>
          </svg>
        </button>
      </div>

      <!-- Mobile Dark Mode Toggle -->
      <div class="mb-4 p-3 bg-gray-50 dark:bg-gray-800 rounded-lg">
        <div class="flex items-center justify-between">
          <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Theme</span>
          <.dark_mode_toggle id_prefix="mobile-nav" />
        </div>
      </div>

      <div class="py-4 space-y-3">
        <!-- Mobile navigation items would go here -->
        <!-- This is a simplified version for the improved navigation -->
        <.mobile_nav_link href={~p"/dashboard"} current_page={@current_page} page={:dashboard}>
          Dashboard
        </.mobile_nav_link>
      </div>
    </div>
    """
  end

  attr :href, :string, required: true
  attr :current_page, :atom, default: nil
  attr :page, :atom, required: true
  slot :inner_block, required: true

  defp mobile_nav_link(assigns) do
    ~H"""
    <.link navigate={@href} class={[
      "flex items-center px-3 py-2 text-sm font-medium rounded-lg transition-colors duration-200",
      if(is_active_page?(@current_page, @page),
         do: "text-indigo-600 dark:text-indigo-400 bg-indigo-50 dark:bg-indigo-900/50",
         else: "text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-50 dark:hover:bg-gray-800")
    ]}>
      <%= render_slot(@inner_block) %>
    </.link>
    """
  end

  defp is_active_page?(current_page, target_page) when current_page == target_page, do: true

  # Handle hierarchical page matching for sub-routes
  defp is_active_page?(:system, :system), do: true
  defp is_active_page?(:analytics, :analytics), do: true
  defp is_active_page?(:dashboard, :dashboard), do: true
  defp is_active_page?(:adapters, :adapters), do: true
  defp is_active_page?(:storage, :storage), do: true
  defp is_active_page?(:osint, :osint), do: true
  defp is_active_page?(:operations, :operations), do: true
  defp is_active_page?(:migrations, :migrations), do: true
  defp is_active_page?(:ai_assistant, :ai_assistant), do: true
  defp is_active_page?(:home, :home), do: true

  # Default case
  defp is_active_page?(_, _), do: false

  # Generate unique IDs to prevent duplicate ID warnings
  defp generate_unique_id(base_id) do
    timestamp = System.system_time(:microsecond)
    "#{base_id}-#{timestamp}"
  end

  @doc """
  Renders an automatic breadcrumb navigation component.

  This component creates breadcrumb navigation based on the current page and path.

  ## Examples

      <.auto_breadcrumb current_page={:dashboard} current_path="/dashboard" page_title="Dashboard" />

  ## Attributes

    * `current_page` (atom) - The current page identifier
    * `current_path` (string) - The current URL path
    * `page_title` (string) - The title for the current page
  """
  attr :current_page, :atom, required: true
  attr :current_path, :string, required: true
  attr :page_title, :string, required: true

  def auto_breadcrumb(assigns) do
    ~H"""
    <nav class="flex mb-4" aria-label="Breadcrumb">
      <ol class="inline-flex items-center space-x-1 md:space-x-3">
        <li class="inline-flex items-center">
          <.link navigate="/" class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-indigo-600 dark:text-gray-400 dark:hover:text-white">
            <svg class="w-3 h-3 mr-2.5" fill="currentColor" viewBox="0 0 20 20">
              <path d="m19.707 9.293-2-2-7-7a1 1 0 0 0-1.414 0l-7 7-2 2a1 1 0 0 0 1.414 1.414L2 10.414V18a2 2 0 0 0 2 2h3a1 1 0 0 0 1-1v-4a1 1 0 0 1 1-1h2a1 1 0 0 1 1 1v4a1 1 0 0 0 1 1h3a2 2 0 0 0 2-2v-7.586l.293.293a1 1 0 0 0 1.414-1.414Z"/>
            </svg>
            Home
          </.link>
        </li>
        <li>
          <div class="flex items-center">
            <svg class="w-3 h-3 text-gray-400 mx-1" fill="none" viewBox="0 0 6 10">
              <path stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="m1 9 4-4-4-4"/>
            </svg>
            <span class="ml-1 text-sm font-medium text-gray-500 md:ml-2 dark:text-gray-400"><%= @page_title %></span>
          </div>
        </li>
      </ol>
    </nav>
    """
  end
end