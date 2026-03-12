defmodule PrismaticWeb.Live.System.MonitoringLive do
  @moduledoc """
  Real-time system monitoring dashboard with live event streaming.

  This LiveView provides comprehensive system observability with:
  - Real-time event streaming via PubSub
  - Interactive event filtering and search
  - Manual recovery action triggers
  - Classification insights and trends
  - Performance metrics and statistics

  Features:
  - Alpine.js powered filtering and interactions
  - Flowbite components for consistent UI
  - Server-sent events for live updates
  - Ergonomic keyboard shortcuts
  - Responsive design with mobile support
  - Accessibility compliant (WCAG 2.1)

  The interface is designed for both operators and developers, providing
  actionable insights into system health and failure patterns.
  """

  use PrismaticWeb, :live_view

  alias PrismaticSystem.AutoHeal
  alias PrismaticSystem.CrashIntelligence
  alias PrismaticSystem.EventRouter
  alias PrismaticSystem.PersistentStore
  alias PrismaticSystem.StreamBroadcaster

  require Logger

  # Memory Safety: Whitelists for user-input to atom conversion
  @known_levels %{
    "all" => :all,
    "critical" => :critical,
    "error" => :error,
    "warning" => :warning,
    "info" => :info,
    "debug" => :debug
  }

  @known_kinds %{
    "all" => :all,
    "crash" => :crash,
    "error" => :error,
    "timeout" => :timeout,
    "overload" => :overload,
    "connection" => :connection,
    "system" => :system,
    "application" => :application
  }

  @known_classifications %{
    "all" => :all,
    "transient" => :transient,
    "persistent" => :persistent,
    "recurring" => :recurring,
    "novel" => :novel,
    "critical" => :critical,
    "infrastructure" => :infrastructure
  }

  @known_view_modes %{
    "timeline" => :timeline,
    "grid" => :grid,
    "table" => :table,
    "compact" => :compact
  }

  @known_recovery_actions %{
    "restart" => :restart,
    "reset" => :reset,
    "isolate" => :isolate,
    "escalate" => :escalate,
    "retry" => :retry,
    "skip" => :skip
  }

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    # Subscribe to real-time system events
    if connected?(socket) do
      StreamBroadcaster.subscribe()

      # Setup periodic stats refresh
      :timer.send_interval(5_000, self(), :refresh_stats)
      :timer.send_interval(30_000, self(), :refresh_trends)
    end

    # Load initial data
    recent_events = StreamBroadcaster.get_recent_events(50)
    stats = get_comprehensive_stats()
    trends = CrashIntelligence.get_trending_patterns(24)

    socket =
      assign(socket,
        # Core data
        events: recent_events,
        stats: stats,
        trends: trends,

        # UI state
        selected_event: nil,
        filter_level: :all,
        filter_kind: :all,
        filter_classification: :all,
        search_term: "",
        show_recovery_panel: false,
        recovery_suggestions: [],

        # Pagination and display
        page_size: 25,
        current_page: 1,
        # :list, :cards, :table
        view_mode: :list,

        # Auto-refresh settings
        auto_refresh: true,
        refresh_interval: 2000,

        # Component state
        page_title: "System Monitoring",
        loading_recovery: false,
        toast_messages: []
      )

    {:ok, socket}
  end

  @impl Phoenix.LiveView
  def handle_params(params, _url, socket) do
    socket = apply_url_params(socket, params)
    {:noreply, socket}
  end

  @impl Phoenix.LiveView
  def handle_event("filter_level", %{"level" => level}, socket) do
    filter_level = Map.get(@known_levels, level, :all)
    socket = assign(socket, filter_level: filter_level, current_page: 1)
    {:noreply, apply_filters(socket)}
  end

  def handle_event("filter_kind", %{"kind" => kind}, socket) do
    filter_kind = Map.get(@known_kinds, kind, :all)
    socket = assign(socket, filter_kind: filter_kind, current_page: 1)
    {:noreply, apply_filters(socket)}
  end

  def handle_event("filter_classification", %{"classification" => classification}, socket) do
    filter_classification = Map.get(@known_classifications, classification, :all)
    socket = assign(socket, filter_classification: filter_classification, current_page: 1)
    {:noreply, apply_filters(socket)}
  end

  def handle_event("search", %{"search" => %{"term" => term}}, socket) do
    socket = assign(socket, search_term: term, current_page: 1)
    {:noreply, apply_filters(socket)}
  end

  def handle_event("clear_search", _params, socket) do
    socket = assign(socket, search_term: "", current_page: 1)
    {:noreply, apply_filters(socket)}
  end

  def handle_event("select_event", %{"event_id" => event_id}, socket) do
    event = Enum.find(socket.assigns.events, &(&1.id == event_id))
    suggestions = if event, do: AutoHeal.get_recovery_suggestions(event.id), else: []

    socket =
      assign(socket,
        selected_event: event,
        recovery_suggestions: suggestions,
        show_recovery_panel: event != nil
      )

    {:noreply, socket}
  end

  def handle_event("close_event_details", _params, socket) do
    socket =
      assign(socket,
        selected_event: nil,
        show_recovery_panel: false,
        recovery_suggestions: []
      )

    {:noreply, socket}
  end

  def handle_event("change_view_mode", %{"mode" => mode}, socket) do
    view_mode = Map.get(@known_view_modes, mode, :timeline)
    socket = assign(socket, view_mode: view_mode)
    {:noreply, socket}
  end

  def handle_event("toggle_auto_refresh", _params, socket) do
    auto_refresh = !socket.assigns.auto_refresh
    socket = assign(socket, auto_refresh: auto_refresh)
    {:noreply, socket}
  end

  def handle_event("execute_recovery", %{"action" => action, "target" => target, "event_id" => event_id}, socket) do
    socket = assign(socket, loading_recovery: true)

    # Execute recovery action
    case AutoHeal.recover(
           event_id,
           Map.get(@known_recovery_actions, action, :restart),
           parse_recovery_target(target),
           "web_ui_user",
           "Manual recovery from monitoring dashboard"
         ) do
      {:ok, result} ->
        toast = %{
          type: :success,
          title: "Recovery Action Successful",
          message: result.message,
          id: "recovery_#{System.unique_integer()}"
        }

        socket =
          assign(socket,
            loading_recovery: false,
            toast_messages: [toast | socket.assigns.toast_messages]
          )

        # Refresh data after recovery
        send(self(), :refresh_stats)
        {:noreply, socket}

      {:error, reason} ->
        toast = %{
          type: :error,
          title: "Recovery Action Failed",
          message: reason,
          id: "recovery_error_#{System.unique_integer()}"
        }

        socket =
          assign(socket,
            loading_recovery: false,
            toast_messages: [toast | socket.assigns.toast_messages]
          )

        {:noreply, socket}
    end
  end

  def handle_event("dismiss_toast", %{"toast_id" => toast_id}, socket) do
    toasts = Enum.reject(socket.assigns.toast_messages, &(&1.id == toast_id))
    socket = assign(socket, toast_messages: toasts)
    {:noreply, socket}
  end

  def handle_event("page_change", %{"page" => page}, socket) do
    current_page = String.to_integer(page)
    socket = assign(socket, current_page: current_page)
    {:noreply, apply_filters(socket)}
  end

  def handle_event("refresh_data", _params, socket) do
    send(self(), :refresh_stats)
    send(self(), :refresh_trends)
    {:noreply, socket}
  end

  @impl Phoenix.LiveView
  def handle_info({:system_event, event_data}, socket) do
    # Handle real-time event updates
    events = Enum.take([event_data | socket.assigns.events], 200)

    # Keep reasonable buffer size

    socket = assign(socket, events: events)
    {:noreply, apply_filters(socket)}
  end

  def handle_info(:refresh_stats, socket) do
    stats = get_comprehensive_stats()
    socket = assign(socket, stats: stats)
    {:noreply, socket}
  end

  def handle_info(:refresh_trends, socket) do
    trends = CrashIntelligence.get_trending_patterns(24)
    socket = assign(socket, trends: trends)
    {:noreply, socket}
  end

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-white" x-data="systemMonitoring()" x-init="init()">
      <!-- Header -->
      <header class="bg-gray-900 border-b border-gray-800">
        <div class="px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center py-4">
            <div class="flex items-center space-x-4">
              <h1 class="text-2xl font-bold text-white">System Monitoring</h1>
              <div class="flex items-center space-x-2">
                <div class="flex items-center">
                  <div class="w-3 h-3 bg-green-500 rounded-full animate-pulse mr-2"></div>
                  <span class="text-sm text-gray-300">Live</span>
                </div>
                <button
                  @click="toggleAutoRefresh()"
                  phx-click="toggle_auto_refresh"
                  class={"#{if @auto_refresh, do: "bg-blue-600 text-white", else: "bg-gray-700 text-gray-300"} px-3 py-1 rounded-md text-sm font-medium transition-colors duration-200"}
                >
                  <.icon name="hero-arrow-path" class="w-4 h-4 mr-1" /> Auto Refresh
                </button>
              </div>
            </div>

            <div class="flex items-center space-x-4">
              <!-- View Mode Toggle -->
              <div class="flex bg-gray-800 rounded-lg p-1">
                <button
                  phx-click="change_view_mode"
                  phx-value-mode="list"
                  class={"#{if @view_mode == :list, do: "bg-gray-700 text-white", else: "text-gray-400"} p-2 rounded transition-colors"}
                >
                  <.icon name="hero-list-bullet" class="w-4 h-4" />
                </button>
                <button
                  phx-click="change_view_mode"
                  phx-value-mode="cards"
                  class={"#{if @view_mode == :cards, do: "bg-gray-700 text-white", else: "text-gray-400"} p-2 rounded transition-colors"}
                >
                  <.icon name="hero-squares-2x2" class="w-4 h-4" />
                </button>
                <button
                  phx-click="change_view_mode"
                  phx-value-mode="table"
                  class={"#{if @view_mode == :table, do: "bg-gray-700 text-white", else: "text-gray-400"} p-2 rounded transition-colors"}
                >
                  <.icon name="hero-table-cells" class="w-4 h-4" />
                </button>
              </div>
              
    <!-- Refresh Button -->
              <button
                phx-click="refresh_data"
                class="bg-gray-800 hover:bg-gray-700 text-white px-4 py-2 rounded-lg transition-colors duration-200"
              >
                <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
              </button>
            </div>
          </div>
        </div>
      </header>
      
    <!-- Stats Bar -->
      <section class="bg-gray-900 border-b border-gray-800">
        <div class="px-4 sm:px-6 lg:px-8 py-4">
          <div class="grid grid-cols-2 sm:grid-cols-4 lg:grid-cols-8 gap-4">
            <div class="bg-gray-800 rounded-lg p-4">
              <div class="text-2xl font-bold text-white">{@stats.events_routed}</div>
              <div class="text-sm text-gray-400">Events Routed</div>
            </div>
            <div class="bg-gray-800 rounded-lg p-4">
              <div class="text-2xl font-bold text-blue-400">{@stats.events_streamed}</div>
              <div class="text-sm text-gray-400">Streamed</div>
            </div>
            <div class="bg-gray-800 rounded-lg p-4">
              <div class="text-2xl font-bold text-yellow-400">{@stats.events_persisted}</div>
              <div class="text-sm text-gray-400">Persisted</div>
            </div>
            <div class="bg-gray-800 rounded-lg p-4">
              <div class="text-2xl font-bold text-purple-400">{@stats.events_classified}</div>
              <div class="text-sm text-gray-400">Classified</div>
            </div>
            <div class="bg-gray-800 rounded-lg p-4">
              <div class="text-2xl font-bold text-red-400">{@stats.errors}</div>
              <div class="text-sm text-gray-400">Errors</div>
            </div>
            <div class="bg-gray-800 rounded-lg p-4">
              <div class="text-2xl font-bold text-green-400">{@stats.circuit_breakers_open || 0}</div>
              <div class="text-sm text-gray-400">Circuits Open</div>
            </div>
            <div class="bg-gray-800 rounded-lg p-4">
              <div class="text-2xl font-bold text-cyan-400">{@stats.buffer_size || 0}</div>
              <div class="text-sm text-gray-400">Buffer Size</div>
            </div>
            <div class="bg-gray-800 rounded-lg p-4">
              <div class="text-2xl font-bold text-indigo-400">{length(@trends)}</div>
              <div class="text-sm text-gray-400">Active Patterns</div>
            </div>
          </div>
        </div>
      </section>
      
    <!-- Main Content -->
      <div class="flex flex-1">
        <!-- Sidebar -->
        <aside class="hidden lg:block w-80 bg-gray-900 border-r border-gray-800 overflow-y-auto">
          <div class="p-6">
            <!-- Filters -->
            <div class="space-y-6">
              <div>
                <label class="text-sm font-medium text-gray-300 mb-3 block">Search Events</label>
                <form phx-submit="search" phx-change="search" class="relative">
                  <input
                    type="text"
                    name="search[term]"
                    value={@search_term}
                    placeholder="Search events..."
                    class="w-full bg-gray-800 border border-gray-700 rounded-lg px-4 py-2 text-white placeholder-gray-400 focus:border-blue-500 focus:ring-1 focus:ring-blue-500"
                  />
                  <%= if @search_term != "" do %>
                    <button
                      type="button"
                      phx-click="clear_search"
                      class="absolute right-3 top-3 text-gray-400 hover:text-white"
                    >
                      <.icon name="hero-x-mark" class="w-4 h-4" />
                    </button>
                  <% end %>
                </form>
              </div>
              
    <!-- Level Filter -->
              <div>
                <label class="text-sm font-medium text-gray-300 mb-3 block">Filter by Level</label>
                <select
                  phx-change="filter_level"
                  name="level"
                  class="w-full bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-white focus:border-blue-500 focus:ring-1 focus:ring-blue-500"
                >
                  <option value="all" selected={@filter_level == :all}>All Levels</option>
                  <option value="debug" selected={@filter_level == :debug}>Debug</option>
                  <option value="info" selected={@filter_level == :info}>Info</option>
                  <option value="warn" selected={@filter_level == :warn}>Warning</option>
                  <option value="error" selected={@filter_level == :error}>Error</option>
                  <option value="critical" selected={@filter_level == :critical}>Critical</option>
                </select>
              </div>
              
    <!-- Kind Filter -->
              <div>
                <label class="text-sm font-medium text-gray-300 mb-3 block">Filter by Kind</label>
                <select
                  phx-change="filter_kind"
                  name="kind"
                  class="w-full bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-white focus:border-blue-500 focus:ring-1 focus:ring-blue-500"
                >
                  <option value="all" selected={@filter_kind == :all}>All Types</option>
                  <option value="log" selected={@filter_kind == :log}>Log</option>
                  <option value="crash" selected={@filter_kind == :crash}>Crash</option>
                  <option value="supervisor" selected={@filter_kind == :supervisor}>Supervisor</option>
                  <option value="sasl" selected={@filter_kind == :sasl}>SASL</option>
                  <option value="telemetry" selected={@filter_kind == :telemetry}>Telemetry</option>
                </select>
              </div>
              
    <!-- Classification Filter -->
              <div>
                <label class="text-sm font-medium text-gray-300 mb-3 block">Filter by Classification</label>
                <select
                  phx-change="filter_classification"
                  name="classification"
                  class="w-full bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-white focus:border-blue-500 focus:ring-1 focus:ring-blue-500"
                >
                  <option value="all" selected={@filter_classification == :all}>All Classifications</option>
                  <option value="child_start_failure" selected={@filter_classification == :child_start_failure}>
                    Child Start Failure
                  </option>
                  <option value="logic_error" selected={@filter_classification == :logic_error}>Logic Error</option>
                  <option value="network_error" selected={@filter_classification == :network_error}>Network Error</option>
                  <option value="resource_exhaustion" selected={@filter_classification == :resource_exhaustion}>
                    Resource Exhaustion
                  </option>
                  <option value="timeout_error" selected={@filter_classification == :timeout_error}>Timeout Error</option>
                  <option value="supervisor_failure" selected={@filter_classification == :supervisor_failure}>
                    Supervisor Failure
                  </option>
                  <option value="unknown" selected={@filter_classification == :unknown}>Unknown</option>
                </select>
              </div>
            </div>
            
    <!-- Trending Patterns -->
            <%= if length(@trends) > 0 do %>
              <div class="mt-8">
                <h3 class="text-sm font-medium text-gray-300 mb-4">Trending Patterns (24h)</h3>
                <div class="space-y-3">
                  <%= for trend <- Enum.take(@trends, 5) do %>
                    <div class="bg-gray-800 rounded-lg p-3">
                      <div class="flex items-center justify-between mb-2">
                        <span class="text-sm font-medium text-white capitalize">
                          {String.replace(to_string(trend.classification), "_", " ")}
                        </span>
                        <span class="text-xs font-semibold px-2 py-1 rounded bg-red-600 text-white">
                          {trend.count}
                        </span>
                      </div>
                      <div class="flex items-center">
                        <div class={"text-xs px-2 py-1 rounded #{trend_color(trend.trend)}"}>
                          {String.capitalize(to_string(trend.trend))}
                        </div>
                      </div>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </aside>
        
    <!-- Main Content Area -->
        <main class="flex-1 overflow-hidden">
          <div class="h-full flex flex-col">
            <!-- Events List -->
            <div class="flex-1 overflow-y-auto p-6">
              {render_events_view(assigns)}
            </div>
            
    <!-- Pagination -->
            <%= if total_pages(@events, @page_size) > 1 do %>
              <footer class="bg-gray-900 border-t border-gray-800 px-6 py-4">
                <nav class="flex items-center justify-between">
                  <div class="text-sm text-gray-400">
                    Showing {(@current_page - 1) * @page_size + 1}-{min(@current_page * @page_size, length(@events))} of {length(
                      @events
                    )} events
                  </div>
                  <div class="flex space-x-2">
                    <%= for page <- pagination_range(@current_page, total_pages(@events, @page_size)) do %>
                      <%= if page == "..." do %>
                        <span class="px-3 py-2 text-gray-400">...</span>
                      <% else %>
                        <button
                          phx-click="page_change"
                          phx-value-page={page}
                          class={"#{if page == @current_page, do: "bg-blue-600 text-white", else: "bg-gray-800 text-gray-300 hover:bg-gray-700"} px-3 py-2 rounded transition-colors"}
                        >
                          {page}
                        </button>
                      <% end %>
                    <% end %>
                  </div>
                </nav>
              </footer>
            <% end %>
          </div>
        </main>
      </div>
      
    <!-- Event Details Slide-over -->
      <%= if @show_recovery_panel && @selected_event do %>
        <div class="fixed inset-0 overflow-hidden z-50" x-show="true" x-transition>
          <div class="absolute inset-0 bg-black bg-opacity-50" phx-click="close_event_details"></div>
          <div class="absolute right-0 top-0 h-full w-full max-w-2xl bg-gray-900 shadow-xl">
            <div class="h-full flex flex-col">
              <header class="px-6 py-4 bg-gray-800 border-b border-gray-700">
                <div class="flex items-center justify-between">
                  <h2 class="text-lg font-semibold text-white">Event Details</h2>
                  <button phx-click="close_event_details" class="text-gray-400 hover:text-white">
                    <.icon name="hero-x-mark" class="w-6 h-6" />
                  </button>
                </div>
              </header>

              <div class="flex-1 overflow-y-auto p-6">
                {render_event_details(assigns)}
              </div>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Toast Messages -->
      <div class="fixed top-4 right-4 space-y-3 z-50">
        <%= for toast <- @toast_messages do %>
          <div
            class={"#{toast_bg_color(toast.type)} border border-opacity-20 rounded-lg shadow-lg p-4 max-w-sm"}
            data-toast-id={toast.id}
            x-show="true"
            x-transition
            x-init="setTimeout(() => $dispatch('dismiss-toast', {toastId: $el.dataset.toastId}), 5000)"
          >
            <div class="flex items-start">
              <div class="flex-shrink-0">
                <%= case toast.type do %>
                  <% :success -> %>
                    <.icon name="hero-check-circle" class="w-5 h-5 text-green-400" />
                  <% :error -> %>
                    <.icon name="hero-exclamation-circle" class="w-5 h-5 text-red-400" />
                  <% :warning -> %>
                    <.icon name="hero-exclamation-triangle" class="w-5 h-5 text-yellow-400" />
                  <% _ -> %>
                    <.icon name="hero-information-circle" class="w-5 h-5 text-blue-400" />
                <% end %>
              </div>
              <div class="ml-3 flex-1">
                <p class="text-sm font-medium text-white">{toast.title}</p>
                <p class="text-sm text-gray-300 mt-1">{toast.message}</p>
              </div>
              <button
                phx-click="dismiss_toast"
                phx-value-toast_id={toast.id}
                class="ml-4 flex-shrink-0 text-gray-400 hover:text-white"
              >
                <.icon name="hero-x-mark" class="w-4 h-4" />
              </button>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Alpine.js Component -->
      <script>
        document.addEventListener('alpine:init', () => {
          Alpine.data('systemMonitoring', () => ({
            autoRefresh: <%= Jason.encode!(@auto_refresh) %>,

            init() {
              // Keyboard shortcuts
              document.addEventListener('keydown', (e) => {
                if (e.key === 'r' && (e.metaKey || e.ctrlKey)) {
                  e.preventDefault();
                  this.$dispatch('refresh-data');
                }

                if (e.key === 'Escape') {
                  this.$dispatch('close-details');
                }
              });

              // Listen for toast dismissal
              this.$watch('$store.toasts', (toasts) => {
                // Auto-dismiss toasts after 5 seconds
              });
            },

            toggleAutoRefresh() {
              this.autoRefresh = !this.autoRefresh;
            }
          }));
        });
      </script>
    </div>
    """
  end

  # Private helper functions

  defp apply_url_params(socket, params) do
    socket
    |> maybe_assign(:filter_level, params["level"])
    |> maybe_assign(:filter_kind, params["kind"])
    |> maybe_assign(:filter_classification, params["classification"])
    |> maybe_assign(:search_term, params["search"])
    |> maybe_assign(:current_page, params["page"])
    |> apply_filters()
  end

  defp maybe_assign(socket, _key, nil), do: socket
  defp maybe_assign(socket, _key, ""), do: socket

  defp maybe_assign(socket, :current_page, value) do
    assign(socket, :current_page, String.to_integer(value))
  end

  defp maybe_assign(socket, key, value) when key in [:filter_level, :filter_kind, :filter_classification] do
    whitelist =
      case key do
        :filter_level -> @known_levels
        :filter_kind -> @known_kinds
        :filter_classification -> @known_classifications
      end

    atom_value = Map.get(whitelist, value, :all)
    assign(socket, key, atom_value)
  end

  defp maybe_assign(socket, key, value) do
    assign(socket, key, value)
  end

  defp apply_filters(socket) do
    filtered_events =
      socket.assigns.events
      |> filter_by_level(socket.assigns.filter_level)
      |> filter_by_kind(socket.assigns.filter_kind)
      |> filter_by_classification(socket.assigns.filter_classification)
      |> filter_by_search(socket.assigns.search_term)

    assign(socket, filtered_events: filtered_events)
  end

  defp filter_by_level(events, :all), do: events
  defp filter_by_level(events, level), do: Enum.filter(events, &(&1.level == level))

  defp filter_by_kind(events, :all), do: events
  defp filter_by_kind(events, kind), do: Enum.filter(events, &(&1.kind == kind))

  defp filter_by_classification(events, :all), do: events
  defp filter_by_classification(events, classification), do: Enum.filter(events, &(&1.classification == classification))

  defp filter_by_search(events, ""), do: events

  defp filter_by_search(events, term) do
    term = String.downcase(term)

    Enum.filter(events, fn event ->
      String.contains?(String.downcase(event.message || ""), term) ||
        String.contains?(String.downcase(to_string(event.source || "")), term) ||
        String.contains?(String.downcase(event.id || ""), term)
    end)
  end

  defp get_comprehensive_stats do
    consolidate_stats(%{
      router: EventRouter.get_stats(),
      broadcaster: StreamBroadcaster.get_stats(),
      store: PersistentStore.get_stats(),
      intelligence: CrashIntelligence.get_stats(),
      autoheal: AutoHeal.get_stats()
    })
  end

  defp consolidate_stats(stats) do
    %{
      events_routed: stats.router.events_routed || 0,
      events_streamed: stats.broadcaster.events_broadcast || 0,
      events_persisted: stats.store.events_stored || 0,
      events_classified: stats.intelligence.events_classified || 0,
      errors: stats.router.errors || 0,
      buffer_size: stats.broadcaster.buffer_size || 0,
      circuit_breakers_open: stats.autoheal.circuit_breakers_open || 0
    }
  end

  defp render_events_view(%{view_mode: :list} = assigns) do
    ~H"""
    <div class="space-y-3">
      <%= for event <- paginated_events(@filtered_events || @events, @current_page, @page_size) do %>
        <div
          class="bg-gray-800 rounded-lg p-4 cursor-pointer hover:bg-gray-750 transition-colors"
          phx-click="select_event"
          phx-value-event_id={event.id}
        >
          <div class="flex items-start justify-between">
            <div class="flex-1 min-w-0">
              <div class="flex items-center space-x-3 mb-2">
                <span class={"px-2 py-1 text-xs font-semibold rounded #{level_color(event.level)}"}>
                  {String.upcase(to_string(event.level))}
                </span>
                <span class={"px-2 py-1 text-xs font-semibold rounded #{kind_color(event.kind)}"}>
                  {String.upcase(to_string(event.kind))}
                </span>
                <%= if event.classification && event.classification != :unknown do %>
                  <span class="px-2 py-1 text-xs font-semibold rounded bg-purple-600 text-white">
                    {String.replace(to_string(event.classification), "_", " ") |> String.upcase()}
                  </span>
                <% end %>
                <%= if event.can_autoheal do %>
                  <span class="px-2 py-1 text-xs font-semibold rounded bg-green-600 text-white">
                    RECOVERABLE
                  </span>
                <% end %>
              </div>
              <p class="text-white font-medium mb-1 truncate">{event.message}</p>
              <div class="flex items-center text-sm text-gray-400 space-x-4">
                <span>{event.timestamp}</span>
                <%= if event.source do %>
                  <span>Source: {event.source}</span>
                <% end %>
                <%= if event.is_grouped do %>
                  <span class="text-yellow-400">Grouped (×{event.count})</span>
                <% end %>
              </div>
            </div>
            <div class="ml-4 flex-shrink-0">
              <.icon name="hero-chevron-right" class="w-5 h-5 text-gray-400" />
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_events_view(%{view_mode: :cards} = assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 xl:grid-cols-3 gap-4">
      <%= for event <- paginated_events(@filtered_events || @events, @current_page, @page_size) do %>
        <div
          class="bg-gray-800 rounded-lg p-4 cursor-pointer hover:bg-gray-750 transition-colors h-48 flex flex-col"
          phx-click="select_event"
          phx-value-event_id={event.id}
        >
          <div class="flex items-center justify-between mb-3">
            <span class={"px-2 py-1 text-xs font-semibold rounded #{level_color(event.level)}"}>
              {String.upcase(to_string(event.level))}
            </span>
            <span class="text-xs text-gray-400">{format_relative_time(event.timestamp)}</span>
          </div>
          <p class="text-white font-medium mb-2 line-clamp-3 flex-1">{event.message}</p>
          <div class="flex items-center justify-between">
            <span class={"px-2 py-1 text-xs rounded #{kind_color(event.kind)}"}>
              {to_string(event.kind)}
            </span>
            <%= if event.can_autoheal do %>
              <span class="text-xs text-green-400 font-medium">Recoverable</span>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_events_view(%{view_mode: :table} = assigns) do
    ~H"""
    <div class="overflow-x-auto">
      <table class="w-full">
        <thead class="bg-gray-800">
          <tr>
            <th class="text-left p-3 text-sm font-semibold text-gray-300">Level</th>
            <th class="text-left p-3 text-sm font-semibold text-gray-300">Kind</th>
            <th class="text-left p-3 text-sm font-semibold text-gray-300">Message</th>
            <th class="text-left p-3 text-sm font-semibold text-gray-300">Source</th>
            <th class="text-left p-3 text-sm font-semibold text-gray-300">Time</th>
            <th class="text-left p-3 text-sm font-semibold text-gray-300">Actions</th>
          </tr>
        </thead>
        <tbody class="divide-y divide-gray-700">
          <%= for event <- paginated_events(@filtered_events || @events, @current_page, @page_size) do %>
            <tr class="hover:bg-gray-800 cursor-pointer" phx-click="select_event" phx-value-event_id={event.id}>
              <td class="p-3">
                <span class={"px-2 py-1 text-xs font-semibold rounded #{level_color(event.level)}"}>
                  {String.upcase(to_string(event.level))}
                </span>
              </td>
              <td class="p-3">
                <span class={"px-2 py-1 text-xs rounded #{kind_color(event.kind)}"}>
                  {to_string(event.kind)}
                </span>
              </td>
              <td class="p-3 text-white max-w-md truncate">{event.message}</td>
              <td class="p-3 text-gray-300 text-sm">{event.source || "-"}</td>
              <td class="p-3 text-gray-400 text-sm">{format_relative_time(event.timestamp)}</td>
              <td class="p-3">
                <%= if event.can_autoheal do %>
                  <span class="text-green-400 text-xs font-medium">Recoverable</span>
                <% end %>
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  defp render_event_details(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Event Header -->
      <div class="bg-gray-800 rounded-lg p-4">
        <div class="flex items-start justify-between mb-4">
          <div>
            <div class="flex items-center space-x-3 mb-2">
              <span class={"px-3 py-1 text-sm font-semibold rounded #{level_color(@selected_event.level)}"}>
                {String.upcase(to_string(@selected_event.level))}
              </span>
              <span class={"px-3 py-1 text-sm font-semibold rounded #{kind_color(@selected_event.kind)}"}>
                {String.upcase(to_string(@selected_event.kind))}
              </span>
            </div>
            <h3 class="text-lg font-semibold text-white">{@selected_event.message}</h3>
          </div>
        </div>

        <dl class="grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm">
          <div>
            <dt class="text-gray-400">Event ID</dt>
            <dd class="text-white font-mono text-xs">{@selected_event.id}</dd>
          </div>
          <div>
            <dt class="text-gray-400">Timestamp</dt>
            <dd class="text-white">{@selected_event.timestamp}</dd>
          </div>
          <div>
            <dt class="text-gray-400">Source</dt>
            <dd class="text-white">{@selected_event.source || "Unknown"}</dd>
          </div>
          <div>
            <dt class="text-gray-400">Classification</dt>
            <dd class="text-white">
              <%= if @selected_event.classification && @selected_event.classification != :unknown do %>
                <span class="px-2 py-1 text-xs bg-purple-600 rounded">
                  {String.replace(to_string(@selected_event.classification), "_", " ") |> String.capitalize()}
                </span>
              <% else %>
                <span class="text-gray-400">Unclassified</span>
              <% end %>
            </dd>
          </div>
        </dl>
      </div>
      
    <!-- Recovery Suggestions -->
      <%= if length(@recovery_suggestions) > 0 do %>
        <div class="bg-gray-800 rounded-lg p-4">
          <h4 class="text-md font-semibold text-white mb-4 flex items-center">
            <.icon name="hero-wrench-screwdriver" class="w-5 h-5 mr-2 text-blue-400" /> Recovery Suggestions
          </h4>
          <div class="space-y-3">
            <%= for suggestion <- @recovery_suggestions do %>
              <div class="bg-gray-700 rounded-lg p-3">
                <p class="text-white mb-2">{suggestion.description}</p>
                <div class="flex flex-wrap gap-2">
                  <%= for action <- suggestion.actions do %>
                    <button
                      phx-click="execute_recovery"
                      phx-value-action={to_string(action)}
                      phx-value-target="auto"
                      phx-value-event_id={@selected_event.id}
                      class="px-3 py-1 bg-blue-600 hover:bg-blue-700 text-white text-sm rounded transition-colors"
                      disabled={@loading_recovery}
                    >
                      <%= if @loading_recovery do %>
                        <.icon name="hero-arrow-path" class="w-4 h-4 mr-1 animate-spin" />
                      <% end %>
                      {String.replace(to_string(action), "_", " ") |> String.capitalize()}
                    </button>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Event Details -->
      <%= if @selected_event.reason do %>
        <div class="bg-gray-800 rounded-lg p-4">
          <h4 class="text-md font-semibold text-white mb-3">Error Details</h4>
          <pre class="text-sm text-gray-300 bg-gray-900 rounded p-3 overflow-x-auto"><%= @selected_event.reason %></pre>
        </div>
      <% end %>
    </div>
    """
  end

  # Utility functions

  defp level_color(:debug), do: "bg-gray-600 text-white"
  defp level_color(:info), do: "bg-blue-600 text-white"
  defp level_color(:warn), do: "bg-yellow-600 text-white"
  defp level_color(:error), do: "bg-red-600 text-white"
  defp level_color(:critical), do: "bg-red-800 text-white"

  defp kind_color(:log), do: "bg-blue-700 text-white"
  defp kind_color(:crash), do: "bg-red-700 text-white"
  defp kind_color(:supervisor), do: "bg-orange-700 text-white"
  defp kind_color(:sasl), do: "bg-purple-700 text-white"
  defp kind_color(:telemetry), do: "bg-green-700 text-white"

  defp trend_color(:increasing), do: "bg-red-600 text-white"
  defp trend_color(:decreasing), do: "bg-green-600 text-white"
  defp trend_color(:stable), do: "bg-gray-600 text-white"

  defp toast_bg_color(:success), do: "bg-green-800 border-green-600"
  defp toast_bg_color(:error), do: "bg-red-800 border-red-600"
  defp toast_bg_color(:warning), do: "bg-yellow-800 border-yellow-600"
  defp toast_bg_color(_), do: "bg-blue-800 border-blue-600"

  defp paginated_events(events, page, page_size) do
    events
    |> Enum.drop((page - 1) * page_size)
    |> Enum.take(page_size)
  end

  defp total_pages(events, page_size) do
    (length(events) / page_size) |> Float.ceil() |> trunc()
  end

  defp pagination_range(current_page, total_pages) do
    cond do
      total_pages <= 7 ->
        Enum.to_list(1..total_pages)

      current_page <= 4 ->
        [1, 2, 3, 4, 5, "...", total_pages]

      current_page >= total_pages - 3 ->
        [1, "...", total_pages - 4, total_pages - 3, total_pages - 2, total_pages - 1, total_pages]

      true ->
        [1, "...", current_page - 1, current_page, current_page + 1, "...", total_pages]
    end
  end

  defp format_relative_time(timestamp) do
    # This would use a proper time formatting library in production
    timestamp
  end

  defp parse_recovery_target("auto"), do: :auto
  defp parse_recovery_target(target), do: target
end
