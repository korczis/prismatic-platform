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

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  alias Prismatic.MCP.Blackboard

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
  @topbar_link_active "text-white bg-white/10"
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

          <%!-- Primary Navigation Links with active states --%>
          <div class="hidden lg:flex items-center space-x-1">
            <.link
              navigate="/hub/dd"
              class={topbar_link_classes(assigns, "/hub/dd", [:dd, :due_diligence])}
            >
              <.icon name="hero-document-magnifying-glass" class="w-4 h-4" />
              <span>DD</span>
            </.link>
            <.link
              navigate="/hub/osint"
              class={topbar_link_classes(assigns, "/hub/osint", [:osint])}
            >
              <.icon name="hero-eye" class="w-4 h-4" />
              <span>OSINT</span>
            </.link>
            <.link
              navigate="/hub/perimeter"
              class={topbar_link_classes(assigns, "/hub/perimeter", [:perimeter, :perimeter_assets, :perimeter_compliance, :perimeter_easm])}
            >
              <.icon name="hero-shield-check" class="w-4 h-4" />
              <span>Perimeter</span>
            </.link>
            <.link
              navigate="/labs"
              class={topbar_link_classes(assigns, "/labs", [:labs])}
            >
              <.icon name="hero-beaker" class="w-4 h-4" />
              <span>Labs</span>
            </.link>
            <.link
              navigate="/hub/llm/dashboard"
              class={topbar_link_classes(assigns, "/hub/llm", [:llm])}
            >
              <.icon name="hero-cpu-chip" class="w-4 h-4" />
              <span>LLM</span>
            </.link>
            <.link
              navigate="/hub/ops/center"
              class={topbar_link_classes(assigns, "/hub/ops", [:ops, :ops_center])}
            >
              <.icon name="hero-cog-6-tooth" class="w-4 h-4" />
              <span>Ops</span>
            </.link>
            <.link
              navigate="/hub/health-dashboard"
              class={topbar_link_classes(assigns, "/hub/health-dashboard", [:health_dashboard, :observability, :telemetry])}
            >
              <.icon name="hero-heart" class="w-4 h-4" />
              <span>Health</span>
            </.link>
            <.link
              navigate="/hub/dashboard"
              class={topbar_link_classes(assigns, "/hub/dashboard", [:dashboard])}
            >
              <.icon name="hero-squares-2x2" class="w-4 h-4" />
              <span>Apps</span>
            </.link>
          </div>
          <%!-- Condensed nav for medium screens --%>
          <div class="hidden md:flex lg:hidden items-center space-x-1">
            <.link
              navigate="/hub/dd"
              class={topbar_link_classes(assigns, "/hub/dd", [:dd, :due_diligence])}
            >
              <.icon name="hero-document-magnifying-glass" class="w-4 h-4" />
              <span>DD</span>
            </.link>
            <.link
              navigate="/hub/osint"
              class={topbar_link_classes(assigns, "/hub/osint", [:osint])}
            >
              <.icon name="hero-eye" class="w-4 h-4" />
              <span>OSINT</span>
            </.link>
            <.link
              navigate="/hub/perimeter"
              class={topbar_link_classes(assigns, "/hub/perimeter", [:perimeter])}
            >
              <.icon name="hero-shield-check" class="w-4 h-4" />
              <span>Perimeter</span>
            </.link>
            <.link
              navigate="/hub/ops/center"
              class={topbar_link_classes(assigns, "/hub/ops", [:ops])}
            >
              <.icon name="hero-cog-6-tooth" class="w-4 h-4" />
              <span>Ops</span>
            </.link>
            <.link
              navigate="/hub/dashboard"
              class={topbar_link_classes(assigns, "/hub/dashboard", [:dashboard])}
            >
              <.icon name="hero-squares-2x2" class="w-4 h-4" />
              <span>Apps</span>
            </.link>
          </div>
        </div>

        <%!-- Right side controls --%>
        <div class="flex items-center gap-x-3">
          <%!-- MCP Status --%>
          <.mcp_status_indicator />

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
      navigate="/hub/mcp"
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
    {:ok, stats} = Blackboard.frame_stats("agents")
    Map.get(stats, :total, 0)
  rescue
    _ -> 0
  end

  defp count_mcp_alerts do
    {:ok, entries} =
      Blackboard.query("coordination",
        filter: %{"type" => "alert"},
        limit: 100
      )

    length(entries)
  rescue
    _ -> 0
  end

  # ---------------------------------------------------------------------------
  # Breadcrumbs
  # ---------------------------------------------------------------------------

  @doc """
  Renders automatic breadcrumb navigation.

  ## Examples

      <.auto_breadcrumb current_page={:dashboard} current_path="/dashboard" page_title="Dashboard" />
  """
  attr :current_page, :atom, required: true
  attr :current_path, :string, required: true
  attr :page_title, :string, required: true

  @spec auto_breadcrumb(term()) :: term()
  def auto_breadcrumb(assigns) do
    ~H"""
    <nav class="flex mb-4" aria-label="Breadcrumb">
      <ol class="inline-flex items-center space-x-1 md:space-x-3">
        <li class="inline-flex items-center">
          <.link
            navigate="/"
            class="inline-flex items-center text-sm font-medium text-gray-400 hover:text-white"
          >
            <svg class="w-3 h-3 mr-2.5" fill="currentColor" viewBox="0 0 20 20">
              <path d="m19.707 9.293-2-2-7-7a1 1 0 0 0-1.414 0l-7 7-2 2a1 1 0 0 0 1.414 1.414L2 10.414V18a2 2 0 0 0 2 2h3a1 1 0 0 0 1-1v-4a1 1 0 0 1 1-1h2a1 1 0 0 1 1 1v4a1 1 0 0 0 1 1h3a2 2 0 0 0 2-2v-7.586l.293.293a1 1 0 0 0 1.414-1.414Z" />
            </svg>
            Home
          </.link>
        </li>
        <li>
          <div class="flex items-center">
            <svg class="w-3 h-3 text-gray-500 mx-1" fill="none" viewBox="0 0 6 10">
              <path
                stroke="currentColor"
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="m1 9 4-4-4-4"
              />
            </svg>
            <span class="ml-1 text-sm font-medium text-gray-500 md:ml-2">
              {@page_title}
            </span>
          </div>
        </li>
      </ol>
    </nav>
    """
  end

  @doc """
  Renders breadcrumb navigation with custom items.

  ## Examples

      <.nav_breadcrumb items={[
        %{label: "OSINT", href: "/osint"},
        %{label: "EU Providers", href: "/osint/eu/providers", current: true}
      ]} />
  """
  attr :items, :list, required: true

  @spec nav_breadcrumb(term()) :: term()
  def nav_breadcrumb(assigns) do
    ~H"""
    <nav class="flex mb-4" aria-label="Breadcrumb">
      <ol class="inline-flex items-center space-x-1 md:space-x-3">
        <li class="inline-flex items-center">
          <.link
            navigate="/"
            class="inline-flex items-center text-sm font-medium text-gray-400 hover:text-white"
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
              <svg class="w-3 h-3 text-gray-500 mx-1" fill="none" viewBox="0 0 6 10">
                <path
                  stroke="currentColor"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="m1 9 4-4-4-4"
                />
              </svg>
              <%= if Map.get(item, :current, false) do %>
                <span class="ml-1 text-sm font-medium text-gray-500 md:ml-2">
                  {item.label}
                </span>
              <% else %>
                <.link
                  navigate={item.href}
                  class="ml-1 text-sm font-medium text-gray-400 hover:text-white md:ml-2"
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

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  @doc """
  Returns CSS classes for a topbar navigation link based on active state.

  Uses the same detection strategy as sidebar: `current_page` atom check
  with URI prefix fallback.
  """
  @spec topbar_link_classes(map(), String.t(), list(atom())) :: String.t()
  def topbar_link_classes(assigns, href_prefix, page_atoms) do
    current_page = assigns[:current_page]

    active? =
      if current_page && current_page in page_atoms do
        true
      else
        uri = assigns[:current_uri] || assigns[:current_route] || ""
        is_binary(uri) && uri != "" && String.starts_with?(uri, href_prefix)
      end

    if active? do
      "#{@topbar_link_base} #{@topbar_link_active}"
    else
      "#{@topbar_link_base} #{@topbar_link_inactive}"
    end
  end

  @doc false
  @spec get_user_initials(map() | nil) :: String.t()
  def get_user_initials(nil), do: "?"

  def get_user_initials(user) do
    user.email
    |> String.split("@")
    |> List.first()
    |> String.at(0)
    |> String.upcase()
  end
end
