# TACH:PROPERTY_OK - Phoenix component module, not a pure function module
# TACH:INTEGRATION_OK - Navigation rendering tested via LiveView integration tests
# DOCS:EXEMPT - Phoenix component module, public functions documented via @doc on key components
# ZERO:BARE_RESCUE_OK - MCP status helpers use defensive rescue for graceful degradation
# OTEL:EXEMPT - UI component module, telemetry handled at controller/LiveView level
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
  import PrismaticWeb.Nav, only: [smart_link: 1]

  alias Phoenix.LiveView.Rendered
  alias Prismatic.DocsPortal
  alias Prismatic.MCP.Blackboard
  alias PrismaticCore.Utils.EtsInfo
  alias PrismaticWeb.RoutingContext

  # ---------------------------------------------------------------------------
  # Main Navbar
  # ---------------------------------------------------------------------------

  @doc """
  Renders the main application navigation header.

  Unified navbar matching the promo site design with 4 Alpine.js dropdown groups:
  Platform (indigo), Developers (blue), Learn (emerald), Company (violet).
  Fixed positioning with backdrop blur.

  ## Examples

      <.main_navbar current_page={@current_page} />
      <.main_navbar current_page={@current_page} show_hamburger={false} />
  """
  attr :current_page, :atom, default: nil
  attr :class, :string, default: ""
  attr :current_user, :map, default: nil
  attr :show_hamburger, :boolean, default: true
  attr :locale, :string, default: "en"

  attr :live_session, :atom,
    default: nil,
    doc: "Current live_session atom; passed to smart_link/1 to avoid cross-session warnings."

  @topbar_link_base "flex items-center gap-1.5 px-2.5 py-2 text-sm font-medium rounded-md transition-colors"
  @topbar_link_active "text-white bg-indigo-600/20 ring-1 ring-indigo-500/30"
  @topbar_link_inactive "text-gray-400 hover:text-white hover:bg-white/5"

  @spec main_navbar(term()) :: term()
  def main_navbar(assigns) do
    assigns =
      assign(
        assigns,
        :dropdown_item_classes,
        "flex items-center gap-2.5 px-3 py-2 text-sm text-gray-300 hover:text-white hover:bg-white/5"
      )

    ~H"""
    <nav
      aria-label="Main navigation"
      x-data="{ mobileMenuOpen: false }"
      @click.outside="mobileMenuOpen = false"
      class={[
        "fixed top-0 z-50 w-full bg-gray-950/80 backdrop-blur-xl border-b border-gray-800",
        @class
      ]}
    >
      <div class="max-w-screen-xl flex flex-wrap items-center justify-between mx-auto px-4 h-16">
        <%!-- Left: Sidebar hamburger + Brand --%>
        <div class="flex items-center gap-3">
          <%!-- Hamburger for sidebar toggle (visible on small screens, only when sidebar exists) --%>
          <%= if @show_hamburger do %>
            <button
              data-drawer-target="sidebar-navigation"
              data-drawer-toggle="sidebar-navigation"
              aria-controls="sidebar-navigation"
              type="button"
              class="inline-flex items-center p-2.5 min-w-[44px] min-h-[44px] text-gray-400 rounded-lg sm:hidden hover:bg-white/5 focus:outline-none focus:ring-4 focus:ring-white/10"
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
          <% end %>

          <%!-- Brand (matches promo: white box + layered-lines SVG) --%>
          <.smart_link from={assigns[:live_session]} navigate={~p"/"} class="flex items-center space-x-3 group">
            <div class="w-8 h-8 bg-white rounded-lg flex items-center justify-center">
              <svg class="w-5 h-5 text-gray-950" fill="currentColor" viewBox="0 0 24 24">
                <path d="M12 2L2 7l10 5 10-5-10-5zM2 17l10 5 10-5M2 12l10 5 10-5" />
              </svg>
            </div>
            <span class="text-lg font-bold tracking-tight text-white">Prismatic</span>
          </.smart_link>
        </div>

        <%!-- Right side controls --%>
        <div class="flex items-center lg:order-2 gap-2">
          <%!-- MCP Status --%>
          <.mcp_status_indicator />

          <%!-- GitHub Link (matches promo styling) --%>
          <a
            href="https://github.com/korczis/prismatic-platform"
            target="_blank"
            rel="noopener noreferrer"
            class="hidden sm:inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-gray-400 hover:text-white bg-gray-800/50 hover:bg-gray-800 rounded-lg border border-gray-700 transition-colors"
            title="View on GitHub"
          >
            <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 24 24">
              <path d="M12 0C5.37 0 0 5.37 0 12c0 5.31 3.435 9.795 8.205 11.385.6.105.825-.255.825-.57 0-.285-.015-1.23-.015-2.235-3.015.555-3.795-.735-4.035-1.41-.135-.345-.72-1.41-1.23-1.695-.42-.225-1.02-.78-.015-.795.945-.015 1.62.87 1.845 1.23 1.08 1.815 2.805 1.305 3.495.99.105-.78.42-1.305.765-1.605-2.67-.3-5.46-1.335-5.46-5.925 0-1.305.465-2.385 1.23-3.225-.12-.3-.54-1.53.12-3.18 0 0 1.005-.315 3.3 1.23.96-.27 1.98-.405 3-.405s2.04.135 3 .405c2.295-1.56 3.3-1.23 3.3-1.23.66 1.65.24 2.88.12 3.18.765.84 1.23 1.905 1.23 3.225 0 4.605-2.805 5.625-5.475 5.925.435.375.81 1.095.81 2.22 0 1.605-.015 2.895-.015 3.3 0 .315.225.69.825.57A12.02 12.02 0 0024 12c0-6.63-5.37-12-12-12z" />
            </svg>
            GitHub
          </a>

          <%!-- Version Badge (links to changelog) --%>
          <.smart_link
            from={assigns[:live_session]}
            navigate={~p"/hub/commits"}
            class="hidden md:inline-flex items-center px-2.5 py-1 text-xs font-semibold text-emerald-400 bg-emerald-900/20 hover:bg-emerald-900/30 rounded-full border border-emerald-500/20 transition-colors"
            title="View changelog"
          >
            {Prismatic.Version.to_display()}
          </.smart_link>

          <%!-- Language Switcher --%>
          <.locale_switcher locale={@locale} />

          <%!-- User / Sign In --%>
          <%= if @current_user do %>
            <div class="flex items-center gap-x-2">
              <div class="h-8 w-8 bg-gradient-to-br from-red-500 to-red-700 rounded-full flex items-center justify-center ring-2 ring-gray-950">
                <span class="text-sm font-bold text-white">
                  {get_user_initials(@current_user)}
                </span>
              </div>
              <.smart_link
                from={assigns[:live_session]}
                href="/logout"
                method="delete"
                class="text-sm text-gray-400 hover:text-white transition-colors"
              >
                Sign out
              </.smart_link>
            </div>
          <% else %>
            <.smart_link
              from={assigns[:live_session]}
              navigate={~p"/login"}
              class="inline-flex items-center px-3 py-1.5 text-sm font-semibold uppercase tracking-wider text-gray-950 bg-white hover:bg-gray-100 rounded-lg transition-colors"
            >
              Sign In
            </.smart_link>
          <% end %>

          <%!-- Mobile navbar menu button (visible when no sidebar, hidden when sidebar exists) --%>
          <button
            @click="mobileMenuOpen = !mobileMenuOpen"
            type="button"
            aria-controls="navbar-menu"
            x-bind:aria-expanded="mobileMenuOpen"
            class={[
              "inline-flex items-center p-2.5 min-w-[44px] min-h-[44px] justify-center text-sm text-gray-400 rounded-lg lg:hidden hover:bg-white/5 focus:outline-none focus:ring-4 focus:ring-white/10",
              (@show_hamburger && "sm:hidden") || ""
            ]}
          >
            <span class="sr-only">Open main menu</span>
            <svg class="w-5 h-5" fill="none" viewBox="0 0 17 14">
              <path
                stroke="currentColor"
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M1 1h15M1 7h15M1 13h15"
              />
            </svg>
          </button>
        </div>

        <%!-- Navigation Menu - 4 Dropdown Groups (matches promo site) --%>
        <%!-- Class-based responsive show/hide. `x-show` was causing inline
             `display: none` to override `lg:!flex` and hide dropdowns on
             desktop. Mobile toggles via :class binding only. --%>
        <div
          class="items-center justify-between w-full lg:w-auto lg:order-1 lg:!flex"
          x-bind:class="mobileMenuOpen ? '!flex' : 'hidden'"
          x-cloak
          id="navbar-menu"
        >
          <ul class="flex flex-col p-4 lg:p-0 mt-4 font-medium rounded-lg bg-gray-900 lg:space-x-0.5 lg:flex-row lg:mt-0 lg:border-0 lg:bg-transparent border-gray-800 text-sm">
            <%!-- Platform dropdown (indigo) --%>
            <li class="relative" x-data="{ open: false }">
              <button
                @click="open = !open"
                @click.outside="open = false"
                aria-expanded="false"
                aria-label="Platform menu"
                x-bind:aria-expanded="open"
                class={platform_group_classes(assigns)}
              >
                <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19.428 15.428a2 2 0 00-1.022-.547l-2.387-.477a6 6 0 00-3.86.517l-.318.158a6 6 0 01-3.86.517L6.05 15.21a2 2 0 00-1.806.547M8 4h8l-1 1v5.172a2 2 0 00.586 1.414l5 5c1.26 1.26.367 3.414-1.415 3.414H4.828c-1.782 0-2.674-2.154-1.414-3.414l5-5A2 2 0 009 10.172V5L8 4z"
                  />
                </svg>
                Platform
                <svg
                  class="w-3 h-3 transition-transform"
                  x-bind:class="open ? 'rotate-180' : ''"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 9l-7 7-7-7"
                  />
                </svg>
              </button>
              <div
                x-show="open"
                x-transition:enter="transition ease-out duration-100"
                x-transition:enter-start="opacity-0 scale-95"
                x-transition:enter-end="opacity-100 scale-100"
                x-transition:leave="transition ease-in duration-75"
                x-transition:leave-start="opacity-100 scale-100"
                x-transition:leave-end="opacity-0 scale-95"
                class="absolute left-0 mt-2 w-56 max-w-[calc(100vw-1rem)] max-h-[calc(100vh-5rem)] overflow-y-auto bg-gray-900 rounded-xl shadow-2xl border border-white/10 py-2 z-50"
                x-cloak
              >
                <div class="px-3 py-1.5 text-xs font-semibold text-gray-500 uppercase tracking-wider">
                  Intelligence
                </div>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/dd"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-indigo-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                    />
                  </svg>
                  Due Diligence
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/osint"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-blue-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
                    />
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
                    />
                  </svg>
                  OSINT
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/labs"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-purple-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9.75 3.104v5.714a2.25 2.25 0 01-.659 1.591L5 14.5M9.75 3.104c-.251.023-.501.05-.75.082m.75-.082a24.301 24.301 0 014.5 0m0 0v5.714a2.25 2.25 0 00.659 1.591L19 14.5m0 0l-1.47 4.409a2.25 2.25 0 01-2.133 1.541H8.603a2.25 2.25 0 01-2.134-1.541L5 14.5m14 0H5"
                    />
                  </svg>
                  Interactive Labs
                </.smart_link>
                <div class="my-1.5 border-t border-white/5"></div>
                <div class="px-3 py-1.5 text-xs font-semibold text-gray-500 uppercase tracking-wider">
                  Ecosystem
                </div>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/dashboard"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-sky-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M4 6a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2H6a2 2 0 01-2-2V6zM14 6a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2h-2a2 2 0 01-2-2V6zM4 16a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2H6a2 2 0 01-2-2v-2zM14 16a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2h-2a2 2 0 01-2-2v-2z"
                    />
                  </svg>
                  Apps
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/perimeter"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-emerald-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                    />
                  </svg>
                  Perimeter (EASM)
                </.smart_link>
                <div class="my-1.5 border-t border-white/5"></div>
                <div class="px-3 py-1.5 text-xs font-semibold text-gray-500 uppercase tracking-wider">
                  Operations
                </div>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/mcp"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-cyan-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M8 9l3 3-3 3m5 0h3M5 20h14a2 2 0 002-2V6a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z"
                    />
                  </svg>
                  MCP Dashboard
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/ops/center"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-amber-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.066 2.573c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.573 1.066c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.066-2.573c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z"
                    />
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
                    />
                  </svg>
                  Ops Center
                </.smart_link>
                <.smart_link
                  from={assigns[:live_session]}
                  navigate={~p"/hub/health-dashboard"}
                  class={@dropdown_item_classes}
                >
                  <svg class="w-4 h-4 text-rose-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M4.318 6.318a4.5 4.5 0 000 6.364L12 20.364l7.682-7.682a4.5 4.5 0 00-6.364-6.364L12 7.636l-1.318-1.318a4.5 4.5 0 00-6.364 0z"
                    />
                  </svg>
                  Health
                </.smart_link>
                <.smart_link
                  from={assigns[:live_session]}
                  navigate={~p"/hub/health/platform"}
                  class={@dropdown_item_classes}
                >
                  <svg class="w-4 h-4 text-blue-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                    />
                  </svg>
                  Platform Health
                </.smart_link>
              </div>
            </li>

            <%!-- Developers dropdown (blue) --%>
            <li class="relative" x-data="{ open: false }">
              <button
                @click="open = !open"
                @click.outside="open = false"
                aria-expanded="false"
                aria-label="Developers menu"
                x-bind:aria-expanded="open"
                class={developers_group_classes(assigns)}
              >
                <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M10 20l4-16m4 4l4 4-4 4M6 16l-4-4 4-4"
                  />
                </svg>
                Developers
                <svg
                  class="w-3 h-3 transition-transform"
                  x-bind:class="open ? 'rotate-180' : ''"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 9l-7 7-7-7"
                  />
                </svg>
              </button>
              <div
                x-show="open"
                x-transition:enter="transition ease-out duration-100"
                x-transition:enter-start="opacity-0 scale-95"
                x-transition:enter-end="opacity-100 scale-100"
                x-transition:leave="transition ease-in duration-75"
                x-transition:leave-start="opacity-100 scale-100"
                x-transition:leave-end="opacity-0 scale-95"
                class="absolute left-0 mt-2 w-52 max-w-[calc(100vw-1rem)] max-h-[calc(100vh-5rem)] overflow-y-auto bg-gray-900 rounded-xl shadow-2xl border border-white/10 py-2 z-50"
                x-cloak
              >
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/dashboard"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-blue-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6"
                    />
                  </svg>
                  Developer Hub
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/agents"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-violet-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"
                    />
                  </svg>
                  Agents
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/api"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-teal-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M8 9l3 3-3 3m5 0h3M5 20h14a2 2 0 002-2V6a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z"
                    />
                  </svg>
                  API Reference
                </.smart_link>
                <%!--
                  Developer documentation portal (ExDoc static HTML). Static
                  multi-page site, not a LiveView route, so this uses a plain
                  `href=` (smart_link's :href branch renders a bare <a>, no
                  navigate=/patch= client-side routing) per the ADR
                  (.aiad/prompts/exdoc-docs-portal/ADR-2026-07-12-exdoc-docs-portal.md).
                  Visibility is gated on Prismatic.DocsPortal.enabled?/0, the
                  same runtime flag PrismaticWeb.Plugs.ExDocStatic checks
                  server-side, so the link and the route can never drift out
                  of sync. The server-side plug remains the authoritative
                  access-control check (auth/guest gating happens there, not
                  here) — this component doesn't have easy access to the
                  current live_session's auth assigns, so a logged-out user
                  may see the link and get redirected to /login on click,
                  which is acceptable per mission prompt 05 §8.3.
                --%>
                <.smart_link
                  :if={DocsPortal.enabled?()}
                  href={DocsPortal.web_path()}
                  class={@dropdown_item_classes}
                >
                  <svg class="w-4 h-4 text-fuchsia-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 6.042A8.967 8.967 0 006 3.75c-1.052 0-2.062.18-3 .512v14.25A8.987 8.987 0 016 18c2.305 0 4.408.867 6 2.292m0-14.25a8.966 8.966 0 016-2.292c1.052 0 2.062.18 3 .512v14.25A8.987 8.987 0 0018 18a8.967 8.967 0 00-6 2.292m0-14.25v14.25"
                    />
                  </svg>
                  Dokumentace pro vývojáře
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/ide-revamped"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-purple-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M10 20l4-16m4 4l4 4-4 4M6 16l-4-4 4-4"
                    />
                  </svg>
                  IDE
                </.smart_link>
                <div class="my-1.5 border-t border-white/5"></div>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/prompts"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-blue-300 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
                    />
                  </svg>
                  Prompts
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/llm"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-cyan-300 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9.663 17h4.673M12 3v1m6.364 1.636l-.707.707M21 12h-1M4 12H3m3.343-5.657l-.707-.707m2.828 9.9a5 5 0 117.072 0l-.548.547A3.374 3.374 0 0014 18.469V19a2 2 0 11-4 0v-.531c0-.895-.356-1.754-.988-2.386l-.548-.547z"
                    />
                  </svg>
                  LLM Tools
                </.smart_link>
                <.smart_link
                  from={assigns[:live_session]}
                  navigate={~p"/hub/analytics/dashboard"}
                  class={@dropdown_item_classes}
                >
                  <svg class="w-4 h-4 text-orange-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                    />
                  </svg>
                  Analytics
                </.smart_link>
              </div>
            </li>

            <%!-- Learn dropdown (emerald) --%>
            <li class="relative" x-data="{ open: false }">
              <button
                @click="open = !open"
                @click.outside="open = false"
                aria-expanded="false"
                aria-label="Learn menu"
                x-bind:aria-expanded="open"
                class={learn_group_classes(assigns)}
              >
                <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
                  />
                </svg>
                Learn
                <svg
                  class="w-3 h-3 transition-transform"
                  x-bind:class="open ? 'rotate-180' : ''"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 9l-7 7-7-7"
                  />
                </svg>
              </button>
              <div
                x-show="open"
                x-transition:enter="transition ease-out duration-100"
                x-transition:enter-start="opacity-0 scale-95"
                x-transition:enter-end="opacity-100 scale-100"
                x-transition:leave="transition ease-in duration-75"
                x-transition:leave-start="opacity-100 scale-100"
                x-transition:leave-end="opacity-0 scale-95"
                class="absolute left-0 mt-2 w-52 max-w-[calc(100vw-1rem)] max-h-[calc(100vh-5rem)] overflow-y-auto bg-gray-900 rounded-xl shadow-2xl border border-white/10 py-2 z-50"
                x-cloak
              >
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/academy"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-emerald-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 14l9-5-9-5-9 5 9 5z" />
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 14l6.16-3.422a12.083 12.083 0 01.665 6.479A11.952 11.952 0 0012 20.055a11.952 11.952 0 00-6.824-2.998 12.078 12.078 0 01.665-6.479L12 14z"
                    />
                  </svg>
                  Academy
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/glossary"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-teal-300 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
                    />
                  </svg>
                  Glossary
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/blog"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-cyan-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M19 20H5a2 2 0 01-2-2V6a2 2 0 012-2h10a2 2 0 012 2v1m2 13a2 2 0 01-2-2V7m2 13a2 2 0 002-2V9a2 2 0 00-2-2h-2m-4-3H9M7 16h6M7 8h6v4H7V8z"
                    />
                  </svg>
                  Blog
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/investigations"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-green-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                    />
                  </svg>
                  Investigations
                </.smart_link>
                <div class="my-1.5 border-t border-white/5"></div>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/blackboard"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-emerald-300 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10"
                    />
                  </svg>
                  Blackboard
                </.smart_link>
              </div>
            </li>

            <%!-- Company dropdown (violet) --%>
            <li class="relative" x-data="{ open: false }">
              <button
                @click="open = !open"
                @click.outside="open = false"
                aria-expanded="false"
                aria-label="System menu"
                x-bind:aria-expanded="open"
                class={company_group_classes(assigns)}
              >
                <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                  />
                </svg>
                System
                <svg
                  class="w-3 h-3 transition-transform"
                  x-bind:class="open ? 'rotate-180' : ''"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 9l-7 7-7-7"
                  />
                </svg>
              </button>
              <div
                x-show="open"
                x-transition:enter="transition ease-out duration-100"
                x-transition:enter-start="opacity-0 scale-95"
                x-transition:enter-end="opacity-100 scale-100"
                x-transition:leave="transition ease-in duration-75"
                x-transition:leave-start="opacity-100 scale-100"
                x-transition:leave-end="opacity-0 scale-95"
                class="absolute left-0 mt-2 w-52 max-w-[calc(100vw-1rem)] max-h-[calc(100vh-5rem)] overflow-y-auto bg-gray-900 rounded-xl shadow-2xl border border-white/10 py-2 z-50"
                x-cloak
              >
                <.smart_link
                  from={assigns[:live_session]}
                  navigate={~p"/hub/mycelial/living"}
                  class={@dropdown_item_classes}
                >
                  <svg class="w-4 h-4 text-violet-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
                  </svg>
                  Living Intelligence
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/system/cpu"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-blue-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 3v2m6-2v2M9 19v2m6-2v2M5 9H3m2 6H3m18-6h-2m2 6h-2M7 19h10a2 2 0 002-2V7a2 2 0 00-2-2H7a2 2 0 00-2 2v10a2 2 0 002 2zM9 9h6v6H9V9z"
                    />
                  </svg>
                  System CPU
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/system/memory"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-green-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10"
                    />
                  </svg>
                  System Memory
                </.smart_link>
                <.smart_link from={assigns[:live_session]} navigate={~p"/hub/system/storage"} class={@dropdown_item_classes}>
                  <svg class="w-4 h-4 text-amber-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4"
                    />
                  </svg>
                  System Storage
                </.smart_link>
                <div class="my-1.5 border-t border-white/5"></div>
                <.smart_link
                  from={assigns[:live_session]}
                  navigate={~p"/hub/analytics/operations"}
                  class={@dropdown_item_classes}
                >
                  <svg class="w-4 h-4 text-pink-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                    />
                  </svg>
                  Operations Analytics
                </.smart_link>
                <.smart_link
                  from={assigns[:live_session]}
                  navigate={~p"/hub/analytics/latency"}
                  class={@dropdown_item_classes}
                >
                  <svg class="w-4 h-4 text-yellow-400 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                    />
                  </svg>
                  Latency Analytics
                </.smart_link>
              </div>
            </li>
          </ul>
        </div>
      </div>
    </nav>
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
    <.smart_link
      from={assigns[:live_session]}
      navigate={~p"/hub/mcp"}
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
      <%= if mcp_activity?(@instance_count, @agent_count, @alert_count) do %>
        <span class="absolute -top-0.5 -right-0.5 w-2.5 h-2.5 bg-green-500 rounded-full border border-gray-950"></span>
      <% end %>
    </.smart_link>
    """
  end

  # nil when there is no :mcp_instances table: no instance count was read. One
  # read replaces the whereis/1 check followed by a `|| 0` size fallback,
  # which leaked :undefined if the table vanished in between. :ets.info/2 on an
  # atom name does not raise, so no rescue is needed.
  defp count_mcp_instances do
    EtsInfo.size_or(:mcp_instances, nil)
  end

  @doc """
  Whether the MCP status indicator shows its activity dot: any known, positive
  instance, agent or alert count. A count that was not read is `nil`, and
  `nil > 0` is true in Erlang term order, so each count must be an integer.

      iex> PrismaticWeb.Components.Navigation.mcp_activity?(nil, 0, 0)
      false

      iex> PrismaticWeb.Components.Navigation.mcp_activity?(2, 0, 0)
      true
  """
  @spec mcp_activity?(integer() | nil, integer() | nil, integer() | nil) :: boolean()
  def mcp_activity?(instance_count, agent_count, alert_count) do
    Enum.any?([instance_count, agent_count, alert_count], &(is_integer(&1) and &1 > 0))
  end

  defp count_active_agents do
    case Blackboard.frame_stats("agents") do
      {:ok, stats} -> Map.get(stats, :total, 0)
      _ -> 0
    end
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] -> 0
  end

  defp count_mcp_alerts do
    case Blackboard.query("coordination", filter: %{"type" => "alert"}, limit: 100) do
      {:ok, entries} -> length(entries)
      _ -> 0
    end
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] -> 0
  end

  # ---------------------------------------------------------------------------
  # URL Helpers
  # ---------------------------------------------------------------------------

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

  @spec breadcrumb(map()) :: Rendered.t()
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
          <.smart_link from={assigns[:live_session]} navigate={@home_href} class={@home_classes} itemprop="item">
            <svg class="w-3 h-3 mr-2.5" fill="currentColor" viewBox="0 0 20 20" xmlns="http://www.w3.org/2000/svg">
              <path d="m19.707 9.293-2-2-7-7a1 1 0 0 0-1.414 0l-7 7-2 2a1 1 0 0 0 1.414 1.414L2 10.414V18a2 2 0 0 0 2 2h3a1 1 0 0 0 1-1v-4a1 1 0 0 1 1-1h2a1 1 0 0 1 1 1v4a1 1 0 0 0 1 1h3a2 2 0 0 0 2-2v-7.586l.293.293a1 1 0 0 0 1.414-1.414Z" />
            </svg>
            <span itemprop="name">{@home_label}</span>
          </.smart_link>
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
                <.smart_link from={assigns[:live_session]} navigate={item.href} class={@link_classes} itemprop="item">
                  <span itemprop="name">{item.label}</span>
                </.smart_link>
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
        [%{label: "Perimeter", href: "/hub/perimeter"}]

      :perimeter_compliance ->
        [%{label: "Perimeter", href: "/hub/perimeter"}]

      :perimeter_easm ->
        [%{label: "Perimeter", href: "/hub/perimeter"}]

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
    do: "inline-flex items-center text-sm font-medium text-gray-400 hover:text-white"

  defp breadcrumb_home_classes(:dark), do: "inline-flex items-center text-sm font-medium text-gray-400 hover:text-white"

  defp breadcrumb_link_classes(:light), do: "ml-1 text-sm font-medium text-gray-400 hover:text-white md:ml-2"

  defp breadcrumb_link_classes(:dark), do: "ml-1 text-sm font-medium text-gray-400 hover:text-white md:ml-2"

  defp breadcrumb_current_classes(:light), do: "ml-1 text-sm font-medium text-gray-400 md:ml-2"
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
          <li><.smart_link from={assigns[:live_session]} navigate={~p"/hub/dashboard"}>Dashboard</.smart_link></li>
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

  @spec fixed_sidebar(map()) :: Rendered.t()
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

  @spec drawer(map()) :: Rendered.t()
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
                "text-gray-400 bg-transparent hover:text-gray-300 rounded-lg text-sm w-8 h-8 flex items-center justify-center",
                "hover:bg-gray-600"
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

  @spec drawer_button(map()) :: Rendered.t()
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
      {render_slot(@inner_block)}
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

  @spec content_sidebar(map()) :: Rendered.t()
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

  @spec sidebar_widget(map()) :: Rendered.t()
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
                if(@theme == :dark, do: "hover:bg-gray-700", else: "hover:bg-gray-50")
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
    "inline-flex items-center justify-center font-medium rounded-lg text-sm transition-colors focus:outline-none focus:ring-4 focus:ring-offset-2"
  end

  # Drawer button variant classes
  defp drawer_button_variant_classes(:primary) do
    "text-white bg-blue-600 hover:bg-blue-700 focus:ring-blue-500"
  end

  defp drawer_button_variant_classes(:outline) do
    "text-gray-300 bg-transparent border border-gray-600 hover:bg-gray-700 focus:ring-gray-500"
  end

  defp drawer_button_variant_classes(:ghost) do
    "text-gray-300 bg-transparent hover:bg-gray-700 focus:ring-gray-500"
  end

  defp drawer_button_variant_classes(:text) do
    "text-blue-400 bg-transparent hover:underline focus:ring-blue-500"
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

  # ---------------------------------------------------------------------------
  # Dropdown Group Active State Helpers
  # Each group button uses a color-coded active/inactive style matching the promo site.
  # ---------------------------------------------------------------------------

  @dropdown_button_base "flex items-center gap-1.5 py-2 px-3 rounded-lg lg:px-3 lg:py-1.5 transition-colors font-medium"

  defp platform_group_classes(assigns) do
    if platform_group_active?(assigns) do
      "#{@dropdown_button_base} text-white bg-indigo-500/20 ring-1 ring-indigo-500/30"
    else
      "#{@dropdown_button_base} text-indigo-300 hover:text-white hover:bg-indigo-500/10"
    end
  end

  defp developers_group_classes(assigns) do
    if developers_group_active?(assigns) do
      "#{@dropdown_button_base} text-white bg-blue-500/20 ring-1 ring-blue-500/30"
    else
      "#{@dropdown_button_base} text-blue-300 hover:text-white hover:bg-blue-500/10"
    end
  end

  defp learn_group_classes(assigns) do
    if learn_group_active?(assigns) do
      "#{@dropdown_button_base} text-white bg-emerald-500/20 ring-1 ring-emerald-500/30"
    else
      "#{@dropdown_button_base} text-emerald-300 hover:text-white hover:bg-emerald-500/10"
    end
  end

  defp company_group_classes(assigns) do
    if company_group_active?(assigns) do
      "#{@dropdown_button_base} text-white bg-violet-500/20 ring-1 ring-violet-500/30"
    else
      "#{@dropdown_button_base} text-violet-300 hover:text-white hover:bg-violet-500/10"
    end
  end

  defp platform_group_active?(assigns) do
    RoutingContext.section_active?(
      assigns,
      [
        "/dd",
        "/osint",
        "/labs",
        "/hub/perimeter",
        "/dashboard",
        "/mcp",
        "/ops",
        "/health-dashboard",
        "/health/platform"
      ],
      [
        :dd,
        :due_diligence,
        :osint,
        :labs,
        :perimeter,
        :perimeter_assets,
        :perimeter_compliance,
        :perimeter_easm,
        :dashboard,
        :mcp,
        :ops,
        :ops_center,
        :health_dashboard,
        :platform_health
      ]
    )
  end

  defp developers_group_active?(assigns) do
    RoutingContext.section_active?(
      assigns,
      ["/dashboard", "/hub/agents", "/prompts", "/llm", "/analytics", "/swaggerui"],
      [:hub, :dashboard, :agents, :prompts, :llm, :analytics, :blackboard]
    )
  end

  defp learn_group_active?(assigns) do
    RoutingContext.section_active?(
      assigns,
      ["/academy", "/investigations", "/hub/glossary", "/blackboard"],
      [:academy, :investigations, :glossary, :blackboard]
    )
  end

  defp company_group_active?(assigns) do
    RoutingContext.section_active?(
      assigns,
      ["/mycelial", "/system", "/analytics"],
      [:mycelial, :system, :system_cpu, :system_memory, :system_storage, :analytics_operations, :analytics_latency]
    )
  end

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
  @spec get_user_initials(nil | map()) :: String.t()
  def get_user_initials(nil), do: "?"

  def get_user_initials(user) do
    case String.split(user.email, "@") do
      [local, domain] ->
        first = local |> String.at(0) |> String.upcase()
        second = domain |> String.at(0) |> String.upcase()
        first <> second

      [local] ->
        local |> String.at(0) |> String.upcase()
    end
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

  @spec nav_tabs(map()) :: Rendered.t()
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
          aria-selected={to_string(@active_tab == Map.get(tab, :key))}
          tabindex={if @active_tab == Map.get(tab, :key), do: 0, else: -1}
          disabled={Map.get(tab, :disabled, false)}
          phx-click="tab_selected"
          phx-value-tab={Map.get(tab, :key)}
          phx-value-tab-group={@id}
          class={tab_button_classes(@style, @size, @active_tab == tab[:key], Map.get(tab, :disabled, false))}
        >
          <div class="flex items-center gap-2">
            <%= if Map.has_key?(tab, :icon) && Map.get(tab, :icon) do %>
              <.icon name={Map.get(tab, :icon)} class={tab_icon_classes(@size)} />
            <% end %>

            <span class={tab_label_classes(@size)}>
              {Map.get(tab, :label)}
            </span>

            <%= if Map.has_key?(tab, :badge) && Map.get(tab, :badge) do %>
              <span class={tab_badge_classes(@style, @size)}>
                {Map.get(tab, :badge)}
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
    base = "flex border-b border-gray-700"
    responsive_class = if responsive, do: " overflow-x-auto scrollbar-thin", else: ""
    spacing = tab_spacing(size)
    "#{base}#{responsive_class} #{spacing} #{additional_classes}"
  end

  defp tab_container_classes(:pills, size, responsive, additional_classes) do
    base = "flex p-1 bg-gray-800 rounded-lg"
    responsive_class = if responsive, do: " overflow-x-auto scrollbar-thin", else: ""
    spacing = tab_spacing(size)
    "#{base}#{responsive_class} #{spacing} #{additional_classes}"
  end

  defp tab_container_classes(:cards, size, responsive, additional_classes) do
    base = "flex border-b border-gray-700"
    responsive_class = if responsive, do: " overflow-x-auto scrollbar-thin", else: ""
    spacing = tab_spacing(size)
    "#{base}#{responsive_class} #{spacing} #{additional_classes}"
  end

  # Tab button styling based on style variant and state
  defp tab_button_classes(:underline, size, active, disabled) do
    base =
      "inline-flex items-center justify-center whitespace-nowrap transition-colors focus:outline-none focus:ring-4 focus:ring-blue-500 focus:ring-offset-2"

    padding = tab_padding(size)

    state_classes =
      cond do
        disabled ->
          "text-gray-600 cursor-not-allowed"

        active ->
          "text-blue-400 border-b-2 border-blue-400"

        true ->
          "text-gray-400 hover:text-gray-300 border-b-2 border-transparent hover:border-gray-600"
      end

    "#{base} #{padding} #{state_classes}"
  end

  defp tab_button_classes(:pills, size, active, disabled) do
    base =
      "inline-flex items-center justify-center whitespace-nowrap rounded-md transition-colors focus:outline-none focus:ring-4 focus:ring-blue-500"

    padding = tab_padding(size)

    state_classes =
      cond do
        disabled ->
          "text-gray-600 cursor-not-allowed"

        active ->
          "bg-gray-700 text-blue-400 shadow-sm"

        true ->
          "text-gray-400 hover:text-gray-300 hover:bg-gray-700/50"
      end

    "#{base} #{padding} #{state_classes}"
  end

  defp tab_button_classes(:cards, size, active, disabled) do
    base =
      "inline-flex items-center justify-center whitespace-nowrap border-t border-l border-r rounded-t-lg transition-colors focus:outline-none focus:ring-4 focus:ring-blue-500"

    padding = tab_padding(size)

    state_classes =
      cond do
        disabled ->
          "text-gray-600 bg-gray-800 border-gray-700 cursor-not-allowed"

        active ->
          "text-blue-400 bg-gray-900 border-gray-600 border-b-transparent"

        true ->
          "text-gray-400 bg-gray-800 border-gray-700 hover:text-gray-300 hover:bg-gray-700"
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

  defp tab_badge_classes(:underline, :sm), do: "bg-blue-900 text-blue-200 text-xs px-1.5 py-0.5 rounded-full"

  defp tab_badge_classes(:underline, :md), do: "bg-blue-900 text-blue-200 text-xs px-2 py-0.5 rounded-full"

  defp tab_badge_classes(:underline, :lg), do: "bg-blue-900 text-blue-200 text-sm px-2 py-1 rounded-full"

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

  @spec tab_panel(map()) :: Rendered.t()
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

  # ---------------------------------------------------------------------------
  # Language Switcher
  # ---------------------------------------------------------------------------

  @doc """
  Renders a compact language switcher dropdown in the navbar.

  Displays the current locale flag and allows switching between
  supported locales via a POST form to `/locale/switch`.

  ## Examples

      <.locale_switcher locale="en" />
      <.locale_switcher locale="cs" />
  """
  attr :locale, :string, default: "en"

  @spec locale_switcher(term()) :: term()
  def locale_switcher(assigns) do
    assigns = assign(assigns, :other_locale, if(assigns.locale == "cs", do: "en", else: "cs"))

    ~H"""
    <div class="relative" x-data="{ open: false }">
      <button
        @click="open = !open"
        @click.outside="open = false"
        type="button"
        class="inline-flex items-center gap-1.5 px-2.5 py-1.5 text-xs font-medium text-gray-400 hover:text-white bg-gray-800/50 hover:bg-gray-800 rounded-lg border border-gray-700 transition-colors"
        aria-label="Language"
        aria-expanded="false"
        x-bind:aria-expanded="open"
      >
        <span class="text-sm">{PrismaticWeb.Locale.flag(@locale)}</span>
        <span class="hidden sm:inline">{PrismaticWeb.Locale.label(@locale)}</span>
        <svg
          class="w-3 h-3 transition-transform"
          x-bind:class="open ? 'rotate-180' : ''"
          fill="none"
          stroke="currentColor"
          viewBox="0 0 24 24"
        >
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
        </svg>
      </button>
      <div
        x-show="open"
        x-transition:enter="transition ease-out duration-100"
        x-transition:enter-start="opacity-0 scale-95"
        x-transition:enter-end="opacity-100 scale-100"
        x-transition:leave="transition ease-in duration-75"
        x-transition:leave-start="opacity-100 scale-100"
        x-transition:leave-end="opacity-0 scale-95"
        class="absolute right-0 mt-2 w-36 max-w-[calc(100vw-1rem)] bg-gray-900 rounded-xl shadow-2xl border border-white/10 py-1 z-50"
        x-cloak
      >
        <form action="/locale/switch" method="post">
          <input type="hidden" name="_csrf_token" value={Plug.CSRFProtection.get_csrf_token_for("/locale/switch")} />
          <input type="hidden" name="locale" value={@other_locale} />
          <button
            type="submit"
            class="flex items-center gap-2 w-full px-3 py-2 text-sm text-gray-300 hover:text-white hover:bg-white/5 transition-colors"
            @click="open = false"
          >
            <span class="text-base">{PrismaticWeb.Locale.flag(@other_locale)}</span>
            {PrismaticWeb.Locale.label(@other_locale)}
          </button>
        </form>
      </div>
    </div>
    """
  end
end
