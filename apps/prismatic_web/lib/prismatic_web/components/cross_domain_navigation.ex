defmodule PrismaticWeb.Components.CrossDomainNavigation do
  @moduledoc """
  Cross-domain navigation component for heavy cross-linking between all Prismatic systems.

  Provides intelligent navigation suggestions based on current context and user activity.
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  alias Phoenix.LiveView.JS

  @doc """
  Renders a comprehensive cross-domain navigation sidebar with contextual suggestions.
  """
  attr :current_page, :atom, required: true
  attr :current_path, :string, required: true
  attr :user_context, :map, default: %{}
  attr :show_suggestions, :boolean, default: true

  @spec cross_domain_sidebar(term()) :: term()
  def cross_domain_sidebar(assigns) do
    ~H"""
    <div
      class="fixed left-0 top-0 h-full w-80 bg-white dark:bg-gray-900 border-r border-gray-200 dark:border-gray-700 shadow-lg z-40 transform transition-transform duration-300 ease-in-out"
      id="cross-domain-sidebar"
    >
      <!-- Header -->
      <div class="p-6 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Platform Navigator</h2>
          <button
            phx-click={JS.add_class("hidden", to: "#cross-domain-sidebar")}
            class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
          >
            <.icon name="hero-x-mark" class="w-5 h-5" />
          </button>
        </div>
        <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">
          Intelligent cross-system navigation
        </p>
      </div>
      
    <!-- Current Context -->
      <div class="p-4 bg-blue-50 dark:bg-blue-900/20 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center space-x-2">
          <div class="w-2 h-2 bg-blue-500 rounded-full animate-pulse"></div>
          <span class="text-sm font-medium text-blue-900 dark:text-blue-300">
            Current: {format_current_page(@current_page)}
          </span>
        </div>
        <div class="text-xs text-blue-700 dark:text-blue-400 mt-1">
          {@current_path}
        </div>
      </div>
      
    <!-- Navigation Sections -->
      <div class="flex-1 overflow-y-auto">
        <!-- Core Systems -->
        <.navigation_section
          title="Core Systems"
          icon="hero-cpu-chip"
          current_page={@current_page}
          items={[
            %{name: "Dashboard", path: "/dashboard", icon: "hero-chart-bar", page: :dashboard},
            %{name: "System Health", path: "/system/cpu", icon: "hero-heart", page: :system},
            %{
              name: "Analytics",
              path: "/analytics/operations",
              icon: "hero-chart-pie",
              page: :analytics
            },
            %{name: "Adapters", path: "/adapters", icon: "hero-server-stack", page: :adapters}
          ]}
        />
        
    <!-- Intelligence Operations -->
        <.navigation_section
          title="Intelligence Operations"
          icon="hero-magnifying-glass"
          current_page={@current_page}
          items={[
            %{name: "OSINT Hub", path: "/osint", icon: "hero-eye", page: :osint},
            %{
              name: "Investigations",
              path: "/investigations",
              icon: "hero-document-magnifying-glass",
              page: :investigations
            },
            %{name: "Due Diligence", path: "/dd", icon: "hero-shield-check", page: :dd},
            %{
              name: "Google Dorks",
              path: "/osint/google-dorks",
              icon: "hero-magnifying-glass-plus",
              page: :google_dorks
            },
            %{
              name: "EU Providers",
              path: "/osint/eu/providers",
              icon: "hero-globe-europe-africa",
              page: :eu_providers
            }
          ]}
        />
        
    <!-- Agent Systems -->
        <.navigation_section
          title="Agent Systems"
          icon="hero-user-group"
          current_page={@current_page}
          items={[
            %{name: "Agent Registry", path: "/agents", icon: "hero-identification", page: :agents},
            %{name: "Societies", path: "/societies", icon: "hero-users", page: :societies},
            %{
              name: "Multi-Agent Chat",
              path: "/multi-agent-chat",
              icon: "hero-chat-bubble-left-right",
              page: :multi_agent_chat
            }
          ]}
        />
        
    <!-- Development Tools -->
        <.navigation_section
          title="Development Tools"
          icon="hero-code-bracket"
          current_page={@current_page}
          items={[
            %{name: "LLM Hub", path: "/llm", icon: "hero-cpu-chip", page: :llm},
            %{name: "Prompt IDE", path: "/prompt-ide", icon: "hero-command-line", page: :prompt_ide},
            %{
              name: "Blackboard",
              path: "/blackboard",
              icon: "hero-rectangle-stack",
              page: :blackboard
            },
            %{name: "Playground", path: "/playground", icon: "hero-beaker", page: :playground}
          ]}
        />
        
    <!-- Enterprise Intelligence -->
        <.navigation_section
          title="Enterprise Intelligence"
          icon="hero-building-office"
          current_page={@current_page}
          items={[
            %{
              name: "Enterprise",
              path: "/enterprise",
              icon: "hero-chart-bar-square",
              page: :enterprise
            },
            %{
              name: "Financial Intel",
              path: "/financial-intelligence/overview",
              icon: "hero-banknotes",
              page: :financial_intelligence
            },
            %{name: "Legal Performance", path: "/legal/performance", icon: "hero-scale", page: :legal}
          ]}
        />
        
    <!-- Contextual Suggestions -->
        <%= if @show_suggestions do %>
          <.contextual_suggestions current_page={@current_page} user_context={@user_context} />
        <% end %>
      </div>
      
    <!-- Footer Actions -->
      <div class="p-4 border-t border-gray-200 dark:border-gray-700">
        <div class="grid grid-cols-2 gap-2">
          <.link
            navigate="/settings/system"
            class="flex items-center justify-center px-3 py-2 text-xs font-medium text-gray-700 dark:text-gray-300 bg-gray-100 dark:bg-gray-800 rounded-lg hover:bg-gray-200 dark:hover:bg-gray-700 transition-colors"
          >
            <.icon name="hero-cog-6-tooth" class="w-4 h-4 mr-1" /> Settings
          </.link>
          <.link
            navigate="/dev/phoenix-dashboard"
            class="flex items-center justify-center px-3 py-2 text-xs font-medium text-gray-700 dark:text-gray-300 bg-gray-100 dark:bg-gray-800 rounded-lg hover:bg-gray-200 dark:hover:bg-gray-700 transition-colors"
          >
            <.icon name="hero-wrench-screwdriver" class="w-4 h-4 mr-1" /> Debug
          </.link>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Navigation section component for grouping related links.
  """
  attr :title, :string, required: true
  attr :icon, :string, required: true
  attr :current_page, :atom, required: true
  attr :items, :list, required: true

  @spec navigation_section(term()) :: term()
  def navigation_section(assigns) do
    ~H"""
    <div class="p-4 border-b border-gray-100 dark:border-gray-800">
      <div class="flex items-center space-x-2 mb-3">
        <.icon name={@icon} class="w-4 h-4 text-gray-500 dark:text-gray-400" />
        <h3 class="text-sm font-semibold text-gray-900 dark:text-white uppercase tracking-wide">
          {@title}
        </h3>
      </div>
      <div class="space-y-1">
        <%= for item <- @items do %>
          <.link
            navigate={item.path}
            class={[
              "flex items-center space-x-3 px-3 py-2 rounded-lg text-sm font-medium transition-all duration-200",
              if(@current_page == item.page,
                do: "bg-blue-100 dark:bg-blue-900/30 text-blue-900 dark:text-blue-300 border-l-4 border-blue-500",
                else:
                  "text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-800 hover:text-gray-900 dark:hover:text-white"
              )
            ]}
          >
            <.icon name={item.icon} class="w-4 h-4 flex-shrink-0" />
            <span class="truncate">{item.name}</span>
            <%= if @current_page == item.page do %>
              <div class="w-2 h-2 bg-blue-500 rounded-full ml-auto"></div>
            <% end %>
          </.link>
        <% end %>
      </div>
    </div>
    """
  end

  @doc """
  Contextual suggestions based on current page and user activity.
  """
  attr :current_page, :atom, required: true
  attr :user_context, :map, default: %{}

  @spec contextual_suggestions(term()) :: term()
  def contextual_suggestions(assigns) do
    suggestions = get_contextual_suggestions(assigns.current_page, assigns.user_context)
    assigns = assign(assigns, :suggestions, suggestions)

    ~H"""
    <%= if length(@suggestions) > 0 do %>
      <div class="p-4 border-b border-gray-100 dark:border-gray-800">
        <div class="flex items-center space-x-2 mb-3">
          <.icon name="hero-light-bulb" class="w-4 h-4 text-amber-500" />
          <h3 class="text-sm font-semibold text-gray-900 dark:text-white uppercase tracking-wide">
            Suggested Actions
          </h3>
        </div>
        <div class="space-y-2">
          <%= for suggestion <- @suggestions do %>
            <.link
              navigate={suggestion.path}
              class="block p-3 bg-amber-50 dark:bg-amber-900/20 border border-amber-200 dark:border-amber-800 rounded-lg hover:bg-amber-100 dark:hover:bg-amber-900/30 transition-colors"
            >
              <div class="flex items-start space-x-2">
                <.icon
                  name={suggestion.icon}
                  class="w-4 h-4 text-amber-600 dark:text-amber-400 mt-0.5 flex-shrink-0"
                />
                <div>
                  <div class="text-sm font-medium text-amber-900 dark:text-amber-300">
                    {suggestion.title}
                  </div>
                  <div class="text-xs text-amber-700 dark:text-amber-400 mt-1">
                    {suggestion.description}
                  </div>
                </div>
              </div>
            </.link>
          <% end %>
        </div>
      </div>
    <% end %>
    """
  end

  @doc """
  Quick action floating button for cross-domain navigation.
  """
  attr :current_page, :atom, required: true

  @spec cross_domain_fab(term()) :: term()
  def cross_domain_fab(assigns) do
    ~H"""
    <div class="fixed bottom-6 right-6 z-50">
      <div class="relative">
        <!-- Main FAB Button -->
        <button
          phx-click={JS.toggle_class("hidden", to: "#cross-domain-sidebar")}
          class="w-14 h-14 bg-blue-600 hover:bg-blue-700 text-white rounded-full shadow-lg hover:shadow-xl transition-all duration-300 flex items-center justify-center group"
          title="Open Platform Navigator"
        >
          <.icon name="hero-squares-2x2" class="w-6 h-6 group-hover:scale-110 transition-transform" />
        </button>
        
    <!-- Quick Actions Menu -->
        <div class="absolute bottom-16 right-0 space-y-2 opacity-0 group-hover:opacity-100 transition-opacity duration-200">
          <.quick_action_button
            path="/osint/analyze"
            icon="hero-magnifying-glass"
            label="Quick Analysis"
            color="emerald"
          />
          <.quick_action_button
            path="/agents"
            icon="hero-user-group"
            label="Agents"
            color="purple"
          />
          <.quick_action_button
            path="/dashboard"
            icon="hero-chart-bar"
            label="Dashboard"
            color="indigo"
          />
        </div>
      </div>
    </div>
    """
  end

  attr :path, :string, required: true
  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :color, :string, default: "blue"

  @spec quick_action_button(term()) :: term()
  def quick_action_button(assigns) do
    ~H"""
    <.link
      navigate={@path}
      class={[
        "flex items-center space-x-2 px-3 py-2 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 text-sm font-medium",
        "bg-#{@color}-600 hover:bg-#{@color}-700 text-white"
      ]}
      title={@label}
    >
      <.icon name={@icon} class="w-4 h-4" />
      <span class="whitespace-nowrap">{@label}</span>
    </.link>
    """
  end

  @doc """
  Information density widget showing key metrics from multiple systems.
  """
  attr :current_page, :atom, required: true
  attr :metrics, :map, default: %{}

  @spec cross_system_metrics(term()) :: term()
  def cross_system_metrics(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-4">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-sm font-semibold text-gray-900 dark:text-white">System Overview</h3>
        <.icon name="hero-chart-bar-square" class="w-4 h-4 text-gray-500 dark:text-gray-400" />
      </div>

      <div class="grid grid-cols-2 gap-3">
        <!-- Storage Metrics -->
        <div class="text-center p-2 bg-blue-50 dark:bg-blue-900/20 rounded">
          <div class="text-lg font-bold text-blue-600 dark:text-blue-400">
            {Map.get(@metrics, :active_adapters) || 0}
          </div>
          <div class="text-xs text-gray-600 dark:text-gray-400">Adapters</div>
        </div>
        
    <!-- Agent Metrics -->
        <div class="text-center p-2 bg-purple-50 dark:bg-purple-900/20 rounded">
          <div class="text-lg font-bold text-purple-600 dark:text-purple-400">
            {Map.get(@metrics, :active_agents) || 0}
          </div>
          <div class="text-xs text-gray-600 dark:text-gray-400">Agents</div>
        </div>
        
    <!-- OSINT Metrics -->
        <div class="text-center p-2 bg-emerald-50 dark:bg-emerald-900/20 rounded">
          <div class="text-lg font-bold text-emerald-600 dark:text-emerald-400">
            {Map.get(@metrics, :osint_reports) || 0}
          </div>
          <div class="text-xs text-gray-600 dark:text-gray-400">Reports</div>
        </div>
        
    <!-- Investigation Metrics -->
        <div class="text-center p-2 bg-amber-50 dark:bg-amber-900/20 rounded">
          <div class="text-lg font-bold text-amber-600 dark:text-amber-400">
            {Map.get(@metrics, :investigations) || 0}
          </div>
          <div class="text-xs text-gray-600 dark:text-gray-400">Cases</div>
        </div>
      </div>
      
    <!-- Quick Links -->
      <div class="mt-4 pt-3 border-t border-gray-200 dark:border-gray-700">
        <div class="flex flex-wrap gap-1">
          <.mini_link path="/dashboard" label="Dashboard" />
          <.mini_link path="/osint" label="OSINT" />
          <.mini_link path="/agents" label="Agents" />
          <.mini_link path="/investigations" label="Cases" />
        </div>
      </div>
    </div>
    """
  end

  attr :path, :string, required: true
  attr :label, :string, required: true

  @spec mini_link(term()) :: term()
  def mini_link(assigns) do
    ~H"""
    <.link
      navigate={@path}
      class="inline-flex items-center px-2 py-1 text-xs font-medium text-gray-600 dark:text-gray-400 bg-gray-100 dark:bg-gray-800 rounded hover:bg-gray-200 dark:hover:bg-gray-700 transition-colors"
    >
      {@label}
    </.link>
    """
  end

  @doc """
  Enhanced breadcrumb with cross-system context.
  """
  attr :current_page, :atom, required: true
  attr :current_path, :string, required: true
  attr :page_title, :string, required: true
  attr :show_cross_links, :boolean, default: true

  @spec enhanced_breadcrumb(term()) :: term()
  def enhanced_breadcrumb(assigns) do
    breadcrumb_items = build_breadcrumb_items(assigns.current_path, assigns.page_title)
    assigns = assign(assigns, :breadcrumb_items, breadcrumb_items)

    ~H"""
    <nav class="flex items-center space-x-2 text-sm" aria-label="Breadcrumb">
      <.link
        navigate="/"
        class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"
      >
        <.icon name="hero-home" class="w-4 h-4" />
      </.link>

      <%= for {item, index} <- Enum.with_index(@breadcrumb_items) do %>
        <.icon name="hero-chevron-right" class="w-4 h-4 text-gray-400" />
        <%= if index == length(@breadcrumb_items) - 1 do %>
          <span class="text-gray-900 dark:text-white font-medium">{item.name}</span>
        <% else %>
          <.link
            navigate={item.path}
            class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"
          >
            {item.name}
          </.link>
        <% end %>
      <% end %>

      <%= if @show_cross_links do %>
        <div class="ml-auto flex items-center space-x-2">
          <.cross_system_quick_links current_page={@current_page} />
        </div>
      <% end %>
    </nav>
    """
  end

  attr :current_page, :atom, required: true

  @spec cross_system_quick_links(term()) :: term()
  def cross_system_quick_links(assigns) do
    related_links = get_related_links(assigns.current_page)
    assigns = assign(assigns, :related_links, related_links)

    ~H"""
    <%= for link <- @related_links do %>
      <.link
        navigate={link.path}
        class="inline-flex items-center px-2 py-1 text-xs font-medium text-blue-600 dark:text-blue-400 bg-blue-50 dark:bg-blue-900/20 rounded hover:bg-blue-100 dark:hover:bg-blue-900/30 transition-colors"
        title={link.description}
      >
        <.icon name={link.icon} class="w-3 h-3 mr-1" />
        {link.name}
      </.link>
    <% end %>
    """
  end

  # Private helper functions

  defp format_current_page(:dashboard), do: "System Dashboard"
  defp format_current_page(:system), do: "System Health"
  defp format_current_page(:analytics), do: "Analytics"
  defp format_current_page(:osint), do: "OSINT Hub"
  defp format_current_page(:investigations), do: "Investigations"
  defp format_current_page(:agents), do: "Agent Registry"
  defp format_current_page(:societies), do: "Agent Societies"
  defp format_current_page(:enterprise), do: "Enterprise Intelligence"
  defp format_current_page(:legal), do: "Legal Analytics"
  defp format_current_page(:dd), do: "Due Diligence"
  defp format_current_page(:google_dorks), do: "Google Dorks"
  defp format_current_page(:eu_providers), do: "EU OSINT Providers"
  defp format_current_page(page), do: Phoenix.Naming.humanize(page)

  defp build_breadcrumb_items(path, page_title) do
    path
    |> String.split("/")
    |> Enum.reject(&(&1 == ""))
    |> Enum.reduce([], fn segment, acc ->
      parent_path =
        case acc do
          [] -> "/#{segment}"
          items -> "#{List.last(items).path}/#{segment}"
        end

      name =
        case segment do
          "osint" -> "OSINT"
          "dd" -> "Due Diligence"
          "eu" -> "EU"
          "google-dorks" -> "Google Dorks"
          segment -> Phoenix.Naming.humanize(segment)
        end

      acc ++ [%{name: name, path: parent_path}]
    end)
    |> case do
      [] ->
        [%{name: page_title, path: path}]

      items ->
        # Update last item with actual page title
        List.update_at(items, -1, &Map.put(&1, :name, page_title))
    end
  end

  defp get_contextual_suggestions(:dashboard, _context) do
    [
      %{
        title: "Check System Health",
        description: "Monitor CPU, memory, and storage",
        path: "/system/cpu",
        icon: "hero-heart"
      },
      %{
        title: "View Analytics",
        description: "Detailed performance analytics",
        path: "/analytics/operations",
        icon: "hero-chart-pie"
      },
      %{
        title: "Manage Adapters",
        description: "Configure storage adapters",
        path: "/adapters",
        icon: "hero-server-stack"
      }
    ]
  end

  defp get_contextual_suggestions(:osint, _context) do
    [
      %{
        title: "Start Investigation",
        description: "Begin new OSINT investigation",
        path: "/investigations",
        icon: "hero-document-magnifying-glass"
      },
      %{
        title: "Use Google Dorks",
        description: "Advanced search queries",
        path: "/osint/google-dorks",
        icon: "hero-magnifying-glass-plus"
      },
      %{
        title: "Check EU Providers",
        description: "27k+ OSINT data sources",
        path: "/osint/eu/providers",
        icon: "hero-globe-europe-africa"
      }
    ]
  end

  defp get_contextual_suggestions(:agents, _context) do
    [
      %{
        title: "Create Society",
        description: "Organize agents into societies",
        path: "/societies",
        icon: "hero-users"
      },
      %{
        title: "Multi-Agent Chat",
        description: "Coordinate multiple agents",
        path: "/multi-agent-chat",
        icon: "hero-chat-bubble-left-right"
      },
      %{
        title: "Agent Performance",
        description: "Monitor agent metrics",
        path: "/agents/performance",
        icon: "hero-chart-bar"
      }
    ]
  end

  defp get_contextual_suggestions(:investigations, _context) do
    [
      %{
        title: "OSINT Analysis",
        description: "Start new OSINT analysis",
        path: "/osint/analyze",
        icon: "hero-magnifying-glass"
      },
      %{
        title: "Due Diligence",
        description: "M&A investigation tools",
        path: "/dd",
        icon: "hero-shield-check"
      },
      %{
        title: "Deploy Agents",
        description: "Use agents for investigation",
        path: "/agents",
        icon: "hero-user-group"
      }
    ]
  end

  defp get_contextual_suggestions(:system, _context) do
    [
      %{
        title: "View Dashboard",
        description: "System overview and metrics",
        path: "/dashboard",
        icon: "hero-chart-bar"
      },
      %{
        title: "Analytics Deep Dive",
        description: "Detailed performance analysis",
        path: "/analytics/operations",
        icon: "hero-chart-pie"
      },
      %{
        title: "Adapter Management",
        description: "Configure storage systems",
        path: "/adapters",
        icon: "hero-server-stack"
      }
    ]
  end

  defp get_contextual_suggestions(_page, _context), do: []

  defp get_related_links(:dashboard) do
    [
      %{name: "Health", path: "/system/cpu", icon: "hero-heart", description: "System health monitoring"},
      %{name: "Analytics", path: "/analytics/operations", icon: "hero-chart-pie", description: "Performance analytics"}
    ]
  end

  defp get_related_links(:osint) do
    [
      %{
        name: "Investigate",
        path: "/investigations",
        icon: "hero-document-magnifying-glass",
        description: "Investigation management"
      },
      %{name: "Agents", path: "/agents", icon: "hero-user-group", description: "Deploy OSINT agents"}
    ]
  end

  defp get_related_links(:agents) do
    [
      %{name: "Societies", path: "/societies", icon: "hero-users", description: "Agent societies"},
      %{
        name: "Chat",
        path: "/multi-agent-chat",
        icon: "hero-chat-bubble-left-right",
        description: "Multi-agent coordination"
      }
    ]
  end

  defp get_related_links(:investigations) do
    [
      %{name: "OSINT", path: "/osint", icon: "hero-eye", description: "OSINT tools"},
      %{name: "DD", path: "/dd", icon: "hero-shield-check", description: "Due diligence"}
    ]
  end

  defp get_related_links(_page), do: []
end
