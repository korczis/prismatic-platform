defmodule PrismaticWeb.CognitionEntityLive do
  @moduledoc """
  Cognition Entity Detail LiveView.

  Provides detailed interface for managing individual cognitive entities including:
  - Entity-specific trait assignments
  - Real-time modality state monitoring
  - State history and trends
  - Cognitive profile visualization
  - Manual state adjustments
  - Entity performance metrics
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Modalities
  alias Prismatic.Traits

  @impl true
  @spec mount(term(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(%{"entity_type" => entity_type, "entity_id" => entity_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to entity-specific events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cognition:entity:#{entity_type}:#{entity_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "modalities:#{entity_type}:#{entity_id}")

      # Start periodic updates
      :timer.send_interval(2000, self(), :update_entity_state)
    end

    entity_type_atom = String.to_existing_atom(entity_type)

    socket =
      socket
      |> assign(:page_title, "Entity: #{entity_type}:#{entity_id}")
      |> assign(:current_page, :cognition)
      |> assign(:entity_type, entity_type_atom)
      |> assign(:entity_id, entity_id)
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:show_update_modal, false)
      |> assign(:selected_modality, nil)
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
  def handle_event("show_update_modal", %{"modality" => modality}, socket) do
    socket =
      socket
      |> assign(:selected_modality, modality)
      |> assign(:show_update_modal, true)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_update_modal", _params, socket) do
    {:noreply, assign(socket, :show_update_modal, false)}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("update_modality", %{"modality" => modality, "value" => value}, socket) do
    case Modalities.set_state(socket.assigns.entity_type, socket.assigns.entity_id, modality, String.to_float(value), %{
           actor: "dashboard_user",
           reason: "manual_update"
         }) do
      {:ok, _event} ->
        socket =
          socket
          |> put_flash(:info, "Modality updated: #{modality} = #{value}")
          |> assign(:show_update_modal, false)
          |> load_entity_state()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to update modality: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("assign_trait", %{"trait_id" => trait_id, "strength" => strength}, socket) do
    case Traits.attach_trait(
           socket.assigns.entity_type,
           socket.assigns.entity_id,
           trait_id,
           %{strength: String.to_float(strength)}
         ) do
      {:ok, _assignment} ->
        socket =
          socket
          |> put_flash(:info, "Trait assigned successfully")
          |> load_entity_traits()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to assign trait: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  def handle_info(:update_entity_state, socket) do
    socket =
      socket
      |> update_entity_metrics()
      |> update_modality_values()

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
          current_path={"/cognition/entities/#{@entity_type}/#{@entity_id}"}
          page_title={"Entity: #{@entity_type}:#{@entity_id}"}
        /> --%>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title={"🎯 Entity: #{String.capitalize(to_string(@entity_type))}"}
          subtitle={"Detailed cognitive profile for #{@entity_id}"}
        />
      </div>
      
    <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
            <.tab_button tab="overview" active_tab={@active_tab} label="Overview" icon="🏠" />
            <.tab_button tab="traits" active_tab={@active_tab} label="Traits" icon="🏷️" />
            <.tab_button tab="modalities" active_tab={@active_tab} label="Modalities" icon="📊" />
            <.tab_button tab="history" active_tab={@active_tab} label="History" icon="📈" />
            <.tab_button tab="profile" active_tab={@active_tab} label="Profile" icon="👤" />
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
            <% "traits" -> %>
              <.traits_tab {assigns} />
            <% "modalities" -> %>
              <.modalities_tab {assigns} />
            <% "history" -> %>
              <.history_tab {assigns} />
            <% "profile" -> %>
              <.profile_tab {assigns} />
            <% _ -> %>
              <.overview_tab {assigns} />
          <% end %>
        <% end %>
      </div>
      
    <!-- Update Modality Modal -->
      <%= if @show_update_modal do %>
        <.update_modality_modal {assigns} />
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
      <!-- Entity Information -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Entity Information
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Basic information and current status
            </p>
          </div>
          <span class={[
            "inline-flex items-center px-3 py-1 rounded-full text-sm font-medium",
            case @entity_status do
              :active -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
              :inactive -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
              :degraded -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
              _ -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
            end
          ]}>
            {@entity_status |> to_string() |> String.upcase()}
          </span>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
          <div class="text-center">
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {String.capitalize(to_string(@entity_type))}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Entity Type</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {@entity_id}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Entity ID</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
              {@assigned_traits_count}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Assigned Traits</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">
              {@active_modalities_count}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Active Modalities</div>
          </div>
        </div>
      </div>
      
    <!-- Current Modality States -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Current Modality States
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <%= for {modality, value} <- @current_modalities do %>
            <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
              <div class="flex items-center justify-between mb-3">
                <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                  {String.capitalize(modality)}
                </span>
                <button
                  phx-click="show_update_modal"
                  phx-value-modality={modality}
                  class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-xs"
                >
                  Update
                </button>
              </div>
              <div class="flex items-center justify-between">
                <span class="text-lg font-bold text-gray-900 dark:text-white">
                  <%= if is_number(value) do %>
                    {Float.round(value, 2)}
                  <% else %>
                    {to_string(value)}
                  <% end %>
                </span>
                <%= if is_number(value) do %>
                  <div class="w-20 bg-gray-200 dark:bg-gray-600 rounded-full h-2">
                    <div
                      class="bg-gradient-to-r from-indigo-500 to-purple-600 h-2 rounded-full transition-all duration-300"
                      style={"width: #{value * 100}%"}
                    >
                    </div>
                  </div>
                <% end %>
              </div>
              <div class="text-xs text-gray-500 dark:text-gray-400 mt-2">
                Last updated: {format_timestamp(@last_updated)}
              </div>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Assigned Traits -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Assigned Traits
        </h3>
        <%= if Enum.empty?(@assigned_traits) do %>
          <div class="text-center py-8">
            <div class="text-gray-500 dark:text-gray-400">
              <p class="text-lg mb-2">No traits assigned</p>
              <p class="text-sm">Assign traits to define this entity's behavioral characteristics</p>
            </div>
          </div>
        <% else %>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            <%= for trait <- @assigned_traits do %>
              <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
                <div class="flex items-center justify-between mb-2">
                  <h4 class="text-sm font-medium text-gray-900 dark:text-white">
                    {trait.name}
                  </h4>
                  <span class="text-sm font-bold text-indigo-600 dark:text-indigo-400">
                    {Float.round(trait.strength, 2)}
                  </span>
                </div>
                <p class="text-xs text-gray-600 dark:text-gray-300 mb-2">
                  {trait.description}
                </p>
                <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
                  <div
                    class="bg-gradient-to-r from-green-500 to-blue-600 h-2 rounded-full transition-all duration-300"
                    style={"width: #{trait.strength * 100}%"}
                  >
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Traits Tab
  defp traits_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Traits Management -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Trait Management
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Manage trait assignments for this specific entity
        </p>
        
    <!-- Trait Assignment Form -->
        <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4 mb-6">
          <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
            Assign New Trait
          </h4>
          <form phx-submit="assign_trait" class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                Trait
              </label>
              <select
                name="trait_id"
                class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
              >
                <%= for trait <- @available_traits do %>
                  <option value={trait.id}>{trait.name}</option>
                <% end %>
              </select>
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                Strength
              </label>
              <input
                type="number"
                name="strength"
                min="0"
                max="1"
                step="0.1"
                value="0.5"
                class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
              />
            </div>
            <div class="flex items-end">
              <button
                type="submit"
                class="w-full px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700"
              >
                Assign Trait
              </button>
            </div>
          </form>
        </div>
        
    <!-- Current Trait Assignments -->
        <div class="space-y-4">
          <%= for trait <- @assigned_traits do %>
            <div class="flex items-center justify-between p-4 border border-gray-200 dark:border-gray-700 rounded-lg">
              <div>
                <h4 class="text-sm font-medium text-gray-900 dark:text-white">
                  {trait.name}
                </h4>
                <p class="text-xs text-gray-500 dark:text-gray-400">
                  Category: {trait.category} • Strength: {Float.round(trait.strength, 2)}
                </p>
              </div>
              <div class="flex items-center space-x-2">
                <div class="w-24 bg-gray-200 dark:bg-gray-600 rounded-full h-2">
                  <div
                    class="bg-gradient-to-r from-green-500 to-blue-600 h-2 rounded-full transition-all duration-300"
                    style={"width: #{trait.strength * 100}%"}
                  >
                  </div>
                </div>
                <button class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300 text-sm">
                  Remove
                </button>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Modalities Tab
  defp modalities_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Modalities Control -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Modality Control Panel
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Monitor and adjust real-time modality values for this entity
        </p>
        
    <!-- Modality Controls Grid -->
        <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
          <%= for {modality, value} <- @current_modalities do %>
            <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
              <div class="flex items-center justify-between mb-4">
                <h4 class="text-base font-medium text-gray-900 dark:text-white">
                  {String.capitalize(modality)}
                </h4>
                <span class="text-lg font-bold text-indigo-600 dark:text-indigo-400">
                  <%= if is_number(value) do %>
                    {Float.round(value, 2)}
                  <% else %>
                    {to_string(value)}
                  <% end %>
                </span>
              </div>

              <%= if is_number(value) do %>
                <!-- Slider Control -->
                <div class="space-y-3">
                  <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-3">
                    <div
                      class="bg-gradient-to-r from-indigo-500 to-purple-600 h-3 rounded-full transition-all duration-300"
                      style={"width: #{value * 100}%"}
                    >
                    </div>
                  </div>
                  <input
                    type="range"
                    min="0"
                    max="1"
                    step="0.01"
                    value={value}
                    class="w-full h-2 bg-gray-200 rounded-lg appearance-none cursor-pointer dark:bg-gray-700"
                    phx-change="update_modality"
                    phx-value-modality={modality}
                  />
                </div>
              <% end %>

              <div class="flex items-center justify-between mt-3">
                <span class="text-xs text-gray-500 dark:text-gray-400">
                  Last updated: {format_timestamp(@last_updated)}
                </span>
                <button
                  phx-click="show_update_modal"
                  phx-value-modality={modality}
                  class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-xs"
                >
                  Manual Update
                </button>
              </div>
            </div>
          <% end %>
        </div>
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
          Entity State History
        </h3>
        <div class="text-center py-8">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-2">State history visualization coming soon</p>
            <p class="text-sm">
              Historical trends and patterns for this entity will be available here
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Profile Tab
  defp profile_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Cognitive Profile -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Cognitive Profile
        </h3>
        <div class="text-center py-8">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-2">Cognitive profile analysis coming soon</p>
            <p class="text-sm">
              Comprehensive cognitive analysis and recommendations will be available here
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Modal Components

  defp update_modality_modal(assigns) do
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
                Update Modality: {if @selected_modality,
                  do: String.capitalize(@selected_modality),
                  else: ""}
              </h3>
              <button
                phx-click="hide_update_modal"
                class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
              >
                <.icon name="hero-x-mark" class="w-5 h-5" />
              </button>
            </div>
            <form phx-submit="update_modality">
              <input type="hidden" name="modality" value={@selected_modality} />
              <div class="space-y-4">
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    New Value
                  </label>
                  <input
                    type="number"
                    name="value"
                    min="0"
                    max="1"
                    step="0.01"
                    value={Map.get(@current_modalities, @selected_modality, 0.5)}
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                  />
                </div>
                <div class="flex justify-end space-x-3">
                  <button
                    type="button"
                    phx-click="hide_update_modal"
                    class="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    class="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
                  >
                    Update Value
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
    |> load_entity_state()
    |> load_entity_traits()
    |> load_available_traits()
    |> load_entity_metrics()
  end

  defp load_entity_state(socket) do
    # Mock entity state data
    current_modalities =
      case socket.assigns.entity_type do
        :agent ->
          %{
            "focus" => 0.8,
            "energy" => 0.7,
            "stress" => 0.3,
            "confidence" => 0.9,
            "accuracy" => 0.85
          }

        :society ->
          %{
            "coordination" => 0.9,
            "efficiency" => 0.8,
            "morale" => 0.85,
            "workload" => 0.6,
            "cohesion" => 0.75
          }

        _ ->
          %{
            "activity" => 0.5,
            "stability" => 0.8
          }
      end

    socket
    |> assign(:current_modalities, current_modalities)
    |> assign(:active_modalities_count, map_size(current_modalities))
    |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
    |> assign(:entity_status, :active)
  end

  defp load_entity_traits(socket) do
    # Mock trait assignments
    assigned_traits = [
      %{
        id: "trait_001",
        name: "Analytical",
        description: "Strong analytical thinking capabilities",
        category: "cognitive",
        strength: 0.8
      },
      %{
        id: "trait_002",
        name: "Persistent",
        description: "Maintains focus on long-term objectives",
        category: "behavioral",
        strength: 0.7
      }
    ]

    socket
    |> assign(:assigned_traits, assigned_traits)
    |> assign(:assigned_traits_count, length(assigned_traits))
  end

  defp load_available_traits(socket) do
    traits = Traits.list_traits()
    assign(socket, :available_traits, traits)
  end

  defp load_entity_metrics(socket) do
    socket
    |> assign(:total_state_changes, 156)
    |> assign(:avg_modality_value, 0.73)
    |> assign(:volatility_score, 0.25)
  end

  defp update_entity_metrics(socket), do: socket
  defp update_modality_values(socket), do: socket

  defp format_timestamp(datetime) do
    case DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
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
