defmodule PrismaticWeb.DD.GraphLive do
  @moduledoc """
  Due Diligence Graph Explorer using PrismaticDd.

  Features:
  - Interactive graph exploration starting from any entity
  - Adjustable depth (1-3 levels)
  - Relationship filtering
  - Visual representation of entity network

  Route: /dd/graph
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Graph Explorer")
      |> assign(:search_query, "")
      |> assign(:selected_entity, nil)
      |> assign(:depth, 2)
      |> assign(:exploration, nil)
      |> assign(:all_entities, PrismaticDd.list_entities())

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"entity" => entity_id}, _uri, socket) do
    case PrismaticDd.get_entity(entity_id) do
      {:ok, entity} ->
        socket =
          socket
          |> assign(:selected_entity, entity)
          |> explore_graph(entity.id, socket.assigns.depth)

        {:noreply, socket}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Entity not found")}
    end
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("search", %{"query" => query}, socket) do
    results =
      if query == "" do
        socket.assigns.all_entities
      else
        PrismaticDd.search_entities(query)
      end

    {:noreply, assign(socket, search_query: query, search_results: results)}
  end

  @impl true
  def handle_event("select_entity", %{"id" => entity_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/dd/graph?entity=#{entity_id}")}
  end

  @impl true
  def handle_event("set_depth", %{"depth" => depth_str}, socket) do
    depth = String.to_integer(depth_str)

    socket =
      if socket.assigns.selected_entity do
        socket
        |> assign(:depth, depth)
        |> explore_graph(socket.assigns.selected_entity.id, depth)
      else
        assign(socket, :depth, depth)
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("expand_entity", %{"id" => entity_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/dd/graph?entity=#{entity_id}")}
  end

  defp explore_graph(socket, entity_id, depth) do
    exploration = PrismaticDd.explore(entity_id, depth: depth)
    assign(socket, :exploration, exploration)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Header -->
      <div class="mb-6">
        <nav class="mb-2">
          <ol class="flex items-center space-x-2 text-sm">
            <li>
              <.link navigate={~p"/dd"} class="text-blue-600 hover:underline dark:text-blue-400">DD</.link>
            </li>
            <li class="text-gray-500">/</li>
            <li class="text-gray-700 dark:text-gray-300">Graph Explorer</li>
          </ol>
        </nav>
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Graph Explorer</h1>
        <p class="mt-2 text-gray-600 dark:text-gray-400">
          Explore entity relationships interactively
        </p>
      </div>
      
    <!-- Controls -->
      <div class="mb-6 flex flex-wrap gap-4 items-center">
        <!-- Entity Search -->
        <div class="flex-1 max-w-md">
          <form phx-change="search" phx-submit="search">
            <input
              type="text"
              name="query"
              value={@search_query}
              placeholder="Search for an entity to explore..."
              class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
              phx-debounce="200"
            />
          </form>
        </div>
        
    <!-- Depth Control -->
        <div class="flex items-center gap-2">
          <label class="text-sm text-gray-600 dark:text-gray-400">Depth:</label>
          <select
            phx-change="set_depth"
            name="depth"
            class="rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white text-sm"
          >
            <option value="1" selected={@depth == 1}>1 level</option>
            <option value="2" selected={@depth == 2}>2 levels</option>
            <option value="3" selected={@depth == 3}>3 levels</option>
          </select>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
        <!-- Entity Selector (Left Panel) -->
        <div class="lg:col-span-1">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Select Entity
            </h2>
            <div class="space-y-2 max-h-96 overflow-y-auto">
              <%= for entity <- Enum.take(@all_entities, 20) do %>
                <button
                  phx-click="select_entity"
                  phx-value-id={entity.id}
                  class={"w-full text-left p-2 rounded-lg flex items-center gap-2 #{if @selected_entity && @selected_entity.id == entity.id, do: "bg-blue-100 dark:bg-blue-900", else: "hover:bg-gray-100 dark:hover:bg-gray-700"}"}
                >
                  <span class={entity_icon_class(entity.type)}>{entity_icon(entity.type)}</span>
                  <div class="min-w-0">
                    <div class="font-medium text-gray-900 dark:text-white truncate text-sm">{entity.name}</div>
                    <div class="text-xs text-gray-500 dark:text-gray-400">{entity.type}</div>
                  </div>
                </button>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Graph Visualization (Main Panel) -->
        <div class="lg:col-span-3">
          <%= if @exploration do %>
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <.graph_view exploration={@exploration} depth={@depth} />
            </div>
          <% else %>
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
              <svg class="mx-auto h-16 w-16 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
                />
              </svg>
              <h3 class="mt-4 text-lg font-medium text-gray-900 dark:text-white">
                Select an entity to explore
              </h3>
              <p class="mt-2 text-gray-500 dark:text-gray-400">
                Choose an entity from the list to visualize its relationship network
              </p>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp graph_view(assigns) do
    ~H"""
    <div>
      <!-- Center Entity -->
      <div class="mb-6">
        <div class="flex items-center justify-center gap-4">
          <div class="p-4 bg-blue-100 dark:bg-blue-900 rounded-xl">
            <div class="flex items-center gap-3">
              <span class="text-3xl">{entity_icon(@exploration.center.type)}</span>
              <div>
                <.link
                  navigate={~p"/dd/entities/#{@exploration.center.id}"}
                  class="text-xl font-bold text-gray-900 dark:text-white hover:text-blue-600"
                >
                  {@exploration.center.name}
                </.link>
                <div class="text-sm text-gray-600 dark:text-gray-400">{@exploration.center.type}</div>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Stats -->
      <div class="mb-6 flex justify-center gap-6 text-sm text-gray-500 dark:text-gray-400">
        <span>{length(@exploration.related)} related entities</span>
        <span>{length(@exploration.relationships)} relationships</span>
        <span>Depth: {@depth}</span>
      </div>
      
    <!-- Related Entities by Level -->
      <%= if Enum.empty?(@exploration.related) do %>
        <div class="text-center py-8 text-gray-500 dark:text-gray-400">
          No related entities found at this depth.
        </div>
      <% else %>
        <%= for level <- 1..@depth do %>
          <% level_entities = Enum.filter(@exploration.related, &(&1.level == level)) %>
          <%= if length(level_entities) > 0 do %>
            <div class="mb-6">
              <h3 class="text-sm font-semibold text-gray-500 dark:text-gray-400 mb-3 flex items-center gap-2">
                <span class={"w-6 h-6 flex items-center justify-center rounded-full text-xs text-white #{level_color(level)}"}>
                  {level}
                </span>
                Level {level} - {length(level_entities)} entities
              </h3>

              <div class="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-3">
                <%= for %{entity: entity} <- level_entities do %>
                  <% rels_to_entity =
                    Enum.filter(@exploration.relationships, fn r ->
                      r.to_id == entity.id || r.from_id == entity.id
                    end) %>

                  <div class="p-3 bg-gray-50 dark:bg-gray-900 rounded-lg border border-gray-200 dark:border-gray-700 hover:shadow-md transition-shadow">
                    <div class="flex items-center justify-between mb-2">
                      <div class="flex items-center gap-2">
                        <span class={entity_icon_class(entity.type)}>{entity_icon(entity.type)}</span>
                        <.link
                          navigate={~p"/dd/entities/#{entity.id}"}
                          class="font-medium text-gray-900 dark:text-white hover:text-blue-600 text-sm truncate"
                        >
                          {entity.name}
                        </.link>
                      </div>
                      <button
                        phx-click="expand_entity"
                        phx-value-id={entity.id}
                        class="text-gray-400 hover:text-blue-600 text-xs"
                        title="Explore from this entity"
                      >
                        ↗
                      </button>
                    </div>
                    <div class="text-xs text-gray-500 dark:text-gray-400">
                      {entity.type} · {length(rels_to_entity)} connections
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        <% end %>
      <% end %>
      
    <!-- Relationships List -->
      <%= if length(@exploration.relationships) > 0 do %>
        <div class="mt-8 pt-6 border-t border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            All Relationships ({length(@exploration.relationships)})
          </h3>
          <div class="space-y-2 max-h-64 overflow-y-auto">
            <%= for rel <- @exploration.relationships do %>
              <% from = find_entity(@exploration, rel.from_id) %>
              <% to = find_entity(@exploration, rel.to_id) %>
              <div class="flex items-center gap-3 p-2 bg-gray-50 dark:bg-gray-900 rounded text-sm">
                <span class="font-medium text-gray-900 dark:text-white truncate max-w-32">
                  {(from && from.name) || rel.from_id}
                </span>
                <span class="px-2 py-0.5 bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-300 rounded text-xs">
                  {PrismaticDd.Graph.Relationship.label(rel.type)}
                </span>
                <span class="text-gray-400">→</span>
                <span class="font-medium text-gray-900 dark:text-white truncate max-w-32">
                  {(to && to.name) || rel.to_id}
                </span>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp find_entity(exploration, id) do
    if exploration.center && exploration.center.id == id do
      exploration.center
    else
      case Enum.find(exploration.related, fn %{entity: e} -> e.id == id end) do
        %{entity: e} -> e
        nil -> nil
      end
    end
  end

  defp level_color(1), do: "bg-blue-500"
  defp level_color(2), do: "bg-purple-500"
  defp level_color(3), do: "bg-orange-500"
  defp level_color(_), do: "bg-gray-500"

  defp entity_icon_class(type) do
    base = "p-1.5 rounded text-sm"

    case type do
      :person -> "#{base} bg-purple-100 dark:bg-purple-900"
      :company -> "#{base} bg-blue-100 dark:bg-blue-900"
      :domain -> "#{base} bg-green-100 dark:bg-green-900"
      :asset -> "#{base} bg-yellow-100 dark:bg-yellow-900"
      _ -> "#{base} bg-gray-100 dark:bg-gray-700"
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
