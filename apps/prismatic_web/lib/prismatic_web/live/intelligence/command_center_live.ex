defmodule PrismaticWeb.Intelligence.CommandCenterLive do
  @moduledoc """
  Intelligence Command Center - Unified DD+OSINT Dashboard.

  This is the hero dashboard that showcases the integrated DD and OSINT capabilities
  of the Prismatic Platform. It combines:
  - Active DD cases with OSINT enrichment status
  - Real-time OSINT source health (122 sources across 7 categories)
  - Live investigation streaming and findings
  - Cross-system entity relationship visualization
  - Intelligence workflow demonstrations

  Route: /intelligence
  """

  use PrismaticWeb, :live_view

  @osint_categories %{
    "czech" => %{name: "Czech Sources", count: 28, icon: "hero-flag", color: "blue"},
    "global" => %{name: "Global Sources", count: 84, icon: "hero-globe-alt", color: "green"},
    "sanctions" => %{name: "Sanctions", count: 3, icon: "hero-shield-exclamation", color: "red"},
    "eu" => %{name: "EU Sources", count: 1, icon: "hero-building-library", color: "purple"},
    "uk" => %{name: "UK Sources", count: 1, icon: "hero-flag", color: "indigo"},
    "us" => %{name: "US Sources", count: 1, icon: "hero-flag", color: "red"},
    "universal" => %{name: "Universal", count: 2, icon: "hero-globe-europe-africa", color: "gray"}
  }

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to real-time updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd_investigations")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint_health")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "intelligence_alerts")
    end

    socket =
      socket
      |> assign(:page_title, "Intelligence Command Center")
      |> assign(:meta_description, "Unified DD+OSINT Intelligence Dashboard - 122 sources, real-time investigations")
      |> assign(:hero_metrics, load_hero_metrics())
      |> assign(:dd_cases, load_dd_cases())
      |> assign(:osint_sources, @osint_categories)
      |> assign(:active_investigations, load_active_investigations())
      |> assign(:recent_findings, load_recent_findings())
      |> assign(:entity_graph, load_entity_graph_preview())
      |> assign(:intelligence_alerts, load_intelligence_alerts())
      |> assign(:loading, false)

    {:ok, socket}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("start_investigation", %{"target" => target}, socket) do
    case PrismaticDd.quick_investigate(target) do
      {:ok, _session_id, _pid} ->
        socket =
          socket
          |> put_flash(:info, "Investigation started for #{target}")
          |> push_navigate(to: ~p"/hub/dd/investigate")

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to start investigation: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("refresh_dashboard", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> assign(:hero_metrics, load_hero_metrics())
      |> assign(:dd_cases, load_dd_cases())
      |> assign(:active_investigations, load_active_investigations())
      |> assign(:recent_findings, load_recent_findings())
      |> assign(:loading, false)

    {:noreply, socket}
  end

  @impl true
  def handle_event("navigate_to", %{"path" => path}, socket) do
    {:noreply, push_navigate(socket, to: path)}
  end

  # Handle real-time PubSub updates
  @impl true
  def handle_info({:dd_case_updated, case_data}, socket) do
    updated_cases =
      Enum.map(socket.assigns.dd_cases, fn case_item ->
        if case_item.id == case_data.id, do: case_data, else: case_item
      end)

    {:noreply, assign(socket, :dd_cases, updated_cases)}
  end

  def handle_info({:osint_finding, finding}, socket) do
    updated_findings = Enum.take([finding | socket.assigns.recent_findings], 10)
    {:noreply, assign(socket, :recent_findings, updated_findings)}
  end

  def handle_info({:intelligence_alert, alert}, socket) do
    updated_alerts = Enum.take([alert | socket.assigns.intelligence_alerts], 5)
    {:noreply, assign(socket, :intelligence_alerts, updated_alerts)}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900">
      <!-- Hero Header -->
      <div class="bg-gradient-to-r from-indigo-900 via-purple-900 to-pink-900 px-4 py-12">
        <div class="max-w-7xl mx-auto">
          <div class="text-center mb-8">
            <h1 class="text-4xl md:text-6xl font-bold text-white mb-4">
              Intelligence Command Center
            </h1>
            <p class="text-xl text-gray-300 max-w-3xl mx-auto">
              Unified Due Diligence + OSINT Platform • 122 Intelligence Sources • Real-time Investigations
            </p>
          </div>
          
    <!-- Hero Metrics -->
          <div class="grid grid-cols-1 lg:grid-cols-4 gap-6 mb-8">
            <div class="bg-white/10 backdrop-blur-sm rounded-xl p-6 border border-white/20">
              <div class="flex items-center">
                <div class="w-12 h-12 bg-blue-500/20 rounded-lg flex items-center justify-center">
                  <.icon name="hero-document-magnifying-glass" class="w-6 h-6 text-blue-400" />
                </div>
                <div class="ml-4">
                  <div class="text-2xl font-bold text-white">{@hero_metrics.active_dd_cases}</div>
                  <div class="text-sm text-gray-300">Active DD Cases</div>
                </div>
              </div>
            </div>

            <div class="bg-white/10 backdrop-blur-sm rounded-xl p-6 border border-white/20">
              <div class="flex items-center">
                <div class="w-12 h-12 bg-green-500/20 rounded-lg flex items-center justify-center">
                  <.icon name="hero-magnifying-glass" class="w-6 h-6 text-green-400" />
                </div>
                <div class="ml-4">
                  <div class="text-2xl font-bold text-white">122</div>
                  <div class="text-sm text-gray-300">OSINT Sources</div>
                </div>
              </div>
            </div>

            <div class="bg-white/10 backdrop-blur-sm rounded-xl p-6 border border-white/20">
              <div class="flex items-center">
                <div class="w-12 h-12 bg-purple-500/20 rounded-lg flex items-center justify-center">
                  <.icon name="hero-bolt" class="w-6 h-6 text-purple-400" />
                </div>
                <div class="ml-4">
                  <div class="text-2xl font-bold text-white">{@hero_metrics.active_investigations}</div>
                  <div class="text-sm text-gray-300">Live Investigations</div>
                </div>
              </div>
            </div>

            <div class="bg-white/10 backdrop-blur-sm rounded-xl p-6 border border-white/20">
              <div class="flex items-center">
                <div class="w-12 h-12 bg-yellow-500/20 rounded-lg flex items-center justify-center">
                  <.icon name="hero-share" class="w-6 h-6 text-yellow-400" />
                </div>
                <div class="ml-4">
                  <div class="text-2xl font-bold text-white">{@hero_metrics.entities_tracked}</div>
                  <div class="text-sm text-gray-300">Entities Tracked</div>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Quick Investigation -->
          <div class="bg-white/10 backdrop-blur-sm rounded-xl p-6 border border-white/20">
            <h3 class="text-lg font-semibold text-white mb-4">Quick Investigation Launch</h3>
            <form phx-submit="start_investigation" class="flex gap-4">
              <input
                type="text"
                name="target"
                placeholder="Enter company name, ICO, domain, email, or person..."
                class="flex-1 px-4 py-3 bg-white/5 border border-white/20 rounded-lg text-white placeholder-gray-400 focus:outline-none focus:ring-4 focus:ring-blue-500"
                required
              />
              <button
                type="submit"
                class="px-6 py-3 bg-gradient-to-r from-blue-500 to-purple-600 text-white rounded-lg font-medium hover:from-blue-600 hover:to-purple-700 transition-all"
              >
                <.icon name="hero-magnifying-glass" class="w-5 h-5 inline mr-2" /> Investigate
              </button>
            </form>
          </div>
        </div>
      </div>
      
    <!-- Main Dashboard Content -->
      <div class="max-w-7xl mx-auto px-4 py-8">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          
    <!-- Left Column: DD Cases & OSINT Sources -->
          <div class="lg:col-span-2 space-y-8">
            
    <!-- Active DD Cases -->
            <div class="bg-gray-800 rounded-xl p-6 border border-gray-700">
              <div class="flex items-center justify-between mb-6">
                <h2 class="text-xl font-semibold text-white">Active DD Cases</h2>
                <.link
                  navigate={~p"/hub/dd/cases"}
                  class="text-blue-400 hover:text-blue-300 text-sm font-medium"
                >
                  View All →
                </.link>
              </div>

              <div class="space-y-3">
                <%= for case_item <- Enum.take(@dd_cases, 5) do %>
                  <div
                    class="bg-gray-700 rounded-lg p-4 hover:bg-gray-600 transition-colors cursor-pointer"
                    phx-click="navigate_to"
                    phx-value-path={"/hub/dd/cases/#{case_item.id}"}
                  >
                    <div class="flex items-center justify-between">
                      <div>
                        <h3 class="font-medium text-white">{case_item.name}</h3>
                        <p class="text-sm text-gray-400">
                          {case_item.entity_count} entities • {String.capitalize(to_string(case_item.status))} •
                          Risk: {String.capitalize(to_string(case_item.risk_level))}
                        </p>
                      </div>
                      <div class="flex items-center gap-2">
                        <span class={["px-2 py-1 rounded-full text-xs font-medium", risk_level_class(case_item.risk_level)]}>
                          {String.capitalize(to_string(case_item.risk_level))}
                        </span>
                        <.icon name="hero-arrow-right" class="w-4 h-4 text-gray-400" />
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
            
    <!-- OSINT Source Categories -->
            <div class="bg-gray-800 rounded-xl p-6 border border-gray-700">
              <div class="flex items-center justify-between mb-6">
                <h2 class="text-xl font-semibold text-white">OSINT Source Categories</h2>
                <.link
                  navigate={~p"/hub/osint/toolbox"}
                  class="text-green-400 hover:text-green-300 text-sm font-medium"
                >
                  Open Toolbox →
                </.link>
              </div>

              <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
                <%= for {key, category} <- @osint_sources do %>
                  <div
                    class="bg-gray-700 rounded-lg p-4 hover:bg-gray-600 transition-colors cursor-pointer"
                    phx-click="navigate_to"
                    phx-value-path={"/osint/toolbox/#{key}"}
                  >
                    <div class="flex items-center">
                      <div class="w-10 h-10 bg-blue-500/20 rounded-lg flex items-center justify-center">
                        <.icon name={category.icon} class="w-5 h-5 text-blue-400" />
                      </div>
                      <div class="ml-4 flex-1">
                        <h3 class="font-medium text-white">{category.name}</h3>
                        <p class="text-sm text-gray-400">{category.count} sources available</p>
                      </div>
                      <div class="w-3 h-3 bg-green-500 rounded-full"></div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Right Column: Live Activity & Alerts -->
          <div class="space-y-8">
            
    <!-- Intelligence Alerts -->
            <div class="bg-gray-800 rounded-xl p-6 border border-gray-700">
              <h2 class="text-xl font-semibold text-white mb-6">Intelligence Alerts</h2>

              <div class="space-y-3">
                <%= for alert <- Enum.take(@intelligence_alerts, 5) do %>
                  <div class={["rounded-lg p-3 border", alert_class(alert.level)]}>
                    <div class="flex items-start">
                      <.icon name={alert_icon(alert.level)} class={"w-4 h-4 mt-0.5 mr-3 #{alert_icon_class(alert.level)}"} />
                      <div class="flex-1">
                        <p class="text-sm font-medium text-white">{alert.message}</p>
                        <p class="text-xs text-gray-400 mt-1">{alert.timestamp}</p>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
            
    <!-- Recent OSINT Findings -->
            <div class="bg-gray-800 rounded-xl p-6 border border-gray-700">
              <h2 class="text-xl font-semibold text-white mb-6">Recent Findings</h2>

              <div class="space-y-3">
                <%= for finding <- Enum.take(@recent_findings, 8) do %>
                  <div class="bg-gray-700 rounded-lg p-3">
                    <div class="flex items-start justify-between">
                      <div class="flex-1">
                        <p class="text-sm text-white font-medium">{finding.source}</p>
                        <p class="text-xs text-gray-400 mt-1">{finding.summary}</p>
                      </div>
                      <span class={["px-2 py-1 rounded text-xs font-medium", confidence_class(finding.confidence)]}>
                        {finding.confidence}%
                      </span>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
            
    <!-- Quick Actions -->
            <div class="bg-gray-800 rounded-xl p-6 border border-gray-700">
              <h2 class="text-xl font-semibold text-white mb-6">Quick Actions</h2>

              <div class="space-y-3">
                <.link
                  navigate={~p"/hub/dd/capital"}
                  class="w-full flex items-center justify-between px-4 py-3 bg-indigo-600 rounded-lg text-white hover:bg-indigo-700 transition-colors"
                >
                  <div class="flex items-center">
                    <.icon name="hero-plus-circle" class="w-5 h-5 mr-3" />
                    <span>New Capital DD</span>
                  </div>
                  <.icon name="hero-arrow-right" class="w-4 h-4" />
                </.link>

                <.link
                  navigate={~p"/hub/dd/investigate"}
                  class="w-full flex items-center justify-between px-4 py-3 bg-green-600 rounded-lg text-white hover:bg-green-700 transition-colors"
                >
                  <div class="flex items-center">
                    <.icon name="hero-magnifying-glass" class="w-5 h-5 mr-3" />
                    <span>Quick Investigation</span>
                  </div>
                  <.icon name="hero-arrow-right" class="w-4 h-4" />
                </.link>

                <.link
                  navigate={~p"/hub/osint/toolbox"}
                  class="w-full flex items-center justify-between px-4 py-3 bg-purple-600 rounded-lg text-white hover:bg-purple-700 transition-colors"
                >
                  <div class="flex items-center">
                    <.icon name="hero-wrench-screwdriver" class="w-5 h-5 mr-3" />
                    <span>OSINT Toolbox</span>
                  </div>
                  <.icon name="hero-arrow-right" class="w-4 h-4" />
                </.link>

                <button
                  phx-click="refresh_dashboard"
                  disabled={@loading}
                  class="w-full flex items-center justify-center px-4 py-3 bg-gray-600 rounded-lg text-white hover:bg-gray-500 transition-colors disabled:opacity-50"
                >
                  <%= if @loading do %>
                    <svg class="animate-spin h-5 w-5 mr-3" fill="none" viewBox="0 0 24 24">
                      <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                      <path
                        class="opacity-75"
                        fill="currentColor"
                        d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                      >
                      </path>
                    </svg>
                    Refreshing...
                  <% else %>
                    <.icon name="hero-arrow-path" class="w-5 h-5 mr-3" /> Refresh Dashboard
                  <% end %>
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp load_hero_metrics do
    %{
      active_dd_cases: Enum.count(PrismaticDd.list_cases()),
      active_investigations: get_active_investigations_count(),
      entities_tracked: Enum.count(PrismaticDd.list_entities()),
      osint_sources_online: 122
    }
  rescue
    _ ->
      %{
        active_dd_cases: 0,
        active_investigations: 0,
        entities_tracked: 0,
        osint_sources_online: 122
      }
  end

  defp load_dd_cases do
    PrismaticDd.list_cases()
    |> Enum.take(10)
    |> Enum.map(fn case_data ->
      entity_count = length(case_data.entity_ids || [])

      %{
        id: case_data.id,
        name: case_data.name,
        status: case_data.status,
        risk_level: case_data.risk_level,
        entity_count: entity_count,
        updated_at: case_data.updated_at
      }
    end)
  rescue
    _ -> []
  end

  defp load_active_investigations do
    # Mock data for now - would integrate with actual investigation tracking
    []
  end

  defp load_recent_findings do
    # Mock recent findings - would integrate with real OSINT findings stream
    [
      %{source: "Czech ARES", summary: "Company registration verified", confidence: 95, timestamp: "2 min ago"},
      %{
        source: "Email Intelligence",
        summary: "Email domain analysis complete",
        confidence: 87,
        timestamp: "5 min ago"
      },
      %{
        source: "Commercial Register",
        summary: "Director relationship identified",
        confidence: 92,
        timestamp: "8 min ago"
      },
      %{source: "ISIR Registry", summary: "No insolvency records found", confidence: 98, timestamp: "12 min ago"},
      %{source: "Domain Analysis", summary: "SSL certificate verified", confidence: 89, timestamp: "15 min ago"}
    ]
  end

  defp load_entity_graph_preview do
    # Would load actual entity relationship graph
    %{nodes: 0, edges: 0}
  end

  defp load_intelligence_alerts do
    # Mock alerts - would integrate with real monitoring system
    [
      %{level: :info, message: "OSINT source health check completed - all systems operational", timestamp: "1 min ago"},
      %{level: :warning, message: "High risk entity detected in new DD case", timestamp: "15 min ago"},
      %{level: :success, message: "Investigation completed with 98% confidence", timestamp: "32 min ago"}
    ]
  end

  defp get_active_investigations_count do
    # Mock count - would integrate with actual investigation tracking
    3
  end

  defp risk_level_class(:low), do: "bg-green-500/20 text-green-300"
  defp risk_level_class(:medium), do: "bg-yellow-500/20 text-yellow-300"
  defp risk_level_class(:high), do: "bg-red-500/20 text-red-300"
  defp risk_level_class(:critical), do: "bg-red-700/20 text-red-300"
  defp risk_level_class(_), do: "bg-gray-500/20 text-gray-300"

  defp confidence_class(confidence) when confidence >= 90, do: "bg-green-500/20 text-green-300"
  defp confidence_class(confidence) when confidence >= 70, do: "bg-yellow-500/20 text-yellow-300"
  defp confidence_class(_), do: "bg-red-500/20 text-red-300"

  defp alert_class(:success), do: "bg-green-500/10 border-green-500/20"
  defp alert_class(:warning), do: "bg-yellow-500/10 border-yellow-500/20"
  defp alert_class(:error), do: "bg-red-500/10 border-red-500/20"
  defp alert_class(_), do: "bg-blue-500/10 border-blue-500/20"

  defp alert_icon(:success), do: "hero-check-circle"
  defp alert_icon(:warning), do: "hero-exclamation-triangle"
  defp alert_icon(:error), do: "hero-x-circle"
  defp alert_icon(_), do: "hero-information-circle"

  defp alert_icon_class(:success), do: "text-green-400"
  defp alert_icon_class(:warning), do: "text-yellow-400"
  defp alert_icon_class(:error), do: "text-red-400"
  defp alert_icon_class(_), do: "text-blue-400"
end
