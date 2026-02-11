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

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    # Ensure PrismaticDd is started
    case Application.ensure_all_started(:prismatic_dd) do
      {:ok, _} -> :ok
      {:error, _} -> :ok
    end

    socket =
      socket
      |> assign(:page_title, "Due Diligence")
      |> load_stats()

    {:ok, socket}
  end

  defp load_stats(socket) do
    cases = PrismaticDd.list_cases()
    entities = PrismaticDd.list_entities()
    relationships = PrismaticDd.list_relationships()

    entity_type_counts = %{
      person: Enum.count(entities, &(&1.type == :person)),
      company: Enum.count(entities, &(&1.type == :company)),
      domain: Enum.count(entities, &(&1.type == :domain)),
      asset: Enum.count(entities, &(&1.type == :asset)),
      document: Enum.count(entities, &(&1.type == :document))
    }

    risk_counts = %{
      unknown: Enum.count(cases, &(&1.risk_level == :unknown)),
      low: Enum.count(cases, &(&1.risk_level == :low)),
      medium: Enum.count(cases, &(&1.risk_level == :medium)),
      high: Enum.count(cases, &(&1.risk_level == :high)),
      critical: Enum.count(cases, &(&1.risk_level == :critical))
    }

    status_counts = %{
      draft: Enum.count(cases, &(&1.status == :draft)),
      active: Enum.count(cases, &(&1.status == :active)),
      review: Enum.count(cases, &(&1.status == :review)),
      closed: Enum.count(cases, &(&1.status == :closed))
    }

    socket
    |> assign(:cases, cases)
    |> assign(:entities, entities)
    |> assign(:relationships, relationships)
    |> assign(:stats, %{
      total_cases: length(cases),
      active_cases: Enum.count(cases, &(&1.status == :active)),
      total_entities: length(entities),
      persons: Enum.count(entities, &(&1.type == :person)),
      companies: Enum.count(entities, &(&1.type == :company)),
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
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Breadcrumb -->
      <nav class="flex mb-4" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-3">
          <li class="inline-flex items-center">
            <span class="inline-flex items-center text-sm font-medium text-gray-700 dark:text-gray-300">
              <svg
                class="w-3 h-3 mr-2.5"
                aria-hidden="true"
                xmlns="http://www.w3.org/2000/svg"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path d="M10.707 2.293a1 1 0 00-1.414 0l-7 7a1 1 0 001.414 1.414L4 10.414V17a1 1 0 001 1h2a1 1 0 001-1v-2a1 1 0 011-1h2a1 1 0 011 1v2a1 1 0 001 1h2a1 1 0 001-1v-6.586l.293.293a1 1 0 001.414-1.414l-7-7z" />
              </svg>
              DD
            </span>
          </li>
        </ol>
      </nav>
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
          Due Diligence Platform
        </h1>
        <p class="mt-2 text-gray-600 dark:text-gray-400">
          Entity-centric investigations with relationship graph exploration
        </p>
      </div>
      
    <!-- Stats Grid -->
      <div class="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-4 mb-8">
        <.link
          navigate={~p"/dd/cases"}
          class="bg-white dark:bg-gray-800 rounded-lg shadow p-4 hover:shadow-lg transition-shadow cursor-pointer group block"
        >
          <div class="flex items-center justify-between">
            <div class="text-sm text-gray-500 dark:text-gray-400">Cases</div>
            <svg
              class="w-4 h-4 text-gray-400 group-hover:text-blue-500 transition-colors"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
            </svg>
          </div>
          <div class="text-2xl font-bold text-gray-900 dark:text-white">{@stats.total_cases}</div>
        </.link>
        <.link
          navigate={~p"/dd/cases?status=active"}
          class="bg-white dark:bg-gray-800 rounded-lg shadow p-4 hover:shadow-lg transition-shadow cursor-pointer group block"
        >
          <div class="flex items-center justify-between">
            <div class="text-sm text-gray-500 dark:text-gray-400">Active</div>
            <svg
              class="w-4 h-4 text-gray-400 group-hover:text-green-500 transition-colors"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
            </svg>
          </div>
          <div class="text-2xl font-bold text-green-600">{@stats.active_cases}</div>
        </.link>
        <.link
          navigate={~p"/dd/entities"}
          class="bg-white dark:bg-gray-800 rounded-lg shadow p-4 hover:shadow-lg transition-shadow cursor-pointer group block"
        >
          <div class="flex items-center justify-between">
            <div class="text-sm text-gray-500 dark:text-gray-400">Entities</div>
            <svg
              class="w-4 h-4 text-gray-400 group-hover:text-blue-500 transition-colors"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
            </svg>
          </div>
          <div class="text-2xl font-bold text-blue-600">{@stats.total_entities}</div>
        </.link>
        <.link
          navigate={~p"/dd/entities?type=person"}
          class="bg-white dark:bg-gray-800 rounded-lg shadow p-4 hover:shadow-lg transition-shadow cursor-pointer group block"
        >
          <div class="flex items-center justify-between">
            <div class="text-sm text-gray-500 dark:text-gray-400">Persons</div>
            <svg
              class="w-4 h-4 text-gray-400 group-hover:text-purple-500 transition-colors"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
            </svg>
          </div>
          <div class="text-2xl font-bold text-purple-600">{@stats.persons}</div>
        </.link>
        <.link
          navigate={~p"/dd/entities?type=company"}
          class="bg-white dark:bg-gray-800 rounded-lg shadow p-4 hover:shadow-lg transition-shadow cursor-pointer group block"
        >
          <div class="flex items-center justify-between">
            <div class="text-sm text-gray-500 dark:text-gray-400">Companies</div>
            <svg
              class="w-4 h-4 text-gray-400 group-hover:text-orange-500 transition-colors"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
            </svg>
          </div>
          <div class="text-2xl font-bold text-orange-600">{@stats.companies}</div>
        </.link>
        <.link
          navigate={~p"/dd/graph"}
          class="bg-white dark:bg-gray-800 rounded-lg shadow p-4 hover:shadow-lg transition-shadow cursor-pointer group block"
        >
          <div class="flex items-center justify-between">
            <div class="text-sm text-gray-500 dark:text-gray-400">Relationships</div>
            <svg
              class="w-4 h-4 text-gray-400 group-hover:text-cyan-500 transition-colors"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
            </svg>
          </div>
          <div class="text-2xl font-bold text-cyan-600">{@stats.total_relationships}</div>
        </.link>
      </div>
      
    <!-- Quick Create -->
      <div class="flex items-center gap-3 mb-6">
        <.link
          navigate={~p"/dd/cases/new"}
          class="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm font-medium text-blue-600 dark:text-blue-400 border border-blue-600 dark:border-blue-400 rounded-lg hover:bg-blue-50 dark:hover:bg-blue-900/30 transition-colors"
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
          </svg>
          New Case
        </.link>
        <.link
          navigate={~p"/dd/entities/new"}
          class="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm font-medium text-purple-600 dark:text-purple-400 border border-purple-600 dark:border-purple-400 rounded-lg hover:bg-purple-50 dark:hover:bg-purple-900/30 transition-colors"
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
          </svg>
          New Entity
        </.link>
      </div>
      
    <!-- Charts Row -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
        <!-- Entity Type Distribution -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-3">Entity Types</h3>
          <div style="height: 200px;">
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
                        @entity_type_counts.person,
                        @entity_type_counts.company,
                        @entity_type_counts.domain,
                        @entity_type_counts.asset,
                        @entity_type_counts.document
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
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-3">Risk Levels</h3>
          <div style="height: 200px;">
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
                        @risk_counts.unknown,
                        @risk_counts.low,
                        @risk_counts.medium,
                        @risk_counts.high,
                        @risk_counts.critical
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
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-3">Case Status</h3>
          <div style="height: 200px;">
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
                        @status_counts.draft,
                        @status_counts.active,
                        @status_counts.review,
                        @status_counts.closed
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
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
        <.link
          navigate={~p"/dd/cases"}
          class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 hover:shadow-lg transition-shadow"
        >
          <div class="flex items-center gap-4">
            <div class="p-3 bg-blue-100 dark:bg-blue-900 rounded-lg">
              <svg class="w-6 h-6 text-blue-600 dark:text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
            </div>
            <div>
              <h3 class="font-semibold text-gray-900 dark:text-white">Cases</h3>
              <p class="text-sm text-gray-500 dark:text-gray-400">Manage investigations</p>
            </div>
          </div>
        </.link>

        <.link
          navigate={~p"/dd/entities"}
          class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 hover:shadow-lg transition-shadow"
        >
          <div class="flex items-center gap-4">
            <div class="p-3 bg-purple-100 dark:bg-purple-900 rounded-lg">
              <svg
                class="w-6 h-6 text-purple-600 dark:text-purple-400"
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
              <h3 class="font-semibold text-gray-900 dark:text-white">Entities</h3>
              <p class="text-sm text-gray-500 dark:text-gray-400">Browse persons & companies</p>
            </div>
          </div>
        </.link>

        <.link
          navigate={~p"/dd/graph"}
          class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 hover:shadow-lg transition-shadow"
        >
          <div class="flex items-center gap-4">
            <div class="p-3 bg-cyan-100 dark:bg-cyan-900 rounded-lg">
              <svg class="w-6 h-6 text-cyan-600 dark:text-cyan-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
                />
              </svg>
            </div>
            <div>
              <h3 class="font-semibold text-gray-900 dark:text-white">Graph Explorer</h3>
              <p class="text-sm text-gray-500 dark:text-gray-400">Visualize relationships</p>
            </div>
          </div>
        </.link>
      </div>
      
    <!-- Recent Cases -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="p-4 border-b border-gray-200 dark:border-gray-700 flex justify-between items-center">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Recent Cases</h2>
          <.link navigate={~p"/dd/cases/new"} class="text-sm text-blue-600 hover:underline dark:text-blue-400">
            + New Case
          </.link>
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
            <h3 class="mt-4 text-lg font-medium text-gray-900 dark:text-white">No investigation cases yet</h3>
            <p class="mt-2 text-sm text-gray-500 dark:text-gray-400 max-w-sm mx-auto">
              Start your first due diligence investigation by creating a case. Cases help you organize entities, relationships, and evidence.
            </p>
            <.link
              navigate={~p"/dd/cases/new"}
              class="mt-6 inline-flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 font-medium text-sm"
            >
              <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
              </svg>
              Create First Case
            </.link>
          </div>
        <% else %>
          <ul class="divide-y divide-gray-200 dark:divide-gray-700">
            <%= for case_data <- Enum.take(@cases, 5) do %>
              <li class="hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors">
                <.link navigate={~p"/dd/cases/#{case_data.id}"} class="block p-4">
                  <div class="flex justify-between items-start">
                    <div class="min-w-0 flex-1">
                      <h3 class="font-medium text-gray-900 dark:text-white truncate">
                        {case_data.name}
                      </h3>
                      <div class="mt-1 flex items-center gap-3 text-xs text-gray-500 dark:text-gray-400">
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
      <div class="mt-6 bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="p-4 border-b border-gray-200 dark:border-gray-700 flex justify-between items-center">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Recent Entities</h2>
          <.link navigate={~p"/dd/entities/new"} class="text-sm text-blue-600 hover:underline dark:text-blue-400">
            + New Entity
          </.link>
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
            <h3 class="mt-4 text-lg font-medium text-gray-900 dark:text-white">No entities created</h3>
            <p class="mt-2 text-sm text-gray-500 dark:text-gray-400 max-w-sm mx-auto">
              Entities represent persons, companies, domains, and assets in your investigations. Create your first entity to begin mapping relationships.
            </p>
            <.link
              navigate={~p"/dd/entities/new"}
              class="mt-6 inline-flex items-center gap-2 px-4 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700 font-medium text-sm"
            >
              <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
              </svg>
              Create First Entity
            </.link>
          </div>
        <% else %>
          <ul class="divide-y divide-gray-200 dark:divide-gray-700">
            <%= for entity <- Enum.take(@entities, 5) do %>
              <li class="hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors">
                <.link navigate={~p"/dd/entities/#{entity.id}"} class="block p-4">
                  <div class="flex justify-between items-start">
                    <div class="flex items-center gap-3 min-w-0">
                      <span class={entity_icon_class(entity.type)}>
                        {entity_icon(entity.type)}
                      </span>
                      <div class="min-w-0">
                        <div class="flex items-center gap-2">
                          <h3 class="font-medium text-gray-900 dark:text-white truncate">
                            {entity.name}
                          </h3>
                          <span class={entity_type_badge_class(entity.type)}>
                            {entity.type}
                          </span>
                        </div>
                        <div class="mt-1 flex items-center gap-3 text-xs text-gray-500 dark:text-gray-400">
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
    </div>
    """
  end

  defp status_badge_class(status) do
    base = "px-2 py-1 text-xs font-medium rounded"

    case status do
      :active -> "#{base} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      :draft -> "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
      :review -> "#{base} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      :closed -> "#{base} bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
      _ -> "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp risk_badge_class(risk) do
    base = "px-2 py-1 text-xs font-medium rounded"

    case risk do
      :low -> "#{base} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      :medium -> "#{base} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      :high -> "#{base} bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
      :critical -> "#{base} bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      _ -> "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp entity_type_badge_class(type) do
    base = "px-2 py-0.5 text-xs font-medium rounded-full"

    case type do
      :person -> "#{base} bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
      :company -> "#{base} bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
      :domain -> "#{base} bg-cyan-100 text-cyan-800 dark:bg-cyan-900 dark:text-cyan-300"
      :asset -> "#{base} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      _ -> "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp entity_icon_class(type) do
    base = "p-2 rounded-lg"

    case type do
      :person -> "#{base} bg-purple-100 text-purple-600 dark:bg-purple-900 dark:text-purple-400"
      :company -> "#{base} bg-blue-100 text-blue-600 dark:bg-blue-900 dark:text-blue-400"
      :domain -> "#{base} bg-green-100 text-green-600 dark:bg-green-900 dark:text-green-400"
      _ -> "#{base} bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-400"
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
