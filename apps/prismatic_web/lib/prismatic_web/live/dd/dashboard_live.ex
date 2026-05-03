# OTEL:NO_LOGGING_OK - UI display LiveView, no business logic telemetry needed
defmodule PrismaticWeb.DD.DashboardLive do
  @moduledoc """
  Due Diligence Dashboard - Main landing page using PrismaticDd.

  Features:
  - Overview stats (cases, entities, relationships)
  - Recent cases list
  - Quick actions
  - Navigation to entities and graph explorer

  Route: /dd
  """

  # OTEL:NO_LOGGING_OK - Dashboard LiveView, telemetry emitted via PrismaticDd backend
  use PrismaticWeb, :live_view

  require Logger

  @impl true
  # PrismaticDd is started via supervision tree - no need for ensure_all_started
  def mount(_params, _session, socket) do
    # Assign safe defaults immediately for fast initial render,
    # then load real data asynchronously to avoid blocking mount (was 7s)
    socket =
      socket
      |> assign(:page_title, "Due Diligence")
      |> assign(:cases, [])
      |> assign(:entities, [])
      |> assign(:stats, %{
        total_cases: 0,
        active_cases: 0,
        total_entities: 0,
        persons: 0,
        companies: 0,
        total_relationships: 0
      })
      |> assign(:entity_type_counts, %{})
      |> assign(:risk_counts, %{})
      |> assign(:status_counts, %{})
      |> assign(:rel_counts, %{})
      |> assign(:recent_activity, [])

    # Defer heavy DB queries to after mount
    if connected?(socket), do: send(self(), :load_stats)

    {:ok, socket}
  end

  @impl true
  def handle_info(:load_stats, socket) do
    socket =
      try do
        load_stats(socket)
      rescue
        e in [
          RuntimeError,
          ArgumentError,
          ErlangError,
          KeyError,
          FunctionClauseError,
          Ecto.QueryError,
          DBConnection.ConnectionError,
          Postgrex.Error
        ] ->
          Logger.warning("#{__MODULE__} load_stats failed: #{inspect(e)}")
          socket
      end

    {:noreply, socket}
  end

  defp load_stats(socket) do
    cases = PrismaticDd.list_cases()
    entities = PrismaticDd.list_entities()
    relationships = PrismaticDd.list_relationships()

    # Single-pass frequency counting instead of N separate Enum.count calls
    entity_type_counts = Enum.frequencies_by(entities, & &1.type)
    risk_counts = Enum.frequencies_by(cases, & &1.risk_level)
    status_counts = Enum.frequencies_by(cases, & &1.status)

    # Only assign recent items for template rendering, not full collections
    recent_cases = cases |> Enum.sort_by(& &1.updated_at, {:desc, DateTime}) |> Enum.take(5)
    recent_entities = entities |> Enum.sort_by(& &1.updated_at, {:desc, DateTime}) |> Enum.take(5)

    socket
    |> assign(:cases, recent_cases)
    |> assign(:entities, recent_entities)
    |> assign(:stats, %{
      total_cases: length(cases),
      active_cases: Map.get(status_counts, :active, 0),
      total_entities: length(entities),
      persons: Map.get(entity_type_counts, :person, 0),
      companies: Map.get(entity_type_counts, :company, 0),
      total_relationships: length(relationships)
    })
    |> assign(:entity_type_counts, entity_type_counts)
    |> assign(:risk_counts, risk_counts)
    |> assign(:status_counts, status_counts)
    |> assign(
      :rel_counts,
      relationships
      |> Enum.flat_map(fn rel -> [rel.from_id, rel.to_id] end)
      |> Enum.frequencies()
    )
    |> assign(:recent_activity, build_recent_activity(entities, cases))
  end

  defp build_recent_activity(entities, cases) do
    recent_entities =
      entities
      |> Enum.sort_by(& &1.updated_at, {:desc, DateTime})
      |> Enum.take(5)

    recent_cases =
      cases
      |> Enum.sort_by(& &1.updated_at, {:desc, DateTime})
      |> Enum.take(5)

    (Enum.map(recent_entities, fn e ->
       %{type: :entity, item: e, time: e.updated_at}
     end) ++
       Enum.map(recent_cases, fn c ->
         %{type: :case, item: c, time: c.updated_at}
       end))
    |> Enum.sort_by(& &1.time, {:desc, DateTime})
    |> Enum.take(10)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="px-3 py-4 sm:px-4 md:p-6 bg-gray-950 min-h-screen">
      <.page_chrome
        title="Due Diligence Platform"
        subtitle="Entity-centric investigations with relationship graph exploration"
        breadcrumbs={[
          %{label: "Home", href: ~p"/"},
          %{label: "Due Diligence", href: ~p"/hub/dd"}
        ]}
      >
        <!-- Section Navigation Tabs -->
        <div class="mb-4 sm:mb-6 border-b border-white/5 -mx-3 px-3 sm:mx-0 sm:px-0">
          <nav class="flex space-x-1 overflow-x-auto scrollbar-thin pb-px" aria-label="DD Navigation">
            <.link
              navigate={~p"/hub/dd"}
              class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-blue-600 border-b-2 border-blue-600 text-blue-400 border-blue-400 whitespace-nowrap"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6"
                />
              </svg>
              Dashboard
            </.link>
            <.link
              navigate={~p"/hub/dd/cases"}
              class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-300 hover:border-b-2 hover:border-white/10 text-gray-400 hover:text-gray-200 whitespace-nowrap"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              Cases
            </.link>
            <.link
              navigate={~p"/hub/dd/entities"}
              class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-300 hover:border-b-2 hover:border-white/10 text-gray-400 hover:text-gray-200 whitespace-nowrap"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"
                />
              </svg>
              Entities
            </.link>
            <.link
              navigate={~p"/hub/dd/graph"}
              class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-300 hover:border-b-2 hover:border-white/10 text-gray-400 hover:text-gray-200 whitespace-nowrap"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
                />
              </svg>
              Graph
            </.link>
            <.link
              navigate={~p"/hub/perimeter"}
              class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-300 hover:border-b-2 hover:border-white/10 text-gray-400 hover:text-gray-200 whitespace-nowrap"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                />
              </svg>
              Perimeter
            </.link>
            <.link
              navigate={~p"/hub/dd/pipeline"}
              class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-300 hover:border-b-2 hover:border-white/10 text-gray-400 hover:text-gray-200 whitespace-nowrap"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
              </svg>
              Pipeline
            </.link>
            <.link
              navigate={~p"/hub/dd/dataroom"}
              class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-300 hover:border-b-2 hover:border-white/10 text-gray-400 hover:text-gray-200 whitespace-nowrap"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M5 8h14M5 8a2 2 0 110-4h14a2 2 0 110 4M5 8v10a2 2 0 002 2h10a2 2 0 002-2V8m-9 4h4"
                />
              </svg>
              Dataroom
            </.link>
            <.link
              navigate={~p"/hub/dd/capital"}
              class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-300 hover:border-b-2 hover:border-white/10 text-gray-400 hover:text-gray-200 whitespace-nowrap"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                />
              </svg>
              Capital
            </.link>
          </nav>
        </div>
        
    <!-- Stats Grid -->
        <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-2 sm:gap-4 mb-6 sm:mb-8">
          <.link
            navigate={~p"/hub/dd/cases"}
            class="bg-white/[0.03] rounded-lg shadow p-3 sm:p-4 hover:shadow-lg transition-shadow cursor-pointer group block active:scale-[0.98]"
          >
            <div class="flex items-center justify-between">
              <div class="text-sm text-gray-400">Cases</div>
              <svg
                class="w-4 h-4 text-gray-400 group-hover:text-blue-500 transition-colors"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
              </svg>
            </div>
            <div class="text-xl sm:text-2xl font-bold text-white">{@stats.total_cases}</div>
          </.link>
          <.link
            navigate={~p"/hub/dd/cases?status=active"}
            class="bg-white/[0.03] rounded-lg shadow p-3 sm:p-4 hover:shadow-lg transition-shadow cursor-pointer group block active:scale-[0.98]"
          >
            <div class="flex items-center justify-between">
              <div class="text-sm text-gray-400">Active</div>
              <svg
                class="w-4 h-4 text-gray-400 group-hover:text-green-500 transition-colors"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
              </svg>
            </div>
            <div class="text-xl sm:text-2xl font-bold text-green-600">{@stats.active_cases}</div>
          </.link>
          <.link
            navigate={~p"/hub/dd/entities"}
            class="bg-white/[0.03] rounded-lg shadow p-3 sm:p-4 hover:shadow-lg transition-shadow cursor-pointer group block active:scale-[0.98]"
          >
            <div class="flex items-center justify-between">
              <div class="text-sm text-gray-400">Entities</div>
              <svg
                class="w-4 h-4 text-gray-400 group-hover:text-blue-500 transition-colors"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
              </svg>
            </div>
            <div class="text-xl sm:text-2xl font-bold text-blue-600">{@stats.total_entities}</div>
          </.link>
          <.link
            navigate={~p"/hub/dd/entities?type=person"}
            class="bg-white/[0.03] rounded-lg shadow p-3 sm:p-4 hover:shadow-lg transition-shadow cursor-pointer group block active:scale-[0.98]"
          >
            <div class="flex items-center justify-between">
              <div class="text-sm text-gray-400">Persons</div>
              <svg
                class="w-4 h-4 text-gray-400 group-hover:text-purple-500 transition-colors"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
              </svg>
            </div>
            <div class="text-xl sm:text-2xl font-bold text-purple-600">{@stats.persons}</div>
          </.link>
          <.link
            navigate={~p"/hub/dd/entities?type=company"}
            class="bg-white/[0.03] rounded-lg shadow p-3 sm:p-4 hover:shadow-lg transition-shadow cursor-pointer group block active:scale-[0.98]"
          >
            <div class="flex items-center justify-between">
              <div class="text-sm text-gray-400">Companies</div>
              <svg
                class="w-4 h-4 text-gray-400 group-hover:text-orange-500 transition-colors"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
              </svg>
            </div>
            <div class="text-xl sm:text-2xl font-bold text-orange-600">{@stats.companies}</div>
          </.link>
          <.link
            navigate={~p"/hub/dd/graph"}
            class="bg-white/[0.03] rounded-lg shadow p-3 sm:p-4 hover:shadow-lg transition-shadow cursor-pointer group block active:scale-[0.98]"
          >
            <div class="flex items-center justify-between">
              <div class="text-sm text-gray-400">Relationships</div>
              <svg
                class="w-4 h-4 text-gray-400 group-hover:text-cyan-500 transition-colors"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
              </svg>
            </div>
            <div class="text-xl sm:text-2xl font-bold text-cyan-600">{@stats.total_relationships}</div>
          </.link>
        </div>
        
    <!-- Quick Create -->
        <div class="flex items-center gap-2 sm:gap-3 mb-4 sm:mb-6">
          <.link
            navigate={~p"/hub/dd/cases/new"}
            class="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm font-medium text-blue-400 border border-blue-600 border-blue-400 rounded-lg hover:bg-blue-50 hover:bg-blue-900/30 transition-colors"
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
            </svg>
            New Case
          </.link>
          <.link
            navigate={~p"/hub/dd/entities/new"}
            class="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm font-medium text-purple-400 border border-purple-600 border-purple-400 rounded-lg hover:bg-purple-50 hover:bg-purple-900/30 transition-colors"
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
            </svg>
            New Entity
          </.link>
        </div>
        
    <!-- Charts Row -->
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 sm:gap-6 mb-6 sm:mb-8">
          <!-- Entity Type Distribution -->
          <div class="bg-white/[0.03] rounded-lg shadow p-4">
            <div class="flex items-center justify-between mb-3">
              <h3 class="text-sm font-medium text-gray-400">Entity Types</h3>
              <.link navigate={~p"/hub/dd/entities"} class="text-xs text-blue-600 hover:underline text-blue-400">
                View All
              </.link>
            </div>
            <div class="h-40 sm:h-48 md:h-52">
              <canvas
                id="entity-type-chart"
                phx-hook="ChartJS"
                data-chart-type="doughnut"
                data-chart-data={
                  Jason.encode!(%{
                    labels: ["Person", "Company", "Domain", "Asset", "Document"],
                    datasets: [
                      %{
                        data: [
                          Map.get(@entity_type_counts, :person, 0),
                          Map.get(@entity_type_counts, :company, 0),
                          Map.get(@entity_type_counts, :domain, 0),
                          Map.get(@entity_type_counts, :asset, 0),
                          Map.get(@entity_type_counts, :document, 0)
                        ],
                        backgroundColor: [
                          "rgba(139, 92, 246, 0.8)",
                          "rgba(59, 130, 246, 0.8)",
                          "rgba(16, 185, 129, 0.8)",
                          "rgba(245, 158, 11, 0.8)",
                          "rgba(239, 68, 68, 0.8)"
                        ],
                        borderColor: [
                          "rgb(139, 92, 246)",
                          "rgb(59, 130, 246)",
                          "rgb(16, 185, 129)",
                          "rgb(245, 158, 11)",
                          "rgb(239, 68, 68)"
                        ],
                        borderWidth: 1
                      }
                    ]
                  })
                }
                data-chart-options={
                  Jason.encode!(%{
                    responsive: true,
                    maintainAspectRatio: false,
                    plugins: %{
                      legend: %{position: "right", labels: %{color: "#9ca3af", font: %{size: 11}}}
                    }
                  })
                }
              >
              </canvas>
            </div>
          </div>
          
    <!-- Case Risk Distribution -->
          <div class="bg-white/[0.03] rounded-lg shadow p-4">
            <div class="flex items-center justify-between mb-3">
              <h3 class="text-sm font-medium text-gray-400">Risk Levels</h3>
              <.link navigate={~p"/hub/dd/cases"} class="text-xs text-blue-600 hover:underline text-blue-400">
                View Cases
              </.link>
            </div>
            <div class="h-40 sm:h-48 md:h-52">
              <canvas
                id="risk-level-chart"
                phx-hook="ChartJS"
                data-chart-type="bar"
                data-chart-data={
                  Jason.encode!(%{
                    labels: ["Unknown", "Low", "Medium", "High", "Critical"],
                    datasets: [
                      %{
                        label: "Cases",
                        data: [
                          Map.get(@risk_counts, :unknown, 0),
                          Map.get(@risk_counts, :low, 0),
                          Map.get(@risk_counts, :medium, 0),
                          Map.get(@risk_counts, :high, 0),
                          Map.get(@risk_counts, :critical, 0)
                        ],
                        backgroundColor: [
                          "rgba(107, 114, 128, 0.8)",
                          "rgba(16, 185, 129, 0.8)",
                          "rgba(245, 158, 11, 0.8)",
                          "rgba(249, 115, 22, 0.8)",
                          "rgba(239, 68, 68, 0.8)"
                        ],
                        borderRadius: 4
                      }
                    ]
                  })
                }
                data-chart-options={
                  Jason.encode!(%{
                    responsive: true,
                    maintainAspectRatio: false,
                    plugins: %{legend: %{display: false}},
                    scales: %{
                      x: %{grid: %{color: "#374151"}, ticks: %{color: "#9ca3af"}},
                      y: %{grid: %{color: "#374151"}, ticks: %{color: "#9ca3af"}, beginAtZero: true}
                    }
                  })
                }
              >
              </canvas>
            </div>
          </div>
          
    <!-- Case Status Distribution -->
          <div class="bg-white/[0.03] rounded-lg shadow p-4">
            <div class="flex items-center justify-between mb-3">
              <h3 class="text-sm font-medium text-gray-400">Case Status</h3>
              <.link navigate={~p"/hub/dd/cases"} class="text-xs text-blue-600 hover:underline text-blue-400">
                View Cases
              </.link>
            </div>
            <div class="h-40 sm:h-48 md:h-52">
              <canvas
                id="case-status-chart"
                phx-hook="ChartJS"
                data-chart-type="doughnut"
                data-chart-data={
                  Jason.encode!(%{
                    labels: ["Draft", "Active", "Review", "Closed"],
                    datasets: [
                      %{
                        data: [
                          Map.get(@status_counts, :draft, 0),
                          Map.get(@status_counts, :active, 0),
                          Map.get(@status_counts, :review, 0),
                          Map.get(@status_counts, :closed, 0)
                        ],
                        backgroundColor: [
                          "rgba(107, 114, 128, 0.8)",
                          "rgba(16, 185, 129, 0.8)",
                          "rgba(245, 158, 11, 0.8)",
                          "rgba(59, 130, 246, 0.8)"
                        ],
                        borderColor: [
                          "rgb(107, 114, 128)",
                          "rgb(16, 185, 129)",
                          "rgb(245, 158, 11)",
                          "rgb(59, 130, 246)"
                        ],
                        borderWidth: 1
                      }
                    ]
                  })
                }
                data-chart-options={
                  Jason.encode!(%{
                    responsive: true,
                    maintainAspectRatio: false,
                    plugins: %{
                      legend: %{position: "right", labels: %{color: "#9ca3af", font: %{size: 11}}}
                    }
                  })
                }
              >
              </canvas>
            </div>
          </div>
        </div>
        
    <!-- Quick Actions -->
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-3 sm:gap-6 mb-6 sm:mb-8">
          <.link
            navigate={~p"/hub/dd/cases"}
            class="bg-white/[0.03] rounded-lg shadow p-6 hover:shadow-lg transition-shadow"
          >
            <div class="flex items-center gap-4">
              <div class="p-3 bg-blue-500/10 rounded-lg">
                <svg class="w-6 h-6 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                  />
                </svg>
              </div>
              <div>
                <h3 class="font-semibold text-white">Cases</h3>
                <p class="text-sm text-gray-400">Manage investigations</p>
              </div>
            </div>
          </.link>

          <.link
            navigate={~p"/hub/dd/entities"}
            class="bg-white/[0.03] rounded-lg shadow p-6 hover:shadow-lg transition-shadow"
          >
            <div class="flex items-center gap-4">
              <div class="p-3 bg-purple-500/10 rounded-lg">
                <svg
                  class="w-6 h-6 text-purple-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
                  />
                </svg>
              </div>
              <div>
                <h3 class="font-semibold text-white">Entities</h3>
                <p class="text-sm text-gray-400">Browse persons & companies</p>
              </div>
            </div>
          </.link>

          <.link
            navigate={~p"/hub/dd/graph"}
            class="bg-white/[0.03] rounded-lg shadow p-6 hover:shadow-lg transition-shadow"
          >
            <div class="flex items-center gap-4">
              <div class="p-3 bg-cyan-500/10 rounded-lg">
                <svg class="w-6 h-6 text-cyan-600 text-cyan-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
                  />
                </svg>
              </div>
              <div>
                <h3 class="font-semibold text-white">Graph Explorer</h3>
                <p class="text-sm text-gray-400">Visualize relationships</p>
              </div>
            </div>
          </.link>

          <.link
            navigate={~p"/hub/dd/dataroom"}
            class="bg-white/[0.03] rounded-lg shadow p-6 hover:shadow-lg transition-shadow"
          >
            <div class="flex items-center gap-4">
              <div class="p-3 bg-amber-500/10 rounded-lg">
                <svg
                  class="w-6 h-6 text-amber-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 8h14M5 8a2 2 0 110-4h14a2 2 0 110 4M5 8v10a2 2 0 002 2h10a2 2 0 002-2V8m-9 4h4"
                  />
                </svg>
              </div>
              <div>
                <h3 class="font-semibold text-white">Dataroom</h3>
                <p class="text-sm text-gray-400">M&A deal documents & Q&A</p>
              </div>
            </div>
          </.link>

          <.link
            navigate={~p"/hub/dd/pipeline-run"}
            class="bg-white/[0.03] rounded-lg shadow p-6 hover:shadow-lg transition-shadow"
          >
            <div class="flex items-center gap-4">
              <div class="p-3 bg-emerald-500/10 rounded-lg">
                <svg
                  class="w-6 h-6 text-emerald-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M13 10V3L4 14h7v7l9-11h-7z"
                  />
                </svg>
              </div>
              <div>
                <h3 class="font-semibold text-white">Run Pipeline</h3>
                <p class="text-sm text-gray-400">Quick DD assessment</p>
              </div>
            </div>
          </.link>
        </div>
        
    <!-- Platform Navigation -->
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-2 sm:gap-4 mb-6 sm:mb-8">
          <.link
            navigate={~p"/hub/dashboard"}
            class="bg-white/[0.03] rounded-lg shadow p-4 hover:shadow-lg hover:ring-2 hover:ring-blue-500/50 transition-all group block"
          >
            <div class="flex flex-col items-center text-center gap-2">
              <div class="p-3 bg-blue-500/50 rounded-full group-hover:scale-110 transition-transform">
                <svg class="w-6 h-6 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 5a1 1 0 011-1h14a1 1 0 011 1v2a1 1 0 01-1 1H5a1 1 0 01-1-1V5zM4 13a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H5a1 1 0 01-1-1v-6zM16 13a1 1 0 011-1h2a1 1 0 011 1v6a1 1 0 01-1 1h-2a1 1 0 01-1-1v-6z"
                  />
                </svg>
              </div>
              <div>
                <h4 class="text-sm font-semibold text-white group-hover:text-blue-600 group-hover:text-blue-400 transition-colors">
                  Dashboard
                </h4>
                <p class="text-xs text-gray-400">System overview</p>
              </div>
            </div>
          </.link>
          <.link
            navigate={~p"/hub/perimeter"}
            class="bg-white/[0.03] rounded-lg shadow p-4 hover:shadow-lg hover:ring-2 hover:ring-green-500/50 transition-all group block"
          >
            <div class="flex flex-col items-center text-center gap-2">
              <div class="p-3 bg-green-500/50 rounded-full group-hover:scale-110 transition-transform">
                <svg class="w-6 h-6 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                  />
                </svg>
              </div>
              <div>
                <h4 class="text-sm font-semibold text-white group-hover:text-green-600 group-hover:text-green-400 transition-colors">
                  Perimeter
                </h4>
                <p class="text-xs text-gray-400">Attack surface</p>
              </div>
            </div>
          </.link>
          <.link
            navigate={~p"/hub/investigations"}
            class="bg-white/[0.03] rounded-lg shadow p-4 hover:shadow-lg hover:ring-2 hover:ring-amber-500/50 transition-all group block"
          >
            <div class="flex flex-col items-center text-center gap-2">
              <div class="p-3 bg-amber-500/50 rounded-full group-hover:scale-110 transition-transform">
                <svg class="w-6 h-6 text-amber-600 text-amber-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                  />
                </svg>
              </div>
              <div>
                <h4 class="text-sm font-semibold text-white group-hover:text-amber-600 group-hover:text-amber-400 transition-colors">
                  Investigations
                </h4>
                <p class="text-xs text-gray-400">IR/PVM reports</p>
              </div>
            </div>
          </.link>
          <.link
            navigate={~p"/hub/health-dashboard"}
            class="bg-white/[0.03] rounded-lg shadow p-4 hover:shadow-lg hover:ring-2 hover:ring-red-500/50 transition-all group block"
          >
            <div class="flex flex-col items-center text-center gap-2">
              <div class="p-3 bg-red-500/50 rounded-full group-hover:scale-110 transition-transform">
                <svg class="w-6 h-6 text-red-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4.318 6.318a4.5 4.5 0 000 6.364L12 20.364l7.682-7.682a4.5 4.5 0 00-6.364-6.364L12 7.636l-1.318-1.318a4.5 4.5 0 00-6.364 0z"
                  />
                </svg>
              </div>
              <div>
                <h4 class="text-sm font-semibold text-white group-hover:text-red-600 group-hover:text-red-400 transition-colors">
                  Health
                </h4>
                <p class="text-xs text-gray-400">System health</p>
              </div>
            </div>
          </.link>
        </div>
        
    <!-- Recent Activity Feed -->
        <div class="mb-8 bg-white/[0.03] rounded-lg shadow">
          <div class="p-4 border-b border-white/5 flex justify-between items-center">
            <h2 class="text-lg font-semibold text-white">Recent Activity</h2>
          </div>
          <%= if Enum.empty?(@recent_activity) do %>
            <div class="p-6 text-center text-gray-400 text-sm">No recent activity</div>
          <% else %>
            <ul class="divide-y divide-white/5">
              <%= for activity <- Enum.take(@recent_activity, 8) do %>
                <li class="hover:bg-white/5 transition-colors">
                  <%= if activity.type == :case do %>
                    <.link navigate={~p"/hub/dd/cases/#{activity.item.id}"} class="flex items-center gap-3 p-3">
                      <span class="flex-shrink-0 w-8 h-8 rounded-full bg-blue-500/50 flex items-center justify-center">
                        <svg class="w-4 h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="2"
                            d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                          />
                        </svg>
                      </span>
                      <div class="min-w-0 flex-1">
                        <p class="text-sm font-medium text-white truncate">{activity.item.name}</p>
                        <p class="text-xs text-gray-400">Case updated</p>
                      </div>
                      <span class={status_badge_class(activity.item.status)}>{activity.item.status}</span>
                    </.link>
                  <% else %>
                    <.link navigate={~p"/hub/dd/entities/#{activity.item.id}"} class="flex items-center gap-3 p-3">
                      <span class="flex-shrink-0 w-8 h-8 rounded-full bg-purple-500/50 flex items-center justify-center">
                        <svg class="w-4 h-4 text-purple-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="2"
                            d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"
                          />
                        </svg>
                      </span>
                      <div class="min-w-0 flex-1">
                        <p class="text-sm font-medium text-white truncate">{activity.item.name}</p>
                        <p class="text-xs text-gray-400">Entity updated</p>
                      </div>
                      <span class={entity_type_badge_class(activity.item.type)}>{activity.item.type}</span>
                    </.link>
                  <% end %>
                </li>
              <% end %>
            </ul>
          <% end %>
        </div>
        
    <!-- Recent Cases -->
        <div class="bg-white/[0.03] rounded-lg shadow">
          <div class="p-4 border-b border-white/5 flex justify-between items-center">
            <h2 class="text-lg font-semibold text-white">Recent Cases</h2>
            <div class="flex items-center gap-3">
              <.link navigate={~p"/hub/dd/cases"} class="text-sm text-gray-500 hover:text-gray-400 hover:text-gray-200">
                View All
              </.link>
              <.link navigate={~p"/hub/dd/cases/new"} class="text-sm text-blue-600 hover:underline text-blue-400">
                + New Case
              </.link>
            </div>
          </div>
          <%= if Enum.empty?(@cases) do %>
            <div class="p-12 text-center">
              <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              <h3 class="mt-4 text-lg font-medium text-white">No investigation cases yet</h3>
              <p class="mt-2 text-sm text-gray-400 max-w-sm mx-auto">
                Start your first due diligence investigation by creating a case. Cases help you organize entities, relationships, and evidence.
              </p>
              <.link
                navigate={~p"/hub/dd/cases/new"}
                class="mt-6 inline-flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 font-medium text-sm"
              >
                <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
                </svg>
                Create First Case
              </.link>
            </div>
          <% else %>
            <ul class="divide-y divide-white/5">
              <%= for case_data <- Enum.take(@cases, 5) do %>
                <li class="hover:bg-white/5 transition-colors">
                  <.link navigate={~p"/hub/dd/cases/#{case_data.id}"} class="block p-4">
                    <div class="flex justify-between items-start">
                      <div class="min-w-0 flex-1">
                        <h3 class="font-medium text-white truncate">
                          {case_data.name}
                        </h3>
                        <div class="mt-1 flex items-center gap-3 text-xs text-gray-400">
                          <span class="inline-flex items-center gap-1">
                            <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                              <path
                                stroke-linecap="round"
                                stroke-linejoin="round"
                                stroke-width="2"
                                d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"
                              />
                            </svg>
                            {length(case_data.entity_ids)} entities
                          </span>
                          <%= if case_data.description != "" do %>
                            <span class="truncate max-w-[200px]">{case_data.description}</span>
                          <% end %>
                        </div>
                      </div>
                      <div class="flex items-center gap-2 ml-4 flex-shrink-0">
                        <span class={risk_badge_class(case_data.risk_level)}>
                          {case_data.risk_level}
                        </span>
                        <span class={status_badge_class(case_data.status)}>
                          {case_data.status}
                        </span>
                      </div>
                    </div>
                  </.link>
                </li>
              <% end %>
            </ul>
          <% end %>
        </div>
        
    <!-- Recent Entities -->
        <div class="mt-6 bg-white/[0.03] rounded-lg shadow">
          <div class="p-4 border-b border-white/5 flex justify-between items-center">
            <h2 class="text-lg font-semibold text-white">Recent Entities</h2>
            <div class="flex items-center gap-3">
              <.link navigate={~p"/hub/dd/entities"} class="text-sm text-gray-500 hover:text-gray-400 hover:text-gray-200">
                View All
              </.link>
              <.link navigate={~p"/hub/dd/entities/new"} class="text-sm text-blue-600 hover:underline text-blue-400">
                + New Entity
              </.link>
            </div>
          </div>
          <%= if Enum.empty?(@entities) do %>
            <div class="p-12 text-center">
              <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
                />
              </svg>
              <h3 class="mt-4 text-lg font-medium text-white">No entities created</h3>
              <p class="mt-2 text-sm text-gray-400 max-w-sm mx-auto">
                Entities represent persons, companies, domains, and assets in your investigations. Create your first entity to begin mapping relationships.
              </p>
              <.link
                navigate={~p"/hub/dd/entities/new"}
                class="mt-6 inline-flex items-center gap-2 px-4 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700 font-medium text-sm"
              >
                <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
                </svg>
                Create First Entity
              </.link>
            </div>
          <% else %>
            <ul class="divide-y divide-white/5">
              <%= for entity <- Enum.take(@entities, 5) do %>
                <li class="hover:bg-white/5 transition-colors">
                  <.link navigate={~p"/hub/dd/entities/#{entity.id}"} class="block p-4">
                    <div class="flex justify-between items-start">
                      <div class="flex items-center gap-3 min-w-0">
                        <span class={entity_icon_class(entity.type)}>
                          {entity_icon(entity.type)}
                        </span>
                        <div class="min-w-0">
                          <div class="flex items-center gap-2">
                            <h3 class="font-medium text-white truncate">
                              {entity.name}
                            </h3>
                            <span class={entity_type_badge_class(entity.type)}>
                              {entity.type}
                            </span>
                          </div>
                          <div class="mt-1 flex items-center gap-3 text-xs text-gray-400">
                            <span class="inline-flex items-center gap-1">
                              <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                <path
                                  stroke-linecap="round"
                                  stroke-linejoin="round"
                                  stroke-width="2"
                                  d="M7 7h.01M7 3h5c.512 0 1.024.195 1.414.586l7 7a2 2 0 010 2.828l-7 7a2 2 0 01-2.828 0l-7-7A2 2 0 013 12V7a4 4 0 014-4z"
                                />
                              </svg>
                              {map_size(entity.identifiers)} identifiers
                            </span>
                            <span class="inline-flex items-center gap-1">
                              <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                <path
                                  stroke-linecap="round"
                                  stroke-linejoin="round"
                                  stroke-width="2"
                                  d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
                                />
                              </svg>
                              {Map.get(@rel_counts, entity.id, 0)} relationships
                            </span>
                          </div>
                        </div>
                      </div>
                    </div>
                  </.link>
                </li>
              <% end %>
            </ul>
          <% end %>
        </div>
      </.page_chrome>
    </div>
    """
  end

  defp status_badge_class(status) do
    base = "px-2 py-1 text-xs font-medium rounded"

    case status do
      :active -> "#{base} bg-green-500/10 text-green-300"
      :draft -> "#{base} bg-white/5 text-gray-300"
      :review -> "#{base} bg-yellow-500/10 text-yellow-300"
      :closed -> "#{base} bg-blue-500/10 text-blue-300"
      _ -> "#{base} bg-white/5 text-gray-300"
    end
  end

  defp risk_badge_class(risk) do
    base = "px-2 py-1 text-xs font-medium rounded"

    case risk do
      :low -> "#{base} bg-green-500/10 text-green-300"
      :medium -> "#{base} bg-yellow-500/10 text-yellow-300"
      :high -> "#{base} bg-orange-500/10 text-orange-300"
      :critical -> "#{base} bg-red-500/10 text-red-300"
      _ -> "#{base} bg-white/5 text-gray-300"
    end
  end

  defp entity_type_badge_class(type) do
    base = "px-2 py-0.5 text-xs font-medium rounded-full"

    case type do
      :person -> "#{base} bg-purple-500/10 text-purple-300"
      :company -> "#{base} bg-orange-500/10 text-orange-300"
      :domain -> "#{base} bg-cyan-900 text-cyan-300"
      :asset -> "#{base} bg-yellow-500/10 text-yellow-300"
      _ -> "#{base} bg-white/5 text-gray-300"
    end
  end

  defp entity_icon_class(type) do
    base = "p-2 rounded-lg"

    case type do
      :person -> "#{base} bg-purple-500/10 text-purple-400"
      :company -> "#{base} bg-blue-500/10 text-blue-400"
      :domain -> "#{base} bg-green-500/10 text-green-400"
      _ -> "#{base} bg-white/5 text-gray-400"
    end
  end

  defp entity_icon(type) do
    case type do
      :person -> "👤"
      :company -> "🏢"
      :domain -> "🌐"
      :asset -> "💰"
      _ -> "📄"
    end
  end
end
