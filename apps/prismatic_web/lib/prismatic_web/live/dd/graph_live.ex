# OTEL:NO_LOGGING_OK - Graph visualization LiveView, logging in PrismaticDd context layer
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

  alias PrismaticDd.Graph.Relationship

  require Logger

  @doc false
  @impl true
  def mount(_params, _session, socket) do
    # `PrismaticDd.list_entities/0` walks EntityStore (~1.6s cold). Defer to
    # connected-mount; dead-render shows empty entity sidebar. Search/filter
    # handlers re-query on user input so initial empty list is fine.
    entities =
      if connected?(socket) do
        try do
          PrismaticDd.list_entities()
        rescue
          # FunctionClauseError covers DateTime.compare/2 raises when ETS rows
          # have nil/non-DateTime `updated_at`. Source is fixed in
          # PrismaticDd.Entity.Store.sort_by_updated_at_desc/1 but the rescue
          # provides defense-in-depth for any future sort/comparator that
          # encounters mixed types in legacy data.
          e in [ArgumentError, RuntimeError, ErlangError, FunctionClauseError] ->
            Logger.warning("DD Graph mount failed: #{inspect(e)}")
            []
        end
      else
        []
      end

    # Subscribe to real-time entity and relationship changes
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:entities")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:graph")
    end

    socket =
      socket
      |> assign(:page_title, "DD Graph Explorer - Entity Relationships")
      |> assign(:sort_field, :name)
      |> assign(:sort_order, :asc)
      |> assign(:search_query, "")
      |> assign(:search_results, [])
      |> assign(:selected_entity, nil)
      |> assign(:depth, 2)
      |> assign(:exploration, nil)
      |> assign(:all_entities, entities)
      |> assign(:entity_page, 1)
      |> assign(:filter_entity_type, nil)
      |> assign(:filter_rel_types, [])
      |> assign(:available_rel_types, [])

    {:ok, socket}
  end

  @doc false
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

  @doc false
  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @doc false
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

  @doc false
  @impl true
  def handle_event("select_entity", %{"id" => entity_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/hub/dd/graph?entity=#{entity_id}")}
  end

  @doc false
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

  @doc false
  @impl true
  def handle_event("expand_entity", %{"id" => entity_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/hub/dd/graph?entity=#{entity_id}")}
  end

  @doc false
  @impl true
  def handle_event("navigate_entity", %{"url" => url}, socket) do
    {:noreply, push_navigate(socket, to: url)}
  end

  @doc false
  @impl true
  def handle_event("change_layout", %{"layout" => layout}, socket) do
    {:noreply, push_event(socket, "graph_layout", %{layout: layout})}
  end

  @doc false
  @impl true
  def handle_event("toggle_rel_type", %{"type" => type}, socket) do
    type_atom = safe_rel_type_atom(type)
    current = socket.assigns.filter_rel_types

    updated =
      if type_atom in current do
        List.delete(current, type_atom)
      else
        [type_atom | current]
      end

    socket =
      socket
      |> assign(:filter_rel_types, updated)
      |> push_filtered_graph()

    {:noreply, socket}
  end

  @doc false
  @impl true
  def handle_event("filter_entity_type", %{"type" => type}, socket) do
    filter =
      case type do
        "all" -> nil
        t -> t
      end

    {:noreply, assign(socket, filter_entity_type: filter, entity_page: 1)}
  end

  @doc false
  @impl true
  def handle_event("load_more_entities", _params, socket) do
    {:noreply, assign(socket, :entity_page, socket.assigns.entity_page + 1)}
  end

  @doc false
  @impl true
  def handle_event("clear_rel_filter", _params, socket) do
    socket =
      socket
      |> assign(:filter_rel_types, [])
      |> push_filtered_graph()

    {:noreply, socket}
  end

  @doc false
  @impl true
  def handle_event("sort_entities", %{"field" => field}, socket) do
    field_atom = safe_sort_field(field)

    new_order =
      if socket.assigns.sort_field == field_atom do
        if socket.assigns.sort_order == :asc, do: :desc, else: :asc
      else
        :asc
      end

    {:noreply, assign(socket, sort_field: field_atom, sort_order: new_order, entity_page: 1)}
  end

  # PubSub: Real-time entity updates from pipeline
  @doc false
  @impl true
  def handle_info({:entity_saved, entity}, socket) do
    all = socket.assigns.all_entities
    updated = [entity | Enum.reject(all, &(&1.id == entity.id))]
    {:noreply, assign(socket, :all_entities, updated)}
  end

  @doc false
  @impl true
  def handle_info({:entity_deleted, id}, socket) do
    all = Enum.reject(socket.assigns.all_entities, &(&1.id == id))

    socket =
      socket
      |> assign(:all_entities, all)
      |> then(fn s ->
        if s.assigns.selected_entity && s.assigns.selected_entity.id == id do
          assign(s, selected_entity: nil, exploration: nil)
        else
          s
        end
      end)

    {:noreply, socket}
  end

  # PubSub: Real-time relationship updates - refresh graph if relevant
  @doc false
  @impl true
  def handle_info({:relationship_saved, rel}, socket) do
    case socket.assigns.selected_entity do
      nil ->
        {:noreply, socket}

      selected ->
        if rel.from_id == selected.id or rel.to_id == selected.id do
          {:noreply, explore_graph(socket, selected.id, socket.assigns.depth)}
        else
          {:noreply, socket}
        end
    end
  end

  @doc false
  @impl true
  def handle_info({:relationship_deleted, _id}, socket) do
    case socket.assigns.selected_entity do
      nil -> {:noreply, socket}
      selected -> {:noreply, explore_graph(socket, selected.id, socket.assigns.depth)}
    end
  end

  @doc false
  @impl true
  def handle_info({:relationships_deleted_for_entity, _entity_id}, socket) do
    case socket.assigns.selected_entity do
      nil -> {:noreply, socket}
      selected -> {:noreply, explore_graph(socket, selected.id, socket.assigns.depth)}
    end
  end

  defp explore_graph(socket, entity_id, depth) do
    exploration = PrismaticDd.explore(entity_id, depth: depth)

    available_types =
      exploration.relationships
      |> Enum.map(& &1.type)
      |> Enum.uniq()
      |> Enum.sort()

    socket
    |> assign(:exploration, exploration)
    |> assign(:available_rel_types, available_types)
    |> assign(:filter_rel_types, [])
    |> push_event("graph_data", exploration_graph_payload(exploration))
  end

  defp push_filtered_graph(socket) do
    case socket.assigns.exploration do
      nil ->
        socket

      exploration ->
        payload = filtered_graph_payload(exploration, socket.assigns.filter_rel_types)
        push_event(socket, "graph_data", payload)
    end
  end

  defp filtered_graph_payload(exploration, []) do
    exploration_graph_payload(exploration)
  end

  defp filtered_graph_payload(exploration, filter_types) do
    full_payload = exploration_graph_payload(exploration)

    filtered_edges =
      Enum.filter(full_payload.edges, fn edge ->
        safe_rel_type_atom(edge.type) in filter_types
      end)

    %{full_payload | edges: filtered_edges}
  end

  @doc false
  @impl true
  def render(assigns) do
    ~H"""
    <div class="px-3 py-4 sm:px-4 md:p-6 bg-gray-950 min-h-screen">
      <!-- Header -->
      <div class="mb-4 sm:mb-6">
        <nav class="mb-2">
          <ol class="flex items-center space-x-2 text-sm">
            <li>
              <.link navigate={~p"/hub/dd"} class="text-blue-400 hover:underline">DD</.link>
            </li>
            <li class="text-gray-500">/</li>
            <li class="text-gray-300">Graph Explorer</li>
          </ol>
        </nav>
        <h1 class="text-2xl sm:text-3xl font-bold text-white">Graph Explorer</h1>
        <p class="mt-1 sm:mt-2 text-sm sm:text-base text-gray-400">
          Explore entity relationships interactively
        </p>
      </div>
      
    <!-- Controls -->
      <div class="mb-4 sm:mb-6 flex flex-col sm:flex-row sm:flex-wrap gap-3 sm:gap-4 sm:items-center">
        <!-- Entity Search -->
        <div class="flex-1 max-w-md">
          <form phx-change="search" phx-submit="search">
            <input
              type="text"
              name="query"
              value={@search_query}
              placeholder="Search for an entity to explore..."
              class="w-full rounded-lg border-white/10 bg-white/5 text-white"
              phx-debounce="200"
            />
          </form>
        </div>
        
    <!-- Depth Control -->
        <div class="flex items-center gap-2">
          <label class="text-sm text-gray-400">Depth:</label>
          <select
            phx-change="set_depth"
            name="depth"
            class="rounded-lg border-white/10 bg-white/5 text-white text-sm"
          >
            <option value="1" selected={@depth == 1}>1 level</option>
            <option value="2" selected={@depth == 2}>2 levels</option>
            <option value="3" selected={@depth == 3}>3 levels</option>
          </select>
        </div>
      </div>
      <!-- Relationship Type Filter -->
      <%= if @available_rel_types != [] do %>
        <div class="mb-6">
          <div class="flex items-center gap-3 flex-wrap">
            <span class="text-sm font-medium text-gray-400">Filter edges:</span>
            <%= for rel_type <- @available_rel_types do %>
              <button
                phx-click="toggle_rel_type"
                phx-value-type={rel_type}
                class={"inline-flex items-center px-2.5 py-1 rounded-full text-xs font-medium cursor-pointer transition-colors " <> rel_type_badge_class(rel_type, @filter_rel_types)}
              >
                {PrismaticDd.Graph.Relationship.label(rel_type)}
              </button>
            <% end %>
            <%= if @filter_rel_types != [] do %>
              <button
                phx-click="clear_rel_filter"
                class="inline-flex items-center px-2.5 py-1 rounded-full text-xs font-medium bg-red-500/10 text-red-300 hover:bg-red-200 hover:bg-red-800 transition-colors"
              >
                Clear filter
              </button>
              <span class="text-xs text-gray-400">
                ({length(@filter_rel_types)}/{length(@available_rel_types)} selected)
              </span>
            <% end %>
          </div>
        </div>
      <% end %>

      <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
        <!-- Entity Selector (Left Panel) -->
        <div class="lg:col-span-1">
          <div class="bg-white/5 rounded-lg shadow p-4">
            <h2 class="text-lg font-semibold text-white mb-2">
              Entities <span class="text-sm font-normal text-gray-400">({length(@all_entities)})</span>
            </h2>
            <!-- Entity type filter pills -->
            <div class="flex flex-wrap gap-1 mb-3">
              <button
                phx-click="filter_entity_type"
                phx-value-type="all"
                class={"px-2 py-0.5 rounded text-xs #{if @filter_entity_type == nil, do: "bg-blue-600 text-white", else: "bg-white/5 text-gray-400 hover:bg-white/10"}"}
              >
                All
              </button>
              <%= for type <- ~w(person company domain asset) do %>
                <button
                  phx-click="filter_entity_type"
                  phx-value-type={type}
                  class={"px-2 py-0.5 rounded text-xs #{if @filter_entity_type == type, do: "bg-blue-600 text-white", else: "bg-white/5 text-gray-400 hover:bg-white/10"}"}
                >
                  {entity_icon(safe_entity_type_atom(type))} {type}
                </button>
              <% end %>
            </div>
            <div class="space-y-2 max-h-96 overflow-y-auto">
              <% display_entities = sidebar_entities(assigns) %>
              <%= for entity <- display_entities do %>
                <button
                  phx-click="select_entity"
                  phx-value-id={entity.id}
                  class={"w-full text-left p-2 rounded-lg flex items-center gap-2 #{if @selected_entity && @selected_entity.id == entity.id, do: "bg-blue-500/10", else: "hover:bg-white/5"}"}
                >
                  <span class={entity_icon_class(entity.type)}>{entity_icon(entity.type)}</span>
                  <div class="min-w-0">
                    <div class="font-medium text-white truncate text-sm">{entity.name}</div>
                    <div class="text-xs text-gray-400">{entity.type}</div>
                  </div>
                </button>
              <% end %>
              <% total = length(filtered_entities(assigns)) %>
              <%= if length(display_entities) < total do %>
                <button
                  phx-click="load_more_entities"
                  class="w-full text-center p-2 text-xs text-blue-400 hover:text-blue-300"
                >
                  Show more ({total - length(display_entities)} remaining)
                </button>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Graph Visualization (Main Panel) -->
        <div class="lg:col-span-3">
          <%= if @exploration do %>
            <div class="bg-white/5 rounded-lg shadow p-6">
              <.graph_view exploration={@exploration} depth={@depth} />
            </div>
          <% else %>
            <%= if @all_entities != [] do %>
              <div class="bg-white/5 rounded-lg shadow p-6">
                <div class="flex items-center justify-between mb-4">
                  <h3 class="text-lg font-medium text-white">Overview</h3>
                  <span class="text-xs text-gray-400">Showing up to 50 entities. Click a node to explore.</span>
                </div>
                <div
                  id="dd-overview-graph"
                  phx-hook="DDEntityGraph"
                  data-graph-data={Jason.encode!(overview_graph_payload(@all_entities))}
                  class="h-96 lg:h-[500px] w-full"
                />
              </div>
            <% else %>
              <div class="bg-white/5 rounded-lg shadow p-12 text-center">
                <svg class="mx-auto h-16 w-16 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
                  />
                </svg>
                <h3 class="mt-4 text-lg font-medium text-white">No entities loaded yet</h3>
                <p class="mt-2 text-gray-400">
                  The pipeline scheduler will populate data automatically.
                  <.link navigate={~p"/hub/dd/pipeline"} class="text-blue-400 hover:text-blue-300">
                    Open Pipeline Dashboard
                  </.link>
                </p>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp graph_view(assigns) do
    graph_json = assigns.exploration |> exploration_graph_payload() |> Jason.encode!()
    assigns = Phoenix.Component.assign(assigns, :graph_json, graph_json)

    ~H"""
    <div>
      <!-- Cytoscape Graph -->
      <div
        id="graph-explorer-cytoscape"
        phx-hook="DDEntityGraph"
        data-graph-data={@graph_json}
        phx-update="ignore"
      >
        <div class="flex items-center gap-2 mb-3">
          <span class="text-xs font-medium text-gray-400">Layout:</span>
          <button
            phx-click="change_layout"
            phx-value-layout="fcose"
            class="px-2 py-1 text-xs rounded bg-blue-600 text-white hover:bg-blue-700"
          >
            Force
          </button>
          <button
            phx-click="change_layout"
            phx-value-layout="dagre"
            class="px-2 py-1 text-xs rounded bg-gray-600 text-white hover:bg-gray-700"
          >
            Hierarchy
          </button>
          <button
            phx-click="change_layout"
            phx-value-layout="cola"
            class="px-2 py-1 text-xs rounded bg-gray-600 text-white hover:bg-gray-700"
          >
            Cola
          </button>
          <button
            phx-click="change_layout"
            phx-value-layout="circle"
            class="px-2 py-1 text-xs rounded bg-gray-600 text-white hover:bg-gray-700"
          >
            Circle
          </button>
          <div class="flex-1"></div>
          <div class="flex items-center gap-3 text-xs text-gray-400">
            <span class="flex items-center gap-1">
              <span class="w-3 h-3 rounded-full bg-purple-500 inline-block"></span> Person
            </span>
            <span class="flex items-center gap-1">
              <span class="w-3 h-3 rounded bg-blue-500 inline-block"></span> Company
            </span>
            <span class="flex items-center gap-1">
              <span class="w-3 h-3 bg-emerald-500 inline-block rotate-45"></span> Domain
            </span>
          </div>
        </div>
        <div
          data-graph-container
          class="w-full rounded-lg border border-gray-700 bg-gray-950 h-64 sm:h-80 md:h-96 lg:h-[500px]"
        >
        </div>
      </div>
      
    <!-- Stats -->
      <div class="mt-4 mb-4 flex justify-center gap-6 text-sm text-gray-400">
        <span>{length(@exploration.related)} related entities</span>
        <span>{length(@exploration.relationships)} relationships</span>
        <span>Depth: {@depth}</span>
      </div>
      
    <!-- Collapsible text detail -->
      <details class="mt-4">
        <summary class="text-sm font-medium text-gray-400 cursor-pointer hover:text-gray-300">
          Entity &amp; Relationship Details
        </summary>
        <div class="mt-4 space-y-6">
          <!-- Center Entity -->
          <%= if @exploration.center do %>
            <div class="flex items-center justify-center gap-4">
              <div class="p-4 bg-blue-500/10 rounded-xl">
                <div class="flex items-center gap-3">
                  <span class="text-3xl">{entity_icon(@exploration.center.type)}</span>
                  <div>
                    <.link
                      navigate={~p"/hub/dd/entities/#{@exploration.center.id}"}
                      class="text-xl font-bold text-white hover:text-blue-600"
                    >
                      {@exploration.center.name}
                    </.link>
                    <div class="text-sm text-gray-400">
                      {@exploration.center.type}
                    </div>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
          
    <!-- Related by level -->
          <%= for level <- 1..@depth do %>
            <% level_entities = Enum.filter(@exploration.related, &(&1.level == level)) %>
            <%= if level_entities != [] do %>
              <div>
                <h3 class="text-sm font-semibold text-gray-400 mb-3 flex items-center gap-2">
                  <span class={"w-6 h-6 flex items-center justify-center rounded-full text-xs text-white #{level_color(level)}"}>
                    {level}
                  </span>
                  Level {level} - {length(level_entities)} entities
                </h3>
                <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 gap-3">
                  <%= for %{entity: entity} <- level_entities do %>
                    <div class="p-3 bg-gray-950 rounded-lg border border-white/5">
                      <div class="flex items-center justify-between mb-2">
                        <div class="flex items-center gap-2">
                          <span class={entity_icon_class(entity.type)}>
                            {entity_icon(entity.type)}
                          </span>
                          <.link
                            navigate={~p"/hub/dd/entities/#{entity.id}"}
                            class="font-medium text-white hover:text-blue-600 text-sm truncate"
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
                      <div class="text-xs text-gray-400">{entity.type}</div>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
          <% end %>
          
    <!-- Relationships -->
          <%= if @exploration.relationships != [] do %>
            <div class="pt-4 border-t border-white/5">
              <h3 class="text-lg font-semibold text-white mb-4">
                All Relationships ({length(@exploration.relationships)})
              </h3>
              <div class="space-y-2 max-h-64 overflow-y-auto">
                <%= for rel <- @exploration.relationships do %>
                  <% from = find_entity(@exploration, rel.from_id) %>
                  <% to = find_entity(@exploration, rel.to_id) %>
                  <div class="flex items-center gap-3 p-2 bg-gray-950 rounded text-sm">
                    <span class="font-medium text-white truncate max-w-32">
                      {(from && from.name) || rel.from_id}
                    </span>
                    <span class="px-2 py-0.5 bg-blue-500/10 text-blue-300 rounded text-xs">
                      {PrismaticDd.Graph.Relationship.label(rel.type)}
                    </span>
                    <span class="text-gray-400">→</span>
                    <span class="font-medium text-white truncate max-w-32">
                      {(to && to.name) || rel.to_id}
                    </span>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </details>
    </div>
    """
  end

  defp exploration_graph_payload(%{center: nil}), do: %{nodes: [], edges: []}

  defp exploration_graph_payload(exploration) do
    center = exploration.center

    center_node = %{
      id: center.id,
      name: center.name,
      type: to_string(center.type),
      identifiers: Enum.map_join(center.identifiers || %{}, ", ", fn {k, v} -> "#{k}: #{v}" end),
      url: "/hub/dd/entities/#{center.id}"
    }

    related_nodes =
      Enum.map(exploration.related, fn %{entity: entity} ->
        %{
          id: entity.id,
          name: entity.name,
          type: to_string(entity.type),
          identifiers: Enum.map_join(entity.identifiers, ", ", fn {k, v} -> "#{k}: #{v}" end),
          url: "/hub/dd/entities/#{entity.id}"
        }
      end)

    edges =
      Enum.map(exploration.relationships, fn rel ->
        %{
          id: rel.id,
          source: rel.from_id,
          target: rel.to_id,
          type: to_string(rel.type),
          label: Relationship.label(rel.type)
        }
      end)

    %{nodes: [center_node | related_nodes], edges: edges}
  end

  @entities_per_page 30

  # Test helpers - @doc false public functions for test access
  @doc false
  def filtered_entities_for_test(assigns), do: filtered_entities(assigns)
  @doc false
  def overview_graph_payload_for_test(entities), do: overview_graph_payload(entities)

  defp filtered_entities(assigns) do
    base =
      if assigns.search_query != "" and assigns.search_results != [] do
        assigns.search_results
      else
        assigns.all_entities
      end

    case assigns.filter_entity_type do
      nil -> base
      type -> Enum.filter(base, &(to_string(&1.type) == type))
    end
  end

  defp sidebar_entities(assigns) do
    assigns
    |> filtered_entities()
    |> Enum.take(assigns.entity_page * @entities_per_page)
  end

  @max_overview_entities 50

  defp overview_graph_payload(all_entities) do
    sampled = Enum.take(all_entities, @max_overview_entities)
    sampled_ids = MapSet.new(sampled, & &1.id)

    rels =
      try do
        Enum.filter(PrismaticDd.Graph.Store.list(), fn rel ->
          MapSet.member?(sampled_ids, rel.from_id) and MapSet.member?(sampled_ids, rel.to_id)
        end)
      rescue
        e in [ArgumentError, RuntimeError, ErlangError] ->
          Logger.warning("[DD.GraphLive] Overview graph relationship load failed: #{Exception.message(e)}")
          []
      end

    nodes =
      Enum.map(sampled, fn entity ->
        %{
          id: entity.id,
          name: entity.name,
          type: to_string(entity.type),
          identifiers: Enum.map_join(Map.get(entity, :identifiers, %{}), ", ", fn {k, v} -> "#{k}: #{v}" end),
          url: "/hub/dd/graph?entity=#{entity.id}"
        }
      end)

    edges =
      Enum.map(rels, fn rel ->
        %{
          id: rel.id,
          source: rel.from_id,
          target: rel.to_id,
          type: to_string(rel.type),
          label: Relationship.label(rel.type)
        }
      end)

    %{nodes: nodes, edges: edges}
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
      :person -> "#{base} bg-purple-500/10"
      :company -> "#{base} bg-blue-500/10"
      :domain -> "#{base} bg-green-500/10"
      :asset -> "#{base} bg-yellow-500/10"
      _ -> "#{base} bg-white/5"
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

  @allowed_rel_type_map %{
    "owns" => :owns,
    "owned_by" => :owned_by,
    "director_of" => :director_of,
    "has_director" => :has_director,
    "shareholder_of" => :shareholder_of,
    "has_shareholder" => :has_shareholder,
    "partner_with" => :partner_with,
    "employee_of" => :employee_of,
    "employs" => :employs,
    "invested_in" => :invested_in,
    "has_investor" => :has_investor,
    "founded" => :founded,
    "founded_by" => :founded_by,
    "family_of" => :family_of,
    "related_to" => :related_to,
    "associated_with" => :associated_with
  }

  @entity_type_map %{
    "person" => :person,
    "company" => :company,
    "domain" => :domain,
    "asset" => :asset
  }

  @allowed_sort_fields %{
    "name" => :name,
    "type" => :type,
    "ico" => :ico,
    "created_at" => :created_at,
    "updated_at" => :updated_at
  }

  defp safe_sort_field(field) when is_binary(field) do
    Map.get(@allowed_sort_fields, field, :name)
  end

  defp safe_rel_type_atom(type_str) when is_binary(type_str) do
    Map.get(@allowed_rel_type_map, type_str, :related_to)
  end

  defp safe_rel_type_atom(type_atom) when is_atom(type_atom), do: type_atom

  defp safe_entity_type_atom(type_str) when is_binary(type_str) do
    Map.get(@entity_type_map, type_str, :unknown)
  end

  @rel_type_colors %{
    owns: "bg-blue-500/10 text-blue-300",
    owned_by: "bg-blue-500/10 text-blue-300",
    director_of: "bg-purple-500/10 text-purple-300",
    has_director: "bg-purple-500/10 text-purple-300",
    shareholder_of: "bg-green-500/10 text-green-300",
    has_shareholder: "bg-green-500/10 text-green-300",
    partner_with: "bg-indigo-500/10 text-indigo-300",
    employee_of: "bg-yellow-500/10 text-yellow-300",
    employs: "bg-yellow-500/10 text-yellow-300",
    invested_in: "bg-emerald-500/10 text-emerald-300",
    has_investor: "bg-emerald-500/10 text-emerald-300",
    founded: "bg-orange-500/10 text-orange-300",
    founded_by: "bg-orange-500/10 text-orange-300",
    family_of: "bg-pink-500/10 text-pink-300",
    related_to: "bg-gray-200 text-gray-200 bg-white/5 text-gray-300",
    associated_with: "bg-teal-900 text-teal-300"
  }

  defp rel_type_badge_class(rel_type, filter_rel_types) do
    classes =
      Map.get(
        @rel_type_colors,
        rel_type,
        "bg-gray-200 text-gray-200 bg-white/5 text-gray-300"
      )

    active = filter_rel_types == [] or rel_type in filter_rel_types

    if active do
      classes <> " ring-2 ring-offset-1 ring-offset-gray-900"
    else
      "bg-gray-500/10 text-gray-400 bg-white/5 text-gray-500"
    end
  end
end
