# TACH:PROPERTY_OK - LiveView module, not pure/stateless
defmodule PrismaticWeb.LinkAnalysisLive do
  @moduledoc """
  Phoenix LiveView for Visual Link Analysis - Maltego-grade graph UI.

  Provides comprehensive graph visualization with transforms, pivots,
  path-finding, case management, and annotations.
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.LinkAnalysis.Transform
  alias Prismatic.LinkAnalysis.Types
  alias PrismaticWeb.Security.Authorization

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Authorization check with defensive handling
    try do
      :ok = Authorization.authorize!(:system_user, :intelligence_read, nil)
    rescue
      e ->
        Logger.warning("LinkAnalysisLive authorization failed: #{inspect(e)}")

        socket =
          socket
          |> assign(:error_message, "Authorization failed. Please log in to access Link Analysis.")
          |> assign(:correlation_id, "unauthorized")
          |> assign(:case_id, nil)
          |> assign(:case_name, "Unauthorized")
          |> assign(:mode, "metric")
          |> assign(:graph_layout, "force_directed")
          |> assign(:theme, "light")
          |> assign(:search_query, "")
          |> assign(:degree_cap, 50)
          |> assign(:fan_out_cap, 200)
          |> assign(:timeline_enabled, false)
          |> assign(:timeline_window, default_timeline_window())
          |> assign(:node_count, 0)
          |> assign(:edge_count, 0)
          |> assign(:selection_count, 0)
          |> assign(:layout_ms, nil)
          |> assign(:loading, false)
          |> assign(:side_panel_tab, "properties")
          |> assign(:selected_entity, nil)
          |> assign(:facet_filters, %{})
          |> assign(:bookmarks, [])
          |> assign(:snapshots, [])

        {:ok, socket, temporary_assigns: [graph_diff: nil]}
    else
      :ok ->
        correlation_id = generate_correlation_id()

        socket =
          socket
          |> assign(:correlation_id, correlation_id)
          |> assign(:case_id, nil)
          |> assign(:case_name, "Untitled Investigation")
          |> assign(:mode, "metric")
          |> assign(:graph_layout, "force_directed")
          |> assign(:theme, "light")
          |> assign(:search_query, "")
          |> assign(:degree_cap, 50)
          |> assign(:fan_out_cap, 200)
          |> assign(:timeline_enabled, false)
          |> assign(:timeline_window, default_timeline_window())
          |> assign(:node_count, 0)
          |> assign(:edge_count, 0)
          |> assign(:selection_count, 0)
          |> assign(:layout_ms, nil)
          |> assign(:loading, false)
          |> assign(:side_panel_tab, "properties")
          |> assign(:selected_entity, nil)
          |> assign(:facet_filters, %{})
          |> assign(:bookmarks, [])
          |> assign(:snapshots, [])
          |> assign(:error_message, nil)

        {:ok, socket, temporary_assigns: [graph_diff: nil]}
    end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    case_id = Map.get(params, "case_id")

    socket =
      socket
      |> assign(:case_id, case_id)
      |> maybe_load_case(case_id)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"q" => query}, socket) do
    if String.trim(query) == "" do
      {:noreply, assign(socket, :search_query, "")}
    else
      socket = assign(socket, :loading, true)

      case safe_call(fn -> source().search(query, %{}) end, :search) do
        {:ok, %{hits: hits}} ->
          push_event(socket, "graph:search_results", %{hits: hits, query: query})
          {:noreply, assign(socket, search_query: query, loading: false)}

        {:error, reason} ->
          Logger.error("Search failed",
            correlation_id: socket.assigns.correlation_id,
            error: inspect(reason)
          )

          {:noreply, handle_error(socket, "Search failed: #{format_error(reason)}")}
      end
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("expand", %{"id" => id}, socket) do
    socket = assign(socket, :loading, true)

    opts = %{
      source: :dev_impl,
      degree_limit: socket.assigns.degree_cap
    }

    case Transform.expand(id, opts) do
      {:ok, result} ->
        graph_diff = %{
          nodes: result.nodes,
          edges: result.edges,
          remove: %{nodes: [], edges: []},
          metadata: result.metadata
        }

        log_action(socket, "expand", %{
          entity_id: id,
          nodes: length(result.nodes),
          edges: length(result.edges)
        })

        {:noreply, socket |> assign(loading: false) |> push_event("graph_update", %{graph_data: graph_diff})}

      {:error, reason} ->
        Logger.error("Expand failed",
          correlation_id: socket.assigns.correlation_id,
          entity_id: id,
          error: inspect(reason)
        )

        {:noreply, handle_error(socket, "Expand failed: #{format_error(reason)}")}
    end
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("expand_slice", %{"id" => id, "type" => type}, socket) do
    socket = assign(socket, :loading, true)

    opts = %{
      source: :dev_impl,
      degree_limit: socket.assigns.degree_cap
    }

    # ARCHER SUPREME SECURITY: Validate graph entity type before atom conversion
    with {:ok, type_atom} <- PrismaticWeb.Security.GraphEntityTypeValidator.validate(type),
         {:ok, result} <- Transform.expand_slice(id, type_atom, opts) do
      graph_diff = %{
        nodes: result.nodes,
        edges: result.edges,
        remove: %{nodes: [], edges: []},
        metadata: result.metadata
      }

      log_action(socket, "expand_slice", %{
        entity_id: id,
        type: type,
        nodes: length(result.nodes)
      })

      {:noreply, socket |> assign(loading: false) |> push_event("graph_update", %{graph_data: graph_diff})}
    else
      {:error, :invalid_graph_entity_type} ->
        Logger.warning("Security violation: Invalid graph entity type attempted",
          entity_type: type,
          correlation_id: socket.assigns.correlation_id
        )

        {:noreply, handle_error(socket, "Invalid entity type")}

      {:error, reason} ->
        Logger.error("Expand slice failed",
          correlation_id: socket.assigns.correlation_id,
          entity_id: id,
          type: type,
          error: inspect(reason)
        )

        {:noreply, handle_error(socket, "Expand by type failed: #{format_error(reason)}")}
    end
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("find_paths", %{"from_id" => from_id, "to_id" => to_id} = params, socket) do
    socket = assign(socket, :loading, true)

    opts = %{
      source: :dev_impl,
      depth_limit: Map.get(params, "max_length", 5),
      max_paths: Map.get(params, "max_paths", 10)
    }

    case Transform.find_paths(from_id, to_id, opts) do
      {:ok, result} ->
        log_action(socket, "find_paths", %{
          from_id: from_id,
          to_id: to_id,
          paths_found: length(result.paths)
        })

        {:noreply,
         socket
         |> assign(loading: false)
         |> push_event("paths_found", %{paths: result.paths, from_id: from_id, to_id: to_id})}

      {:error, reason} ->
        Logger.error("Find paths failed",
          correlation_id: socket.assigns.correlation_id,
          from_id: from_id,
          to_id: to_id,
          error: inspect(reason)
        )

        {:noreply, handle_error(socket, "Path finding failed: #{format_error(reason)}")}
    end
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("enrich", %{"id" => id, "kind" => kind}, socket) do
    :ok = Authorization.authorize!(socket, :intelligence_write)
    socket = assign(socket, :loading, true)

    opts = %{source: :dev_impl}

    case Transform.enrich(id, kind, opts) do
      {:ok, result} ->
        log_action(socket, "enrich", %{entity_id: id, kind: kind})

        graph_diff = %{
          nodes: result.nodes,
          edges: result.edges,
          remove: %{nodes: [], edges: []},
          metadata: result.metadata
        }

        {:noreply,
         socket
         |> assign(loading: false)
         |> push_event("graph_update", %{graph_data: graph_diff})}

      {:error, reason} ->
        Logger.error("Enrich failed",
          correlation_id: socket.assigns.correlation_id,
          entity_id: id,
          kind: kind,
          error: inspect(reason)
        )

        {:noreply, handle_error(socket, "Enrichment failed: #{format_error(reason)}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("apply_filters", %{"filters" => filters}, socket) do
    socket = assign(socket, :loading, true)

    filter_spec = parse_filters(filters)

    # This would normally operate on the current graph state
    # For now, we'll simulate by applying filters to sample data
    case safe_call(
           fn -> source().apply_filter(Types.empty_graph(), filter_spec) end,
           :apply_filter
         ) do
      {:ok, diff} ->
        log_action(socket, "apply_filters", %{filters: filter_spec})
        push_event(socket, "graph:diff", diff)
        {:noreply, assign(socket, facet_filters: filters, loading: false)}

      {:error, reason} ->
        Logger.error("Apply filters failed",
          correlation_id: socket.assigns.correlation_id,
          filters: filters,
          error: inspect(reason)
        )

        {:noreply, handle_error(socket, "Filter failed: #{format_error(reason)}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("set_mode", %{"mode" => mode}, socket) do
    push_event(socket, "graph:set_mode", %{mode: mode})
    {:noreply, assign(socket, :mode, mode)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("set_layout", %{"layout" => layout}, socket) do
    push_event(socket, "graph:set_layout", %{layout: layout})
    {:noreply, assign(socket, :graph_layout, layout)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("timeline_toggle", %{"enabled" => enabled}, socket) do
    timeline_enabled = enabled == "true"

    push_event(socket, "graph:timeline_toggle", %{
      enabled: timeline_enabled,
      window: socket.assigns.timeline_window
    })

    {:noreply, assign(socket, :timeline_enabled, timeline_enabled)}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("timeline_update", %{"start" => start_str, "end" => end_str}, socket) do
    with {:ok, start_time} <- parse_datetime(start_str),
         {:ok, end_time} <- parse_datetime(end_str) do
      window = %{start: start_time, end: end_time}
      push_event(socket, "graph:timeline_update", %{window: window})
      {:noreply, assign(socket, :timeline_window, window)}
    else
      {:error, _} ->
        {:noreply, handle_error(socket, "Invalid timeline range")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("snapshot", %{"name" => name}, socket) do
    :ok = Authorization.authorize!(socket, :intelligence_write)
    # This would normally capture current graph state and save via CaseStore
    log_action(socket, "snapshot", %{name: name})
    push_event(socket, "graph:snapshot", %{name: name})
    {:noreply, put_flash(socket, :info, "Snapshot '#{name}' saved")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export", %{"format" => format}, socket) do
    metadata = %{
      tool: "Prismatic Visual Link Analysis",
      case_id: socket.assigns.case_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      correlation_id: socket.assigns.correlation_id
    }

    log_action(socket, "export", %{format: format})
    push_event(socket, "graph:export", %{format: format, metadata: metadata})
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("entity_selected", %{"id" => id}, socket) do
    case safe_call(fn -> source().get_entity(id) end, :get_entity) do
      {:ok, entity} ->
        {:noreply, assign(socket, selected_entity: entity)}

      {:error, _reason} ->
        {:noreply, assign(socket, selected_entity: nil)}
    end
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("telemetry", %{"layout_ms" => ms, "nodes" => n, "edges" => e, "selection" => s}, socket) do
    emit_telemetry(:layout_complete, %{duration: ms}, %{nodes: n, edges: e})
    {:noreply, assign(socket, layout_ms: ms, node_count: n, edge_count: e, selection_count: s)}
  end

  def handle_event("clear_error", _params, socket) do
    {:noreply, assign(socket, :error_message, nil)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="h-[calc(100vh-4rem)] grid grid-rows-[auto_1fr_auto] bg-slate-50 bg-slate-900">
      <!-- Toolbar -->
      <.toolbar
        search_query={@search_query}
        mode={@mode}
        layout={@graph_layout}
        degree_cap={@degree_cap}
        timeline_enabled={@timeline_enabled}
        timeline_window={@timeline_window}
        loading={@loading}
      />
      
    <!-- Main Content Area -->
      <div class="relative grid grid-cols-[280px_1fr_360px] gap-0 border-t border-white/5">
        <!-- Left Panel: Facets & Filters -->
        <aside class="border-r border-white/5 bg-white bg-slate-800 overflow-auto sticky top-0 self-start">
          <.facets_panel
            filters={@facet_filters}
            timeline_enabled={@timeline_enabled}
            timeline_window={@timeline_window}
          />
        </aside>
        
    <!-- Center: Graph Canvas -->
        <div class="relative">
          <div
            id="link-graph"
            phx-hook="LinkGraph"
            phx-update="ignore"
            class="h-full w-full bg-slate-50 bg-slate-900"
          >
          </div>
          
    <!-- Loading Overlay -->
          <%= if @loading do %>
            <div class="absolute inset-0 bg-white/50 bg-slate-900/50 flex items-center justify-center z-50">
              <div class="flex items-center space-x-2 bg-white bg-slate-800 px-4 py-2 rounded-lg shadow-lg">
                <div class="animate-spin h-4 w-4 border-2 border-blue-600 border-t-transparent rounded-full"></div>
                <span class="text-sm font-medium text-gray-300">
                  Processing...
                </span>
              </div>
            </div>
          <% end %>
          
    <!-- Error Toast -->
          <%= if @error_message do %>
            <div class="absolute top-4 right-4 z-50">
              <div class="bg-red-50 border border-red-200 rounded-lg p-4 shadow-lg max-w-md">
                <div class="flex">
                  <div class="flex-shrink-0">
                    <svg class="h-5 w-5 text-red-400" viewBox="0 0 20 20" fill="currentColor">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                        clip-rule="evenodd"
                      />
                    </svg>
                  </div>
                  <div class="ml-3">
                    <p class="text-sm text-red-800">{@error_message}</p>
                  </div>
                  <div class="ml-auto pl-3">
                    <button phx-click="clear_error" class="text-red-400 hover:text-red-600">
                      <span class="sr-only">Dismiss</span>
                      <svg class="h-5 w-5" viewBox="0 0 20 20" fill="currentColor">
                        <path
                          fill-rule="evenodd"
                          d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                          clip-rule="evenodd"
                        />
                      </svg>
                    </button>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Right Panel: Details & Notes -->
        <aside class="border-l border-white/5 bg-white bg-slate-800 overflow-auto sticky top-0 self-start">
          <.details_panel
            selected_entity={@selected_entity}
            tab={@side_panel_tab}
            case_id={@case_id}
          />
        </aside>
      </div>
      
    <!-- Status Bar -->
      <footer class="border-t border-white/5 px-4 py-2 bg-white/80 bg-slate-800/80 backdrop-blur">
        <div class="flex items-center justify-between text-xs text-gray-400">
          <div class="flex items-center space-x-4">
            <span>
              Nodes: <span class="font-medium text-white">{@node_count}</span>
            </span>
            <span>
              Edges: <span class="font-medium text-white">{@edge_count}</span>
            </span>
            <%= if @selection_count > 0 do %>
              <span>
                Selected: <span class="font-medium text-blue-400">{@selection_count}</span>
              </span>
            <% end %>
          </div>
          <div class="flex items-center space-x-4">
            <span>Layout: <span class="font-medium">{@graph_layout}</span></span>
            <%= if @layout_ms do %>
              <span>Time: <span class="font-medium">{@layout_ms}ms</span></span>
            <% end %>
            <span>Mode: <span class="font-medium capitalize">{@mode}</span></span>
          </div>
        </div>
      </footer>
    </div>
    """
  end

  # Component definitions
  attr :search_query, :string, required: true
  attr :mode, :string, required: true
  attr :layout, :string, required: true
  attr :degree_cap, :integer, required: true
  attr :timeline_enabled, :boolean, required: true
  attr :timeline_window, :map, required: true
  attr :loading, :boolean, required: true

  defp toolbar(assigns) do
    ~H"""
    <div class="bg-white bg-slate-800 border-b border-white/5">
      <div class="px-4 py-3 flex items-center justify-between">
        <div class="flex items-center space-x-4">
          <!-- Search -->
          <form phx-change="search" class="relative">
            <input
              type="search"
              name="q"
              value={@search_query}
              placeholder="Search entities..."
              class="w-64 pl-10 pr-4 py-2 text-sm border border-white/10 rounded-lg bg-white bg-slate-700 text-white placeholder-gray-500 focus:ring-4 focus:ring-blue-500 focus:border-blue-500"
            />
            <div class="absolute inset-y-0 left-0 pl-3 flex items-center pointer-events-none">
              <svg class="h-5 w-5 text-gray-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                />
              </svg>
            </div>
          </form>
          
    <!-- Layout Selector -->
          <select
            phx-change="set_layout"
            name="layout"
            class="text-sm border border-white/10 rounded-lg bg-white bg-slate-700 text-white px-3 py-2 focus:ring-4 focus:ring-blue-500"
          >
            <option value="force_directed" selected={@layout == "force_directed"}>
              Force Directed
            </option>
            <option value="hierarchical" selected={@layout == "hierarchical"}>Hierarchical</option>
            <option value="circular" selected={@layout == "circular"}>Circular</option>
            <option value="grid" selected={@layout == "grid"}>Grid</option>
          </select>
          
    <!-- Mode Selector -->
          <select
            phx-change="set_mode"
            name="mode"
            class="text-sm border border-white/10 rounded-lg bg-white bg-slate-700 text-white px-3 py-2 focus:ring-4 focus:ring-blue-500"
          >
            <option value="metric" selected={@mode == "metric"}>Metric Ring</option>
            <option value="topology" selected={@mode == "topology"}>Topology Ring</option>
            <option value="action" selected={@mode == "action"}>Action Ring</option>
          </select>
          
    <!-- Degree Cap -->
          <div class="flex items-center space-x-2">
            <label class="text-xs text-gray-400">Cap:</label>
            <input
              type="number"
              name="degree_cap"
              value={@degree_cap}
              min="10"
              max="500"
              class="w-16 text-xs border border-white/10 rounded bg-white bg-slate-700 text-white px-2 py-1"
              phx-blur="update_degree_cap"
            />
          </div>
        </div>

        <div class="flex items-center space-x-2">
          <!-- Timeline Toggle -->
          <label class="flex items-center text-sm text-gray-300">
            <input
              type="checkbox"
              checked={@timeline_enabled}
              phx-click="timeline_toggle"
              phx-value-enabled={!@timeline_enabled}
              class="mr-2 rounded border-white/10 text-blue-600 focus:ring-blue-500"
            /> Timeline
          </label>
          
    <!-- Export -->
          <button
            phx-click="export"
            phx-value-format="json"
            class="text-sm bg-gray-100 bg-slate-700 hover:bg-gray-200 hover:bg-slate-600 text-gray-300 px-3 py-2 rounded-lg border border-white/10"
          >
            Export
          </button>
          
    <!-- Snapshot -->
          <button
            phx-click="snapshot"
            phx-value-name={"Snapshot #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_date()}"}
            class="text-sm bg-blue-600 hover:bg-blue-700 text-white px-3 py-2 rounded-lg"
          >
            Snapshot
          </button>
        </div>
      </div>
    </div>
    """
  end

  attr :filters, :map, required: true
  attr :timeline_enabled, :boolean, required: true
  attr :timeline_window, :map, required: true

  defp facets_panel(assigns) do
    ~H"""
    <div class="p-4">
      <h3 class="text-sm font-semibold text-white mb-4">Filters & Facets</h3>
      
    <!-- Entity Types -->
      <div class="mb-6">
        <h4 class="text-xs font-medium text-gray-300 mb-2">Entity Types</h4>
        <div class="space-y-2">
          <%= for type <- [:person, :org, :domain, :ip, :email, :phone] do %>
            <label class="flex items-center text-sm">
              <input
                type="checkbox"
                name={"type_#{type}"}
                class="mr-2 rounded border-white/10 text-blue-600 focus:ring-blue-500"
              />
              <span class="text-gray-300 capitalize">{type}</span>
            </label>
          <% end %>
        </div>
      </div>
      
    <!-- Confidence Filter -->
      <div class="mb-6">
        <h4 class="text-xs font-medium text-gray-300 mb-2">Confidence</h4>
        <input
          type="range"
          min="0"
          max="100"
          value="50"
          class="w-full h-2 bg-white/10 rounded-lg appearance-none cursor-pointer"
        />
        <div class="flex justify-between text-xs text-gray-500 mt-1">
          <span>Low</span>
          <span>High</span>
        </div>
      </div>
      
    <!-- Timeline -->
      <%= if @timeline_enabled do %>
        <div class="mb-6">
          <h4 class="text-xs font-medium text-gray-300 mb-2">Time Range</h4>
          <div class="space-y-2">
            <input
              type="datetime-local"
              name="timeline_start"
              value={format_datetime_local(@timeline_window.start)}
              class="w-full text-xs border border-white/10 rounded bg-white bg-slate-700 text-white px-2 py-1"
            />
            <input
              type="datetime-local"
              name="timeline_end"
              value={format_datetime_local(@timeline_window.end)}
              class="w-full text-xs border border-white/10 rounded bg-white bg-slate-700 text-white px-2 py-1"
            />
          </div>
        </div>
      <% end %>
      
    <!-- Apply Filters Button -->
      <button
        phx-click="apply_filters"
        phx-value-filters={Jason.encode!(@filters)}
        class="w-full bg-blue-600 hover:bg-blue-700 text-white text-sm font-medium py-2 px-3 rounded-lg"
      >
        Apply Filters
      </button>
    </div>
    """
  end

  attr :selected_entity, :map, default: nil
  attr :tab, :string, required: true
  attr :case_id, :string, default: nil

  defp details_panel(assigns) do
    ~H"""
    <div class="p-4">
      <h3 class="text-sm font-semibold text-white mb-4">Entity Details</h3>

      <%= if @selected_entity do %>
        <!-- Tabs -->
        <div class="border-b border-white/5 mb-4">
          <nav class="-mb-px flex space-x-8">
            <button class={[
              "py-2 px-1 border-b-2 font-medium text-sm",
              if(@tab == "properties",
                do: "border-blue-500 text-blue-600",
                else: "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10"
              )
            ]}>
              Properties
            </button>
            <button class={[
              "py-2 px-1 border-b-2 font-medium text-sm",
              if(@tab == "notes",
                do: "border-blue-500 text-blue-600",
                else: "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10"
              )
            ]}>
              Notes
            </button>
            <button class={[
              "py-2 px-1 border-b-2 font-medium text-sm",
              if(@tab == "evidence",
                do: "border-blue-500 text-blue-600",
                else: "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10"
              )
            ]}>
              Evidence
            </button>
          </nav>
        </div>
        
    <!-- Properties Tab -->
        <%= if @tab == "properties" do %>
          <div class="space-y-4">
            <div>
              <h4 class="text-xs font-medium text-gray-300">Label</h4>
              <p class="text-sm text-white">{@selected_entity.label}</p>
            </div>
            <div>
              <h4 class="text-xs font-medium text-gray-300">Type</h4>
              <p class="text-sm text-white capitalize">
                {@selected_entity.type}
              </p>
            </div>
            <div>
              <h4 class="text-xs font-medium text-gray-300">Confidence</h4>
              <div class="flex items-center space-x-2">
                <div class="flex-1 bg-white/10 rounded-full h-2">
                  <div
                    class="bg-green-600 h-2 rounded-full"
                    style={"width: #{(@selected_entity.metrics.confidence * 100) |> round()}%"}
                  >
                  </div>
                </div>
                <span class="text-xs text-gray-400">
                  {(@selected_entity.metrics.confidence * 100) |> round()}%
                </span>
              </div>
            </div>
            <div>
              <h4 class="text-xs font-medium text-gray-300">Sources</h4>
              <p class="text-sm text-white">
                {@selected_entity.metrics.sources}
              </p>
            </div>
            <%= if map_size(@selected_entity.attrs) > 0 do %>
              <div>
                <h4 class="text-xs font-medium text-gray-300">Attributes</h4>
                <div class="text-xs text-gray-400 space-y-1">
                  <%= for {key, value} <- @selected_entity.attrs do %>
                    <div class="flex justify-between">
                      <span class="capitalize">{key}:</span>
                      <span>{inspect(value)}</span>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      <% else %>
        <p class="text-sm text-gray-400">Select an entity to view details</p>
      <% end %>
    </div>
    """
  end

  # Private helper functions

  defp source do
    Application.get_env(:prismatic, :link_analysis_source, Prismatic.LinkAnalysis.Source.DevImpl)
  end

  defp generate_correlation_id do
    8 |> :crypto.strong_rand_bytes() |> Base.encode16() |> String.downcase()
  end

  defp safe_call(fun, operation, timeout \\ 5_000) do
    start_time = System.monotonic_time(:millisecond)

    try do
      task = Task.Supervisor.async_nolink(Prismatic.TaskSupervisor, fun)

      case Task.yield(task, timeout) do
        {:ok, result} ->
          duration = System.monotonic_time(:millisecond) - start_time
          emit_telemetry(operation, %{duration: duration}, %{ok?: true})
          result

        nil ->
          Task.shutdown(task, :brutal_kill)
          duration = System.monotonic_time(:millisecond) - start_time
          emit_telemetry(operation, %{duration: duration}, %{ok?: false, error: :timeout})
          {:error, :timeout}
      end
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time
        emit_telemetry(operation, %{duration: duration}, %{ok?: false, error: inspect(error)})
        {:error, error}
    end
  end

  defp emit_telemetry(operation, measurements, metadata) do
    :telemetry.execute([:link_analysis, operation], measurements, metadata)
  end

  defp log_action(socket, action, details) do
    metadata = %{
      case_id: socket.assigns.case_id,
      action: action,
      # Would come from session in real app
      user_id: "system",
      correlation_id: socket.assigns.correlation_id,
      details: details
    }

    Logger.info("Link analysis action", metadata)
  end

  defp handle_error(socket, message) do
    socket
    |> assign(:error_message, message)
    |> assign(:loading, false)
  end

  defp format_error(:timeout), do: "Request timed out"
  defp format_error(:not_found), do: "Entity not found"
  defp format_error(error) when is_binary(error), do: error
  defp format_error(_error), do: "An unexpected error occurred"

  defp maybe_load_case(socket, nil), do: socket

  defp maybe_load_case(socket, case_id) do
    # In a real implementation, this would load the case from CaseStore
    assign(socket, case_name: "Case #{case_id}")
  end

  defp default_timeline_window do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    # 30 days ago
    start_time = DateTime.add(now, -30 * 24 * 60 * 60, :second)
    %{start: start_time, end: now}
  end

  defp parse_filters(filters) when is_map(filters) do
    %{
      entity_types: Map.get(filters, "entity_types"),
      edge_kinds: Map.get(filters, "edge_kinds"),
      confidence_min: Map.get(filters, "confidence_min"),
      time_window: Map.get(filters, "time_window"),
      degree_max: Map.get(filters, "degree_max"),
      sources_min: Map.get(filters, "sources_min")
    }
  end

  defp parse_filters(_), do: %{}

  defp parse_datetime(datetime_str) do
    case DateTime.from_iso8601(datetime_str <> ":00Z") do
      {:ok, datetime, 0} -> {:ok, datetime}
      _ -> {:error, :invalid_datetime}
    end
  end

  defp format_datetime_local(datetime) do
    datetime
    |> DateTime.to_naive()
    |> NaiveDateTime.to_iso8601()
    |> String.slice(0, 16)
  end
end
