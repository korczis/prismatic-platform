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
  attr :current_user, :map, default: nil

  def main_navbar(assigns) do
    ~H"""
    <header class={[
      "bg-white dark:bg-gray-900 shadow-lg border-b border-gray-200 dark:border-gray-700 sticky top-0 z-50",
      @class
    ]}>
      <nav
        class="mx-auto flex h-16 max-w-7xl items-center justify-between px-4 lg:px-8"
        aria-label="Global"
      >
        <!-- Logo and Brand -->
        <div class="flex lg:flex-1">
          <.link navigate="/" class="flex items-center space-x-3 group">
            <!-- Professional square logo with Prismatic crystal icon -->
            <div class="relative h-10 w-10 bg-gradient-to-br from-indigo-600 via-purple-600 to-blue-600 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 group-hover:scale-105">
              <div class="absolute inset-0 bg-white/10 rounded-lg"></div>
              <div class="relative h-full w-full flex items-center justify-center">
                <!-- Prismatic Crystal Icon -->
                <svg
                  class="h-6 w-6 text-white"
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
                  <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 9L12 13.5L16.5 9" />
                </svg>
              </div>
              <!-- Subtle glow effect -->
              <div class="absolute -inset-0.5 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-lg opacity-30 group-hover:opacity-50 transition-opacity duration-200 blur-sm -z-10">
              </div>
            </div>
            <div class="hidden sm:block">
              <div class="flex flex-col justify-center">
                <span class="text-xl font-bold text-gray-900 dark:text-white leading-none tracking-tight">
                  PRISMATIC
                </span>
              </div>
            </div>
          </.link>
        </div>
        
    <!-- Mobile menu button -->
        <div class="flex lg:hidden">
          <button
            type="button"
            data-drawer-target="drawer-navigation"
            data-drawer-show="drawer-navigation"
            class="p-2.5 text-gray-400 hover:text-gray-500 dark:hover:text-gray-300 focus:outline-none focus:ring-2 focus:ring-indigo-500 dark:focus:ring-indigo-400 focus:ring-offset-2 dark:focus:ring-offset-gray-900 transition-all duration-200 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-800"
          >
            <span class="sr-only">Open main menu</span>
            <svg
              class="h-6 w-6"
              fill="none"
              viewBox="0 0 24 24"
              stroke-width="1.5"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                d="M3.75 6.75h16.5M3.75 12h16.5m-16.5 5.25h16.5"
              />
            </svg>
          </button>
        </div>
        
    <!-- Desktop Navigation with Dropdown Categories -->
        <div class="hidden md:flex md:items-center md:gap-x-1">
          <!-- EXACTLY 8 MAIN DROPDOWNS (7±2 Principle) -->
          <!-- 1. Dashboard Dropdown -->
          <.nav_dropdown
            id="dashboard-dropdown"
            label="Dashboard"
            icon="chart-bar"
            current_page={@current_page}
            items={[
              %{label: "System Overview", href: "/dashboard", description: "Main system dashboard"},
              %{
                label: "CPU Monitoring",
                href: "/system/cpu",
                description: "Processor usage and performance"
              },
              %{
                label: "Memory Monitoring",
                href: "/system/memory",
                description: "RAM usage and allocation"
              },
              %{
                label: "Storage Monitoring",
                href: "/system/storage",
                description: "Disk usage and I/O"
              },
              %{
                label: "Operations Analytics",
                href: "/analytics/operations",
                description: "Throughput analysis"
              },
              %{
                label: "Latency Analytics",
                href: "/analytics/latency",
                description: "Response time distribution"
              },
              %{label: "Blackboard", href: "/blackboard", description: "Knowledge system"}
            ]}
          />
          
    <!-- 2. Intelligence (OSINT) Dropdown -->
          <.nav_dropdown
            id="intelligence-dropdown"
            label="Intelligence"
            icon="search-circle"
            current_page={@current_page}
            badge="27k"
            badge_color="red"
            items={[
              %{
                label: "Investigations Dashboard",
                href: "/investigations",
                description: "Triple-verified investigation reports"
              },
              %{
                label: "Due Diligence",
                href: "/dd",
                description: "48-hour M&A intelligence reports"
              },
              %{
                label: "OSINT Hub",
                href: "/osint",
                description: "Main OSINT operations center"
              },
              %{
                label: "Analysis Hub",
                href: "/osint/analyze",
                description: "Intelligence analysis tools"
              },
              %{
                label: "Graph",
                href: "/osint/graph",
                description: "Knowledge Graph – interactive OSINT entity visualization"
              },
              %{
                label: "EU OSINT Providers",
                href: "/osint/eu/providers",
                description: "27k European intelligence sources"
              },
              %{
                label: "Google Dorks",
                href: "/osint/google-dorks",
                description: "Advanced Google search queries"
              }
            ]}
          />
          
    <!-- 3. Enterprise Dropdown -->
          <.nav_dropdown
            id="enterprise-dropdown"
            label="Enterprise"
            icon="building-office"
            current_page={@current_page}
            items={[
              %{
                label: "Financial Intelligence",
                href: "/enterprise/financial",
                description: "Comprehensive financial analytics"
              },
              %{
                label: "Revenue Analytics",
                href: "/enterprise/revenue",
                description: "Revenue forecasting and analysis"
              },
              %{
                label: "Risk Management",
                href: "/enterprise/risk",
                description: "Enterprise risk assessment"
              },
              %{
                label: "Market Intelligence",
                href: "/enterprise/market",
                description: "Market analysis and positioning"
              }
            ]}
          />
          
    <!-- 4. AI Systems Dropdown -->
          <.nav_dropdown
            id="ai-systems-dropdown"
            label="AI"
            icon="cpu-chip"
            current_page={@current_page}
            badge="27k+"
            badge_color="indigo"
            items={[
              %{
                label: "🌟 PRISMATIC SINGULARITY",
                href: "/singularity",
                description: "Transcendent consciousness interface - The ultimate convergence"
              },
              %{
                label: "LLM Hub",
                href: "/llm",
                description: "Browse and execute 27k+ prompts"
              },
              %{
                label: "Prompt IDE",
                href: "/prompt-ide",
                description: "Interactive prompt engineering & execution"
              },
              %{
                label: "Agent Registry",
                href: "/agents",
                description: "Real-time agent system dashboard"
              },
              %{
                label: "Agent Management",
                href: "/agents/management",
                description: "Create, configure, and manage agents"
              },
              %{
                label: "Agent Registry",
                href: "/agents",
                description: "Real-time agent system dashboard"
              },
              %{
                label: "Agent Management",
                href: "/agents/management",
                description: "Create, configure, and manage agents"
              },
              %{
                label: "Multi-Agent Chat",
                href: "/multi_agent_chat",
                description: "Interact with collaborating agents and LLMs (IRC-style live chat)"
              },
              %{
                label: "LLM IRC Demo",
                href: "/llm-irc-demo",
                description:
                  "Demonstration of IRC-style chat with real LLM providers and agent societies"
              },
              %{
                label: "Agent Societies",
                href: "/societies",
                description:
                  "Overview and governance of all agent societies (multi-agent organisms, coordination, resilience)"
              },
              %{
                label: "Validation Orchestrator",
                href: "/validation",
                description:
                  "Tri-modal validation system — coordinate Prolog, Lean4, Nabla agents, workflow and evidence dashboard"
              },
              %{label: "Blackboard System", href: "/blackboard", description: "Knowledge system"},
              %{
                label: "MCP Dashboard",
                href: "/mcp",
                description: "Model Context Protocol monitoring"
              },
              %{
                label: "Cognition Management",
                href: "/cognition",
                description: "Traits and modalities system"
              },
              %{
                label: "System Mirror",
                href: "/mirror",
                description: "System introspection and self-awareness"
              },
              %{label: "Concept Labs", href: "/labs", description: "Experimental cognitive models"},
              %{
                label: "Concept Apps",
                href: "/apps",
                description: "Production cognitive applications"
              }
            ]}
          />
          
    <!-- 5. Apps Dropdown -->
          <.nav_dropdown
            id="apps-dropdown"
            label="Apps"
            icon="squares-2x2"
            current_page={@current_page}
            badge="NEW"
            badge_color="green"
            items={[
              %{
                label: "Apps Catalog",
                href: "/apps",
                description: "Browse and launch all applications"
              },
              %{
                label: "Featured Apps",
                href: "/apps?featured=true",
                description: "Highlighted applications"
              },
              %{
                label: "Operations Apps",
                href: "/apps?capability=ops",
                description: "Operational task applications"
              },
              %{
                label: "Intelligence Apps",
                href: "/apps?capability=osint",
                description: "OSINT and analysis tools"
              },
              %{
                label: "Analytics Apps",
                href: "/apps?capability=analytics",
                description: "Data analysis applications"
              },
              %{
                label: "Monitoring Apps",
                href: "/apps?capability=monitoring",
                description: "System monitoring tools"
              }
            ]}
          />
          
    <!-- 6. Operations Dropdown -->
          <.nav_dropdown
            id="operations-dropdown"
            label="Operations"
            icon="shield-exclamation"
            current_page={@current_page}
            badge="OPS"
            badge_color="purple"
            items={[
              %{
                label: "Operations Dashboard",
                href: "/ops",
                description: "Monitor and manage operational tasks"
              },
              %{
                label: "White Ops",
                href: "/ops?taxonomy=white",
                description: "Intelligence gathering operations"
              },
              %{
                label: "Gray Ops",
                href: "/ops?taxonomy=gray",
                description: "Reconnaissance & OSINT operations"
              },
              %{
                label: "Tactical Ops",
                href: "/ops?taxonomy=tactical",
                description: "Field operations and immediate response"
              },
              %{
                label: "Strategic Ops",
                href: "/ops?taxonomy=strategic",
                description: "Long-term planning and coordination"
              },
              %{
                label: "Psychological Ops",
                href: "/ops?taxonomy=psychological",
                description: "Influence and behavioral operations"
              },
              %{
                label: "Cognitive Ops",
                href: "/ops?taxonomy=cognitive",
                description: "AI analysis and decision support"
              },
              %{
                label: "Black Ops",
                href: "/ops?taxonomy=black",
                description: "Covert and classified operations"
              }
            ]}
          />
          
    <!-- 6. Kernel Dropdown -->
          <.nav_dropdown
            id="kernel-dropdown"
            label="Kernel"
            icon="shield-check"
            current_page={@current_page}
            badge="AUTO"
            badge_color="green"
            items={[
              %{
                label: "Kernel Dashboard",
                href: "/kernel",
                description: "Self-healing kernel overview"
              },
              %{
                label: "🚀 AI Platform Integration",
                href: "/kernel/ai-platform",
                description: "Comprehensive AI system coordination and automation"
              },
              %{
                label: "Operations",
                href: "/kernel/operations",
                description: "Healing operations and history"
              },
              %{
                label: "Diagnostics",
                href: "/kernel/diagnostics",
                description: "System health analysis"
              },
              %{
                label: "System Health",
                href: "/system/health",
                description: "System-wide self-test, traffic lights, health dashboard"
              },
              %{
                label: "System Info",
                href: "/system/info",
                description: "Version, changelog, tests, coverage, and documentation"
              },
              %{
                label: "ADR Runner",
                href: "/adrs/run",
                description: "Pipeline for running and verifying ADRs with evidence"
              },
              %{
                label: "ADR Management",
                href: "/kernel/adr",
                description: "Architecture decision records"
              },
              %{
                label: "Settings",
                href: "/kernel/settings",
                description: "Kernel configuration"
              }
            ]}
          />
          
    <!-- 7. Platform Dropdown -->
          <.nav_dropdown
            id="platform-dropdown"
            label="Platform"
            icon="database"
            current_page={@current_page}
            items={[
              %{label: "Storage Adapters", href: "/adapters", description: "Manage all adapters"},
              %{
                label: "PostgreSQL",
                href: "/adapters/postgresql",
                description: "Relational database"
              },
              %{label: "MeiliSearch", href: "/adapters/meilisearch", description: "Full-text search"},
              %{
                label: "Health Checks",
                href: "/operations/health",
                description: "Infrastructure health"
              },
              %{
                label: "API Documentation",
                href: "/swaggerui",
                description: "OpenAPI Swagger documentation"
              }
            ]}
          />
          
    <!-- 8. Settings Dropdown -->
          <.nav_dropdown
            id="settings-dropdown"
            label="Settings"
            icon="cog"
            current_page={@current_page}
            items={[
              %{
                label: "System Configuration",
                href: "/settings/system",
                description: "System-wide settings"
              },
              %{
                label: "User Management",
                href: "/settings/users",
                description: "User accounts and roles"
              },
              %{
                label: "Security Settings",
                href: "/settings/security",
                description: "Security configuration"
              }
            ]}
          />
        </div>
        
    <!-- Right side actions -->
        <div class="hidden lg:flex lg:flex-1 lg:justify-end lg:items-center lg:gap-x-2">
          <!-- MCP Status Indicator -->
          <.mcp_status_indicator />

          <!-- Advanced Theme Management -->
          <PrismaticWeb.Components.ThemeManagement.advanced_theme_toggle
            id="main-nav-theme-toggle"
            size={:md}
          />

    <!-- Notifications -->
          <.notification_button id_prefix="main-nav" />

    <!-- Profile Dropdown -->
          <.profile_dropdown id_prefix="main-nav" current_user={@current_user} />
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
    <.link
      navigate={@href}
      class={[
        "flex items-center text-sm font-medium px-3 py-2.5 rounded-lg transition-all duration-200",
        if(active_page?(@current_page, @page),
          do:
            "text-indigo-600 dark:text-indigo-400 bg-indigo-50 dark:bg-indigo-900/50 border border-indigo-200 dark:border-indigo-700 shadow-sm",
          else:
            "text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-50 dark:hover:bg-gray-800"
        )
      ]}
    >
      {render_slot(@inner_block)}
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
  attr :badge, :string, default: nil
  attr :badge_color, :string, default: "blue"

  def nav_dropdown(assigns) do
    ~H"""
    <div class="relative">
      <!-- Clickable dropdown button -->
      <button
        type="button"
        phx-click={JS.toggle(to: "##{@id}-menu")}
        class="flex items-center text-sm font-medium px-3 py-2.5 rounded-lg transition-all duration-200 text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-50 dark:hover:bg-gray-800 focus:outline-none focus:ring-2 focus:ring-indigo-500 dark:focus:ring-indigo-400"
      >
        <span class="flex items-center">
          <.dropdown_icon icon={@icon} /> {@label}
          <%= if @badge do %>
            <span class={badge_classes(@badge_color)}>
              {@badge}
            </span>
          <% end %>
          <!-- Dropdown arrow -->
          <svg
            class="w-4 h-4 ml-1 transition-transform duration-200"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7">
            </path>
          </svg>
        </span>
      </button>
      
    <!-- Dropdown menu with JavaScript toggle -->
      <div id={"#{@id}-menu"} class="absolute left-0 top-full mt-2 w-80 hidden z-50">
        <div class="bg-white dark:bg-gray-800 divide-y divide-gray-100 dark:divide-gray-600 rounded-xl shadow-xl border border-gray-200 dark:border-gray-600">
          <div class="px-4 py-3 border-b border-gray-100 dark:border-gray-600">
            <span class="block text-sm font-semibold text-gray-900 dark:text-white">
              {@label} Navigation
            </span>
            <span class="block text-xs text-gray-500 dark:text-gray-400">
              Quick access to {String.downcase(@label)} features
            </span>
          </div>
          <ul class="py-2 max-h-96 overflow-y-auto">
            <%= for item <- @items do %>
              <li>
                <.link
                  navigate={item.href}
                  phx-click={JS.hide(to: "##{@id}-menu")}
                  class="block px-4 py-3 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200"
                >
                  <div class="flex flex-col">
                    <span class="font-medium">{item.label}</span>
                    <%= if Map.get(item, :description) do %>
                      <span class="text-xs text-gray-500 dark:text-gray-400 mt-0.5">
                        {item.description}
                      </span>
                    <% end %>
                  </div>
                </.link>
              </li>
            <% end %>
          </ul>
        </div>
      </div>
    </div>
    """
  end

  # Helper function to get primary route for each dropdown
  defp get_primary_route("Dashboard"), do: "/dashboard"
  defp get_primary_route("Intelligence"), do: "/osint/reports"
  defp get_primary_route("Legal"), do: "/legal/performance"
  defp get_primary_route("Enterprise"), do: "/enterprise/financial"
  defp get_primary_route("AI"), do: "/llm"
  defp get_primary_route("Platform"), do: "/adapters"
  defp get_primary_route("Settings"), do: "/settings/system"
  defp get_primary_route(_), do: "/dashboard"

  defp dropdown_icon(%{icon: "database"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-blue-500 dark:text-blue-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4"
      />
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "adjustments"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-green-500 dark:text-green-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 6V4m0 2a2 2 0 100 4m0-4a2 2 0 110 4m-6 8a2 2 0 100-4m0 4a2 2 0 100 4m0-4v2m0-6V4m6 6v10m6-2a2 2 0 100-4m0 4a2 2 0 100 4m0-4v2m0-6V4"
      />
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "chart-bar"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-purple-500 dark:text-purple-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
      />
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "search-circle"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-red-500 dark:text-red-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M8 16l2.879-2.879m0 0a3 3 0 104.243-4.242 3 3 0 00-4.243 4.242zM21 12a9 9 0 11-18 0 9 9 0 0118 0z"
      />
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "puzzle-piece"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-orange-500 dark:text-orange-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M11 4a2 2 0 114 0v1a1 1 0 001 1h3a1 1 0 011 1v3a1 1 0 01-1 1h-1a2 2 0 100 4h1a1 1 0 011 1v3a1 1 0 01-1 1h-3a1 1 0 01-1-1v-1a2 2 0 10-4 0v1a1 1 0 01-1 1H7a1 1 0 01-1-1v-3a1 1 0 011-1h1a2 2 0 100-4H7a1 1 0 01-1-1V7a1 1 0 011-1h3a1 1 0 001-1V4z"
      />
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "cog"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-gray-500 dark:text-gray-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.065 2.572c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.572 1.065c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.065-2.572c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z"
      />
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
      />
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "shield-check"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-green-500 dark:text-green-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
      />
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "shield-exclamation"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-purple-500 dark:text-purple-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 9v3.75m0-10.036A11.959 11.959 0 013.598 6 11.99 11.99 0 003 9.75c0 5.592 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.306-.21-2.571-.598-3.75A11.959 11.959 0 0112 2.964zm0 14.036h.01"
      />
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "users"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-cyan-500 dark:text-cyan-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197m13.5-9a2.5 2.5 0 11-5 0 2.5 2.5 0 015 0z"
      />
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "cpu-chip"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-indigo-500 dark:text-indigo-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M9 3v2m6-2v2M9 19v2m6-2v2M5 9H3m2 6H3m18-6h-2m2 6h-2M7 19h10a2 2 0 002-2V7a2 2 0 00-2-2H7a2 2 0 00-2 2v10a2 2 0 002 2zM9 9h6v6H9V9z"
      />
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "building-office"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-orange-500 dark:text-orange-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
      />
    </svg>
    """
  end

  defp dropdown_icon(%{icon: "squares-2x2"} = assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-green-500 dark:text-green-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M3 7v10a2 2 0 002 2h14a2 2 0 002-2V9a2 2 0 00-2-2H5a2 2 0 00-2-2z"
      />
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M8 5a2 2 0 012-2h4a2 2 0 012 2v2H8V5z"
      />
    </svg>
    """
  end

  defp dropdown_icon(assigns) do
    ~H"""
    <svg
      class="w-4 h-4 mr-2 text-gray-500 dark:text-gray-400"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 6v6m0 0v6m0-6h6m-6 0H6"
      />
    </svg>
    """
  end

  @doc """
  Renders the notification button with dropdown toggle.
  """
  attr :id_prefix, :string, default: ""

  @doc """
  MCP Status Indicator

  Displays real-time status of MCP coordination system:
  - Active Claude instances (green badge)
  - Running agents (blue badge)
  - Coordination alerts (red badge)

  Clicking navigates to full MCP dashboard.
  """
  def mcp_status_indicator(assigns) do
    # Load MCP stats from ETS table
    assigns =
      assigns
      |> assign(:instance_count, count_mcp_instances())
      |> assign(:agent_count, count_active_agents())
      |> assign(:alert_count, count_mcp_alerts())

    ~H"""
    <.link
      navigate="/mcp"
      class="relative p-2.5 text-gray-400 hover:text-gray-500 dark:hover:text-gray-300 focus:outline-none focus:ring-2 focus:ring-indigo-500 dark:focus:ring-indigo-400 focus:ring-offset-2 dark:focus:ring-offset-gray-900 transition-all duration-200 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-800 group"
      title="MCP Coordination Dashboard"
    >
      <span class="sr-only">MCP Status</span>
      <!-- Network/Coordination Icon -->
      <svg
        class="w-5 h-5 group-hover:text-indigo-500 transition-colors"
        fill="none"
        viewBox="0 0 24 24"
        stroke="currentColor"
      >
        <path
          stroke-linecap="round"
          stroke-linejoin="round"
          stroke-width="2"
          d="M8 9l3 3-3 3m5 0h3M5 20h14a2 2 0 002-2V6a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z"
        />
      </svg>

      <!-- Status Badges -->
      <div class="absolute -top-1 -right-1 flex flex-col gap-0.5">
        <!-- Instances badge (green) -->
        <%= if @instance_count > 0 do %>
          <span class="inline-flex items-center justify-center w-4 h-4 text-xs font-bold leading-none text-white bg-green-500 rounded-full">
            {@instance_count}
          </span>
        <% end %>

        <!-- Agents badge (blue) -->
        <%= if @agent_count > 0 do %>
          <span class="inline-flex items-center justify-center w-4 h-4 text-xs font-bold leading-none text-white bg-blue-500 rounded-full">
            {@agent_count}
          </span>
        <% end %>

        <!-- Alerts badge (red) -->
        <%= if @alert_count > 0 do %>
          <span class="inline-flex items-center justify-center w-4 h-4 text-xs font-bold leading-none text-white bg-red-500 rounded-full animate-pulse">
            {@alert_count}
          </span>
        <% end %>
      </div>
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
    # Count agents from blackboard "agents" frame
    case Prismatic.MCP.Blackboard.frame_stats("agents") do
      {:ok, stats} -> Map.get(stats, :total, 0)
      {:error, _} -> 0
    end
  rescue
    _ -> 0
  end

  defp count_mcp_alerts do
    # Count coordination alerts from blackboard
    case Prismatic.MCP.Blackboard.query("coordination",
           filter: %{"type" => "alert"},
           limit: 100
         ) do
      {:ok, entries} -> length(entries)
      {:error, _} -> 0
    end
  rescue
    _ -> 0
  end

  def notification_button(assigns) do
    assigns = assign(assigns, :dropdown_id, assigns[:id_prefix] || "notification-dropdown")

    ~H"""
    <button
      type="button"
      data-dropdown-toggle={@dropdown_id}
      class="relative p-2.5 text-gray-400 hover:text-gray-500 dark:hover:text-gray-300 focus:outline-none focus:ring-2 focus:ring-indigo-500 dark:focus:ring-indigo-400 focus:ring-offset-2 dark:focus:ring-offset-gray-900 transition-all duration-200 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-800"
    >
      <span class="sr-only">View notifications</span>
      <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
        <path d="M10 2a6 6 0 00-6 6v3.586l-.707.707A1 1 0 004 14h12a1 1 0 00.707-1.707L16 11.586V8a6 6 0 00-6-6zM10 18a3 3 0 01-3-3h6a3 3 0 01-3 3z">
        </path>
      </svg>
      <!-- Notification badge -->
      <span class="absolute top-1.5 right-1.5 inline-flex items-center justify-center px-1.5 py-0.5 text-xs font-bold leading-none text-red-100 bg-red-600 rounded-full">
        3
      </span>
    </button>
    """
  end

  attr :id_prefix, :string, default: ""
  attr :current_user, :map, default: nil

  def profile_dropdown(assigns) do
    assigns = assign(assigns, :dropdown_id, assigns[:id_prefix] || "user-dropdown")

    # Get user initials for avatar
    assigns = assign(assigns, :user_initials, get_user_initials(assigns[:current_user]))

    ~H"""
    <%= if @current_user do %>
      <div class="relative">
        <button
          type="button"
          data-dropdown-toggle={@dropdown_id}
          data-dropdown-placement="bottom-end"
          class="flex text-sm rounded-full focus:ring-4 focus:ring-indigo-300 dark:focus:ring-indigo-600 hover:bg-gray-50 dark:hover:bg-gray-800 p-1 transition-all duration-200"
        >
          <span class="sr-only">Open user menu</span>
          <div class="w-8 h-8 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-full flex items-center justify-center ring-2 ring-white dark:ring-gray-800">
            <span class="text-sm font-bold text-white"><%= @user_initials %></span>
          </div>
        </button>

        <!-- Enhanced Dropdown menu -->
        <div
          id={@dropdown_id}
          class="z-50 hidden my-4 text-base list-none bg-white divide-y divide-gray-100 rounded-xl shadow-xl dark:bg-gray-800 dark:divide-gray-600 border border-gray-200 dark:border-gray-600"
          data-popper-placement="bottom"
        >
          <div class="px-4 py-3">
            <span class="block text-sm text-gray-900 dark:text-white font-semibold">
              <%= @current_user.email %>
            </span>
            <span class="block text-xs text-gray-500 dark:text-gray-400 truncate mt-1">
              Authenticated
            </span>
          </div>
          <ul class="py-2" aria-labelledby="user-menu-button">
            <li>
              <.link
                navigate="/profile"
                class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200"
              >
                <div class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z"
                      clip-rule="evenodd"
                    >
                    </path>
                  </svg>
                  Profile Settings
                </div>
              </.link>
            </li>
            <li>
              <.link
                navigate="/preferences"
                class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200"
              >
                <div class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M11.49 3.17c-.38-1.56-2.6-1.56-2.98 0a1.532 1.532 0 01-2.286.948c-1.372-.836-2.942.734-2.106 2.106.54.886.061 2.042-.947 2.287-1.561.379-1.561 2.6 0 2.978a1.532 1.532 0 01.947 2.287c-.836 1.372.734 2.942 2.106 2.106a1.532 1.532 0 012.287.947c.379 1.561 2.6 1.561 2.978 0a1.533 1.533 0 012.287-.947c1.372.836 2.942-.734 2.106-2.106a1.533 1.533 0 01.947-2.287c1.561-.379 1.561-2.6 0-2.978a1.532 1.532 0 01-.947-2.287c.836-1.372-.734-2.942-2.106-2.106a1.532 1.532 0 01-2.287-.947zM10 13a3 3 0 100-6 3 3 0 000 6z"
                      clip-rule="evenodd"
                    >
                    </path>
                  </svg>
                  Preferences
                </div>
              </.link>
            </li>
          </ul>
          <div class="py-1">
            <.link
              href="/logout"
              method="delete"
              class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200"
            >
              <div class="flex items-center">
                <svg class="w-4 h-4 mr-2 text-red-400" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M3 3a1 1 0 00-1 1v12a1 1 0 102 0V4a1 1 0 00-1-1zm10.293 9.293a1 1 0 001.414 1.414l3-3a1 1 0 000-1.414l-3-3a1 1 0 10-1.414 1.414L14.586 9H7a1 1 0 100 2h7.586l-1.293 1.293z"
                    clip-rule="evenodd"
                  >
                  </path>
                </svg>
                Sign out
              </div>
            </.link>
          </div>
        </div>
      </div>
    <% else %>
      <.link
        navigate="/login"
        class="inline-flex items-center justify-center px-4 py-2 text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 rounded-lg transition-colors duration-200 shadow-sm hover:shadow-md"
      >
        <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M11 16l-4-4m0 0l4-4m-4 4h14m-5 4v1a3 3 0 01-3 3H6a3 3 0 01-3-3V7a3 3 0 013-3h7a3 3 0 013 3v1"
          />
        </svg>
        Sign In
      </.link>
    <% end %>
    """
  end

  defp get_user_initials(nil), do: "?"

  defp get_user_initials(user) do
    user.email
    |> String.split("@")
    |> List.first()
    |> String.at(0)
    |> String.upcase()
  end

  @doc """
  Renders the dark mode toggle button with proper Flowbite styling.
  """
  attr :id_prefix, :string, default: ""

  def dark_mode_toggle(assigns) do
    # Use predictable IDs that match the JavaScript hook expectations
    theme_prefix =
      if assigns[:id_prefix] && assigns[:id_prefix] != "",
        do: assigns[:id_prefix],
        else: "desktop"

    assigns = assign(assigns, :theme_prefix, theme_prefix)

    ~H"""
    <button
      id={"#{@theme_prefix}-theme-toggle"}
      phx-hook="ThemeToggle"
      data-id-prefix={@theme_prefix}
      type="button"
      class="text-gray-500 dark:text-gray-400 hover:bg-gray-100 dark:hover:bg-gray-700 focus:outline-none focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-700 rounded-lg text-sm p-2.5 transition-all duration-200"
    >
      <!-- Moon icon for dark mode toggle (shown in light mode) -->
      <svg
        id={"#{@theme_prefix}-theme-toggle-dark-icon"}
        class="w-5 h-5"
        fill="currentColor"
        viewBox="0 0 20 20"
        xmlns="http://www.w3.org/2000/svg"
      >
        <path d="M17.293 13.293A8 8 0 016.707 2.707a8.001 8.001 0 1010.586 10.586z"></path>
      </svg>
      <!-- Sun icon for light mode toggle (shown in dark mode) -->
      <svg
        id={"#{@theme_prefix}-theme-toggle-light-icon"}
        class="hidden w-5 h-5"
        fill="currentColor"
        viewBox="0 0 20 20"
        xmlns="http://www.w3.org/2000/svg"
      >
        <path
          d="M10 2a1 1 0 011 1v1a1 1 0 11-2 0V3a1 1 0 011-1zm4 8a4 4 0 11-8 0 4 4 0 018 0zm-.464 4.95l.707.707a1 1 0 001.414-1.414l-.707-.707a1 1 0 00-1.414 1.414zm2.12-10.607a1 1 0 010 1.414l-.706.707a1 1 0 11-1.414-1.414l.707-.707a1 1 0 011.414 0zM17 11a1 1 0 100-2h-1a1 1 0 100 2h1zm-7 4a1 1 0 011 1v1a1 1 0 11-2 0v-1a1 1 0 011-1zM5.05 6.464A1 1 0 106.465 5.05l-.708-.707a1 1 0 00-1.414 1.414l.707.707zm1.414 8.486l-.707.707a1 1 0 01-1.414-1.414l.707-.707a1 1 0 011.414 1.414zM4 11a1 1 0 100-2H3a1 1 0 000 2h1z"
          fill-rule="evenodd"
          clip-rule="evenodd"
        >
        </path>
      </svg>
    </button>
    """
  end

  attr :current_page, :atom, default: nil

  defp mobile_drawer(assigns) do
    ~H"""
    <div
      id="drawer-navigation"
      class="fixed top-0 left-0 z-40 w-64 h-screen p-4 overflow-y-auto transition-transform -translate-x-full bg-white dark:bg-gray-900 border-r border-gray-200 dark:border-gray-700"
      tabindex="-1"
    >
      <div class="flex items-center justify-between mb-5">
        <div class="flex items-center space-x-3">
          <div class="h-9 w-9 bg-gradient-to-br from-indigo-600 via-purple-600 to-blue-600 rounded-lg flex items-center justify-center shadow-lg">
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
              <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 9L12 13.5L16.5 9" />
            </svg>
          </div>
          <div class="flex flex-col">
            <span class="text-lg font-bold text-gray-900 dark:text-white leading-tight tracking-tight">
              Prismatic
            </span>
            <span class="text-xs font-medium text-gray-500 dark:text-gray-400 leading-tight uppercase tracking-wide">
              Storage Platform
            </span>
          </div>
        </div>
        <button
          type="button"
          data-drawer-hide="drawer-navigation"
          class="text-gray-400 bg-transparent hover:bg-gray-200 hover:text-gray-900 rounded-lg text-sm p-1.5 ml-auto inline-flex items-center dark:hover:bg-gray-600 dark:hover:text-white"
        >
          <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
              clip-rule="evenodd"
            >
            </path>
          </svg>
        </button>
      </div>
      
    <!-- Mobile Advanced Theme Toggle -->
      <div class="mb-4 p-3 bg-gray-50 dark:bg-gray-800 rounded-lg">
        <div class="flex items-center justify-between">
          <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Theme</span>
          <PrismaticWeb.Components.ThemeManagement.advanced_theme_toggle
            id="mobile-nav-theme-toggle"
            size={:sm}
          />
        </div>
      </div>

      <div class="py-4 space-y-2">
        <!-- Main Platform Features -->
        <div class="mb-4">
          <h3 class="text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-2">
            Main Platform
          </h3>
          <.mobile_nav_link href={~p"/dashboard"} current_page={@current_page} page={:dashboard}>
            📊 Dashboard
          </.mobile_nav_link>
          <.mobile_nav_link href={~p"/llm"} current_page={@current_page} page={:llm}>
            🤖 LLM Hub
          </.mobile_nav_link>
        </div>
        
    <!-- OSINT Intelligence -->
        <div class="mb-4">
          <h3 class="text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-2">
            OSINT Intelligence
          </h3>
          <.mobile_nav_link href={~p"/osint"} current_page={@current_page} page={:osint}>
            🔍 Intelligence Hub
          </.mobile_nav_link>
          <.mobile_nav_link
            href={~p"/osint/eu/providers"}
            current_page={@current_page}
            page={:osint_eu}
          >
            🇪🇺 EU Providers (27k)
          </.mobile_nav_link>
          <.mobile_nav_link href={~p"/osint/email"} current_page={@current_page} page={:osint_email}>
            ✉️ Email Investigation
          </.mobile_nav_link>
          <.mobile_nav_link
            href={~p"/osint/darkweb"}
            current_page={@current_page}
            page={:osint_darkweb}
          >
            🕸️ Dark Web Intel
          </.mobile_nav_link>
        </div>
        
    <!-- Storage & Enterprise -->
        <div class="mb-4">
          <h3 class="text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-2">
            Storage & Enterprise
          </h3>
          <.mobile_nav_link href={~p"/adapters"} current_page={@current_page} page={:adapters}>
            🔧 Storage Adapters
          </.mobile_nav_link>
          <.mobile_nav_link
            href={~p"/enterprise/consolidation"}
            current_page={@current_page}
            page={:enterprise}
          >
            🏢 Enterprise Suite
          </.mobile_nav_link>
          <.mobile_nav_link href={~p"/legal/performance"} current_page={@current_page} page={:legal}>
            ⚖️ Legal Performance
          </.mobile_nav_link>
        </div>
        
    <!-- Operations Suite -->
        <div class="mb-4">
          <h3 class="text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-2">
            Operations Suite
          </h3>
          <.mobile_nav_link href={~p"/ops"} current_page={@current_page} page={:ops}>
            🛡️ Operations Dashboard
          </.mobile_nav_link>
          <.mobile_nav_link
            href={~p"/ops?taxonomy=tactical"}
            current_page={@current_page}
            page={:ops_tactical}
          >
            🎯 Tactical Ops
          </.mobile_nav_link>
          <.mobile_nav_link
            href={~p"/ops?taxonomy=strategic"}
            current_page={@current_page}
            page={:ops_strategic}
          >
            🗺️ Strategic Ops
          </.mobile_nav_link>
        </div>
        
    <!-- Analytics & System -->
        <div class="mb-4">
          <h3 class="text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-2">
            Analytics & System
          </h3>
          <.mobile_nav_link
            href={~p"/analytics/operations"}
            current_page={@current_page}
            page={:analytics}
          >
            📈 Analytics
          </.mobile_nav_link>
          <.mobile_nav_link href={~p"/system/cpu"} current_page={@current_page} page={:system}>
            💻 System Health
          </.mobile_nav_link>
          <.mobile_nav_link href={~p"/agents"} current_page={@current_page} page={:agents}>
            👥 AI Agents
          </.mobile_nav_link>
          <.mobile_nav_link href={~p"/societies"} current_page={@current_page} page={:societies}>
            🤝 Agent Societies
          </.mobile_nav_link>
          <.mobile_nav_link href={~p"/kernel"} current_page={@current_page} page={:kernel}>
            🛡️ Self-Healing Kernel
          </.mobile_nav_link>
        </div>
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
    <.link
      navigate={@href}
      class={[
        "flex items-center px-3 py-2 text-sm font-medium rounded-lg transition-colors duration-200",
        if(active_page?(@current_page, @page),
          do: "text-indigo-600 dark:text-indigo-400 bg-indigo-50 dark:bg-indigo-900/50",
          else:
            "text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-50 dark:hover:bg-gray-800"
        )
      ]}
    >
      {render_slot(@inner_block)}
    </.link>
    """
  end

  defp active_page?(current_page, target_page) when current_page == target_page, do: true

  # Handle hierarchical page matching for sub-routes
  defp active_page?(:system, :system), do: true
  defp active_page?(:analytics, :analytics), do: true
  defp active_page?(:dashboard, :dashboard), do: true
  defp active_page?(:adapters, :adapters), do: true
  defp active_page?(:storage, :storage), do: true
  defp active_page?(:osint, :osint), do: true
  defp active_page?(:operations, :operations), do: true
  defp active_page?(:migrations, :migrations), do: true
  defp active_page?(:ai_assistant, :ai_assistant), do: true
  defp active_page?(:home, :home), do: true

  # Default case
  defp active_page?(_, _), do: false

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
          <.link
            navigate="/"
            class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-indigo-600 dark:text-gray-400 dark:hover:text-white"
          >
            <svg class="w-3 h-3 mr-2.5" fill="currentColor" viewBox="0 0 20 20">
              <path d="m19.707 9.293-2-2-7-7a1 1 0 0 0-1.414 0l-7 7-2 2a1 1 0 0 0 1.414 1.414L2 10.414V18a2 2 0 0 0 2 2h3a1 1 0 0 0 1-1v-4a1 1 0 0 1 1-1h2a1 1 0 0 1 1 1v4a1 1 0 0 0 1 1h3a2 2 0 0 0 2-2v-7.586l.293.293a1 1 0 0 0 1.414-1.414Z" />
            </svg>
            Home
          </.link>
        </li>
        <li>
          <div class="flex items-center">
            <svg class="w-3 h-3 text-gray-400 mx-1" fill="none" viewBox="0 0 6 10">
              <path
                stroke="currentColor"
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="m1 9 4-4-4-4"
              />
            </svg>
            <span class="ml-1 text-sm font-medium text-gray-500 md:ml-2 dark:text-gray-400">
              {Map.get(assigns, :page_title, "Page")}
            </span>
          </div>
        </li>
      </ol>
    </nav>
    """
  end

  @doc """
  Renders a navigation breadcrumb component with custom items.

  This component creates breadcrumb navigation based on a list of items.

  ## Examples

      <.nav_breadcrumb items={[
        %{label: "OSINT", href: "/osint"},
        %{label: "EU Providers", href: "/osint/eu/providers", current: true}
      ]} />

  ## Attributes

    * `items` (list) - A list of breadcrumb items, each with label, href, and optional current flag
  """
  def nav_breadcrumb(assigns) do
    ~H"""
    <nav class="flex mb-4" aria-label="Breadcrumb">
      <ol class="inline-flex items-center space-x-1 md:space-x-3">
        <li class="inline-flex items-center">
          <.link
            navigate="/"
            class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-indigo-600 dark:text-gray-400 dark:hover:text-white"
          >
            <svg class="w-3 h-3 mr-2.5" fill="currentColor" viewBox="0 0 20 20">
              <path d="M10.707 2.293a1 1 0 00-1.414 0l-7 7a1 1 0 001.414 1.414L4 10.414V17a1 1 0 001 1h2a1 1 0 001-1v-2a1 1 0 011-1h2a1 1 0 011 1v2a1 1 0 001 1h2a1 1 0 001-1v-6.586l.293.293a1 1 0 001.414-1.414l-7-7z">
              </path>
            </svg>
            Home
          </.link>
        </li>
        <%= for item <- @items do %>
          <li>
            <div class="flex items-center">
              <svg class="w-3 h-3 text-gray-400 mx-1" fill="none" viewBox="0 0 6 10">
                <path
                  stroke="currentColor"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="m1 9 4-4-4-4"
                />
              </svg>
              <%= if Map.get(item, :current, false) do %>
                <span class="ml-1 text-sm font-medium text-gray-500 md:ml-2 dark:text-gray-400">
                  {item.label}
                </span>
              <% else %>
                <.link
                  navigate={item.href}
                  class="ml-1 text-sm font-medium text-gray-700 hover:text-indigo-600 md:ml-2 dark:text-gray-400 dark:hover:text-white"
                >
                  {item.label}
                </.link>
              <% end %>
            </div>
          </li>
        <% end %>
      </ol>
    </nav>
    """
  end

  # Helper function for badge color classes
  defp badge_classes(color) do
    base = "inline-flex items-center justify-center px-2 py-0.5 ms-2 text-xs font-medium rounded"

    color_classes =
      case color do
        "red" ->
          "text-red-800 bg-red-100 dark:bg-red-900 dark:text-red-200"

        "blue" ->
          "text-blue-800 bg-blue-100 dark:bg-blue-900 dark:text-blue-200"

        "indigo" ->
          "text-indigo-800 bg-indigo-100 dark:bg-indigo-900 dark:text-indigo-200"

        "green" ->
          "text-green-800 bg-green-100 dark:bg-green-900 dark:text-green-200"

        "yellow" ->
          "text-yellow-800 bg-yellow-100 dark:bg-yellow-900 dark:text-yellow-200"

        "purple" ->
          "text-purple-800 bg-purple-100 dark:bg-purple-900 dark:text-purple-200"

        _ ->
          "text-gray-800 bg-gray-100 dark:bg-gray-900 dark:text-gray-200"
      end

    [base, color_classes]
  end

  @doc """
  Renders a dense cross-link navigation component for easy traversal.

  This component provides quick access to all major platform sections
  and can be included on any page for improved navigation.
  """
  attr :current_page, :atom, default: nil
  attr :class, :string, default: ""

  def cross_link_navigation(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm p-3 sm:p-4 mb-6",
      @class
    ]}>
      <div class="flex items-center justify-between mb-3">
        <h3 class="text-sm font-semibold text-gray-900 dark:text-white flex items-center">
          <svg
            class="w-4 h-4 mr-2 text-indigo-500"
            fill="none"
            viewBox="0 0 24 24"
            stroke="currentColor"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M13 10V3L4 14h7v7l9-11h-7z"
            />
          </svg>
          Quick Navigation
        </h3>
        <button class="text-xs text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 transition-colors duration-200">
          <svg class="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M12 5v.01M12 12v.01M12 19v.01M12 6a1 1 0 110-2 1 1 0 010 2zm0 7a1 1 0 110-2 1 1 0 010 2zm0 7a1 1 0 110-2 1 1 0 010 2z"
            />
          </svg>
        </button>
      </div>
      
    <!-- Responsive Grid: 3 cols on mobile, 4 on tablet, 6 on desktop, 8 on large screens -->
      <div class="grid grid-cols-3 sm:grid-cols-4 md:grid-cols-6 lg:grid-cols-6 xl:grid-cols-8 gap-2">
        <!-- Core Platform -->
        <.quick_nav_link href="/dashboard" icon="📊" label="Dashboard" current_page={@current_page} />
        <.quick_nav_link href="/system/cpu" icon="💻" label="System" current_page={@current_page} />
        <.quick_nav_link
          href="/analytics/operations"
          icon="📈"
          label="Analytics"
          current_page={@current_page}
        />
        
    <!-- Intelligence Suite -->
        <.quick_nav_link href="/dd" icon="🔍" label="Due Diligence" current_page={@current_page} />
        <.quick_nav_link
          href="/investigations"
          icon="🕵️"
          label="Investigations"
          current_page={@current_page}
        />
        <.quick_nav_link href="/osint" icon="🌐" label="OSINT Hub" current_page={@current_page} />
        
    <!-- AI & Automation -->
        <.quick_nav_link href="/llm" icon="🤖" label="AI Hub" current_page={@current_page} />
        <.quick_nav_link
          href="/prompt-ide"
          icon="⚡"
          label="Prompt IDE"
          current_page={@current_page}
        />
        <.quick_nav_link href="/agents" icon="👥" label="Agents" current_page={@current_page} />
        
    <!-- Enterprise Suite -->
        <.quick_nav_link
          href="/enterprise/financial"
          icon="💰"
          label="Financial"
          current_page={@current_page}
        />
        <.quick_nav_link
          href="/enterprise/risk"
          icon="⚠️"
          label="Risk"
          current_page={@current_page}
        />
        <.quick_nav_link
          href="/legal/performance"
          icon="⚖️"
          label="Legal"
          current_page={@current_page}
        />
        
    <!-- Platform Management -->
        <.quick_nav_link href="/adapters" icon="🔧" label="Storage" current_page={@current_page} />
        <.quick_nav_link href="/kernel" icon="🛡️" label="Kernel" current_page={@current_page} />
        <.quick_nav_link
          href="/blackboard"
          icon="🧠"
          label="Knowledge"
          current_page={@current_page}
        />
        <.quick_nav_link
          href="/settings/system"
          icon="⚙️"
          label="Settings"
          current_page={@current_page}
        />
      </div>
    </div>
    """
  end

  @doc """
  Renders a quick navigation link for the cross-link navigation.
  """
  attr :href, :string, required: true
  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :current_page, :atom, default: nil

  def quick_nav_link(assigns) do
    is_active = is_current_nav_page?(assigns.current_page, assigns.href)
    assigns = assign(assigns, :is_active, is_active)

    ~H"""
    <.link
      navigate={@href}
      class={[
        "flex flex-col items-center p-2 text-xs font-medium rounded-lg transition-all duration-200 group relative",
        if(@is_active,
          do:
            "text-indigo-600 dark:text-indigo-400 bg-indigo-50 dark:bg-indigo-900/50 ring-2 ring-indigo-200 dark:ring-indigo-700",
          else:
            "text-gray-600 dark:text-gray-400 hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-50 dark:hover:bg-gray-700"
        )
      ]}
    >
      <span class={[
        "text-base sm:text-lg mb-1 transition-transform duration-200",
        if(@is_active, do: "scale-110", else: "group-hover:scale-110")
      ]}>
        {@icon}
      </span>
      <span class="text-center leading-tight text-[10px] sm:text-xs">
        {@label}
      </span>
      <%= if @is_active do %>
        <div class="absolute -bottom-1 left-1/2 transform -translate-x-1/2 w-1 h-1 bg-indigo-500 rounded-full">
        </div>
      <% end %>
    </.link>
    """
  end

  # Helper function to determine if current page matches navigation link
  def is_current_nav_page?(current_page, href) do
    case {current_page, href} do
      {:dashboard, "/dashboard"} -> true
      {:system, "/system/cpu"} -> true
      {:analytics, "/analytics/operations"} -> true
      {:due_diligence, "/dd"} -> true
      {:investigations, "/investigations"} -> true
      {:osint, "/osint"} -> true
      {:osint_analyze, "/osint"} -> true
      {:llm, "/llm"} -> true
      {:prompt_ide, "/prompt-ide"} -> true
      {:agents, "/agents"} -> true
      {:enterprise_financial, "/enterprise/financial"} -> true
      {:enterprise_risk, "/enterprise/risk"} -> true
      {:legal, "/legal/performance"} -> true
      {:adapters, "/adapters"} -> true
      {:blackboard, "/blackboard"} -> true
      {:kernel, "/kernel"} -> true
      {:settings, "/settings/system"} -> true
      _ -> false
    end
  end

  @doc """
  Renders a contextual navigation sidebar for specific sections.

  This provides section-specific navigation that adapts based on the current area.
  """
  attr :section, :atom, required: true
  attr :current_page, :atom, default: nil
  attr :class, :string, default: ""

  def contextual_sidebar(assigns) do
    ~H"""
    <div class={[
      "w-64 bg-white dark:bg-gray-800 border-r border-gray-200 dark:border-gray-700 h-full overflow-y-auto",
      @class
    ]}>
      <div class="p-4">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          {section_title(@section)}
        </h2>

        <nav class="space-y-1">
          <%= for item <- get_section_navigation(@section) do %>
            <.link
              navigate={item.href}
              class={[
                "flex items-center px-3 py-2 text-sm font-medium rounded-lg transition-colors duration-200",
                if(item.current,
                  do: "text-indigo-600 dark:text-indigo-400 bg-indigo-50 dark:bg-indigo-900/50",
                  else:
                    "text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-50 dark:hover:bg-gray-800"
                )
              ]}
            >
              <span class="mr-3">{item.icon}</span>
              {item.label}
              <%= if Map.get(item, :badge) do %>
                <span class="ml-auto px-2 py-0.5 text-xs font-medium bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-400 rounded">
                  {item.badge}
                </span>
              <% end %>
            </.link>
          <% end %>
        </nav>
      </div>
    </div>
    """
  end

  # Section-specific navigation items
  defp get_section_navigation(:intelligence) do
    [
      %{href: "/dd", icon: "🔍", label: "Due Diligence", current: false},
      %{href: "/investigations", icon: "🕵️", label: "Investigations", current: false},
      %{href: "/osint", icon: "🌐", label: "OSINT Hub", current: false},
      %{href: "/osint/eu/providers", icon: "🇪🇺", label: "EU Providers", badge: "27k", current: false},
      %{href: "/osint/google-dorks", icon: "🔎", label: "Google Dorks", current: false},
      %{href: "/osint/link-analysis", icon: "🕸️", label: "Link Analysis", current: false}
    ]
  end

  defp get_section_navigation(:enterprise) do
    [
      %{href: "/enterprise/financial", icon: "💰", label: "Financial Intelligence", current: false},
      %{href: "/enterprise/revenue", icon: "📊", label: "Revenue Analytics", current: false},
      %{href: "/enterprise/risk", icon: "⚠️", label: "Risk Management", current: false},
      %{href: "/enterprise/market", icon: "📈", label: "Market Intelligence", current: false},
      %{href: "/enterprise/dependencies", icon: "🔗", label: "Dependencies", current: false}
    ]
  end

  defp get_section_navigation(:legal) do
    [
      %{href: "/legal/performance", icon: "📊", label: "Performance Analytics", current: false},
      %{href: "/legal/cases", icon: "📋", label: "Case Management", current: false},
      %{href: "/legal/compliance", icon: "✅", label: "Compliance Monitor", current: false},
      %{href: "/legal/documents", icon: "📄", label: "Document Analysis", current: false}
    ]
  end

  defp get_section_navigation(:ai) do
    [
      %{href: "/llm", icon: "🤖", label: "LLM Hub", current: false},
      %{href: "/prompt-ide", icon: "⚡", label: "Prompt IDE", current: false},
      %{href: "/agents", icon: "👥", label: "Agent Registry", current: false},
      %{href: "/agents/management", icon: "🎛️", label: "Agent Management", current: false},
      %{href: "/blackboard", icon: "🧠", label: "Knowledge System", current: false}
    ]
  end

  defp get_section_navigation(_), do: []

  defp section_title(:intelligence), do: "Intelligence & OSINT"
  defp section_title(:enterprise), do: "Enterprise Suite"
  defp section_title(:legal), do: "Legal Analytics"
  defp section_title(:ai), do: "AI Systems"
  defp section_title(_), do: "Navigation"
end
