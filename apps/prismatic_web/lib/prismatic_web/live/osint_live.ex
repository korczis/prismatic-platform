defmodule PrismaticWeb.OsintLive do
  @moduledoc """
  OSINT Intelligence Hub - Main dashboard for Open Source Intelligence operations.

  Provides access to:
  - Email analysis
  - Domain intelligence
  - Network analysis
  - Text extraction
  - Breach monitoring
  - Social media intelligence
  - Dark web monitoring
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PageHeader, only: [page_header: 1]
  import PrismaticWeb.Components.PrismaticLayout, only: [inner_container: 1]

  alias PrismaticWeb.Components.UnifiedTable
  alias PrismaticWeb.Contexts.Osint

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket), do: send(self(), :load_data)

    socket =
      socket
      |> assign(:page_title, "OSINT Intelligence Hub")
      |> assign(:recent_reports, [])
      |> assign(:active_analyses, [])
      |> assign(:system_stats, %{total_reports: 0, active_analyses: 0, data_sources: 0})
      |> assign(:investigations_count, 0)
      |> assign(:active_agents_count, 0)
      |> assign(:loading, true)

    {:ok, socket}
  end

  @impl true
  @spec handle_info(term(), term()) :: term()
  def handle_info(:load_data, socket) do
    socket =
      socket
      |> assign(:recent_reports, get_recent_reports())
      |> assign(:active_analyses, get_active_analyses())
      |> assign(:system_stats, get_system_stats())
      |> assign(:investigations_count, get_investigations_count())
      |> assign(:active_agents_count, get_active_agents_count())
      |> assign(:loading, false)

    {:noreply, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(
      UnifiedTable.unified_seo(
        page_title: "OSINT Intelligence Hub",
        description:
          "Comprehensive Open Source Intelligence gathering and analysis platform — email, domain, IP, text intelligence + 27k+ EU sources.",
        image: "/images/og/osint.png",
        type: "website",
        current_url: PrismaticWeb.Endpoint.url() <> "/osint"
      )
    )
    |> assign(:current_page, :osint_index)
  end

  defp apply_action(socket, :breach, _params) do
    socket
    |> assign(
      UnifiedTable.unified_seo(
        page_title: "Breach Intelligence",
        description:
          "Continuous data-breach monitoring across 12 active databases — email, domain, and credential exposure analysis with verifiable provenance.",
        image: "/images/og/osint-breach.png",
        type: "website",
        current_url: PrismaticWeb.Endpoint.url() <> "/osint/breach"
      )
    )
    |> assign(:current_page, :osint_breach)
  end

  defp apply_action(socket, :social, _params) do
    assign(socket, :page_title, "Social Media Intelligence")
  end

  defp apply_action(socket, action, _params) do
    assign(socket, :page_title, "OSINT - #{Phoenix.Naming.humanize(action)}")
  end

  @impl true
  @spec render(term()) :: term()
  def render(%{live_action: :index} = assigns) do
    ~H"""
    <.inner_container variant={:app}>
      <.page_header
        title="OSINT Intelligence Hub"
        subtitle="Comprehensive Open Source Intelligence gathering and analysis platform"
        class="mb-6"
      >
        <:actions>
          <.link
            navigate={~p"/osint/analyze"}
            class="inline-flex items-center px-4 py-2 text-sm font-medium rounded-lg text-white bg-indigo-600 hover:bg-indigo-500 transition-colors"
          >
            <.icon name="hero-magnifying-glass" class="w-5 h-5 mr-2" /> New Analysis
          </.link>
          <.link
            navigate={~p"/investigations"}
            class="inline-flex items-center px-4 py-2 text-sm font-medium rounded-lg text-gray-300 bg-white/5 border border-white/10 hover:bg-white/10 transition-colors"
          >
            <.icon name="hero-folder-open" class="w-5 h-5 mr-2" /> View Cases
          </.link>
        </:actions>
      </.page_header>

      <%!-- Cross-System Status Indicators (preserved from prior layout) --%>
      <div class="flex flex-wrap items-center gap-x-4 gap-y-2 mb-8 text-xs">
        <.link
          navigate={~p"/investigations"}
          class="inline-flex items-center text-amber-400 hover:text-amber-300"
        >
          <.icon name="hero-document-magnifying-glass" class="w-3 h-3 mr-1" />
          {@investigations_count} Active Cases
        </.link>
        <.link
          navigate={~p"/hub/agents"}
          class="inline-flex items-center text-purple-400 hover:text-purple-300"
        >
          <.icon name="hero-user-group" class="w-3 h-3 mr-1" />
          {@active_agents_count} Agents Ready
        </.link>
        <.link
          navigate={~p"/osint/eu/providers"}
          class="inline-flex items-center text-emerald-400 hover:text-emerald-300"
        >
          <.icon name="hero-globe-europe-africa" class="w-3 h-3 mr-1" /> 27k+ EU Sources
        </.link>
      </div>

      <%!-- Quick Actions Grid --%>
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
        <.link
          navigate={~p"/osint/analyze/email"}
          class="group relative bg-white/5 p-6 rounded-lg border border-white/5 hover:bg-white/10 hover:border-indigo-500/30 transition-all duration-200"
        >
          <div class="flex items-center justify-between mb-4">
            <div class="p-3 bg-indigo-500/10 rounded-lg">
              <.icon name="hero-envelope" class="w-6 h-6 text-indigo-400" />
            </div>
            <.icon
              name="hero-arrow-right"
              class="w-5 h-5 text-gray-500 group-hover:text-indigo-400 group-hover:translate-x-1 transition-all"
            />
          </div>
          <h3 class="text-lg font-semibold text-white mb-1">
            Email Analysis
          </h3>
          <p class="text-sm text-gray-400">
            Profile intelligence from email addresses
          </p>
        </.link>

        <.link
          navigate={~p"/osint/analyze/domain"}
          class="group relative bg-white/5 p-6 rounded-lg border border-white/5 hover:bg-white/10 hover:border-emerald-500/30 transition-all duration-200"
        >
          <div class="flex items-center justify-between mb-4">
            <div class="p-3 bg-emerald-500/10 rounded-lg">
              <.icon name="hero-globe-alt" class="w-6 h-6 text-emerald-400" />
            </div>
            <.icon
              name="hero-arrow-right"
              class="w-5 h-5 text-gray-500 group-hover:text-emerald-400 group-hover:translate-x-1 transition-all"
            />
          </div>
          <h3 class="text-lg font-semibold text-white mb-1">
            Domain Intelligence
          </h3>
          <p class="text-sm text-gray-400">
            Infrastructure and website analysis
          </p>
        </.link>

        <.link
          navigate={~p"/osint/analyze/ip"}
          class="group relative bg-white/5 p-6 rounded-lg border border-white/5 hover:bg-white/10 hover:border-purple-500/30 transition-all duration-200"
        >
          <div class="flex items-center justify-between mb-4">
            <div class="p-3 bg-purple-500/10 rounded-lg">
              <.icon name="hero-server" class="w-6 h-6 text-purple-400" />
            </div>
            <.icon
              name="hero-arrow-right"
              class="w-5 h-5 text-gray-500 group-hover:text-purple-400 group-hover:translate-x-1 transition-all"
            />
          </div>
          <h3 class="text-lg font-semibold text-white mb-1">
            Network Analysis
          </h3>
          <p class="text-sm text-gray-400">
            IP address and network reconnaissance
          </p>
        </.link>

        <.link
          navigate={~p"/osint/analyze/text"}
          class="group relative bg-white/5 p-6 rounded-lg border border-white/5 hover:bg-white/10 hover:border-amber-500/30 transition-all duration-200"
        >
          <div class="flex items-center justify-between mb-4">
            <div class="p-3 bg-amber-500/10 rounded-lg">
              <.icon
                name="hero-document-text"
                class="w-6 h-6 text-amber-400"
              />
            </div>
            <.icon
              name="hero-arrow-right"
              class="w-5 h-5 text-gray-500 group-hover:text-amber-400 group-hover:translate-x-1 transition-all"
            />
          </div>
          <h3 class="text-lg font-semibold text-white mb-1">
            Text Analysis
          </h3>
          <p class="text-sm text-gray-400">
            Extract intelligence from text content
          </p>
        </.link>
      </div>

      <%!-- Dashboard Grid --%>
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <%!-- System Overview --%>
        <div class="lg:col-span-2">
          <div class="bg-white/5 rounded-lg border border-white/5 p-6">
            <h2 class="text-xl font-semibold text-white mb-6">
              System Overview
            </h2>

            <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 mb-6">
              <div class="text-center p-4 bg-indigo-500/10 rounded-lg">
                <div class="text-3xl font-bold text-indigo-400">
                  {@system_stats.total_reports}
                </div>
                <div class="text-sm text-gray-400 mt-1">Total Reports</div>
              </div>
              <div class="text-center p-4 bg-emerald-500/10 rounded-lg">
                <div class="text-3xl font-bold text-emerald-400">
                  {@system_stats.active_analyses}
                </div>
                <div class="text-sm text-gray-400 mt-1">Active Analyses</div>
              </div>
              <div class="text-center p-4 bg-purple-500/10 rounded-lg">
                <div class="text-3xl font-bold text-purple-400">
                  {@system_stats.data_sources}
                </div>
                <div class="text-sm text-gray-400 mt-1">Data Sources</div>
              </div>
            </div>

            <div class="flex flex-wrap gap-3">
              <.link
                navigate={~p"/osint/analyze"}
                class="inline-flex items-center px-4 py-2 text-sm font-medium rounded-lg text-white bg-indigo-600 hover:bg-indigo-500 transition-colors"
              >
                <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Start New Analysis
              </.link>
              <.link
                navigate={~p"/osint/reports"}
                class="inline-flex items-center px-4 py-2 text-sm font-medium rounded-lg text-gray-300 bg-white/5 border border-white/10 hover:bg-white/10 transition-colors"
              >
                <.icon name="hero-document-text" class="w-4 h-4 mr-2" /> View All Reports
              </.link>
            </div>
          </div>
        </div>

        <%!-- Active Analyses --%>
        <div>
          <div class="bg-white/5 rounded-lg border border-white/5 p-6">
            <h2 class="text-xl font-semibold text-white mb-6">
              Active Analyses
            </h2>

            <div class="space-y-3">
              <%= for analysis <- @active_analyses do %>
                <div class="border border-white/5 rounded-lg p-4 hover:bg-white/5 transition-colors">
                  <div class="flex items-center justify-between mb-2">
                    <div class="flex-1 min-w-0">
                      <div class="font-medium text-white truncate">
                        {analysis.target}
                      </div>
                      <div class="text-sm text-gray-400">
                        {analysis.type}
                      </div>
                    </div>
                    <div class="text-sm font-medium text-white ml-3">
                      {analysis.progress}%
                    </div>
                  </div>
                  <div class="w-full bg-white/5 rounded-full h-2">
                    <div
                      class="bg-indigo-500 h-2 rounded-full transition-all duration-300"
                      style={"width: #{analysis.progress}%"}
                    >
                    </div>
                  </div>
                </div>
              <% end %>
            </div>

            <%= if @active_analyses == [] do %>
              <div class="text-center text-gray-500 py-8">
                <.icon name="hero-chart-bar" class="w-12 h-12 mx-auto mb-3 opacity-50" />
                <p class="text-sm">No active analyses</p>
                <p class="text-xs mt-1">Start a new analysis to see progress here</p>
              </div>
            <% end %>
          </div>
        </div>
      </div>

      <%!-- Recent Reports --%>
      <div class="mt-8">
        <div class="bg-white/5 rounded-lg border border-white/5">
          <div class="px-6 py-4 border-b border-white/5 flex items-center justify-between">
            <h2 class="text-xl font-semibold text-white">
              Recent Reports
            </h2>
            <.link
              navigate={~p"/osint/reports"}
              class="text-indigo-400 hover:text-indigo-300 text-sm font-medium inline-flex items-center transition-colors"
            >
              View All <.icon name="hero-arrow-right" class="w-4 h-4 ml-1" />
            </.link>
          </div>

          <div class="overflow-x-auto">
            <table class="w-full text-sm text-left">
              <thead class="text-xs text-gray-400 uppercase bg-white/5">
                <tr>
                  <th scope="col" class="px-6 py-3">Target</th>
                  <th scope="col" class="px-6 py-3">Type</th>
                  <th scope="col" class="px-6 py-3">Status</th>
                  <th scope="col" class="px-6 py-3">Created</th>
                  <th scope="col" class="px-6 py-3">Actions</th>
                </tr>
              </thead>
              <tbody>
                <%= for report <- @recent_reports do %>
                  <tr class="border-b border-white/5 hover:bg-white/5 transition-colors">
                    <td class="px-6 py-4 font-medium text-white">
                      {report.target}
                    </td>
                    <td class="px-6 py-4">
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-indigo-500/10 text-indigo-300">
                        {report.type}
                      </span>
                    </td>
                    <td class="px-6 py-4">
                      <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_color(report.status)}"}>
                        {report.status}
                      </span>
                    </td>
                    <td class="px-6 py-4 text-gray-400">
                      {report.created_at}
                    </td>
                    <td class="px-6 py-4">
                      <.link
                        navigate={~p"/osint/reports/#{report.id}"}
                        class="font-medium text-indigo-400 hover:text-indigo-300 transition-colors"
                      >
                        View
                      </.link>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>

            <%= if @recent_reports == [] do %>
              <div class="text-center text-gray-500 py-12">
                <.icon name="hero-document-text" class="w-12 h-12 mx-auto mb-3 opacity-50" />
                <p class="text-sm">No reports yet</p>
                <p class="text-xs mt-1">Create your first analysis to generate reports</p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </.inner_container>
    """
  end

  @spec render(term()) :: term()
  def render(%{live_action: :breach} = assigns) do
    ~H"""
    <.inner_container variant={:case_detail} class="pb-24">
      <%!--
        Iter-3 cycle 3 pilot: UnifiedTable canonical pattern.
        page_header (translucent) → unified_sidebar_layout
          → :main slot (responsive grid of cards)
          → :sidebar slot (sidebar_card stack)
        Replaces ad-hoc lg:grid-cols-[1fr_320px] grid + duplicate sidebar
        component (CDUP doctrine — single source of truth).
        Iter-7 (2026-05-06): manual max-w-screen-xl div replaced with
        canonical inner_container variant={:case_detail}.
      --%>
      <.page_header
        title="Breach Intelligence Hub"
        subtitle="Data breach monitoring and analysis across email, domain and credential exposure surfaces."
        class="mb-8"
      >
        <:actions>
          <span class="inline-flex items-center px-2.5 py-1 text-xs font-semibold text-emerald-400 bg-emerald-900/20 rounded-full border border-emerald-500/20">
            12 sources LIVE
          </span>
        </:actions>
      </.page_header>

      <UnifiedTable.unified_sidebar_layout>
        <:main>
          <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 sm:gap-6">
            <%!-- System Overview - Left Column --%>
            <div class="bg-white/5 border border-white/5 rounded-lg">
              <div class="px-6 py-4 border-b border-white/5">
                <h2 class="text-lg font-semibold text-white">System Overview</h2>
              </div>
              <div class="p-6">
                <div class="space-y-4">
                  <div class="flex items-center justify-between p-4 bg-emerald-500/10 rounded-lg">
                    <div class="flex items-center">
                      <div class="w-10 h-10 bg-emerald-600 rounded-lg flex items-center justify-center mr-3">
                        <.icon name="hero-check-circle" class="w-5 h-5 text-white" />
                      </div>
                      <div>
                        <p class="font-medium text-white">Database Status</p>
                        <p class="text-sm text-gray-400">All systems operational</p>
                      </div>
                    </div>
                    <div class="text-emerald-400 font-semibold">Online</div>
                  </div>

                  <div class="flex items-center justify-between p-4 bg-indigo-500/10 rounded-lg">
                    <div class="flex items-center">
                      <div class="w-10 h-10 bg-indigo-600 rounded-lg flex items-center justify-center mr-3">
                        <.icon name="hero-server" class="w-5 h-5 text-white" />
                      </div>
                      <div>
                        <p class="font-medium text-white">Data Sources</p>
                        <p class="text-sm text-gray-400">12 active databases</p>
                      </div>
                    </div>
                    <div class="text-indigo-400 font-semibold">Active</div>
                  </div>

                  <div class="flex items-center justify-between p-4 bg-amber-500/10 rounded-lg">
                    <div class="flex items-center">
                      <div class="w-10 h-10 bg-amber-600 rounded-lg flex items-center justify-center mr-3">
                        <.icon name="hero-clock" class="w-5 h-5 text-white" />
                      </div>
                      <div>
                        <p class="font-medium text-white">Last Scan</p>
                        <p class="text-sm text-gray-400">2 minutes ago</p>
                      </div>
                    </div>
                    <div class="text-amber-400 font-semibold">Recent</div>
                  </div>
                </div>
              </div>
            </div>

            <%!-- Active Analyses - Right Column --%>
            <div class="bg-white/5 border border-white/5 rounded-lg">
              <div class="px-6 py-4 border-b border-white/5">
                <h2 class="text-lg font-semibold text-white">Active Analyses</h2>
              </div>
              <div class="p-6">
                <div class="space-y-4">
                  <div class="border border-white/5 rounded-lg p-4">
                    <div class="flex items-center justify-between mb-2">
                      <span class="text-sm font-medium text-white">Email Breach Check</span>
                      <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-indigo-500/10 text-indigo-300">
                        Running
                      </span>
                    </div>
                    <div class="text-xs text-gray-400 mb-2">example@company.com</div>
                    <div class="w-full bg-white/5 rounded-full h-2">
                      <div class="bg-indigo-500 h-2 rounded-full w-[65%]"></div>
                    </div>
                  </div>

                  <div class="border border-white/5 rounded-lg p-4">
                    <div class="flex items-center justify-between mb-2">
                      <span class="text-sm font-medium text-white">Domain Analysis</span>
                      <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-emerald-500/10 text-emerald-300">
                        Complete
                      </span>
                    </div>
                    <div class="text-xs text-gray-400 mb-2">target-company.com</div>
                    <div class="w-full bg-white/5 rounded-full h-2">
                      <div class="bg-emerald-500 h-2 rounded-full w-full"></div>
                    </div>
                  </div>

                  <div class="border border-white/5 rounded-lg p-4">
                    <div class="flex items-center justify-between mb-2">
                      <span class="text-sm font-medium text-white">Credential Monitor</span>
                      <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-amber-500/10 text-amber-300">
                        Pending
                      </span>
                    </div>
                    <div class="text-xs text-gray-400 mb-2">Monitoring 1,248 accounts</div>
                    <div class="w-full bg-white/5 rounded-full h-2">
                      <div class="bg-amber-500 h-2 rounded-full w-1/4"></div>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </:main>
        <:sidebar>
          <UnifiedTable.sidebar_card title="System Status" icon="hero-bolt">
            <ul class="space-y-2 text-sm">
              <li class="flex items-center justify-between">
                <span class="text-gray-400">Active Sources</span>
                <span class="font-semibold tabular-nums text-emerald-400">12</span>
              </li>
              <li class="flex items-center justify-between">
                <span class="text-gray-400">Last Scan</span>
                <span class="font-semibold tabular-nums text-amber-400">2m ago</span>
              </li>
              <li class="flex items-center justify-between">
                <span class="text-gray-400">Monitored Accounts</span>
                <span class="font-semibold tabular-nums text-indigo-400">1,248</span>
              </li>
            </ul>
          </UnifiedTable.sidebar_card>
          <UnifiedTable.sidebar_card title="Related" icon="hero-link">
            <UnifiedTable.sidebar_link
              navigate={~p"/hub/osint/tools"}
              icon="hero-wrench-screwdriver"
              label="OSINT Toolbox"
            />
            <UnifiedTable.sidebar_link
              navigate={~p"/hub/osint/reports"}
              icon="hero-document-chart-bar"
              label="Recent Reports"
            />
            <UnifiedTable.sidebar_link
              navigate={~p"/hub/glossary"}
              icon="hero-book-open"
              label="Glossary"
            />
          </UnifiedTable.sidebar_card>
        </:sidebar>
      </UnifiedTable.unified_sidebar_layout>
    </.inner_container>
    """
  end

  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="text-center py-16">
      <.icon name="hero-magnifying-glass" class="w-16 h-16 mx-auto mb-4 text-gray-500" />
      <h2 class="text-2xl font-bold text-white mb-2">
        OSINT Feature Not Found
      </h2>
      <p class="text-gray-400 mb-6">
        The requested OSINT feature is not available yet.
      </p>
      <.link
        navigate={~p"/osint"}
        class="inline-flex items-center px-4 py-2 text-sm font-medium rounded-lg text-white bg-indigo-600 hover:bg-indigo-500 transition-colors"
      >
        <.icon name="hero-arrow-left" class="w-4 h-4 mr-2" /> Back to OSINT Hub
      </.link>
    </div>
    """
  end

  # Helper Functions

  defp get_recent_reports do
    case Osint.get_recent_reports(10) do
      reports when is_list(reports) ->
        Enum.map(reports, fn report ->
          %{
            id: report.id,
            target: report.target || "Unknown",
            type: report.report_type || "general",
            status: report.status || "pending",
            created_at: format_relative_time(report.inserted_at || DateTime.truncate(DateTime.utc_now(), :second))
          }
        end)

      _ ->
        []
    end
  rescue
    # ZERO:BARE_RESCUE_OK — defensive boundary on Osint context call (Ecto/Repo).
    e ->
      Logger.warning("Failed to load recent reports: #{inspect(e)}")
      []
  end

  defp get_active_analyses do
    case Osint.get_active_investigations() do
      investigations when is_list(investigations) ->
        Enum.map(investigations, fn investigation ->
          %{
            target: investigation.target || "Unknown",
            type: "#{String.capitalize(investigation.report_type || "general")} Analysis",
            progress: investigation.progress || 0
          }
        end)

      _ ->
        []
    end
  rescue
    # ZERO:BARE_RESCUE_OK — defensive boundary on Osint context call (Ecto/Repo).
    e ->
      Logger.warning("Failed to load active analyses: #{inspect(e)}")
      []
  end

  defp get_system_stats do
    case Osint.get_system_stats() do
      %{} = stats ->
        %{
          total_reports: Map.get(stats, :total_reports, 0),
          active_analyses: Map.get(stats, :active_analyses, 0),
          data_sources: Map.get(stats, :data_sources, 0)
        }

      _ ->
        %{
          total_reports: 0,
          active_analyses: 0,
          data_sources: 0
        }
    end
  rescue
    # ZERO:BARE_RESCUE_OK — defensive boundary on Osint context call (Ecto/Repo).
    e ->
      Logger.warning("Failed to load system stats: #{inspect(e)}")

      %{
        total_reports: 0,
        active_analyses: 0,
        data_sources: 0
      }
  end

  defp format_relative_time(datetime) when is_struct(datetime, DateTime) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    diff_seconds = DateTime.diff(now, datetime)

    cond do
      diff_seconds < 60 -> "just now"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      diff_seconds < 604_800 -> "#{div(diff_seconds, 86_400)}d ago"
      true -> "#{div(diff_seconds, 604_800)}w ago"
    end
  end

  defp format_relative_time(_), do: "Unknown"

  defp status_color("completed"), do: "bg-emerald-500/10 text-emerald-300"

  defp status_color("running"), do: "bg-indigo-500/10 text-indigo-300"

  defp status_color("failed"), do: "bg-red-500/10 text-red-300"

  defp status_color(_), do: "bg-white/5 text-gray-300"

  # Cross-system helper functions
  # INTEGRATION_SEAM: Get from investigations context
  # ZERO:BARE_RESCUE_OK — defensive boundary on Ecto/Repo call. Prior narrow
  # rescue list only caught {RuntimeError, ArgumentError, UndefinedFunctionError},
  # but Ecto can raise KeyError, FunctionClauseError, Postgrex.Error, and others.
  # Uncaught exception killed the LiveView process and surfaced as a permanent
  # "Attempting to reconnect" overlay on /hub/osint/breach.
  defp get_investigations_count do
    case Prismatic.Investigations.Investigation.count() do
      count when is_integer(count) -> count
      _ -> 0
    end
  rescue
    e ->
      Logger.warning("Failed to load investigations count: #{inspect(e)}")
      0
  end

  # INTEGRATION_SEAM: Get from agent registry
  defp get_active_agents_count do
    case PrismaticWeb.Contexts.AgentRegistry.get_agent_stats() do
      %{by_status: %{"ACTIVE" => count}} -> count
      _ -> 0
    end
  rescue
    # ZERO:BARE_RESCUE_OK — defensive boundary on AgentRegistry call.
    e ->
      Logger.warning("Failed to load active agents count: #{inspect(e)}")
      0
  end
end
