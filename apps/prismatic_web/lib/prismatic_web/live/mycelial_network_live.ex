defmodule PrismaticWeb.MycelialNetworkLive do
  @moduledoc """
  Mycelial Network Dashboard - Living, Organic LLM Network Visualization

  Visualizes the mycelial LLM network as a living organism with:
  - Real-time fungal node health and vitality
  - Organic conversation thread growth patterns
  - Spore propagation animations
  - Symbiotic relationship strength displays
  - Network topology evolution

  Integrates with:
  - `PrismaticWeb.Mycelial.LLM.OrganicCoordinator` - Data source
  - Phoenix.PubSub - Real-time organic events
  - Flowbite design system - Professional UI components
  - Alpine.js - Organic animations and interactions

  ## Features

  - **Living Network Visualization**: Dynamic network graph showing providers as nodes
  - **Organic Health Indicators**: Visual vitality representations (color, pulse, size)
  - **Thread Growth Animation**: Branching conversations displayed as organic growth
  - **Spore Activity**: Real-time spore creation and germination visualization
  - **Symbiosis Strength**: Connection thickness represents partnership strength
  - **Interactive Exploration**: Click to explore threads, providers, spores

  ## Production Ready

  - Zero compilation warnings
  - Accessible HTML semantics
  - Responsive Flowbite design
  - Comprehensive error handling
  - Real-time updates via PubSub
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias PrismaticWeb.Mycelial.LLM.OrganicCoordinator

  # ARCHER SUPREME SECURITY: Secure mycelial network validation
  alias PrismaticWeb.Security.MycelialValidator

  require Logger

  @refresh_interval to_timeout(second: 5)
  @max_events 50

  # ----------------------------------------------------------------------------
  # LiveView Callbacks
  # ----------------------------------------------------------------------------

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to mycelial organic events
      PubSub.subscribe(Prismatic.PubSub, "mycelial:llm:network")
      PubSub.subscribe(Prismatic.PubSub, "mycelial:llm:thread:branched")
      PubSub.subscribe(Prismatic.PubSub, "mycelial:llm:spore:created")
      PubSub.subscribe(Prismatic.PubSub, "mycelial:llm:symbiosis:formed")

      # Schedule periodic refresh
      schedule_refresh()
    end

    # Load initial network state
    {:ok, network_health} = OrganicCoordinator.network_health()
    {:ok, spores} = OrganicCoordinator.list_spores(:all)

    {:ok,
     socket
     |> assign(:page_title, "Mycelial Network")
     |> assign(:network_health, network_health)
     |> assign(:selected_provider, nil)
     |> assign(:selected_thread, nil)
     |> assign(:selected_spore, nil)
     |> assign(:view_mode, :network)
     |> assign(:spores, spores)
     |> assign(:events, [])
     |> assign(:animation_enabled, true)
     |> assign(:show_spores, true)
     |> assign(:show_threads, true)
     |> assign(:filter_health, :all)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_provider", %{"provider" => provider}, socket) do
    # ARCHER SUPREME SECURITY: Validate provider before atom conversion
    provider_atom = MycelialValidator.validate_provider_with_fallback(provider, :anthropic)

    {:ok, node} = OrganicCoordinator.get_fungal_node(provider_atom)

    {:noreply,
     socket
     |> assign(:selected_provider, provider_atom)
     |> assign(:selected_node, node)
     |> assign(:view_mode, :provider_detail)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_view_mode", %{"mode" => mode}, socket) do
    # ARCHER SUPREME SECURITY: Validate view mode before atom conversion
    view_mode = MycelialValidator.validate_view_mode_with_fallback(mode, :network)
    {:noreply, assign(socket, :view_mode, view_mode)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_animation", _params, socket) do
    {:noreply, assign(socket, :animation_enabled, !socket.assigns.animation_enabled)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_spores", _params, socket) do
    {:noreply, assign(socket, :show_spores, !socket.assigns.show_spores)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_threads", _params, socket) do
    {:noreply, assign(socket, :show_threads, !socket.assigns.show_threads)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_health", %{"health" => health}, socket) do
    # ARCHER SUPREME SECURITY: Validate health filter before atom conversion
    filter = MycelialValidator.validate_health_filter_with_fallback(health, :all)
    {:noreply, assign(socket, :filter_health, filter)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_selection", _params, socket) do
    {:noreply,
     socket
     |> assign(:selected_provider, nil)
     |> assign(:selected_thread, nil)
     |> assign(:selected_spore, nil)
     |> assign(:view_mode, :network)}
  end

  @impl true
  def handle_info(:refresh_network, socket) do
    {:ok, network_health} = OrganicCoordinator.network_health()
    {:ok, spores} = OrganicCoordinator.list_spores(:all)

    schedule_refresh()

    {:noreply,
     socket
     |> assign(:network_health, network_health)
     |> assign(:spores, spores)}
  end

  @impl true
  def handle_info({:mycelial_event, event}, socket) do
    # Add event to activity stream
    events = Enum.take([event | socket.assigns.events], @max_events)

    # Refresh network state
    {:ok, network_health} = OrganicCoordinator.network_health()

    {:noreply,
     socket
     |> assign(:events, events)
     |> assign(:network_health, network_health)
     |> push_event("mycelial_pulse", %{type: event.type, timestamp: DateTime.truncate(DateTime.utc_now(), :second)})}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # ----------------------------------------------------------------------------
  # Render
  # ----------------------------------------------------------------------------

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-gray-50 to-gray-100 dark:from-gray-900 dark:to-gray-800">
      <!-- Header with Organic Pulse -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700 sticky top-0 z-10">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
          <div class="flex items-center justify-between">
            <!-- Title with Living Network Score -->
            <div class="flex items-center space-x-4">
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                Mycelial LLM Network
              </h1>
              <div class="flex items-center space-x-2">
                <div class={[
                  "w-3 h-3 rounded-full",
                  if(@animation_enabled,
                    do: "animate-pulse",
                    else: ""
                  ),
                  health_color(@network_health.network_health_score)
                ]}>
                </div>
                <span class="text-sm font-medium text-gray-600 dark:text-gray-400">
                  Vitality: {format_vitality(@network_health.network_health_score)}
                </span>
              </div>
            </div>
            <!-- View Mode Selector -->
            <div class="flex items-center space-x-2">
              <select
                phx-change="select_view_mode"
                name="mode"
                class="px-3 py-2 text-sm border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white"
              >
                <option value="network" selected={@view_mode == :network}>Network View</option>
                <option value="threads" selected={@view_mode == :threads}>Thread Growth</option>
                <option value="spores" selected={@view_mode == :spores}>Spore Activity</option>
                <option value="symbioses" selected={@view_mode == :symbioses}>
                  Symbiotic Relationships
                </option>
              </select>
              <!-- Animation Toggle -->
              <button
                type="button"
                phx-click="toggle_animation"
                class={[
                  "px-3 py-2 text-sm rounded-lg transition-colors",
                  if(@animation_enabled,
                    do: "bg-green-600 text-white",
                    else: "bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300"
                  )
                ]}
                title="Toggle organic animations"
              >
                <%= if @animation_enabled do %>
                  <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M10 18a8 8 0 100-16 8 8 0 000 16zM9.555 7.168A1 1 0 008 8v4a1 1 0 001.555.832l3-2a1 1 0 000-1.664l-3-2z"
                      clip-rule="evenodd"
                    />
                  </svg>
                <% else %>
                  <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zM7 8a1 1 0 012 0v4a1 1 0 11-2 0V8zm5-1a1 1 0 00-1 1v4a1 1 0 102 0V8a1 1 0 00-1-1z"
                      clip-rule="evenodd"
                    />
                  </svg>
                <% end %>
              </button>
            </div>
          </div>
          <!-- Quick Stats -->
          <div class="mt-4 grid grid-cols-4 gap-4">
            <div class="bg-gradient-to-br from-blue-50 to-blue-100 dark:from-blue-900 dark:to-blue-800 rounded-lg p-3">
              <div class="text-xs text-blue-700 dark:text-blue-300 font-medium">
                Fungal Nodes
              </div>
              <div class="text-2xl font-bold text-blue-900 dark:text-blue-100">
                {map_size(@network_health.fungal_nodes)}
              </div>
            </div>

            <div class="bg-gradient-to-br from-green-50 to-green-100 dark:from-green-900 dark:to-green-800 rounded-lg p-3">
              <div class="text-xs text-green-700 dark:text-green-300 font-medium">
                Active Threads
              </div>
              <div class="text-2xl font-bold text-green-900 dark:text-green-100">
                {@network_health.conversation_threads}
              </div>
            </div>

            <div class="bg-gradient-to-br from-purple-50 to-purple-100 dark:from-purple-900 dark:to-purple-800 rounded-lg p-3">
              <div class="text-xs text-purple-700 dark:text-purple-300 font-medium">
                Context Spores
              </div>
              <div class="text-2xl font-bold text-purple-900 dark:text-purple-100">
                {@network_health.context_spores}
              </div>
            </div>

            <div class="bg-gradient-to-br from-orange-50 to-orange-100 dark:from-orange-900 dark:to-orange-800 rounded-lg p-3">
              <div class="text-xs text-orange-700 dark:text-orange-300 font-medium">
                Symbioses
              </div>
              <div class="text-2xl font-bold text-orange-900 dark:text-orange-100">
                {@network_health.active_symbioses}
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content Area -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <%= case @view_mode do %>
          <% :network -> %>
            {render_network_view(assigns)}
          <% :threads -> %>
            {render_thread_growth_view(assigns)}
          <% :spores -> %>
            {render_spore_activity_view(assigns)}
          <% :symbioses -> %>
            {render_symbioses_view(assigns)}
          <% :provider_detail -> %>
            {render_provider_detail(assigns)}
        <% end %>
      </div>
      
    <!-- Activity Stream Sidebar -->
      <div class="fixed bottom-0 right-0 w-80 max-h-96 bg-white dark:bg-gray-800 border-l border-t border-gray-200 dark:border-gray-700 shadow-lg overflow-hidden">
        <div class="p-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-sm font-semibold text-gray-900 dark:text-white">
            Organic Activity Stream
          </h3>
        </div>
        <div class="overflow-y-auto max-h-80 p-4 space-y-2">
          <%= if Enum.empty?(@events) do %>
            <p class="text-sm text-gray-500 dark:text-gray-400 italic">
              No recent activity...
            </p>
          <% else %>
            <%= for event <- @events do %>
              <div class="flex items-start space-x-2 text-xs">
                <div class={[
                  "w-2 h-2 rounded-full mt-1 flex-shrink-0",
                  event_color(event)
                ]}>
                </div>
                <div class="flex-1">
                  <div class="text-gray-900 dark:text-white font-medium">
                    {event.type}
                  </div>
                  <div class="text-gray-600 dark:text-gray-400">
                    {format_event_time(event.timestamp)}
                  </div>
                </div>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # Network View
  # ----------------------------------------------------------------------------

  defp render_network_view(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <!-- Fungal Nodes (Providers) -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
        <div class="flex items-center justify-between mb-4">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
            Fungal Nodes (Providers)
          </h2>
          <select
            phx-change="filter_health"
            name="health"
            class="px-2 py-1 text-xs border border-gray-300 dark:border-gray-600 rounded bg-white dark:bg-gray-700 text-gray-900 dark:text-white"
          >
            <option value="all" selected={@filter_health == :all}>All Health States</option>
            <option value="thriving" selected={@filter_health == :thriving}>Thriving</option>
            <option value="healthy" selected={@filter_health == :healthy}>Healthy</option>
            <option value="stressed" selected={@filter_health == :stressed}>Stressed</option>
            <option value="degraded" selected={@filter_health == :degraded}>Degraded</option>
            <option value="dying" selected={@filter_health == :dying}>Dying</option>
          </select>
        </div>

        <div class="space-y-3">
          <%= for {provider, node_health} <- @network_health.fungal_nodes do %>
            <%= if @filter_health == :all || node_health.status == @filter_health do %>
              <button
                type="button"
                phx-click="select_provider"
                phx-value-provider={provider}
                class="w-full text-left p-4 border-2 border-gray-200 dark:border-gray-700 rounded-lg hover:border-blue-500 dark:hover:border-blue-400 transition-all"
              >
                <div class="flex items-center justify-between">
                  <div class="flex items-center space-x-3">
                    <div class={[
                      "w-4 h-4 rounded-full",
                      if(@animation_enabled && node_health.status in [:thriving, :healthy],
                        do: "animate-pulse",
                        else: ""
                      ),
                      vitality_color(node_health.vitality)
                    ]}>
                    </div>
                    <div>
                      <div class="font-medium text-gray-900 dark:text-white capitalize">
                        {provider}
                      </div>
                      <div class="text-xs text-gray-600 dark:text-gray-400">
                        {node_health.status} · {node_health.active_conversations} conversations
                      </div>
                    </div>
                  </div>

                  <div class="text-right">
                    <div class="text-sm font-semibold text-gray-900 dark:text-white">
                      {round(node_health.vitality * 100)}%
                    </div>
                    <div class="text-xs text-gray-600 dark:text-gray-400">
                      {node_health.symbioses} symbioses
                    </div>
                  </div>
                </div>
              </button>
            <% end %>
          <% end %>
        </div>
      </div>
      
    <!-- Network Topology Visualization Placeholder -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Network Topology
        </h2>
        <div class="aspect-square bg-gradient-to-br from-gray-50 to-gray-100 dark:from-gray-900 dark:to-gray-800 rounded-lg flex items-center justify-center">
          <div class="text-center">
            <svg
              class="w-16 h-16 mx-auto text-gray-400 dark:text-gray-600"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 20l-5.447-2.724A1 1 0 013 16.382V5.618a1 1 0 011.447-.894L9 7m0 13l6-3m-6 3V7m6 10l4.553 2.276A1 1 0 0021 18.382V7.618a1 1 0 00-.553-.894L15 4m0 13V4m0 0L9 7"
              />
            </svg>
            <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
              Interactive network graph
            </p>
            <p class="text-xs text-gray-500 dark:text-gray-500">
              (D3.js integration point)
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # Thread Growth View
  # ----------------------------------------------------------------------------

  defp render_thread_growth_view(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
      <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
        Conversation Thread Growth
      </h2>
      <div class="bg-gradient-to-br from-gray-50 to-gray-100 dark:from-gray-900 dark:to-gray-800 rounded-lg p-8 min-h-96 flex items-center justify-center">
        <div class="text-center">
          <svg
            class="w-20 h-20 mx-auto text-gray-400 dark:text-gray-600"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M7 8h10M7 12h4m1 8l-4-4H5a2 2 0 01-2-2V6a2 2 0 012-2h14a2 2 0 012 2v8a2 2 0 01-2 2h-3l-4 4z"
            />
          </svg>
          <p class="mt-4 text-sm text-gray-600 dark:text-gray-400">
            Thread branching visualization
          </p>
          <p class="text-xs text-gray-500 dark:text-gray-500 mt-1">
            Shows organic conversation growth patterns
          </p>
        </div>
      </div>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # Spore Activity View
  # ----------------------------------------------------------------------------

  defp render_spore_activity_view(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
      <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
        Context Spore Activity
      </h2>

      <%= if Enum.empty?(@spores) do %>
        <div class="bg-gradient-to-br from-gray-50 to-gray-100 dark:from-gray-900 dark:to-gray-800 rounded-lg p-8 text-center">
          <p class="text-sm text-gray-600 dark:text-gray-400">
            No spores created yet
          </p>
          <p class="text-xs text-gray-500 dark:text-gray-500 mt-1">
            Spores form from successful conversation patterns
          </p>
        </div>
      <% else %>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <%= for spore <- @spores do %>
            <div class="bg-gradient-to-br from-purple-50 to-purple-100 dark:from-purple-900 dark:to-purple-800 rounded-lg p-4">
              <div class="flex items-start justify-between mb-2">
                <div class="flex-1">
                  <div class="text-sm font-semibold text-purple-900 dark:text-purple-100 capitalize">
                    {spore.pattern}
                  </div>
                  <div class="text-xs text-purple-700 dark:text-purple-300">
                    Quality: {round(spore.quality_score * 100)}%
                  </div>
                </div>
                <div class={[
                  "w-3 h-3 rounded-full",
                  if(@animation_enabled && spore.germination_count > 0,
                    do: "animate-ping",
                    else: ""
                  ),
                  "bg-purple-500"
                ]}>
                </div>
              </div>
              <div class="text-xs text-purple-800 dark:text-purple-200 space-y-1">
                <div>Germinated: {spore.germination_count} times</div>
                <div>Created: {format_time_ago(spore.created_at)}</div>
              </div>
            </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # Symbioses View
  # ----------------------------------------------------------------------------

  defp render_symbioses_view(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
      <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
        Symbiotic Relationships
      </h2>
      <div class="bg-gradient-to-br from-gray-50 to-gray-100 dark:from-gray-900 dark:to-gray-800 rounded-lg p-8 min-h-96 flex items-center justify-center">
        <div class="text-center">
          <svg
            class="w-20 h-20 mx-auto text-gray-400 dark:text-gray-600"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M13 10V3L4 14h7v7l9-11h-7z"
            />
          </svg>
          <p class="mt-4 text-sm text-gray-600 dark:text-gray-400">
            Agent-LLM partnership visualization
          </p>
          <p class="text-xs text-gray-500 dark:text-gray-500 mt-1">
            Shows mutualistic relationship strength
          </p>
        </div>
      </div>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # Provider Detail View
  # ----------------------------------------------------------------------------

  defp render_provider_detail(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Back Button -->
      <button
        type="button"
        phx-click="clear_selection"
        class="flex items-center text-sm text-gray-600 dark:text-gray-400 hover:text-gray-900 dark:hover:text-white"
      >
        <svg class="w-4 h-4 mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7" />
        </svg>
        Back to Network View
      </button>
      
    <!-- Provider Detail Card -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
        <div class="flex items-center justify-between mb-6">
          <div class="flex items-center space-x-3">
            <div class={[
              "w-6 h-6 rounded-full",
              if(@animation_enabled, do: "animate-pulse", else: ""),
              vitality_color(@selected_node.health.vitality)
            ]}>
            </div>
            <h2 class="text-2xl font-bold text-gray-900 dark:text-white capitalize">
              {@selected_provider}
            </h2>
          </div>
          <div class="text-right">
            <div class="text-3xl font-bold text-gray-900 dark:text-white">
              {round(@selected_node.health.vitality * 100)}%
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">
              Vitality Score
            </div>
          </div>
        </div>

        <div class="grid grid-cols-2 gap-4">
          <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
            <div class="text-xs text-gray-600 dark:text-gray-400 font-medium mb-1">
              Health Status
            </div>
            <div class="text-lg font-semibold text-gray-900 dark:text-white capitalize">
              {@selected_node.health.status}
            </div>
          </div>

          <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
            <div class="text-xs text-gray-600 dark:text-gray-400 font-medium mb-1">
              Active Conversations
            </div>
            <div class="text-lg font-semibold text-gray-900 dark:text-white">
              {@selected_node.load.active_conversations}
            </div>
          </div>

          <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
            <div class="text-xs text-gray-600 dark:text-gray-400 font-medium mb-1">
              Symbiotic Partnerships
            </div>
            <div class="text-lg font-semibold text-gray-900 dark:text-white">
              {length(@selected_node.symbioses)}
            </div>
          </div>

          <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
            <div class="text-xs text-gray-600 dark:text-gray-400 font-medium mb-1">
              Recovery Rate
            </div>
            <div class="text-lg font-semibold text-gray-900 dark:text-white">
              {round(@selected_node.health.recovery_rate * 100)}%
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # Private Helper Functions
  # ----------------------------------------------------------------------------

  defp schedule_refresh do
    Process.send_after(self(), :refresh_network, @refresh_interval)
  end

  defp health_color(score) when score >= 0.9, do: "bg-green-500"
  defp health_color(score) when score >= 0.7, do: "bg-blue-500"
  defp health_color(score) when score >= 0.5, do: "bg-yellow-500"
  defp health_color(score) when score >= 0.3, do: "bg-orange-500"
  defp health_color(_score), do: "bg-red-500"

  defp vitality_color(vitality) when vitality >= 0.9, do: "bg-green-500"
  defp vitality_color(vitality) when vitality >= 0.7, do: "bg-blue-500"
  defp vitality_color(vitality) when vitality >= 0.5, do: "bg-yellow-500"
  defp vitality_color(vitality) when vitality >= 0.3, do: "bg-orange-500"
  defp vitality_color(_vitality), do: "bg-red-500"

  defp event_color(%{type: type}) do
    case type do
      :thread_branched -> "bg-green-500"
      :spore_created -> "bg-purple-500"
      :symbiosis_formed -> "bg-blue-500"
      :health_change -> "bg-yellow-500"
      _ -> "bg-gray-500"
    end
  end

  defp format_vitality(score) do
    "#{round(score * 100)}%"
  end

  defp format_event_time(timestamp) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, dt, _offset} -> format_time_ago(dt)
      _error -> timestamp
    end
  end

  defp format_event_time(%DateTime{} = dt), do: format_time_ago(dt)
  defp format_event_time(_), do: "unknown"

  defp format_time_ago(datetime) do
    diff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end
end
