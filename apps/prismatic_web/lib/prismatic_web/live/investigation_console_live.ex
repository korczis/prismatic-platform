defmodule PrismaticWeb.InvestigationConsoleLive do
  @moduledoc """
  LiveView Investigation Console for OSINT operations.

  Provides real-time interactive interface for:
  - Investigation case management
  - Entity graph visualization
  - Live crawl monitoring
  - Entity unification control
  - Graph analysis results
  - Investigation recommendations

  Step 6 of OSINT MVP 7×7 protocol.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Investigations
  alias Prismatic.Investigations.Case
  alias Prismatic.Investigations.EntityUnificationLayer
  alias Prismatic.Investigations.GraphInferenceEngine

  require Logger

  @type investigation_state :: %{
          case: Case.t() | nil,
          crawl_status: :idle | :running | :completed | :error,
          entities: [map()],
          unified_entities: map(),
          relationships: [map()],
          graph_analysis: map(),
          recommendations: [map()],
          artifacts: [map()],
          logs: [map()],
          selected_entity: String.t() | nil,
          view_mode: :overview | :entities | :graph | :artifacts | :logs
        }

  @impl true
  def mount(params, _session, socket) do
    case_id = params["case_id"]

    socket =
      socket
      |> assign(:page_title, "Investigation Console")
      |> assign(:investigation_state, initial_investigation_state())
      |> assign(:case_id, case_id)
      |> maybe_load_case(case_id)
      |> subscribe_to_investigation_updates()

    {:ok, socket, temporary_assigns: [logs: []]}
  end

  @impl true
  def handle_params(%{"case_id" => case_id} = params, _url, socket) do
    # Valid view modes whitelist for memory safety
    view_mode =
      case params["view"] do
        "overview" -> :overview
        "entities" -> :entities
        "graph" -> :graph
        "artifacts" -> :artifacts
        "logs" -> :logs
        _ -> :overview
      end

    socket =
      socket
      |> assign(:case_id, case_id)
      |> maybe_load_case(case_id)
      |> assign(:view_mode, view_mode)

    {:noreply, socket}
  end

  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center py-6">
            <div class="flex items-center">
              <.icon name="hero-magnifying-glass" class="h-8 w-8 text-blue-600 dark:text-blue-400 mr-3" />
              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Investigation Console</h1>
                <p :if={@investigation_state.case} class="text-sm text-gray-600 dark:text-gray-400">
                  Case: {@investigation_state.case.title}
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-4">
              <!-- Status Indicator -->
              <div class="flex items-center">
                <div class={[
                  "h-3 w-3 rounded-full mr-2",
                  case @investigation_state.crawl_status do
                    :idle -> "bg-gray-400"
                    :running -> "bg-yellow-400 animate-pulse"
                    :completed -> "bg-green-400"
                    :error -> "bg-red-400"
                  end
                ]}>
                </div>
                <span class="text-sm text-gray-600 dark:text-gray-400 capitalize">
                  {@investigation_state.crawl_status}
                </span>
              </div>
              
    <!-- Actions -->
              <div class="flex space-x-2">
                <button
                  :if={@investigation_state.crawl_status == :idle}
                  phx-click="start_investigation"
                  class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 focus:ring-4 focus:ring-blue-300 text-sm font-medium"
                >
                  Start Investigation
                </button>

                <button
                  :if={@investigation_state.crawl_status == :running}
                  phx-click="stop_investigation"
                  class="px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 focus:ring-4 focus:ring-red-300 text-sm font-medium"
                >
                  Stop Investigation
                </button>

                <button
                  phx-click="export_results"
                  class="px-4 py-2 bg-gray-600 text-white rounded-lg hover:bg-gray-700 focus:ring-4 focus:ring-gray-300 text-sm font-medium"
                >
                  Export
                </button>
              </div>
            </div>
          </div>
          
    <!-- Navigation Tabs -->
          <nav class="flex space-x-8 -mb-px">
            <button
              phx-click="change_view"
              phx-value-view="overview"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm",
                if(@view_mode == :overview,
                  do: "border-blue-500 text-blue-600",
                  else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"
                )
              ]}
            >
              Overview
            </button>

            <button
              phx-click="change_view"
              phx-value-view="entities"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm",
                if(@view_mode == :entities,
                  do: "border-blue-500 text-blue-600",
                  else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"
                )
              ]}
            >
              Entities ({length(@investigation_state.entities)})
            </button>

            <button
              phx-click="change_view"
              phx-value-view="graph"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm",
                if(@view_mode == :graph,
                  do: "border-blue-500 text-blue-600",
                  else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"
                )
              ]}
            >
              Graph Analysis
            </button>

            <button
              phx-click="change_view"
              phx-value-view="artifacts"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm",
                if(@view_mode == :artifacts,
                  do: "border-blue-500 text-blue-600",
                  else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"
                )
              ]}
            >
              Artifacts ({length(@investigation_state.artifacts)})
            </button>

            <button
              phx-click="change_view"
              phx-value-view="logs"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm",
                if(@view_mode == :logs,
                  do: "border-blue-500 text-blue-600",
                  else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"
                )
              ]}
            >
              Live Logs
            </button>
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <%= case @view_mode do %>
          <% :overview -> %>
            {render_overview(assigns)}
          <% :entities -> %>
            {render_entities_view(assigns)}
          <% :graph -> %>
            {render_graph_view(assigns)}
          <% :artifacts -> %>
            {render_artifacts_view(assigns)}
          <% :logs -> %>
            {render_logs_view(assigns)}
        <% end %>
      </div>
    </div>
    """
  end

  # Overview Dashboard
  defp render_overview(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Investigation Summary -->
      <div class="lg:col-span-2">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center mb-4">
            <.icon name="hero-chart-bar" class="h-5 w-5 text-gray-600 dark:text-gray-400 mr-2" />
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Investigation Progress</h3>
          </div>
          
    <!-- Progress Metrics -->
          <div class="grid grid-cols-2 gap-4 mb-6">
            <div class="text-center p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg">
              <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
                {length(@investigation_state.entities)}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Entities Discovered</div>
            </div>

            <div class="text-center p-4 bg-green-50 dark:bg-green-900/20 rounded-lg">
              <div class="text-2xl font-bold text-green-600 dark:text-green-400">
                {map_size(@investigation_state.unified_entities)}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Unified Entities</div>
            </div>

            <div class="text-center p-4 bg-purple-50 dark:bg-purple-900/20 rounded-lg">
              <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
                {length(@investigation_state.relationships)}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Relationships Found</div>
            </div>

            <div class="text-center p-4 bg-orange-50 dark:bg-orange-900/20 rounded-lg">
              <div class="text-2xl font-bold text-orange-600 dark:text-orange-400">
                {length(@investigation_state.artifacts)}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Artifacts Collected</div>
            </div>
          </div>
          
    <!-- Recent Activity -->
          <div class="border-t border-gray-200 dark:border-gray-700 pt-4">
            <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-3">Recent Activity</h4>
            <div class="space-y-2">
              <div :for={log <- Enum.take(@investigation_state.logs, 5)} class="flex items-center text-sm">
                <div class="h-1.5 w-1.5 bg-blue-400 rounded-full mr-3"></div>
                <span class="text-gray-600 dark:text-gray-400 mr-2">{log.timestamp}</span>
                <span class="text-gray-900 dark:text-white">{log.message}</span>
              </div>

              <div :if={length(@investigation_state.logs) == 0} class="text-gray-500 dark:text-gray-400 text-center py-4">
                No activity yet. Start investigation to begin.
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Quick Actions & Recommendations -->
      <div class="space-y-6">
        <!-- Recommendations -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center mb-4">
            <.icon name="hero-light-bulb" class="h-5 w-5 text-yellow-500 mr-2" />
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">AI Recommendations</h3>
          </div>

          <div :if={length(@investigation_state.recommendations) > 0} class="space-y-3">
            <div
              :for={rec <- Enum.take(@investigation_state.recommendations, 3)}
              class="p-3 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg border border-yellow-200 dark:border-yellow-800"
            >
              <div class="flex items-start">
                <div class="flex-shrink-0 mr-3">
                  <div class="h-2 w-2 bg-yellow-400 rounded-full mt-2"></div>
                </div>
                <div class="flex-1">
                  <p class="text-sm font-medium text-yellow-800 dark:text-yellow-200">{rec.title}</p>
                  <p class="text-xs text-yellow-600 dark:text-yellow-400 mt-1">{rec.description}</p>
                </div>
              </div>
            </div>
          </div>

          <div
            :if={length(@investigation_state.recommendations) == 0}
            class="text-center py-8 text-gray-500 dark:text-gray-400"
          >
            <.icon name="hero-light-bulb" class="h-8 w-8 mx-auto mb-2 opacity-50" />
            <p class="text-sm">No recommendations yet.</p>
            <p class="text-xs">Start investigation to get AI insights.</p>
          </div>
        </div>
        
    <!-- Quick Actions -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Quick Actions</h3>

          <div class="space-y-2">
            <button
              phx-click="manual_entity_unification"
              class="w-full px-3 py-2 text-left bg-gray-50 dark:bg-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 rounded-lg text-sm transition-colors"
            >
              <.icon name="hero-arrows-right-left" class="h-4 w-4 inline mr-2" /> Unify Entities Manually
            </button>

            <button
              phx-click="force_graph_analysis"
              class="w-full px-3 py-2 text-left bg-gray-50 dark:bg-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 rounded-lg text-sm transition-colors"
            >
              <.icon name="hero-chart-bar" class="h-4 w-4 inline mr-2" /> Re-run Graph Analysis
            </button>

            <button
              phx-click="export_case_data"
              class="w-full px-3 py-2 text-left bg-gray-50 dark:bg-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 rounded-lg text-sm transition-colors"
            >
              <.icon name="hero-arrow-down-tray" class="h-4 w-4 inline mr-2" /> Download Full Report
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Entities Management View
  defp render_entities_view(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
      <!-- Entity List -->
      <div class="lg:col-span-3">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
          <!-- Entity Filters -->
          <div class="p-4 border-b border-gray-200 dark:border-gray-700">
            <div class="flex items-center justify-between mb-4">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Discovered Entities</h3>
              <button
                phx-click="run_entity_unification"
                class="px-3 py-1 bg-blue-600 text-white rounded text-sm hover:bg-blue-700"
              >
                Unify Duplicates
              </button>
            </div>
            
    <!-- Filter Buttons -->
            <div class="flex flex-wrap gap-2">
              <button class="px-3 py-1 bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300 rounded-full text-xs hover:bg-gray-200 dark:hover:bg-gray-600">
                All ({length(@investigation_state.entities)})
              </button>
              <button class="px-3 py-1 bg-blue-100 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300 rounded-full text-xs hover:bg-blue-200 dark:hover:bg-blue-900/50">
                Persons
              </button>
              <button class="px-3 py-1 bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-300 rounded-full text-xs hover:bg-green-200 dark:hover:bg-green-900/50">
                Companies
              </button>
              <button class="px-3 py-1 bg-purple-100 dark:bg-purple-900/30 text-purple-700 dark:text-purple-300 rounded-full text-xs hover:bg-purple-200 dark:hover:bg-purple-900/50">
                Emails
              </button>
              <button class="px-3 py-1 bg-orange-100 dark:bg-orange-900/30 text-orange-700 dark:text-orange-300 rounded-full text-xs hover:bg-orange-200 dark:hover:bg-orange-900/50">
                Locations
              </button>
            </div>
          </div>
          
    <!-- Entity Cards -->
          <div class="p-4">
            <div :if={length(@investigation_state.entities) > 0} class="grid gap-4">
              <div
                :for={entity <- @investigation_state.entities}
                class={[
                  "border border-gray-200 dark:border-gray-700 rounded-lg p-4 hover:bg-gray-50 dark:hover:bg-gray-700/50 cursor-pointer transition-colors",
                  if(@selected_entity == entity.id, do: "ring-2 ring-blue-500", else: "")
                ]}
                phx-click="select_entity"
                phx-value-entity_id={entity.id}
              >
                <div class="flex items-start justify-between">
                  <div class="flex-1">
                    <div class="flex items-center mb-2">
                      <div class={[
                        "h-3 w-3 rounded-full mr-3",
                        case entity.type do
                          :person -> "bg-blue-400"
                          :company -> "bg-green-400"
                          :email -> "bg-purple-400"
                          :phone -> "bg-orange-400"
                          :url -> "bg-gray-400"
                          _ -> "bg-gray-300"
                        end
                      ]}>
                      </div>
                      <span class="font-medium text-gray-900 dark:text-white capitalize">
                        {entity.type}
                      </span>
                      <span class="ml-2 px-2 py-0.5 bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-400 rounded-full text-xs">
                        Confidence: {Float.round(entity.confidence * 100)}%
                      </span>
                    </div>

                    <div class="space-y-1">
                      <div :for={{key, value} <- entity.attributes} class="text-sm">
                        <span class="text-gray-600 dark:text-gray-400 capitalize">{key}:</span>
                        <span class="text-gray-900 dark:text-white ml-1">{value}</span>
                      </div>
                    </div>

                    <div class="mt-2 text-xs text-gray-500 dark:text-gray-500">
                      Sources: {length(entity.source_urls)} URLs
                    </div>
                  </div>

                  <div class="flex space-x-1">
                    <button class="p-1 text-gray-400 hover:text-blue-600 dark:hover:text-blue-400">
                      <.icon name="hero-pencil" class="h-4 w-4" />
                    </button>
                    <button class="p-1 text-gray-400 hover:text-red-600 dark:hover:text-red-400">
                      <.icon name="hero-trash" class="h-4 w-4" />
                    </button>
                  </div>
                </div>
              </div>
            </div>

            <div :if={length(@investigation_state.entities) == 0} class="text-center py-12">
              <.icon name="hero-user-group" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
              <p class="text-gray-500 dark:text-gray-400">No entities discovered yet.</p>
              <p class="text-sm text-gray-400 dark:text-gray-500">Start investigation to discover entities.</p>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Entity Details Panel -->
      <div class="lg:col-span-1">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6 sticky top-6">
          <div :if={@selected_entity} id="entity-details">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Entity Details</h3>
            <!-- Entity details content -->
            <div class="space-y-4">
              <div class="text-sm">
                <span class="text-gray-600 dark:text-gray-400">ID:</span>
                <span class="text-gray-900 dark:text-white ml-1 font-mono text-xs">{@selected_entity}</span>
              </div>
            </div>
          </div>

          <div :if={!@selected_entity} class="text-center text-gray-500 dark:text-gray-400 py-8">
            <.icon name="hero-cursor-arrow-rays" class="h-8 w-8 mx-auto mb-2 opacity-50" />
            <p class="text-sm">Select an entity to view details</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Graph Analysis View
  defp render_graph_view(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Graph Visualization -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Entity Relationship Graph</h3>
          <div class="flex space-x-2">
            <button class="px-3 py-1 bg-blue-600 text-white rounded text-sm hover:bg-blue-700">
              Recalculate
            </button>
            <button class="px-3 py-1 bg-gray-600 text-white rounded text-sm hover:bg-gray-700">
              Export SVG
            </button>
          </div>
        </div>
        
    <!-- Graph Canvas Placeholder -->
        <div class="h-96 bg-gray-50 dark:bg-gray-700 rounded-lg flex items-center justify-center border-2 border-dashed border-gray-300 dark:border-gray-600">
          <div class="text-center">
            <.icon name="hero-chart-bar" class="h-12 w-12 text-gray-400 mx-auto mb-2" />
            <p class="text-gray-500 dark:text-gray-400">Interactive Graph Visualization</p>
            <p class="text-sm text-gray-400 dark:text-gray-500">D3.js graph will be rendered here</p>
          </div>
        </div>
      </div>
      
    <!-- Graph Analytics -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Communities -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Detected Communities</h4>

          <div :if={Map.get(@investigation_state.graph_analysis, :communities)} class="space-y-3">
            <div
              :for={{community_id, members} <- @investigation_state.graph_analysis.communities}
              class="border border-gray-200 dark:border-gray-700 rounded-lg p-3"
            >
              <div class="flex items-center justify-between mb-2">
                <span class="font-medium text-gray-900 dark:text-white">Community {community_id}</span>
                <span class="text-sm text-gray-500 dark:text-gray-400">{length(members)} members</span>
              </div>
              <div class="flex flex-wrap gap-1">
                <span
                  :for={member <- Enum.take(members, 5)}
                  class="px-2 py-0.5 bg-blue-100 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300 rounded-full text-xs"
                >
                  {member}
                </span>
                <span
                  :if={length(members) > 5}
                  class="px-2 py-0.5 bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-400 rounded-full text-xs"
                >
                  +{length(members) - 5} more
                </span>
              </div>
            </div>
          </div>

          <div
            :if={!Map.get(@investigation_state.graph_analysis, :communities)}
            class="text-center py-8 text-gray-500 dark:text-gray-400"
          >
            <p class="text-sm">No communities detected yet.</p>
          </div>
        </div>
        
    <!-- Top Entities -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Most Influential Entities</h4>

          <div :if={Map.get(@investigation_state.graph_analysis, :influence_scores)} class="space-y-3">
            <div
              :for={{entity_id, score} <- Enum.take(@investigation_state.graph_analysis.influence_scores, 10)}
              class="flex items-center justify-between py-2 border-b border-gray-100 dark:border-gray-700 last:border-0"
            >
              <span class="text-sm font-medium text-gray-900 dark:text-white">{entity_id}</span>
              <div class="flex items-center">
                <div class="w-20 bg-gray-200 dark:bg-gray-700 rounded-full h-2 mr-3">
                  <div class="bg-blue-600 h-2 rounded-full" style={"width: #{Float.round(score * 100)}%"}></div>
                </div>
                <span class="text-xs text-gray-500 dark:text-gray-400">
                  {Float.round(score, 3)}
                </span>
              </div>
            </div>
          </div>

          <div
            :if={!Map.get(@investigation_state.graph_analysis, :influence_scores)}
            class="text-center py-8 text-gray-500 dark:text-gray-400"
          >
            <p class="text-sm">No influence scores calculated yet.</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Artifacts View
  defp render_artifacts_view(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Collected Artifacts</h3>
      </div>

      <div :if={length(@investigation_state.artifacts) > 0} class="divide-y divide-gray-200 dark:divide-gray-700">
        <div :for={artifact <- @investigation_state.artifacts} class="p-4 hover:bg-gray-50 dark:hover:bg-gray-700/50">
          <div class="flex items-start justify-between">
            <div class="flex-1">
              <div class="flex items-center mb-2">
                <.icon name="hero-document" class="h-4 w-4 text-gray-400 mr-2" />
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {artifact.url || "Unknown Source"}
                </span>
                <span
                  :if={artifact.status}
                  class={[
                    "ml-2 px-2 py-0.5 rounded-full text-xs",
                    if(artifact.status == :success,
                      do: "bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-300",
                      else: "bg-red-100 dark:bg-red-900/30 text-red-700 dark:text-red-300"
                    )
                  ]}
                >
                  {artifact.status}
                </span>
              </div>

              <p :if={artifact.content} class="text-sm text-gray-600 dark:text-gray-400 line-clamp-2 mb-2">
                {String.slice(artifact.content, 0, 200)}<span :if={String.length(artifact.content) > 200}>...</span>
              </p>

              <div class="flex items-center text-xs text-gray-500 dark:text-gray-500 space-x-4">
                <span :if={artifact.timestamp}>
                  <.icon name="hero-clock" class="h-3 w-3 inline mr-1" />
                  {artifact.timestamp}
                </span>
                <span :if={artifact.content}>
                  {String.length(artifact.content)} characters
                </span>
              </div>
            </div>

            <div class="flex space-x-2 ml-4">
              <button class="p-1 text-gray-400 hover:text-blue-600 dark:hover:text-blue-400">
                <.icon name="hero-eye" class="h-4 w-4" />
              </button>
              <button class="p-1 text-gray-400 hover:text-green-600 dark:hover:text-green-400">
                <.icon name="hero-arrow-down-tray" class="h-4 w-4" />
              </button>
            </div>
          </div>
        </div>
      </div>

      <div :if={length(@investigation_state.artifacts) == 0} class="text-center py-12">
        <.icon name="hero-document-text" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
        <p class="text-gray-500 dark:text-gray-400">No artifacts collected yet.</p>
        <p class="text-sm text-gray-400 dark:text-gray-500">Start investigation to collect data.</p>
      </div>
    </div>
    """
  end

  # Live Logs View
  defp render_logs_view(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Investigation Logs</h3>
          <button class="px-3 py-1 bg-gray-600 text-white rounded text-sm hover:bg-gray-700">
            Clear Logs
          </button>
        </div>
      </div>

      <div class="h-96 overflow-y-auto p-4 font-mono text-sm bg-gray-50 dark:bg-gray-900">
        <div
          :for={log <- @investigation_state.logs}
          class={[
            "mb-2 p-2 rounded",
            case log.level do
              :info -> "bg-blue-50 dark:bg-blue-900/20 text-blue-800 dark:text-blue-200"
              :warn -> "bg-yellow-50 dark:bg-yellow-900/20 text-yellow-800 dark:text-yellow-200"
              :error -> "bg-red-50 dark:bg-red-900/20 text-red-800 dark:text-red-200"
              _ -> "bg-gray-100 dark:bg-gray-800 text-gray-800 dark:text-gray-200"
            end
          ]}
        >
          <div class="flex items-start">
            <span class="text-xs text-gray-500 dark:text-gray-400 mr-3 font-mono">
              {log.timestamp}
            </span>
            <span class="flex-1">{log.message}</span>
          </div>
        </div>

        <div :if={length(@investigation_state.logs) == 0} class="text-center py-8 text-gray-500 dark:text-gray-400">
          <p>No logs yet. Start investigation to see live activity.</p>
        </div>
      </div>
    </div>
    """
  end

  # Event Handlers

  @impl true
  def handle_event("start_investigation", _params, socket) do
    case_id = socket.assigns.case_id

    # Start the DAG orchestration
    task =
      Task.async(fn ->
        start_osint_investigation(case_id)
      end)

    socket =
      socket
      |> assign(:investigation_task, task)
      |> update(:investigation_state, &%{&1 | crawl_status: :running})
      |> add_log(:info, "Investigation started for case #{case_id}")

    {:noreply, socket}
  end

  def handle_event("stop_investigation", _params, socket) do
    # Stop any running investigation
    if task = Map.get(socket.assigns, :investigation_task) do
      Task.shutdown(task, 5000)
    end

    socket =
      socket
      |> assign(:investigation_task, nil)
      |> update(:investigation_state, &%{&1 | crawl_status: :idle})
      |> add_log(:info, "Investigation stopped by user")

    {:noreply, socket}
  end

  def handle_event("change_view", %{"view" => view}, socket) do
    # Valid view modes whitelist for memory safety
    view_mode =
      case view do
        "overview" -> :overview
        "entities" -> :entities
        "graph" -> :graph
        "artifacts" -> :artifacts
        "logs" -> :logs
        _ -> :overview
      end

    {:noreply, assign(socket, :view_mode, view_mode)}
  end

  def handle_event("select_entity", %{"entity_id" => entity_id}, socket) do
    {:noreply, assign(socket, :selected_entity, entity_id)}
  end

  def handle_event("run_entity_unification", _params, socket) do
    entities = socket.assigns.investigation_state.entities

    case EntityUnificationLayer.unify_entities(entities) do
      {:ok, result} ->
        socket =
          socket
          |> update(:investigation_state, &%{&1 | unified_entities: result.unified_entities})
          |> add_log(:info, "Entity unification completed - #{map_size(result.unified_entities)} unified entities")

        {:noreply, socket}

      {:error, reason} ->
        socket = add_log(socket, :error, "Entity unification failed: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  def handle_event("force_graph_analysis", _params, socket) do
    unified_entities = socket.assigns.investigation_state.unified_entities
    relationships = socket.assigns.investigation_state.relationships

    case GraphInferenceEngine.analyze_graph(unified_entities, relationships) do
      {:ok, analysis} ->
        socket =
          socket
          |> update(
            :investigation_state,
            &%{&1 | graph_analysis: analysis.graph, recommendations: analysis.recommendations}
          )
          |> add_log(:info, "Graph analysis completed - #{length(analysis.insights)} insights generated")

        {:noreply, socket}

      {:error, reason} ->
        socket = add_log(socket, :error, "Graph analysis failed: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  def handle_event(event, params, socket) do
    Logger.debug("Unhandled event: #{event}", params: params)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:investigation_update, data}, socket) do
    socket =
      case data.type do
        :artifact_collected ->
          socket
          |> update(:investigation_state, fn state ->
            %{state | artifacts: [data.artifact | state.artifacts]}
          end)
          |> add_log(:info, "New artifact collected: #{data.artifact.url}")

        :entity_discovered ->
          socket
          |> update(:investigation_state, fn state ->
            %{state | entities: [data.entity | state.entities]}
          end)
          |> add_log(:info, "New entity discovered: #{data.entity.type} - #{data.entity.id}")

        :relationship_found ->
          socket
          |> update(:investigation_state, fn state ->
            %{state | relationships: [data.relationship | state.relationships]}
          end)
          |> add_log(:info, "New relationship: #{data.relationship.from_id} -> #{data.relationship.to_id}")

        :investigation_completed ->
          socket
          |> update(:investigation_state, &%{&1 | crawl_status: :completed})
          |> add_log(:info, "Investigation completed successfully")

        :investigation_error ->
          socket
          |> update(:investigation_state, &%{&1 | crawl_status: :error})
          |> add_log(:error, "Investigation error: #{data.error}")

        _ ->
          socket
      end

    {:noreply, socket}
  end

  def handle_info({_ref, _result}, socket) do
    # Handle task completion
    {:noreply, socket}
  end

  def handle_info({:DOWN, _ref, :process, _pid, _reason}, socket) do
    # Handle task process down
    {:noreply, socket}
  end

  # Private Functions

  defp initial_investigation_state do
    %{
      case: nil,
      crawl_status: :idle,
      entities: [],
      unified_entities: %{},
      relationships: [],
      graph_analysis: %{},
      recommendations: [],
      artifacts: [],
      logs: [],
      selected_entity: nil,
      view_mode: :overview
    }
  end

  defp maybe_load_case(socket, nil), do: socket

  defp maybe_load_case(socket, case_id) do
    investigation_case = Investigations.get_case!(case_id)
    assign(socket, :investigation_state, %{socket.assigns.investigation_state | case: investigation_case})
  rescue
    Ecto.NoResultsError ->
      socket
  end

  defp subscribe_to_investigation_updates(socket) do
    if case_id = socket.assigns.case_id do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{case_id}")
    end

    socket
  end

  defp add_log(socket, level, message) do
    log_entry = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string(),
      level: level,
      message: message
    }

    update(socket, :investigation_state, fn state ->
      %{state | logs: [log_entry | Enum.take(state.logs, 99)]}
    end)
  end

  defp start_osint_investigation(case_id) do
    Logger.info("Starting OSINT investigation", case_id: case_id)

    # This would integrate with the DAG orchestration from previous steps
    # For now, we'll simulate the process
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      1000 -> :ok
    end

    # Simulate sending updates
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "investigation:#{case_id}", {
      :investigation_update,
      %{type: :investigation_completed}
    })

    :ok
  end
end
