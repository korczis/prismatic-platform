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
        <div class="lg:flex lg:items-center lg:gap-x-1">
          <!-- EXACTLY 7 MAIN DROPDOWNS (7±2 Principle) -->
          <!-- 1. Dashboard Dropdown -->
          <.nav_dropdown
            id="dashboard-dropdown"
            label="Dashboard"
            icon="chart-bar"
            current_page={@current_page}
            items={
              [
                %{label: "System Overview", href: "/dashboard", description: "Main system dashboard"},
                # TODO: Re-enable when CrossDomainDashboardLive infrastructure is ready
                # %{
                #   label: "Cross-Domain Integration",
                #   href: "/cross-domain",
                #   description: "Ultimate platform oversight and coordination"
                # },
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
                %{
                  label: "ML Analytics",
                  href: "/analytics/ml",
                  description: "Machine Learning metrics"
                },
                %{
                  label: "Data Science",
                  href: "/analytics/datascience",
                  description: "Data science workflows"
                },
                %{
                  label: "Predictive Analytics",
                  href: "/analytics/predictive",
                  description: "Predictive modeling"
                },
                %{
                  label: "BI Dashboard",
                  href: "/analytics/bi",
                  description: "Business Intelligence"
                },
                %{label: "Blackboard", href: "/blackboard", description: "Knowledge system"},
                %{
                  label: "Documentation & Testing",
                  href: "/blackboard/docs",
                  description: "Ex_docs, test results, coverage reports"
                }
              ]
            }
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
                label: "Investigations Dashboard ⭐ NEW",
                href: "/investigations",
                description: "Triple-verified investigation reports"
              },
              %{
                label: "Due Diligence (M&A Quick Scan)",
                href: "/dd",
                description: "48-hour M&A intelligence reports"
              },
              %{
                label: "Start Investigation",
                href: "/osint/investigate",
                description: "Begin new person investigation"
              },
              %{
                label: "Intelligence Hub",
                href: "/osint",
                description: "Main OSINT operations center"
              },
              %{
                label: "Graph Visualization",
                href: "/osint/graph",
                description: "Maltego-style entity graph"
              },
              %{
                label: "Link Analysis",
                href: "/osint/link-analysis",
                description: "Maltego-grade graph visualization"
              },
              %{
                label: "Czech Legal OSINT",
                href: "/osint/czech-legal",
                description: "Czech Republic legal intelligence"
              },
              %{
                label: "Email Analysis",
                href: "/osint/analyze/email",
                description: "Email-to-profile intelligence"
              },
              %{
                label: "Domain Analysis",
                href: "/osint/analyze/domain",
                description: "Domain intelligence and research"
              },
              %{
                label: "IP Analysis",
                href: "/osint/analyze/ip",
                description: "IP address intelligence"
              },
              %{
                label: "Social Media Analysis",
                href: "/osint/analyze/social",
                description: "Social media intelligence"
              },
              %{
                label: "Bulk Analysis",
                href: "/osint/analyze/bulk",
                description: "Batch intelligence operations"
              },
              %{
                label: "Google Dorks",
                href: "/osint/google-dorks",
                description: "Advanced Google search queries"
              },
              %{
                label: "EU OSINT Providers",
                href: "/osint/eu/providers",
                description: "27k European intelligence sources"
              },
              %{
                label: "Reports Center",
                href: "/osint/reports",
                description: "Comprehensive intelligence reports"
              },
              %{
                label: "Dark Web Intelligence",
                href: "/osint/darkweb",
                description: "Dark web monitoring and threats"
              }
            ]}
          />

    <!-- 3. Legal Dropdown -->
          <.nav_dropdown
            id="legal-dropdown"
            label="Legal"
            icon="shield-check"
            current_page={@current_page}
            items={[
              %{
                label: "Performance Analytics",
                href: "/legal/performance",
                description: "Legal performance dashboards"
              },
              %{label: "Case Management", href: "/legal/cases", description: "Legal case tracking"},
              %{
                label: "Compliance Monitor",
                href: "/legal/compliance",
                description: "Compliance monitoring"
              },
              %{
                label: "Document Analysis",
                href: "/legal/documents",
                description: "Legal document processing"
              }
            ]}
          />

    <!-- 4. Enterprise Dropdown -->
          <.nav_dropdown
            id="enterprise-dropdown"
            label="Enterprise"
            icon="building-office"
            current_page={@current_page}
            items={[
              %{
                label: "Consolidation Dashboard",
                href: "/enterprise/consolidation",
                description: "Enterprise system consolidation"
              },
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
              },
              %{
                label: "Dependencies Analysis",
                href: "/enterprise/dependencies",
                description: "System dependency mapping"
              }
            ]}
          />

    <!-- 5. AI Systems Dropdown -->
          <.nav_dropdown
            id="ai-systems-dropdown"
            label="AI"
            icon="cpu-chip"
            current_page={@current_page}
            badge="27k+"
            badge_color="indigo"
            items={[
              %{
                label: "Prompt Library",
                href: "/llm",
                description: "Browse and execute 27k+ prompts"
              },
              %{
                label: "Prompt IDE",
                href: "/prompt-ide",
                description: "Interactive prompt engineering & execution"
              },
              %{label: "LLM Hub", href: "/llm/hub", description: "Main LLM management interface"},
              %{
                label: "Conversations",
                href: "/llm/hub?view=conversations",
                description: "Chat interface and history"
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
                label: "Agent Coordination",
                href: "/agents/coordination",
                description: "Multi-agent task routing and orchestration"
              },
              %{
                label: "Agent Performance",
                href: "/agents/performance",
                description: "Advanced performance metrics and insights"
              },
              %{
                label: "IDE Workspace",
                href: "/ide",
                description: "Smalltalk-like IDE workspace"
              },
              %{label: "Blackboard System", href: "/blackboard", description: "Knowledge system"},
              %{
                label: "Blackboard Frames",
                href: "/blackboard/frames",
                description: "Frame-based knowledge representation"
              }
            ]}
          />

    <!-- 6. Platform Dropdown -->
          <.nav_dropdown
            id="platform-dropdown"
            label="Platform"
            icon="database"
            current_page={@current_page}
            items={[
              %{label: "Storage Adapters", href: "/adapters", description: "Manage all adapters"},
              %{
                label: "ETS In-Memory",
                href: "/adapters/ets",
                description: "High-performance caching"
              },
              %{
                label: "PostgreSQL",
                href: "/adapters/postgresql",
                description: "Relational database"
              },
              %{label: "MeiliSearch", href: "/adapters/meilisearch", description: "Full-text search"},
              %{label: "KuzuDB", href: "/adapters/kuzudb", description: "Graph database"},
              %{label: "Redis", href: "/adapters/redis", description: "Distributed cache"},
              %{label: "Migration Tools", href: "/migrations", description: "Data migrations"},
              %{
                label: "DevOps",
                href: "/operations/devops",
                description: "DevOps operations"
              },
              %{
                label: "Performance",
                href: "/operations/performance",
                description: "Performance monitoring"
              },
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

    <!-- 7. Settings Dropdown -->
          <.nav_dropdown
            id="settings-dropdown"
            label="Settings"
            icon="cog"
            current_page={@current_page}
            items={
              [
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
                },
                %{label: "Migration Tools", href: "/migrations", description: "Data migrations"},
                %{
                  label: "Health Checks",
                  href: "/operations/health",
                  description: "Infrastructure health"
                },
                %{label: "AI Assistant", href: "/flowbite-ai", description: "Intelligent assistance"}
                # TODO: Add Preferences when SettingsPreferencesLive is implemented
                # %{label: "Preferences", href: "/settings/preferences", description: "User preferences"}
              ]
            }
          />
        </div>

    <!-- Right side actions -->
        <div class="hidden lg:flex lg:flex-1 lg:justify-end lg:items-center lg:gap-x-2">
          <!-- Advanced Theme Management -->
          <PrismaticWeb.Components.ThemeManagement.advanced_theme_toggle
            id="main-nav-theme-toggle"
            size={:md}
          />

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
      <button
        type="button"
        id={"#{@id}-button"}
        data-dropdown-toggle={@id}
        aria-haspopup="true"
        aria-expanded="false"
        aria-controls={@id}
        phx-click={toggle_dropdown(@id)}
        class="flex items-center text-sm font-medium px-3 py-2.5 rounded-lg transition-all duration-200 text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-50 dark:hover:bg-gray-800 focus:outline-none focus:ring-2 focus:ring-indigo-500 dark:focus:ring-indigo-400 focus:ring-offset-2 dark:focus:ring-offset-gray-900"
        tabindex="0"
      >
        <span class="flex items-center">
          <.dropdown_icon icon={@icon} /> {@label}
          <%= if @badge do %>
            <span class={badge_classes(@badge_color)}>
              {@badge}
            </span>
          <% end %>
        </span>
        <svg
          class="w-4 h-4 ml-1 text-gray-400 dark:text-gray-500"
          fill="none"
          viewBox="0 0 24 24"
          stroke="currentColor"
        >
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
        </svg>
      </button>
      <div
        id={@id}
        data-dropdown-placement="bottom-start"
        class="absolute left-0 z-20 mt-2 w-80 origin-top-left rounded-xl shadow-xl bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-600 transition-all duration-150 ease-in-out scale-95 opacity-0 pointer-events-none hidden"
        role="menu"
        aria-labelledby={"#{@id}-button"}
        tabindex="-1"
      >
        <div class="py-2 text-sm text-gray-700 dark:text-gray-200">
          <%= for item <- @items do %>
            <.link
              navigate={item.href}
              class={[
                "block px-4 py-3 rounded-lg mx-2 first:mt-0 last:mb-0 group transition-colors duration-200 hover:bg-gray-50 dark:hover:bg-gray-700",
                if(@current_page == item[:page],
                  do: "bg-indigo-50 dark:bg-indigo-950 font-semibold",
                  else: ""
                )
              ]}
              role="menuitem"
              tabindex="-1"
            >
              <div class="flex flex-col">
                <span class="font-semibold text-gray-900 dark:text-white group-hover:text-indigo-600 dark:group-hover:text-indigo-400 transition-colors duration-200">
                  {item.label}
                </span>
                <span class="text-xs text-gray-500 dark:text-gray-400 mt-1 group-hover:text-gray-600 dark:group-hover:text-gray-300">
                  {item.description}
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

  def profile_dropdown(assigns) do
    assigns = assign(assigns, :dropdown_id, assigns[:id_prefix] || "user-dropdown")

    ~H"""
    <div class="relative">
      <button
        type="button"
        data-dropdown-toggle={@dropdown_id}
        data-dropdown-placement="bottom-end"
        class="flex text-sm rounded-full focus:ring-4 focus:ring-indigo-300 dark:focus:ring-indigo-600 hover:bg-gray-50 dark:hover:bg-gray-800 p-1 transition-all duration-200"
      >
        <span class="sr-only">Open user menu</span>
        <div class="w-8 h-8 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-full flex items-center justify-center ring-2 ring-white dark:ring-gray-800">
          <span class="text-sm font-bold text-white">A</span>
        </div>
      </button>

    <!-- Enhanced Dropdown menu -->
      <div
        id={@dropdown_id}
        class="z-50 hidden my-4 text-base list-none bg-white divide-y divide-gray-100 rounded-xl shadow-xl dark:bg-gray-800 dark:divide-gray-600 border border-gray-200 dark:border-gray-600"
        data-popper-placement="bottom"
      >
        <div class="px-4 py-3">
          <span class="block text-sm text-gray-900 dark:text-white font-semibold">Admin User</span>
          <span class="block text-sm text-gray-500 dark:text-gray-400 truncate">
            admin@prismatic.storage
          </span>
        </div>
        <ul class="py-2" aria-labelledby="user-menu-button">
          <li>
            <a
              href="#"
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
            </a>
          </li>
          <li>
            <a
              href="#"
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
            </a>
          </li>
          <li>
            <a
              href="#"
              class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200"
            >
              <div class="flex items-center">
                <svg class="w-4 h-4 mr-2 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M3 3a1 1 0 000 2v8a2 2 0 002 2h2.586l-1.293 1.293a1 1 0 101.414 1.414L10 15.414l2.293 2.293a1 1 0 001.414-1.414L12.414 15H15a2 2 0 002-2V5a1 1 0 100-2H3zm11.707 4.707a1 1 0 00-1.414-1.414L10 9.586 8.707 8.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                    clip-rule="evenodd"
                  >
                  </path>
                </svg>
                Activity Log
              </div>
            </a>
          </li>
        </ul>
        <div class="py-1">
          <a
            href="#"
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

  # Helper function for dropdown toggle using Phoenix.LiveView.JS
  defp toggle_dropdown(dropdown_id) do
    alias Phoenix.LiveView.JS

    # Toggle logic: if hidden class exists, show it; otherwise hide it
    [
      to: "##{dropdown_id}",
      in: {"ease-out duration-150", "opacity-0 scale-95", "opacity-100 scale-100"},
      out: {"ease-in duration-150", "opacity-100 scale-100", "opacity-0 scale-95"}
    ]
    |> JS.toggle()
    |> JS.toggle_class("hidden", to: "##{dropdown_id}")
    |> JS.toggle_class("pointer-events-none", to: "##{dropdown_id}")
  end
end
