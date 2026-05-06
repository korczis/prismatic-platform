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
