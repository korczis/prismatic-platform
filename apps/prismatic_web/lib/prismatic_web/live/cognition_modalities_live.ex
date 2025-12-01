defmodule PrismaticWeb.CognitionModalitiesLive do
  @moduledoc """
  Cognition Modalities Management LiveView.

  Provides comprehensive interface for managing cognitive modalities including:
  - Modality definition and configuration
  - Real-time state monitoring
  - Modality value updates
  - State history tracking
  - Volatility analysis
  - Cross-entity state correlation
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Modalities

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to modality events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cognition:modalities")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "modalities:state_changes")

      # Start periodic updates
      :timer.send_interval(3000, self(), :update_modality_states)
    end

    socket =
      socket
      |> assign(:page_title, "Cognition Modalities")
      |> assign(:current_page, :cognition)
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:selected_modality, nil)
      |> assign(:show_create_modal, false)
      |> assign(:show_update_modal, false)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "overview"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, false)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_modality", %{"modality" => modality_params}, socket) do
    # Wrap in try-rescue to make both success and error clauses reachable
    result =
      try do
        Modalities.create_modality(modality_params)
      rescue
        error -> {:error, {:exception_raised, error}}
      end

    case result do
      {:ok, modality} ->
        socket =
          socket
          |> put_flash(:info, "Modality created successfully: #{modality.name}")
          |> assign(:show_create_modal, false)
          |> load_modalities()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create modality: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_modality", %{"modality_id" => modality_id}, socket) do
    modality = Enum.find(socket.assigns.available_modalities, &(&1.id == modality_id))
    {:noreply, assign(socket, :selected_modality, modality)}
  end

  @impl true
  def handle_event(
        "update_modality_value",
        %{"entity_type" => entity_type, "entity_id" => entity_id, "modality" => modality, "value" => value},
        socket
      ) do
    entity_type_atom = String.to_existing_atom(entity_type)

    case Modalities.set_state(entity_type_atom, entity_id, modality, String.to_float(value), %{
           actor: "dashboard_user",
           reason: "manual_update"
         }) do
      {:ok, _event} ->
        socket =
          socket
          |> put_flash(:info, "Modality updated: #{modality} = #{value}")
          |> load_entity_states()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to update modality: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  def handle_info(:update_modality_states, socket) do
    socket =
      socket
      |> update_modality_metrics()
      |> update_entity_states()

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:cognition}
          current_path="/cognition/modalities"
          page_title="Cognition Modalities"
        /> --%>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="📊 Cognition Modalities Management"
          subtitle="Monitor and control dynamic state variables across all cognitive entities"
        />
      </div>
      
    <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
            <.tab_button tab="overview" active_tab={@active_tab} label="Overview" icon="🏠" />
            <.tab_button tab="definitions" active_tab={@active_tab} label="Definitions" icon="📝" />
            <.tab_button tab="states" active_tab={@active_tab} label="Live States" icon="⚡" />
            <.tab_button tab="history" active_tab={@active_tab} label="History" icon="📈" />
            <.tab_button tab="analytics" active_tab={@active_tab} label="Analytics" icon="📊" />
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <%= case @active_tab do %>
            <% "overview" -> %>
              <.overview_tab {assigns} />
            <% "definitions" -> %>
              <.definitions_tab {assigns} />
            <% "states" -> %>
              <.states_tab {assigns} />
            <% "history" -> %>
              <.history_tab {assigns} />
            <% "analytics" -> %>
              <.analytics_tab {assigns} />
            <% _ -> %>
              <.overview_tab {assigns} />
          <% end %>
        <% end %>
      </div>
      
    <!-- Create Modality Modal -->
      <%= if @show_create_modal do %>
        <.create_modality_modal {assigns} />
      <% end %>
    </div>
    """
  end

  # Tab Components

  defp tab_button(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={[
        "border-b-2 py-3 px-1 text-sm font-medium transition-colors whitespace-nowrap inline-flex items-center",
        if(@tab == @active_tab,
          do: "border-indigo-600 text-indigo-600 dark:border-indigo-400 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
      aria-current={if @tab == @active_tab, do: "page", else: false}
    >
      <span class="mr-2">{@icon}</span>
      {@label}
    </button>
    """
  end

  # Overview Tab
  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Modalities System Status -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.modality_stat_card
          title="Total Modalities"
          value={@modalities_count}
          icon="📊"
          color="blue"
          subtitle={"#{@active_modalities} active"}
        />
        <.modality_stat_card
          title="Scalar Modalities"
          value={@scalar_modalities}
          icon="📈"
          color="green"
          subtitle="continuous values"
        />
        <.modality_stat_card
          title="Vector Modalities"
          value={@vector_modalities}
          icon="🎯"
          color="purple"
          subtitle="multi-dimensional"
        />
        <.modality_stat_card
          title="State Changes/min"
          value={@state_changes_per_minute}
          icon="⚡"
          color="yellow"
          subtitle={"#{@total_state_changes} total"}
        />
      </div>
      
    <!-- Quick Actions -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Quick Actions
        </h3>
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          <button
            phx-click="show_create_modal"
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
          >
            <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Create Modality
          </button>
          <.link
            navigate="/cognition/modalities?tab=definitions"
            class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-document-text" class="w-4 h-4 mr-2" /> Manage Definitions
          </.link>
          <.link
            navigate="/cognition/modalities?tab=states"
            class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-bolt" class="w-4 h-4 mr-2" /> Live States
          </.link>
          <button
            phx-click="refresh_data"
            class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
          </button>
        </div>
      </div>
      
    <!-- Real-time Modality Activity -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <.activity_card title="Recent State Changes" items={@recent_state_changes} type="state" />
        <.activity_card
          title="High Volatility Modalities"
          items={@volatile_modalities}
          type="volatility"
        />
      </div>
    </div>
    """
  end

  # Definitions Tab
  defp definitions_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Definitions Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Modality Definitions
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Define and configure dynamic state variables for cognitive entities
            </p>
          </div>
          <button
            phx-click="show_create_modal"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700"
          >
            <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Create Modality
          </button>
        </div>
        
    <!-- Modalities Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.modality_stat_card
            title="Total Modalities"
            value={@modalities_count}
            icon="📊"
            color="blue"
          />
          <.modality_stat_card
            title="Scalar Modalities"
            value={@scalar_modalities}
            icon="📈"
            color="green"
          />
          <.modality_stat_card
            title="Vector Modalities"
            value={@vector_modalities}
            icon="🎯"
            color="purple"
          />
          <.modality_stat_card
            title="Avg Volatility"
            value={"#{@avg_volatility}%"}
            icon="⚡"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Modalities Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <%= for modality <- @available_modalities do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
            <div class="flex items-start justify-between mb-4">
              <div class="flex-1">
                <h4 class="text-lg font-medium text-gray-900 dark:text-white">
                  {modality.name}
                </h4>
                <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                  Type: {String.capitalize(to_string(modality.dtype))}
                </p>
              </div>
              <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300">
                {modality.metadata.category || "General"}
              </span>
            </div>

            <div class="space-y-2 mb-4">
              <%= case modality.dtype do %>
                <% :scalar -> %>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Range: {modality.domain_spec.min} - {modality.domain_spec.max}
                  </div>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Default: {modality.domain_spec.default}
                  </div>
                <% :vector -> %>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Dimensions: {modality.domain_spec.dimensions}
                  </div>
                <% :enum -> %>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Values: {Enum.join(modality.domain_spec.values, ", ")}
                  </div>
                <% _ -> %>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Boolean modality
                  </div>
              <% end %>
            </div>

            <div class="flex items-center justify-between">
              <button
                phx-click="select_modality"
                phx-value-modality_id={modality.id}
                class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm font-medium"
              >
                View Details
              </button>
              <div class="flex items-center space-x-2">
                <button class="text-gray-600 hover:text-gray-900 dark:text-gray-400 dark:hover:text-gray-300 text-sm">
                  Edit
                </button>
                <button
                  class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300 text-sm"
                  data-confirm="Are you sure you want to delete this modality?"
                >
                  Delete
                </button>
              </div>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # States Tab
  defp states_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Live States Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Real-time Modality States
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Monitor and update live modality values across all entities
        </p>
        
    <!-- State Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.modality_stat_card
            title="Active States"
            value={@active_states_count}
            icon="⚡"
            color="blue"
          />
          <.modality_stat_card
            title="Updates/min"
            value={@state_updates_per_minute}
            icon="🔄"
            color="green"
          />
          <.modality_stat_card
            title="Entities Monitored"
            value={@monitored_entities_count}
            icon="🎯"
            color="purple"
          />
          <.modality_stat_card
            title="Avg Response Time"
            value={"#{@avg_response_time}ms"}
            icon="⏱️"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Entity State Grid -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <%= for entity <- @monitored_entities do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
            <div class="flex items-center justify-between mb-4">
              <div>
                <h4 class="text-lg font-medium text-gray-900 dark:text-white">
                  {entity.type |> to_string() |> String.capitalize()}: {entity.id}
                </h4>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  Last updated: {format_timestamp(entity.last_updated)}
                </p>
              </div>
              <.link
                navigate={"/cognition/entities/#{entity.type}/#{entity.id}"}
                class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm"
              >
                View Details
              </.link>
            </div>
            
    <!-- Modality Values -->
            <div class="space-y-3">
              <%= for {modality, value} <- entity.modalities do %>
                <div class="flex items-center justify-between">
                  <span class="text-sm font-medium text-gray-700 dark:text-gray-300">{modality}</span>
                  <div class="flex items-center space-x-2">
                    <span class="text-sm font-bold text-gray-900 dark:text-white">
                      <%= if is_number(value) do %>
                        {Float.round(value, 2)}
                      <% else %>
                        {to_string(value)}
                      <% end %>
                    </span>
                    <%= if is_number(value) do %>
                      <div class="w-16 bg-gray-200 dark:bg-gray-600 rounded-full h-2">
                        <div
                          class="bg-gradient-to-r from-indigo-500 to-purple-600 h-2 rounded-full transition-all duration-300"
                          style={"width: #{value * 100}%"}
                        >
                        </div>
                      </div>
                    <% end %>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # History Tab
  defp history_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- History Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Modality State History
        </h3>
        <div class="text-center py-8">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-2">State history visualization coming soon</p>
            <p class="text-sm">Historical modality trends and patterns will be available here</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Analytics Tab
  defp analytics_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Analytics Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Modality Analytics
        </h3>
        <div class="text-center py-8">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-2">Analytics dashboard coming soon</p>
            <p class="text-sm">Detailed modality analytics and correlations will be available here</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Modal Components

  defp create_modality_modal(assigns) do
    ~H"""
    <div
      class="fixed inset-0 z-50 overflow-y-auto"
      aria-labelledby="modal-title"
      role="dialog"
      aria-modal="true"
    >
      <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
        <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true"></div>
        <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
          <div class="p-6">
            <div class="flex items-center justify-between mb-4">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                Create New Modality
              </h3>
              <button
                phx-click="hide_create_modal"
                class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
              >
                <.icon name="hero-x-mark" class="w-5 h-5" />
              </button>
            </div>
            <form phx-submit="create_modality">
              <div class="space-y-4">
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Modality Name
                  </label>
                  <input
                    type="text"
                    name="modality[name]"
                    required
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                    placeholder="e.g., Focus Level"
                  />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Slug
                  </label>
                  <input
                    type="text"
                    name="modality[slug]"
                    required
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                    placeholder="e.g., focus"
                  />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Data Type
                  </label>
                  <select
                    name="modality[dtype]"
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                  >
                    <option value="scalar">Scalar (0.0 - 1.0)</option>
                    <option value="vector">Vector (multi-dimensional)</option>
                    <option value="enum">Enum (categorical)</option>
                    <option value="boolean">Boolean (true/false)</option>
                  </select>
                </div>
                <div class="flex justify-end space-x-3">
                  <button
                    type="button"
                    phx-click="hide_create_modal"
                    class="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    class="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
                  >
                    Create Modality
                  </button>
                </div>
              </div>
            </form>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp load_initial_data(socket) do
    socket
    |> assign(:loading, false)
    |> assign(:error, nil)
    |> load_modalities()
    |> load_entity_states()
    |> load_modality_metrics()
  end

  defp load_modalities(socket) do
    modalities = Modalities.list_modalities()

    socket
    |> assign(:available_modalities, modalities)
    |> assign(:modalities_count, length(modalities))
    |> assign(:active_modalities, Enum.count(modalities, & &1.active))
    |> assign(:scalar_modalities, Enum.count(modalities, &(&1.dtype == :scalar)))
    |> assign(:vector_modalities, Enum.count(modalities, &(&1.dtype == :vector)))
  end

  defp load_entity_states(socket) do
    # Mock entity data with modality states
    entities = [
      %{
        type: :agent,
        id: "osint-analyst-001",
        modalities: %{focus: 0.8, energy: 0.7, stress: 0.3, confidence: 0.9},
        last_updated: DateTime.truncate(DateTime.utc_now(), :second)
      },
      %{
        type: :society,
        id: "osint-team-alpha",
        modalities: %{coordination: 0.9, efficiency: 0.8, morale: 0.85, workload: 0.6},
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-300, :second)
      },
      %{
        type: :agent,
        id: "validation-agent-001",
        modalities: %{accuracy: 0.95, speed: 0.7, thoroughness: 0.85},
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-120, :second)
      }
    ]

    socket
    |> assign(:monitored_entities, entities)
    |> assign(:monitored_entities_count, length(entities))
    |> assign(:active_states_count, 23)
  end

  defp load_modality_metrics(socket) do
    socket
    |> assign(:avg_volatility, 35.2)
    |> assign(:state_changes_per_minute, 12.5)
    |> assign(:total_state_changes, 3456)
    |> assign(:state_updates_per_minute, 8.3)
    |> assign(:avg_response_time, 45)
    |> assign(:recent_state_changes, [])
    |> assign(:volatile_modalities, [])
  end

  defp update_modality_metrics(socket), do: socket
  defp update_entity_states(socket), do: socket

  defp format_timestamp(datetime) do
    case DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end

  # Component Functions

  defp modality_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <span class="text-2xl">{@icon}</span>
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                {@title}
              </dt>
              <dd class={[
                "text-lg font-medium",
                case @color do
                  "green" -> "text-green-600 dark:text-green-400"
                  "blue" -> "text-blue-600 dark:text-blue-400"
                  "purple" -> "text-purple-600 dark:text-purple-400"
                  "yellow" -> "text-yellow-600 dark:text-yellow-400"
                  "indigo" -> "text-indigo-600 dark:text-indigo-400"
                  "red" -> "text-red-600 dark:text-red-400"
                  _ -> "text-gray-900 dark:text-white"
                end
              ]}>
                {@value}
              </dd>
              <%= if Map.get(assigns, :subtitle) do %>
                <dd class="text-sm text-gray-500 dark:text-gray-400">
                  {@subtitle}
                </dd>
              <% end %>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp activity_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
      <div class="p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          {@title}
        </h3>
        <div class="space-y-3 max-h-64 overflow-y-auto">
          <%= if Enum.empty?(@items) do %>
            <div class="text-gray-500 dark:text-gray-400 text-sm italic">
              No recent activity
            </div>
          <% else %>
            <%= for item <- Enum.take(@items, 10) do %>
              <div class="flex items-center space-x-3 p-2 rounded-lg bg-gray-50 dark:bg-gray-700">
                <div class="flex-shrink-0">
                  <span class="inline-flex items-center justify-center h-8 w-8 rounded-full bg-purple-100 dark:bg-purple-900">
                    <span class="text-sm font-medium text-purple-600 dark:text-purple-400">M</span>
                  </span>
                </div>
                <div class="flex-1 min-w-0">
                  <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
                    Modality Activity
                  </p>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    Description
                  </p>
                </div>
                <div class="text-xs text-gray-400 dark:text-gray-500">
                  Now
                </div>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Loading Spinner
  defp loading_spinner(assigns) do
    ~H"""
    <div class="flex justify-center items-center h-64">
      <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
    </div>
    """
  end
end
