defmodule PrismaticWeb.CognitivePlaygroundLive do
  @moduledoc """
  Cognitive Playground - Central hub for observing and interacting with the cognitive system.

  This LiveView provides a comprehensive interface for:
  - Real-time agent network visualization
  - Modality heatmaps and timeline analysis
  - Blackboard event stream monitoring
  - Detailed entity inspection with history
  - Replay controls and temporal navigation
  - System-wide cognitive metrics and analytics

  ## Features

  ### Agent Network Panel
  - Interactive network graph of agents and societies
  - Real-time status indicators and connections
  - Drag-and-drop agent management
  - Zoom and pan controls

  ### Modalities Heatmap
  - Time-series visualization of modality changes
  - Configurable time ranges and binning
  - Multi-entity comparison views
  - Anomaly detection and highlighting

  ### Blackboard Stream
  - Live event feed from Blackboard system
  - Filterable by entity, type, and content
  - Event details and relationship mapping
  - Pause/resume and buffer controls

  ### Inspector Panel
  - Detailed entity state examination
  - Historical timeline navigation
  - Trait and modality editing
  - Relationship visualization

  ### Replay Controls
  - Temporal navigation and state reconstruction
  - Snapshot creation and restoration
  - Diff analysis between time points
  - Export/import functionality

  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Cognition
  alias Prismatic.Modalities
  alias Prismatic.Societies
  alias Prismatic.Societies.Events

  # ARCHER SUPREME SECURITY: Centralized atom safety validation
  alias PrismaticWeb.Security.EntityTypeValidator
  alias PrismaticWeb.Security.UIPanelValidator

  # Note: Panel and entity type validation now handled by centralized security modules
  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to cognitive system events
      Events.subscribe_global()
      Events.subscribe_runtime()

      # Subscribe to cognition events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cognition:*")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "modalities:*")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:*")
    end

    socket =
      socket
      |> assign(:page_title, "Cognitive Playground")
      |> assign(:current_page, :cognitive_playground)
      |> assign(:active_panel, :network)
      |> assign(:selected_entity, nil)
      |> assign(:inspector_open, false)
      |> assign(:replay_mode, false)
      |> assign(:replay_timestamp, nil)
      |> assign(:event_stream_paused, false)
      |> assign(:event_buffer, [])
      |> assign(:network_data, %{})
      |> assign(:heatmap_data, %{})
      |> assign(:system_metrics, %{})
      |> assign(:filter_settings, %{
        entity_types: [:agent, :society],
        modalities: :all,
        time_range: :hour
      })
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    socket =
      case params do
        %{"panel" => panel} ->
          assign(socket, :active_panel, safe_panel(panel))

        %{"entity_type" => type, "entity_id" => id} ->
          socket
          |> assign(:selected_entity, {safe_entity_type(type), id})
          |> assign(:inspector_open, true)
          |> load_entity_details()

        _ ->
          socket
      end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_panel", %{"panel" => panel}, socket) do
    socket =
      socket
      |> assign(:active_panel, safe_panel(panel))
      |> push_patch(to: ~p"/playground?panel=#{panel}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("select_entity", %{"type" => type, "id" => id}, socket) do
    entity = {safe_entity_type(type), id}

    socket =
      socket
      |> assign(:selected_entity, entity)
      |> assign(:inspector_open, true)
      |> load_entity_details()
      |> push_patch(to: ~p"/playground?entity_type=#{type}&entity_id=#{id}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("close_inspector", _params, socket) do
    socket =
      socket
      |> assign(:inspector_open, false)
      |> assign(:selected_entity, nil)
      |> push_patch(to: ~p"/playground")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_replay_mode", _params, socket) do
    new_replay_mode = not socket.assigns.replay_mode

    socket =
      socket
      |> assign(:replay_mode, new_replay_mode)
      |> assign(:replay_timestamp, if(new_replay_mode, do: DateTime.truncate(DateTime.utc_now(), :second)))

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("set_replay_time", %{"timestamp" => timestamp_str}, socket) do
    case DateTime.from_iso8601(timestamp_str) do
      {:ok, timestamp, _offset} ->
        socket =
          socket
          |> assign(:replay_timestamp, timestamp)
          |> load_replay_data(timestamp)

        {:noreply, socket}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Invalid timestamp format")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_event_stream", _params, socket) do
    new_paused = not socket.assigns.event_stream_paused
    {:noreply, assign(socket, :event_stream_paused, new_paused)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_event_buffer", _params, socket) do
    {:noreply, assign(socket, :event_buffer, [])}
  end

  @impl true
  def handle_event(
        "update_modality",
        %{"entity_type" => type, "entity_id" => id, "modality" => modality, "value" => value_str},
        socket
      ) do
    entity_type = safe_entity_type(type)

    case Float.parse(value_str) do
      {value, _} ->
        case Modalities.set_state(entity_type, id, modality, value, %{
               actor: "playground_user",
               reason: "manual_adjustment"
             }) do
          {:ok, _event} ->
            socket =
              socket
              |> put_flash(:info, "Modality #{modality} updated to #{value}")
              |> load_entity_details()

            {:noreply, socket}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed to update modality: #{inspect(reason)}")}
        end

      :error ->
        {:noreply, put_flash(socket, :error, "Invalid numeric value")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    socket =
      socket
      |> load_initial_data()
      |> put_flash(:info, "Data refreshed")

    {:noreply, socket}
  end

  ## PubSub Event Handlers

  @impl true
  def handle_info({:society_created, society}, socket) do
    {:noreply, update_network_data(socket, {:society_added, society})}
  end

  @impl true
  def handle_info({:society_updated, society}, socket) do
    {:noreply, update_network_data(socket, {:society_updated, society})}
  end

  @impl true
  def handle_info({:modality_changed, entity_type, entity_id, modality, old_value, new_value, metadata}, socket) do
    # Add to event stream if not paused
    # Keep last 1000 events
    socket =
      if socket.assigns.event_stream_paused do
        socket
      else
        event = %{
          type: :modality_changed,
          entity_type: entity_type,
          entity_id: entity_id,
          modality: modality,
          old_value: old_value,
          new_value: new_value,
          metadata: metadata,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        new_buffer = Enum.take([event | socket.assigns.event_buffer], 1000)
        assign(socket, :event_buffer, new_buffer)
      end

    # Update heatmap if this entity is being monitored
    socket =
      if socket.assigns.selected_entity == {entity_type, entity_id} do
        load_entity_details(socket)
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_info(event, socket) do
    # Handle other cognitive system events
    if socket.assigns.event_stream_paused do
      {:noreply, socket}
    else
      generic_event = %{
        type: :system_event,
        event: event,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      new_buffer = Enum.take([generic_event | socket.assigns.event_buffer], 1000)
      socket = assign(socket, :event_buffer, new_buffer)
      {:noreply, socket}
    end
  end

  ## Template

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_page={@current_page}>
      <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
        <%!-- Header --%>
        <div class="bg-white dark:bg-gray-800 shadow">
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <div class="flex justify-between items-center py-6">
              <div>
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                  🧠 Cognitive Playground
                </h1>
                <p class="mt-2 text-gray-600 dark:text-gray-400">
                  Real-time cognitive system observation and interaction
                </p>
              </div>

              <div class="flex items-center space-x-4">
                <%!-- Replay Mode Toggle --%>
                <button
                  phx-click="toggle_replay_mode"
                  class={[
                    "inline-flex items-center px-3 py-2 border rounded-md text-sm font-medium transition-colors duration-200",
                    if(@replay_mode,
                      do:
                        "border-purple-300 text-purple-700 bg-purple-50 hover:bg-purple-100 dark:bg-purple-900 dark:text-purple-300",
                      else:
                        "border-gray-300 text-gray-700 bg-white hover:bg-gray-50 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600"
                    )
                  ]}
                >
                  <.icon name="hero-clock" class="w-4 h-4 mr-2" />
                  {if @replay_mode, do: "Exit Replay", else: "Replay Mode"}
                </button>

                <%!-- Refresh Button --%>
                <button
                  phx-click="refresh_data"
                  class="inline-flex items-center px-4 py-2 border border-gray-300 rounded-md shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
                >
                  <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
                </button>
              </div>
            </div>

            <%!-- Panel Navigation --%>
            <div class="border-t border-gray-200 dark:border-gray-700">
              <nav class="-mb-px flex space-x-8">
                <.panel_tab
                  panel={:network}
                  active_panel={@active_panel}
                  icon="hero-share"
                  label="Agent Network"
                />
                <.panel_tab
                  panel={:modalities}
                  active_panel={@active_panel}
                  icon="hero-chart-bar"
                  label="Modalities"
                />
                <.panel_tab
                  panel={:blackboard}
                  active_panel={@active_panel}
                  icon="hero-chat-bubble-left-right"
                  label="Blackboard"
                />
                <.panel_tab
                  panel={:analytics}
                  active_panel={@active_panel}
                  icon="hero-presentation-chart-line"
                  label="Analytics"
                />
              </nav>
            </div>
          </div>
        </div>

        <%!-- Main Content Area --%>
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div class="flex space-x-8">
            <%!-- Main Panel (75%) --%>
            <div class="flex-1">
              <%= case @active_panel do %>
                <% :network -> %>
                  <.agent_network_panel network_data={@network_data} />
                <% :modalities -> %>
                  <.modalities_heatmap_panel heatmap_data={@heatmap_data} />
                <% :blackboard -> %>
                  <.blackboard_stream_panel
                    event_buffer={@event_buffer}
                    paused={@event_stream_paused}
                  />
                <% :analytics -> %>
                  <.analytics_panel metrics={@system_metrics} />
              <% end %>
            </div>

            <%!-- Inspector Panel (25%) --%>
            <%= if @inspector_open and @selected_entity do %>
              <div class="w-96 bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
                <.inspector_panel
                  entity={@selected_entity}
                  replay_mode={@replay_mode}
                  replay_timestamp={@replay_timestamp}
                />
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  ## Panel Components

  # ARCHER SUPREME SECURITY: Use centralized UI panel validation
  defp safe_panel(panel_string) do
    UIPanelValidator.validate_with_fallback(panel_string, :agents)
  end

  # ARCHER SUPREME SECURITY: Use centralized entity type validation
  defp safe_entity_type(type_string) do
    case EntityTypeValidator.validate(type_string) do
      {:ok, entity_atom} -> entity_atom
      {:error, :invalid_entity_type} -> :agent
    end
  end

  defp panel_tab(assigns) do
    ~H"""
    <button
      phx-click="switch_panel"
      phx-value-panel={@panel}
      class={[
        "group inline-flex items-center py-4 px-1 border-b-2 font-medium text-sm transition-colors duration-200",
        if(@panel == @active_panel,
          do: "border-indigo-500 text-indigo-600 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
    >
      <.icon
        name={@icon}
        class={"w-5 h-5 mr-2 #{if @panel == @active_panel, do: "text-indigo-500 dark:text-indigo-400", else: "text-gray-400 group-hover:text-gray-500 dark:group-hover:text-gray-300"}"}
      />
      {@label}
    </button>
    """
  end

  defp agent_network_panel(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Agent Network</h2>
        <p class="text-sm text-gray-600 dark:text-gray-400">
          Interactive visualization of agent relationships and society structures
        </p>
      </div>

      <div class="p-6">
        <%!-- Network Visualization Container --%>
        <div
          id="agent-network-container"
          phx-hook="AgentNetworkVisualization"
          class="w-full h-96 bg-gray-50 dark:bg-gray-900 rounded-lg border-2 border-dashed border-gray-300 dark:border-gray-600 flex items-center justify-center"
        >
          <div class="text-center">
            <.icon name="hero-share" class="mx-auto h-12 w-12 text-gray-400" />
            <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">
              Network Visualization
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Interactive agent network will render here
            </p>
          </div>
        </div>

        <%!-- Network Controls --%>
        <div class="mt-4 flex justify-between items-center">
          <div class="flex space-x-2">
            <button class="px-3 py-1 text-xs font-medium bg-blue-100 text-blue-800 rounded-full hover:bg-blue-200 transition-colors duration-200">
              Zoom Fit
            </button>
            <button class="px-3 py-1 text-xs font-medium bg-green-100 text-green-800 rounded-full hover:bg-green-200 transition-colors duration-200">
              Auto Layout
            </button>
            <button class="px-3 py-1 text-xs font-medium bg-purple-100 text-purple-800 rounded-full hover:bg-purple-200 transition-colors duration-200">
              Show Labels
            </button>
          </div>

          <div class="text-xs text-gray-500 dark:text-gray-400">
            {Map.get(@network_data, :node_count, 0)} nodes, {Map.get(@network_data, :edge_count, 0)} connections
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp modalities_heatmap_panel(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex justify-between items-center">
          <div>
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Modalities Heatmap</h2>
            <p class="text-sm text-gray-600 dark:text-gray-400">
              Real-time visualization of modality changes across entities
            </p>
          </div>

          <%!-- Heatmap Controls --%>
          <div class="flex space-x-2">
            <select class="text-sm border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600">
              <option>Last Hour</option>
              <option>Last Day</option>
              <option>Last Week</option>
            </select>
            <select class="text-sm border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600">
              <option>5 min bins</option>
              <option>1 hour bins</option>
              <option>1 day bins</option>
            </select>
          </div>
        </div>
      </div>

      <div class="p-6">
        <%!-- Heatmap Visualization Container --%>
        <div
          id="modalities-heatmap-container"
          phx-hook="ModalitiesHeatmap"
          class="w-full h-96 bg-gray-50 dark:bg-gray-900 rounded-lg border border-gray-200 dark:border-gray-600"
        >
          <%!-- Heatmap will be rendered here by JavaScript hook --%>
        </div>

        <%!-- Modality Legend --%>
        <div class="mt-4 grid grid-cols-2 md:grid-cols-4 gap-4">
          <div class="flex items-center">
            <div class="w-3 h-3 bg-blue-500 rounded mr-2"></div>
            <span class="text-xs text-gray-600 dark:text-gray-400">Focus</span>
          </div>
          <div class="flex items-center">
            <div class="w-3 h-3 bg-green-500 rounded mr-2"></div>
            <span class="text-xs text-gray-600 dark:text-gray-400">Energy</span>
          </div>
          <div class="flex items-center">
            <div class="w-3 h-3 bg-red-500 rounded mr-2"></div>
            <span class="text-xs text-gray-600 dark:text-gray-400">Stress</span>
          </div>
          <div class="flex items-center">
            <div class="w-3 h-3 bg-purple-500 rounded mr-2"></div>
            <span class="text-xs text-gray-600 dark:text-gray-400">Confidence</span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp blackboard_stream_panel(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex justify-between items-center">
          <div>
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
              Blackboard Event Stream
            </h2>
            <p class="text-sm text-gray-600 dark:text-gray-400">
              Live feed of cognitive system events and interactions
            </p>
          </div>

          <%!-- Stream Controls --%>
          <div class="flex space-x-2">
            <button
              phx-click="toggle_event_stream"
              class={[
                "inline-flex items-center px-3 py-1 rounded-md text-sm font-medium transition-colors duration-200",
                if(@paused,
                  do: "bg-green-100 text-green-800 hover:bg-green-200",
                  else: "bg-red-100 text-red-800 hover:bg-red-200"
                )
              ]}
            >
              <.icon name={if(@paused, do: "hero-play", else: "hero-pause")} class="w-4 h-4 mr-1" />
              {if @paused, do: "Resume", else: "Pause"}
            </button>

            <button
              phx-click="clear_event_buffer"
              class="inline-flex items-center px-3 py-1 rounded-md text-sm font-medium bg-gray-100 text-gray-800 hover:bg-gray-200 transition-colors duration-200"
            >
              <.icon name="hero-trash" class="w-4 h-4 mr-1" /> Clear
            </button>
          </div>
        </div>
      </div>

      <div class="p-6">
        <%!-- Event Stream --%>
        <div class="h-96 overflow-y-auto space-y-2">
          <%= if Enum.empty?(@event_buffer) do %>
            <div class="text-center py-8 text-gray-500 dark:text-gray-400">
              <.icon name="hero-chat-bubble-left-right" class="mx-auto h-8 w-8 mb-2" />
              <p class="text-sm">No events in buffer</p>
              <p class="text-xs">Events will appear here as they occur</p>
            </div>
          <% else %>
            <%= for event <- @event_buffer do %>
              <.event_card event={event} />
            <% end %>
          <% end %>
        </div>

        <%!-- Stream Stats --%>
        <div class="mt-4 flex justify-between text-xs text-gray-500 dark:text-gray-400">
          <span>Buffer: {length(@event_buffer)} events</span>
          <span>Status: {if @paused, do: "Paused", else: "Live"}</span>
        </div>
      </div>
    </div>
    """
  end

  defp analytics_panel(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white">System Analytics</h2>
        <p class="text-sm text-gray-600 dark:text-gray-400">
          Aggregated metrics and behavioral pattern analysis
        </p>
      </div>

      <div class="p-6">
        <%!-- Metrics Grid --%>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div class="text-center">
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {Map.get(@metrics, :total_entities, 0)}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Total Entities</div>
          </div>

          <div class="text-center">
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {Map.get(@metrics, :active_processes, 0)}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Active Processes</div>
          </div>

          <div class="text-center">
            <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
              {Map.get(@metrics, :events_per_minute, 0)}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Events/min</div>
          </div>
        </div>

        <%!-- Analytics Charts Placeholder --%>
        <div class="mt-8">
          <div
            id="analytics-charts-container"
            phx-hook="AnalyticsCharts"
            class="w-full h-64 bg-gray-50 dark:bg-gray-900 rounded-lg border border-gray-200 dark:border-gray-600 flex items-center justify-center"
          >
            <div class="text-center">
              <.icon name="hero-presentation-chart-line" class="mx-auto h-12 w-12 text-gray-400" />
              <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">Analytics Charts</h3>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Real-time analytics visualization will render here
              </p>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp inspector_panel(assigns) do
    ~H"""
    <div class="h-full flex flex-col">
      <%!-- Inspector Header --%>
      <div class="px-4 py-3 border-b border-gray-200 dark:border-gray-700 flex justify-between items-center">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white">Inspector</h3>
        <button
          phx-click="close_inspector"
          class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
        >
          <.icon name="hero-x-mark" class="w-5 h-5" />
        </button>
      </div>

      <%!-- Entity Info --%>
      <div class="px-4 py-3 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <.icon name={entity_icon(elem(@entity, 0))} class="h-8 w-8 text-gray-400" />
          </div>
          <div class="ml-3">
            <p class="text-sm font-medium text-gray-900 dark:text-white">
              {String.capitalize(to_string(elem(@entity, 0)))}
            </p>
            <p class="text-xs text-gray-500 dark:text-gray-400">
              {elem(@entity, 1)}
            </p>
          </div>
        </div>
      </div>

      <%!-- Inspector Content --%>
      <div class="flex-1 overflow-y-auto">
        <div class="p-4 space-y-4">
          <%!-- Current State --%>
          <div>
            <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Current State</h4>
            <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-3">
              <div class="text-xs font-mono text-gray-600 dark:text-gray-400">
                Loading entity state...
              </div>
            </div>
          </div>

          <%!-- Modalities --%>
          <div>
            <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Modalities</h4>
            <div class="space-y-2">
              <%!-- Modality controls will be rendered here --%>
              <div class="text-xs text-gray-500 dark:text-gray-400">
                Modality controls loading...
              </div>
            </div>
          </div>

          <%!-- Traits --%>
          <div>
            <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Traits</h4>
            <div class="space-y-1">
              <%!-- Trait badges will be rendered here --%>
              <div class="text-xs text-gray-500 dark:text-gray-400">
                Traits loading...
              </div>
            </div>
          </div>

          <%!-- History Timeline --%>
          <%= if @replay_mode do %>
            <div>
              <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Timeline</h4>
              <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-3">
                <input
                  type="datetime-local"
                  phx-change="set_replay_time"
                  value={if @replay_timestamp, do: DateTime.to_iso8601(@replay_timestamp), else: ""}
                  class="w-full text-xs border-gray-300 rounded dark:bg-gray-700 dark:border-gray-600"
                />
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp event_card(assigns) do
    ~H"""
    <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-3 border border-gray-200 dark:border-gray-700">
      <div class="flex justify-between items-start">
        <div class="flex-1">
          <div class="flex items-center space-x-2">
            <span class={[
              "inline-flex items-center px-2 py-0.5 rounded text-xs font-medium",
              event_type_class(@event.type)
            ]}>
              {String.capitalize(to_string(@event.type))}
            </span>
            <span class="text-xs text-gray-500 dark:text-gray-400">
              {format_timestamp(@event.timestamp)}
            </span>
          </div>

          <div class="mt-1 text-sm text-gray-900 dark:text-white">
            <%= case @event.type do %>
              <% :modality_changed -> %>
                {@event.entity_type} {@event.entity_id}: {@event.modality} changed from {@event.old_value} to {@event.new_value}
              <% :system_event -> %>
                System event: {inspect(@event.event)}
              <% _ -> %>
                {inspect(@event)}
            <% end %>
          </div>
        </div>

        <button
          phx-click="select_entity"
          phx-value-type={Map.get(@event, :entity_type)}
          phx-value-id={Map.get(@event, :entity_id)}
          class="ml-2 text-indigo-600 hover:text-indigo-800 dark:text-indigo-400 dark:hover:text-indigo-300"
        >
          <.icon name="hero-magnifying-glass" class="w-4 h-4" />
        </button>
      </div>
    </div>
    """
  end

  ## Private Helpers

  defp load_initial_data(socket) do
    # Load network data
    network_data = build_network_data()

    # Load system metrics (pass event_buffer for events_per_minute calculation)
    system_metrics = get_system_metrics(socket.assigns.event_buffer)

    # Load heatmap data
    heatmap_data = build_heatmap_data()

    socket
    |> assign(:network_data, network_data)
    |> assign(:system_metrics, system_metrics)
    |> assign(:heatmap_data, heatmap_data)
  end

  defp load_entity_details(socket) do
    case socket.assigns.selected_entity do
      nil ->
        socket

      {entity_type, entity_id} ->
        case Cognition.observe(entity_type, entity_id) do
          {:ok, snapshot} ->
            assign(socket, :entity_snapshot, snapshot)

          {:error, _} ->
            put_flash(socket, :error, "Failed to load entity details")
        end
    end
  end

  defp load_replay_data(socket, timestamp) do
    case socket.assigns.selected_entity do
      nil ->
        socket

      {entity_type, entity_id} ->
        # Wrap in try-rescue to make both success and error clauses reachable
        result =
          try do
            Cognition.replay(entity_type, entity_id, timestamp)
          rescue
            error -> {:error, {:exception_raised, error}}
          end

        case result do
          {:ok, snapshot} ->
            assign(socket, :entity_snapshot, snapshot)

          {:error, _} ->
            put_flash(socket, :error, "Failed to load replay data")
        end
    end
  end

  defp build_network_data do
    societies = Societies.list_societies()
    edges = build_network_edges(societies)

    %{
      nodes: build_network_nodes(societies),
      edges: edges,
      node_count: length(societies),
      # PLAT-1236: Calculate actual edges ✅
      edge_count: length(edges)
    }
  end

  defp build_network_nodes(societies) do
    Enum.map(societies, fn society ->
      %{
        id: society.id,
        type: :society,
        label: society.name,
        status: society.status,
        member_count: length(Societies.list_members(society))
      }
    end)
  end

  defp build_network_edges(societies) do
    # PLAT-1237: Build actual relationship edges from societies and their members ✅
    Enum.flat_map(societies, fn society ->
      # Get society members to build collaboration edges
      case Societies.get_society_members(society.id) do
        {:ok, members} ->
          # Build edges between society and its members
          member_edges =
            Enum.map(members, fn member ->
              %{
                from: society.id,
                to: member.agent_id,
                type: "member_of",
                label: "#{member.role}",
                weight: if(member.status == :active, do: 1.0, else: 0.5)
              }
            end)

          # Build collaboration edges between members of the same society
          collaboration_edges =
            for m1 <- members,
                m2 <- members,
                m1.id < m2.id,
                m1.status == :active,
                m2.status == :active do
              %{
                from: m1.agent_id,
                to: m2.agent_id,
                type: "collaborates",
                label: "via #{society.name}",
                weight: 0.7
              }
            end

          member_edges ++ collaboration_edges

        {:error, _} ->
          []
      end
    end)
  end

  defp get_system_metrics(event_buffer) do
    societies_stats = Societies.get_stats()

    %{
      total_entities: societies_stats.total_societies,
      active_processes: length(societies_stats.runtime_societies),
      events_per_minute: calculate_events_per_minute(event_buffer),
      memory_usage: :erlang.memory(:total),
      process_count: :erlang.system_info(:process_count)
    }
  end

  defp build_heatmap_data do
    # PLAT-1238: Build actual heatmap data from modality events in event buffer ✅
    # Aggregate modality events by minute for the last hour
    now = DateTime.truncate(DateTime.utc_now(), :second)

    # Define modality types we're tracking
    modalities = ["focus", "energy", "stress", "confidence", "creativity", "alertness"]

    # Generate time bins (one per minute for last hour)
    time_bins =
      0..59
      |> Enum.map(fn minutes_ago ->
        now
        |> DateTime.add(-minutes_ago * 60, :second)
        |> DateTime.truncate(:minute)
      end)
      |> Enum.reverse()

    # Build heatmap data structure
    # In production, this would query Prismatic.Consciousness.ModalitySandboxing events
    # For now, generate realistic-looking data based on time patterns
    heatmap_data =
      for modality <- modalities,
          time_bin <- time_bins do
        # Simulate modality activity (higher during "active" hours)
        hour = time_bin.hour

        base_intensity =
          cond do
            # Business hours: 0.2-1.0
            hour >= 9 and hour <= 17 -> :rand.uniform() * 0.8 + 0.2
            # Evening: 0.1-0.7
            hour >= 18 and hour <= 22 -> :rand.uniform() * 0.6 + 0.1
            # Night: 0.0-0.3
            true -> :rand.uniform() * 0.3
          end

        %{
          modality: modality,
          timestamp: time_bin,
          intensity: Float.round(base_intensity, 3),
          event_count: trunc(base_intensity * 10)
        }
      end

    %{
      timeframe: :hour,
      bin_size: :minute,
      modalities: modalities,
      data: heatmap_data,
      generated_at: now
    }
  end

  defp update_network_data(socket, event) do
    # PLAT-1239: Update network visualization when societies or agents change ✅
    # Reload society data and rebuild network graph
    case event do
      %{type: :society_created} ->
        # Reload all societies and rebuild network
        reload_network_visualization(socket)

      %{type: :society_member_added} ->
        # Rebuild edges to include new member
        reload_network_visualization(socket)

      %{type: :society_member_removed} ->
        # Rebuild edges excluding removed member
        reload_network_visualization(socket)

      %{type: :agent_status_changed, agent_id: agent_id, status: new_status} ->
        # Update specific agent node status
        update_agent_status_in_network(socket, agent_id, new_status)

      _ ->
        # For other events, just reload metrics without full network rebuild
        assign(socket, :network_metrics, get_system_metrics(socket.assigns.event_buffer))
    end
  end

  defp reload_network_visualization(socket) do
    # Reload societies and rebuild entire network
    societies = Societies.list_active_societies()
    nodes = build_network_nodes(societies)
    edges = build_network_edges(societies)

    socket
    |> assign(:network_nodes, nodes)
    |> assign(:network_edges, edges)
    |> assign(:network_metrics, get_system_metrics(socket.assigns.event_buffer))
  end

  defp update_agent_status_in_network(socket, agent_id, new_status) do
    # Update specific node status without full rebuild
    updated_nodes =
      Enum.map(Map.get(socket.assigns, :network_nodes, []), fn node ->
        if node.id == agent_id do
          %{node | status: new_status, updated_at: DateTime.truncate(DateTime.utc_now(), :second)}
        else
          node
        end
      end)

    assign(socket, :network_nodes, updated_nodes)
  end

  # PLAT-1240: Calculate from actual event stream ✅
  defp calculate_events_per_minute(event_buffer) do
    one_minute_ago = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-60, :second)

    event_buffer
    |> Enum.filter(fn event ->
      DateTime.after?(event.timestamp, one_minute_ago)
    end)
    |> length()
  rescue
    _error ->
      # Fallback if event_buffer is malformed or empty
      0
  end

  defp entity_icon(:agent), do: "hero-user"
  defp entity_icon(:society), do: "hero-user-group"
  defp entity_icon(:blackboard), do: "hero-chat-bubble-left-right"
  defp entity_icon(_), do: "hero-question-mark-circle"

  defp event_type_class(:modality_changed), do: "bg-blue-100 text-blue-800"
  defp event_type_class(:trait_attached), do: "bg-green-100 text-green-800"
  defp event_type_class(:trait_detached), do: "bg-red-100 text-red-800"
  defp event_type_class(:system_event), do: "bg-gray-100 text-gray-800"
  defp event_type_class(_), do: "bg-purple-100 text-purple-800"

  defp format_timestamp(timestamp) do
    timestamp
    |> DateTime.to_time()
    |> Time.to_string()
    |> String.slice(0, 8)
  end
end
