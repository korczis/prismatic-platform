defmodule PrismaticWeb.DD.Cases.Components.GraphTab do
  @moduledoc """
  Phoenix function component rendering the DD case relationship graph
  tab. Builds the JSON payload for the `DDEntityGraph` JS hook and
  emits `change_layout` events for the four supported layouts.

  Reads `graph` (relationship list) and `entities` (for resolving
  endpoint names in the fallback list).

  Extracted from `PrismaticWeb.DD.CasesLiveNew` (Phase 3).
  """

  use PrismaticWeb, :html

  alias PrismaticDd.Graph.Relationship
  alias PrismaticWeb.DD.Cases.Helpers.Export

  attr :graph, :list, required: true
  attr :entities, :list, required: true

  def graph_tab(assigns) do
    graph_json =
      assigns
      |> Export.graph_payload()
      |> Jason.encode!()

    assigns = assign(assigns, :graph_json, graph_json)

    ~H"""
    <%= if Enum.empty?(@graph) do %>
      <div class="p-12 text-center">
        <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
          />
        </svg>
        <h3 class="mt-4 text-lg font-medium text-white">No relationships mapped</h3>
        <p class="mt-2 text-sm text-gray-400 max-w-sm mx-auto">
          Create relationships between entities in this case to visualize the network graph. Add entities first, then link them together.
        </p>
      </div>
    <% else %>
      <div id="dd-entity-graph" phx-hook="DDEntityGraph" data-graph-data={@graph_json} phx-update="ignore">
        <!-- Layout controls -->
        <div class="flex flex-col sm:flex-row sm:items-center gap-2 mb-3">
          <div class="flex items-center gap-1.5 sm:gap-2 overflow-x-auto scrollbar-thin">
            <span class="text-xs font-medium text-gray-400 whitespace-nowrap">Layout:</span>
            <button
              phx-click="change_layout"
              phx-value-layout="fcose"
              class="px-2 py-1.5 sm:py-1 text-xs rounded bg-blue-600 text-white hover:bg-blue-700 whitespace-nowrap"
            >
              Force
            </button>
            <button
              phx-click="change_layout"
              phx-value-layout="dagre"
              class="px-2 py-1.5 sm:py-1 text-xs rounded bg-white/10 text-gray-300 hover:bg-white/[0.15] whitespace-nowrap"
            >
              Hierarchy
            </button>
            <button
              phx-click="change_layout"
              phx-value-layout="cola"
              class="px-2 py-1.5 sm:py-1 text-xs rounded bg-white/10 text-gray-300 hover:bg-white/[0.15] whitespace-nowrap"
            >
              Cola
            </button>
            <button
              phx-click="change_layout"
              phx-value-layout="circle"
              class="px-2 py-1.5 sm:py-1 text-xs rounded bg-white/10 text-gray-300 hover:bg-white/[0.15] whitespace-nowrap"
            >
              Circle
            </button>
          </div>
          <div class="flex-1"></div>
          <div class="flex items-center gap-2 sm:gap-3 text-[10px] sm:text-xs text-gray-400">
            <span class="flex items-center gap-1">
              <span class="w-2.5 h-2.5 sm:w-3 sm:h-3 rounded-full bg-purple-500 inline-block"></span> Person
            </span>
            <span class="flex items-center gap-1">
              <span class="w-2.5 h-2.5 sm:w-3 sm:h-3 rounded bg-blue-500 inline-block"></span> Company
            </span>
            <span class="flex items-center gap-1">
              <span class="w-2.5 h-2.5 sm:w-3 sm:h-3 rotate-45 bg-emerald-500 inline-block"></span> Domain
            </span>
          </div>
        </div>
        <!-- Graph container -->
        <div
          data-graph-container
          class="w-full rounded-lg border border-white/10 bg-gray-950 h-64 sm:h-80 md:h-96 lg:h-[500px] min-h-[300px]"
        >
        </div>
        <!-- Relationship list (fallback/detail) -->
        <details class="mt-4">
          <summary class="text-sm font-medium text-gray-400 cursor-pointer hover:text-gray-300">
            Relationship list ({length(@graph)})
          </summary>
          <div class="mt-2 space-y-2">
            <%= for rel <- @graph do %>
              <% from = Enum.find(@entities, &(&1.id == rel.from_id)) %>
              <% to = Enum.find(@entities, &(&1.id == rel.to_id)) %>
              <div class="flex items-center gap-3 p-2 text-sm bg-gray-950 rounded">
                <span class="font-medium text-white">{(from && from.name) || rel.from_id}</span>
                <span class="px-2 py-0.5 text-xs bg-blue-500/10 text-blue-300 rounded">
                  {Relationship.label(rel.type)}
                </span>
                <span class="font-medium text-white">{(to && to.name) || rel.to_id}</span>
              </div>
            <% end %>
          </div>
        </details>
      </div>
    <% end %>
    """
  end
end
