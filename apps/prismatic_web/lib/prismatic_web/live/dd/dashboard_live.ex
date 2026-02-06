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
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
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
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Cases</div>
          <div class="text-2xl font-bold text-gray-900 dark:text-white">{@stats.total_cases}</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Active</div>
          <div class="text-2xl font-bold text-green-600">{@stats.active_cases}</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Entities</div>
          <div class="text-2xl font-bold text-blue-600">{@stats.total_entities}</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Persons</div>
          <div class="text-2xl font-bold text-purple-600">{@stats.persons}</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Companies</div>
          <div class="text-2xl font-bold text-orange-600">{@stats.companies}</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Relationships</div>
          <div class="text-2xl font-bold text-cyan-600">{@stats.total_relationships}</div>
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
          <div class="p-8 text-center text-gray-500 dark:text-gray-400">
            No cases yet. Create your first investigation case.
          </div>
        <% else %>
          <ul class="divide-y divide-gray-200 dark:divide-gray-700">
            <%= for case_data <- Enum.take(@cases, 5) do %>
              <li class="p-4 hover:bg-gray-50 dark:hover:bg-gray-700">
                <.link navigate={~p"/dd/cases/#{case_data.id}"} class="block">
                  <div class="flex justify-between items-start">
                    <div>
                      <h3 class="font-medium text-gray-900 dark:text-white">{case_data.name}</h3>
                      <p class="text-sm text-gray-500 dark:text-gray-400">
                        {length(case_data.entity_ids)} entities
                      </p>
                    </div>
                    <div class="flex gap-2">
                      <span class={status_badge_class(case_data.status)}>
                        {case_data.status}
                      </span>
                      <span class={risk_badge_class(case_data.risk_level)}>
                        {case_data.risk_level}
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
          <div class="p-8 text-center text-gray-500 dark:text-gray-400">
            No entities yet. Create persons, companies, or other entities.
          </div>
        <% else %>
          <ul class="divide-y divide-gray-200 dark:divide-gray-700">
            <%= for entity <- Enum.take(@entities, 5) do %>
              <li class="p-4 hover:bg-gray-50 dark:hover:bg-gray-700">
                <.link navigate={~p"/dd/entities/#{entity.id}"} class="block">
                  <div class="flex justify-between items-start">
                    <div class="flex items-center gap-3">
                      <span class={entity_icon_class(entity.type)}>
                        {entity_icon(entity.type)}
                      </span>
                      <div>
                        <h3 class="font-medium text-gray-900 dark:text-white">{entity.name}</h3>
                        <p class="text-sm text-gray-500 dark:text-gray-400">{entity.type}</p>
                      </div>
                    </div>
                    <div class="text-xs text-gray-400">
                      {length(PrismaticDd.relationships_for(entity.id))} relationships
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
