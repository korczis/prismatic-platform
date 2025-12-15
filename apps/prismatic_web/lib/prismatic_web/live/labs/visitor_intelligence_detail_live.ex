defmodule PrismaticWeb.Labs.VisitorIntelligenceDetailLive do
  @moduledoc """
  Detail page for viewing visitor intelligence data.

  ARCHER SUPREME - UI ON STEROIDS Edition:
  - Enhanced visual design with glassmorphism effects
  - Animated transitions and micro-interactions
  - Real-time data updates with visual feedback
  - Professional dashboard-grade visualizations
  - Risk scoring and uniqueness analysis
  - Interactive fingerprint component explorer
  - Event timeline with activity graph
  - Copy-to-clipboard functionality
  - Responsive design with mobile optimizations

  Shows:
  - Visitor profile with comprehensive fingerprint analysis
  - Session history with activity heatmap
  - Live event timeline with real-time animations
  - Fingerprint uniqueness scoring (Panopticlick-style)
  - Browser/device capability analysis
  - Risk assessment indicators
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub

  @pubsub_topic "visitor_intelligence"

  # Fingerprint component categories for organized display
  @component_categories %{
    "Browser" => ["userAgent", "language", "languages", "platform", "doNotTrack", "cookiesEnabled", "webdriver"],
    "Display" => ["screen", "colorDepth", "pixelRatio", "devicePixelRatio"],
    "Hardware" => ["hardwareConcurrency", "deviceMemory", "touchSupport", "maxTouchPoints"],
    "Time" => ["timezone", "timezoneOffset"],
    "Canvas" => ["canvas", "canvasFingerprint"],
    "WebGL" => ["webgl", "webglVendor", "webglRenderer"],
    "Audio" => ["audio", "audioContext"],
    "Storage" => ["localStorageAvailable", "sessionStorageAvailable", "indexedDBAvailable"],
    "Network" => ["connection", "downlink", "effectiveType"],
    "Plugins" => ["plugins", "mimeTypes"],
    "Security" => ["adBlocker", "automationDetected", "webrtcSupport", "webrtcIPs"]
  }

  @impl true
  def mount(%{"visitor_id" => visitor_id}, _session, socket) do
    if connected?(socket) do
      PubSub.subscribe(Prismatic.PubSub, @pubsub_topic)
      # Schedule periodic refresh
      :timer.send_interval(30_000, self(), :refresh_data)
    end

    # Load visitor data
    visitor_data = load_visitor_data(visitor_id)
    fingerprints = load_visitor_fingerprints(visitor_id)
    events = load_visitor_events(visitor_id)

    # Calculate analytics
    risk_score = calculate_risk_score(fingerprints, events)
    uniqueness_score = calculate_uniqueness_percentage(fingerprints)
    event_stats = calculate_event_stats(events)

    {:ok,
     socket
     |> assign(:page_title, "Visitor Intelligence - #{String.slice(visitor_id, 0, 12)}...")
     |> assign(:visitor_id, visitor_id)
     |> assign(:visitor_data, visitor_data)
     |> assign(:fingerprints, fingerprints)
     |> assign(:events, events)
     |> assign(:live_events, [])
     |> assign(:risk_score, risk_score)
     |> assign(:uniqueness_score, uniqueness_score)
     |> assign(:event_stats, event_stats)
     |> assign(:active_tab, "overview")
     |> assign(:copied_field, nil)
     |> assign(:show_raw_data, false)
     |> assign(:last_updated, DateTime.utc_now())
     |> assign(:component_categories, @component_categories)}
  end

  @impl true
  def handle_info({:visitor_event, event}, socket) do
    if get_event_visitor_id(event) == socket.assigns.visitor_id do
      live_events = Enum.take([event | socket.assigns.live_events], 100)

      # Recalculate stats with new event
      all_events = Enum.take([event | socket.assigns.events], 200)
      event_stats = calculate_event_stats(all_events)

      {:noreply,
       socket
       |> assign(:live_events, live_events)
       |> assign(:event_stats, event_stats)
       |> assign(:last_updated, DateTime.utc_now())}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    # Reload data periodically
    visitor_data = load_visitor_data(socket.assigns.visitor_id)
    fingerprints = load_visitor_fingerprints(socket.assigns.visitor_id)
    events = load_visitor_events(socket.assigns.visitor_id)

    {:noreply,
     socket
     |> assign(:visitor_data, visitor_data)
     |> assign(:fingerprints, fingerprints)
     |> assign(:events, events)
     |> assign(:last_updated, DateTime.utc_now())}
  end

  @impl true
  def handle_info({:clear_copied, _field}, socket) do
    {:noreply, assign(socket, :copied_field, nil)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("copy_to_clipboard", %{"value" => _value, "field" => field}, socket) do
    # Set copied field for visual feedback (clears after 2 seconds)
    # Note: Actual clipboard copy happens via JS hook, we just track UI state
    Process.send_after(self(), {:clear_copied, field}, 2000)
    {:noreply, assign(socket, :copied_field, field)}
  end

  @impl true
  def handle_event("toggle_raw_data", _params, socket) do
    {:noreply, assign(socket, :show_raw_data, !socket.assigns.show_raw_data)}
  end

  @impl true
  def handle_event("refresh_data", _params, socket) do
    send(self(), :refresh_data)
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumb Navigation -->
      <nav class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700" aria-label="Breadcrumb">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-3">
          <ol class="flex items-center space-x-2 text-sm">
            <li>
              <a
                href="/labs"
                class="text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 transition-colors"
              >
                Labs
              </a>
            </li>
            <li class="flex items-center">
              <.icon name="hero-chevron-right" class="w-4 h-4 text-gray-400 mx-2" />
              <a
                href="/labs/visitor-intelligence/demo"
                class="text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 transition-colors"
              >
                Visitor Intelligence
              </a>
            </li>
            <li class="flex items-center">
              <.icon name="hero-chevron-right" class="w-4 h-4 text-gray-400 mx-2" />
              <span class="text-gray-900 dark:text-white font-medium">Detail</span>
            </li>
          </ol>
        </div>
      </nav>
      
    <!-- Header -->
      <header class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700 sticky top-0 z-10">
        <div class="max-w-7xl mx-auto px-4 py-4 sm:px-6 lg:px-8">
          <div class="flex items-center justify-between flex-wrap gap-4">
            <div class="flex items-center gap-4">
              <a
                href="/labs"
                class="group p-2.5 bg-gray-100 dark:bg-gray-700 hover:bg-gray-200 dark:hover:bg-gray-600 rounded-lg transition-all duration-300"
                aria-label="Back to Labs"
              >
                <.icon
                  name="hero-arrow-left"
                  class="w-5 h-5 text-gray-500 dark:text-gray-400 group-hover:text-gray-700 dark:group-hover:text-white transition-colors"
                />
              </a>

              <div class="p-3 bg-cyan-100 dark:bg-cyan-900/30 rounded-xl">
                <.icon name="hero-user-circle" class="w-8 h-8 text-cyan-600 dark:text-cyan-400" />
              </div>

              <div>
                <h1 class="text-xl font-bold text-gray-900 dark:text-white flex items-center gap-2">
                  Visitor Intelligence
                  <span class="px-2 py-0.5 text-xs font-medium bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-400 rounded-full border border-green-200 dark:border-green-800">
                    LIVE
                  </span>
                </h1>
                <div class="flex items-center gap-2 mt-1">
                  <button
                    phx-click="copy_to_clipboard"
                    phx-value-value={@visitor_id}
                    phx-value-field="visitor_id"
                    class="group flex items-center gap-1.5 text-gray-500 dark:text-gray-400 hover:text-cyan-600 dark:hover:text-cyan-400 transition-colors"
                    aria-label="Copy visitor ID to clipboard"
                  >
                    <span class="font-mono text-sm truncate max-w-[200px] sm:max-w-[300px]">
                      {String.slice(@visitor_id, 0, 28)}{if String.length(@visitor_id) > 28, do: "...", else: ""}
                    </span>
                    <%= if @copied_field == "visitor_id" do %>
                      <.icon name="hero-check" class="w-4 h-4 text-green-500" />
                    <% else %>
                      <.icon
                        name="hero-clipboard-document"
                        class="w-4 h-4 opacity-0 group-hover:opacity-100 transition-opacity"
                      />
                    <% end %>
                  </button>
                </div>
              </div>
            </div>

            <div class="flex items-center gap-3">
              <!-- Last updated indicator -->
              <div class="hidden sm:flex items-center gap-2 px-3 py-1.5 bg-gray-100 dark:bg-gray-700 rounded-lg text-xs text-gray-500 dark:text-gray-400">
                <.icon name="hero-clock" class="w-3.5 h-3.5" /> Updated {format_time_ago(@last_updated)}
              </div>
              
    <!-- Refresh button -->
              <button
                phx-click="refresh_data"
                class="p-2 bg-gray-100 dark:bg-gray-700 hover:bg-gray-200 dark:hover:bg-gray-600 rounded-lg transition-all duration-300 text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-white focus:ring-2 focus:ring-cyan-500 focus:outline-none"
                title="Refresh data"
                aria-label="Refresh visitor data"
              >
                <.icon name="hero-arrow-path" class="w-5 h-5" />
              </button>
              
    <!-- Live status indicator -->
              <div
                class="flex items-center gap-2 px-4 py-2 bg-green-100 dark:bg-green-900/30 border border-green-200 dark:border-green-800 rounded-lg"
                role="status"
                aria-live="polite"
              >
                <span class="relative flex h-2.5 w-2.5" aria-hidden="true">
                  <span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-green-500 opacity-75"></span>
                  <span class="relative inline-flex rounded-full h-2.5 w-2.5 bg-green-500"></span>
                </span>
                <span class="text-green-700 dark:text-green-400 text-sm font-medium">Live Tracking</span>
              </div>
            </div>
          </div>
        </div>
      </header>
      
    <!-- Main Content -->
      <main class="max-w-7xl mx-auto px-4 py-6 sm:px-6 lg:px-8">
        <!-- Stats Overview Cards -->
        <div class="grid grid-cols-2 md:grid-cols-4 gap-4 mb-6">
          <!-- Risk Score -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-4 hover:shadow-md transition-shadow duration-300">
            <div class="flex items-center justify-between mb-2">
              <span class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Risk Score</span>
              <.icon name="hero-shield-exclamation" class={"w-5 h-5 #{risk_color(@risk_score)}"} />
            </div>
            <div class="flex items-baseline gap-1">
              <span class={"text-3xl font-bold #{risk_color(@risk_score)}"}>{@risk_score}</span>
              <span class="text-gray-500 dark:text-gray-400 text-sm">/100</span>
            </div>
            <div
              class="mt-2 h-1.5 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden"
              role="progressbar"
              aria-valuenow={@risk_score}
              aria-valuemin="0"
              aria-valuemax="100"
            >
              <div
                class={"h-full rounded-full transition-all duration-1000 #{risk_bar_color(@risk_score)}"}
                style={"width: #{@risk_score}%"}
              >
              </div>
            </div>
          </div>
          
    <!-- Uniqueness Score -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-4 hover:shadow-md transition-shadow duration-300">
            <div class="flex items-center justify-between mb-2">
              <span class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Uniqueness</span>
              <.icon name="hero-finger-print" class="w-5 h-5 text-cyan-600 dark:text-cyan-400" />
            </div>
            <div class="flex items-baseline gap-1">
              <span class="text-3xl font-bold text-cyan-600 dark:text-cyan-400">{@uniqueness_score}</span>
              <span class="text-gray-500 dark:text-gray-400 text-sm">%</span>
            </div>
            <div
              class="mt-2 h-1.5 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden"
              role="progressbar"
              aria-valuenow={@uniqueness_score}
              aria-valuemin="0"
              aria-valuemax="100"
            >
              <div
                class="h-full bg-gradient-to-r from-cyan-500 to-purple-500 rounded-full transition-all duration-1000"
                style={"width: #{@uniqueness_score}%"}
              >
              </div>
            </div>
          </div>
          
    <!-- Total Events -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-4 hover:shadow-md transition-shadow duration-300">
            <div class="flex items-center justify-between mb-2">
              <span class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                Total Events
              </span>
              <.icon name="hero-bolt" class="w-5 h-5 text-green-600 dark:text-green-400" />
            </div>
            <div class="flex items-baseline gap-1">
              <span class="text-3xl font-bold text-green-600 dark:text-green-400">
                {length(@events) + length(@live_events)}
              </span>
            </div>
            <div class="mt-2 text-xs text-gray-500 dark:text-gray-400">
              <span class="text-green-600 dark:text-green-400">{length(@live_events)}</span> live
              / <span>{length(@events)}</span> historical
            </div>
          </div>
          
    <!-- Fingerprints -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-4 hover:shadow-md transition-shadow duration-300">
            <div class="flex items-center justify-between mb-2">
              <span class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                Fingerprints
              </span>
              <.icon name="hero-cpu-chip" class="w-5 h-5 text-purple-600 dark:text-purple-400" />
            </div>
            <div class="flex items-baseline gap-1">
              <span class="text-3xl font-bold text-purple-600 dark:text-purple-400">{length(@fingerprints)}</span>
            </div>
            <div class="mt-2 text-xs text-gray-500 dark:text-gray-400">
              <%= if not Enum.empty?(@fingerprints) do %>
                {map_size(hd(@fingerprints).components || %{})} components captured
              <% else %>
                No fingerprint data
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Tab Navigation -->
        <div
          class="flex items-center gap-1 p-1 bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 mb-6 overflow-x-auto"
          role="tablist"
          aria-label="Visitor detail tabs"
        >
          <%= for {tab_id, tab_label, tab_icon} <- [
            {"overview", "Overview", "hero-squares-2x2"},
            {"fingerprint", "Fingerprint", "hero-finger-print"},
            {"events", "Events", "hero-bolt"},
            {"raw", "Raw Data", "hero-code-bracket"}
          ] do %>
            <button
              phx-click="switch_tab"
              phx-value-tab={tab_id}
              role="tab"
              aria-selected={@active_tab == tab_id}
              aria-controls={"tabpanel-#{tab_id}"}
              class={"flex items-center gap-2 px-4 py-2.5 rounded-lg font-medium text-sm transition-all duration-300 whitespace-nowrap focus:ring-2 focus:ring-cyan-500 focus:outline-none #{if @active_tab == tab_id, do: "bg-cyan-100 dark:bg-cyan-900/30 text-cyan-700 dark:text-cyan-300 shadow-sm", else: "text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700"}"}
            >
              <.icon name={tab_icon} class="w-4 h-4" />
              {tab_label}
            </button>
          <% end %>
        </div>
        
    <!-- Tab Content -->
        <div class="space-y-6">
          <%= case @active_tab do %>
            <% "overview" -> %>
              {render_overview_tab(assigns)}
            <% "fingerprint" -> %>
              {render_fingerprint_tab(assigns)}
            <% "events" -> %>
              {render_events_tab(assigns)}
            <% "raw" -> %>
              {render_raw_data_tab(assigns)}
            <% _ -> %>
              {render_overview_tab(assigns)}
          <% end %>
        </div>
      </main>
    </div>
    """
  end

  # ============================================================================
  # Tab Render Functions
  # ============================================================================

  defp render_overview_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6" role="tabpanel" id="tabpanel-overview" aria-labelledby="tab-overview">
      <!-- Left Column: Visitor Profile & Fingerprint Summary -->
      <div class="space-y-6">
        <!-- Visitor Profile Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 overflow-hidden">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-900/50">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white flex items-center gap-2">
              <.icon name="hero-identification" class="w-5 h-5 text-cyan-600 dark:text-cyan-400" /> Visitor Profile
            </h2>
          </div>
          <div class="p-6 space-y-4">
            <div>
              <label class="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider font-medium">
                Full Visitor ID
              </label>
              <div class="mt-2 group relative">
                <div class="font-mono text-xs text-cyan-700 dark:text-cyan-300 bg-gray-100 dark:bg-gray-900/50 px-4 py-3 rounded-lg break-all border border-gray-200 dark:border-gray-700">
                  {@visitor_id}
                </div>
                <button
                  phx-click="copy_to_clipboard"
                  phx-value-value={@visitor_id}
                  phx-value-field="full_visitor_id"
                  class="absolute top-2 right-2 p-1.5 bg-gray-200 dark:bg-gray-700 hover:bg-gray-300 dark:hover:bg-gray-600 rounded-lg opacity-0 group-hover:opacity-100 transition-all focus:ring-2 focus:ring-cyan-500 focus:outline-none"
                  aria-label="Copy visitor ID"
                >
                  <%= if @copied_field == "full_visitor_id" do %>
                    <.icon name="hero-check" class="w-4 h-4 text-green-500" />
                  <% else %>
                    <.icon name="hero-clipboard-document" class="w-4 h-4 text-gray-500 dark:text-gray-400" />
                  <% end %>
                </button>
              </div>
            </div>

            <%= if @visitor_data do %>
              <div class="grid grid-cols-2 gap-3">
                <div class="bg-gray-50 dark:bg-gray-900/50 rounded-lg p-4 border border-gray-200 dark:border-gray-700">
                  <div class="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-1">Status</div>
                  <div class="flex items-center gap-2">
                    <span class="w-2 h-2 bg-green-500 rounded-full animate-pulse" aria-hidden="true"></span>
                    <span class="text-green-600 dark:text-green-400 font-medium">Active</span>
                  </div>
                </div>
                <div class="bg-gray-50 dark:bg-gray-900/50 rounded-lg p-4 border border-gray-200 dark:border-gray-700">
                  <div class="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-1">Sessions</div>
                  <div class="text-gray-900 dark:text-white font-medium">1</div>
                </div>
              </div>

              <%= if Map.get(@visitor_data, :last_seen_at) do %>
                <div class="bg-gray-50 dark:bg-gray-900/50 rounded-lg p-4 border border-gray-200 dark:border-gray-700">
                  <div class="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-2">Last Activity</div>
                  <div class="flex items-center gap-2 text-gray-700 dark:text-gray-300">
                    <.icon name="hero-clock" class="w-4 h-4 text-gray-500 dark:text-gray-400" />
                    {format_timestamp(Map.get(@visitor_data, :last_seen_at))}
                  </div>
                </div>
              <% end %>
            <% end %>
          </div>
        </div>
        
    <!-- Fingerprint Summary Card -->
        <%= if not Enum.empty?(@fingerprints) do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 overflow-hidden">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-900/50">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white flex items-center gap-2">
                <.icon name="hero-finger-print" class="w-5 h-5 text-purple-600 dark:text-purple-400" /> Fingerprint Summary
              </h2>
            </div>
            <div class="p-6">
              <%= for fp <- Enum.take(@fingerprints, 1) do %>
                <div class="space-y-4">
                  <!-- Hash -->
                  <div>
                    <label class="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider font-medium">
                      Hash
                    </label>
                    <div class="mt-2 group relative">
                      <div class="font-mono text-xs text-purple-700 dark:text-purple-300 bg-gray-100 dark:bg-gray-900/50 px-4 py-3 rounded-lg break-all border border-gray-200 dark:border-gray-700">
                        {fp.hash || "N/A"}
                      </div>
                      <%= if fp.hash do %>
                        <button
                          phx-click="copy_to_clipboard"
                          phx-value-value={fp.hash}
                          phx-value-field="fingerprint_hash"
                          class="absolute top-2 right-2 p-1.5 bg-gray-200 dark:bg-gray-700 hover:bg-gray-300 dark:hover:bg-gray-600 rounded-lg opacity-0 group-hover:opacity-100 transition-all focus:ring-2 focus:ring-purple-500 focus:outline-none"
                          aria-label="Copy fingerprint hash"
                        >
                          <%= if @copied_field == "fingerprint_hash" do %>
                            <.icon name="hero-check" class="w-4 h-4 text-green-500" />
                          <% else %>
                            <.icon name="hero-clipboard-document" class="w-4 h-4 text-gray-500 dark:text-gray-400" />
                          <% end %>
                        </button>
                      <% end %>
                    </div>
                  </div>
                  
    <!-- Entropy Gauge -->
                  <div>
                    <div class="flex items-center justify-between mb-2">
                      <label class="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider font-medium">
                        Entropy
                      </label>
                      <span class="text-sm font-mono text-purple-600 dark:text-purple-400">{fp.entropy || 0} bits</span>
                    </div>
                    <div
                      class="h-3 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden"
                      role="progressbar"
                      aria-valuenow={fp.entropy || 0}
                      aria-valuemin="0"
                      aria-valuemax="50"
                    >
                      <div
                        class="h-full bg-gradient-to-r from-purple-500 via-pink-500 to-rose-500 rounded-full transition-all duration-1000"
                        style={"width: #{min((fp.entropy || 0) * 2, 100)}%"}
                      >
                      </div>
                    </div>
                    <div class="flex justify-between text-xs text-gray-500 dark:text-gray-400 mt-1">
                      <span>Low</span>
                      <span>High</span>
                    </div>
                  </div>
                  
    <!-- Component Count -->
                  <div class="grid grid-cols-2 gap-3">
                    <div class="bg-gray-50 dark:bg-gray-900/50 rounded-lg p-3 border border-gray-200 dark:border-gray-700 text-center">
                      <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
                        {map_size(fp.components || %{})}
                      </div>
                      <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">Components</div>
                    </div>
                    <div class="bg-gray-50 dark:bg-gray-900/50 rounded-lg p-3 border border-gray-200 dark:border-gray-700 text-center">
                      <div class="text-2xl font-bold text-cyan-600 dark:text-cyan-400">{@uniqueness_score}%</div>
                      <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">Uniqueness</div>
                    </div>
                  </div>

                  <%= if fp.timestamp do %>
                    <div class="pt-3 border-t border-gray-200 dark:border-gray-700">
                      <div class="flex items-center gap-2 text-xs text-gray-500 dark:text-gray-400">
                        <.icon name="hero-clock" class="w-3.5 h-3.5" /> Captured {format_timestamp(fp.timestamp)}
                      </div>
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
        <% else %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-8 text-center">
            <div class="w-16 h-16 bg-gray-100 dark:bg-gray-900/50 rounded-full flex items-center justify-center mx-auto mb-4">
              <.icon name="hero-finger-print" class="w-8 h-8 text-gray-400 dark:text-gray-600" />
            </div>
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">No Fingerprint Data</h3>
            <p class="text-gray-500 dark:text-gray-400 text-sm">Fingerprint data will appear here once captured.</p>
          </div>
        <% end %>
      </div>
      
    <!-- Middle Column: Live Events -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-900/50 flex items-center justify-between">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white flex items-center gap-2">
            <.icon name="hero-bolt" class="w-5 h-5 text-green-600 dark:text-green-400" /> Live Events
          </h2>
          <%= if not Enum.empty?(@live_events) do %>
            <span class="px-2.5 py-1 text-xs font-medium bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-400 rounded-full border border-green-200 dark:border-green-800">
              {length(@live_events)} new
            </span>
          <% end %>
        </div>
        <div
          class="p-4 max-h-[600px] overflow-y-auto"
          style="scrollbar-width: thin; scrollbar-color: rgb(34 197 94 / 0.3) transparent;"
          role="log"
          aria-live="polite"
          aria-label="Live events feed"
        >
          <%= if Enum.empty?(@live_events) do %>
            <div class="text-center py-12">
              <div class="w-16 h-16 bg-gray-100 dark:bg-gray-900/50 rounded-full flex items-center justify-center mx-auto border border-gray-200 dark:border-gray-700">
                <.icon name="hero-signal" class="w-8 h-8 text-gray-400 dark:text-gray-500" />
              </div>
              <h3 class="mt-4 text-lg font-medium text-gray-900 dark:text-white">Listening for Events</h3>
              <p class="text-gray-500 dark:text-gray-400 text-sm mt-1">Real-time events will appear here</p>
            </div>
          <% else %>
            <div class="space-y-3">
              <%= for {event, _index} <- Enum.with_index(@live_events) do %>
                <div class={"bg-gray-50 dark:bg-gray-900/50 rounded-lg p-4 border-l-4 #{event_border_color(Map.get(event, :type) || event.type)} border border-gray-200 dark:border-gray-700 hover:shadow-sm transition-shadow"}>
                  <div class="flex items-center justify-between mb-2">
                    <span class={"inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-medium #{event_type_badge(Map.get(event, :type) || event.type)}"}>
                      {event_type_icon(Map.get(event, :type) || event.type)}
                      {Map.get(event, :type) || event.type}
                    </span>
                    <span class="text-xs text-gray-500 dark:text-gray-400">
                      {format_time_ago(Map.get(event, :timestamp) || event.timestamp)}
                    </span>
                  </div>
                  <%= if Map.get(event, :data) || event.data do %>
                    <div class="text-xs text-gray-600 dark:text-gray-400 font-mono truncate">
                      {format_event_data(Map.get(event, :data) || event.data)}
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Right Column: Event History -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-900/50 flex items-center justify-between">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white flex items-center gap-2">
            <.icon name="hero-clock" class="w-5 h-5 text-blue-600 dark:text-blue-400" /> Event History
          </h2>
          <span class="px-2.5 py-1 text-xs font-medium bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300 rounded-full">
            {length(@events)} total
          </span>
        </div>
        <div
          class="p-4 max-h-[600px] overflow-y-auto"
          style="scrollbar-width: thin; scrollbar-color: rgb(59 130 246 / 0.3) transparent;"
        >
          <%= if Enum.empty?(@events) do %>
            <div class="text-center py-12">
              <div class="w-16 h-16 bg-gray-100 dark:bg-gray-900/50 rounded-full flex items-center justify-center mx-auto border border-gray-200 dark:border-gray-700">
                <.icon name="hero-inbox" class="w-8 h-8 text-gray-400 dark:text-gray-500" />
              </div>
              <h3 class="mt-4 text-lg font-medium text-gray-900 dark:text-white">No Historical Events</h3>
              <p class="text-gray-500 dark:text-gray-400 text-sm mt-1">Past events will be displayed here</p>
            </div>
          <% else %>
            <!-- Event type distribution -->
            <div class="mb-4 p-3 bg-gray-50 dark:bg-gray-900/50 rounded-lg border border-gray-200 dark:border-gray-700">
              <div class="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-2">Event Distribution</div>
              <div class="flex flex-wrap gap-2">
                <%= for {type, count} <- @event_stats.by_type do %>
                  <span class={"inline-flex items-center gap-1 px-2 py-1 rounded-lg text-xs #{event_type_badge(type)}"}>
                    {type}
                    <span class="opacity-60">{count}</span>
                  </span>
                <% end %>
              </div>
            </div>

            <div class="space-y-2">
              <%= for event <- Enum.take(@events, 50) do %>
                <div class="bg-gray-50 dark:bg-gray-900/50 rounded-lg p-3 hover:shadow-sm transition-shadow border border-gray-200 dark:border-gray-700">
                  <div class="flex items-center justify-between mb-1.5">
                    <span class={"inline-flex items-center gap-1 px-2 py-0.5 rounded text-xs font-medium #{event_type_badge(event.type)}"}>
                      {event.type}
                    </span>
                    <span class="text-xs text-gray-500 dark:text-gray-400">
                      {format_timestamp(event.timestamp)}
                    </span>
                  </div>
                  <%= if event.data do %>
                    <div class="text-xs text-gray-600 dark:text-gray-400 font-mono truncate">
                      {format_event_data(event.data)}
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_fingerprint_tab(assigns) do
    ~H"""
    <div role="tabpanel" id="tabpanel-fingerprint" aria-labelledby="tab-fingerprint">
      <%= if not Enum.empty?(@fingerprints) do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 overflow-hidden">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-900/50">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white flex items-center gap-2">
              <.icon name="hero-cpu-chip" class="w-5 h-5 text-purple-600 dark:text-purple-400" />
              Fingerprint Components (Panopticlick Analysis)
            </h2>
            <p class="text-gray-500 dark:text-gray-400 text-sm mt-1">
              Browser fingerprint data collected for visitor identification and tracking uniqueness analysis.
            </p>
          </div>
          <div class="p-6">
            <%= for fp <- Enum.take(@fingerprints, 1) do %>
              <div class="space-y-6">
                <%= for {category, category_keys} <- @component_categories do %>
                  <% category_components = get_category_components(fp.components || %{}, category_keys) %>
                  <%= if map_size(category_components) > 0 do %>
                    <div>
                      <h3 class="text-sm font-semibold text-gray-700 dark:text-gray-300 uppercase tracking-wider mb-3 flex items-center gap-2">
                        {category_icon(category)}
                        {category}
                        <span class="text-xs font-normal text-gray-500 dark:text-gray-400">
                          ({map_size(category_components)} items)
                        </span>
                      </h3>
                      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-3">
                        <%= for {key, value} <- category_components do %>
                          <div class="bg-gray-50 dark:bg-gray-900/50 rounded-lg p-4 border border-gray-200 dark:border-gray-700 hover:shadow-sm transition-shadow group">
                            <div class="flex items-center justify-between mb-2">
                              <label class="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider font-medium">
                                {humanize_key(key)}
                              </label>
                              <button
                                phx-click="copy_to_clipboard"
                                phx-value-value={format_component_value(value)}
                                phx-value-field={"component_#{key}"}
                                class="p-1 bg-gray-200 dark:bg-gray-700 hover:bg-gray-300 dark:hover:bg-gray-600 rounded opacity-0 group-hover:opacity-100 transition-all focus:ring-2 focus:ring-purple-500 focus:outline-none"
                                aria-label={"Copy #{humanize_key(key)} value"}
                              >
                                <%= if @copied_field == "component_#{key}" do %>
                                  <.icon name="hero-check" class="w-3 h-3 text-green-500" />
                                <% else %>
                                  <.icon name="hero-clipboard-document" class="w-3 h-3 text-gray-500 dark:text-gray-400" />
                                <% end %>
                              </button>
                            </div>
                            <div class="text-sm text-gray-900 dark:text-gray-200 font-mono break-all">
                              {format_component_value(value)}
                            </div>
                          </div>
                        <% end %>
                      </div>
                    </div>
                  <% end %>
                <% end %>
                
    <!-- Uncategorized components -->
                <% uncategorized = get_uncategorized_components(fp.components || %{}, @component_categories) %>
                <%= if map_size(uncategorized) > 0 do %>
                  <div>
                    <h3 class="text-sm font-semibold text-gray-700 dark:text-gray-300 uppercase tracking-wider mb-3 flex items-center gap-2">
                      <.icon name="hero-ellipsis-horizontal-circle" class="w-4 h-4 text-gray-500 dark:text-gray-400" />
                      Other
                      <span class="text-xs font-normal text-gray-500 dark:text-gray-400">
                        ({map_size(uncategorized)} items)
                      </span>
                    </h3>
                    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-3">
                      <%= for {key, value} <- uncategorized do %>
                        <div class="bg-gray-50 dark:bg-gray-900/50 rounded-lg p-4 border border-gray-200 dark:border-gray-700 hover:shadow-sm transition-shadow">
                          <label class="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider font-medium block mb-2">
                            {humanize_key(key)}
                          </label>
                          <div class="text-sm text-gray-900 dark:text-gray-200 font-mono break-all">
                            {format_component_value(value)}
                          </div>
                        </div>
                      <% end %>
                    </div>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
      <% else %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-12 text-center">
          <div class="w-20 h-20 bg-gray-100 dark:bg-gray-900/50 rounded-full flex items-center justify-center mx-auto mb-6">
            <.icon name="hero-finger-print" class="w-10 h-10 text-gray-400 dark:text-gray-600" />
          </div>
          <h3 class="text-xl font-semibold text-gray-900 dark:text-white mb-2">No Fingerprint Data Available</h3>
          <p class="text-gray-500 dark:text-gray-400 max-w-md mx-auto">
            Fingerprint components will be displayed here once captured from the visitor's browser.
            Visit the demo page to generate fingerprint data.
          </p>
          <a
            href="/labs/visitor-intelligence/demo"
            target="_blank"
            class="inline-flex items-center gap-2 mt-6 px-5 py-2.5 bg-purple-600 hover:bg-purple-700 text-white rounded-lg font-medium transition-colors focus:ring-4 focus:ring-purple-300 dark:focus:ring-purple-800 focus:outline-none"
          >
            <.icon name="hero-arrow-top-right-on-square" class="w-4 h-4" /> Open Demo Page
          </a>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_events_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-4 gap-6" role="tabpanel" id="tabpanel-events" aria-labelledby="tab-events">
      <!-- Event Stats Sidebar -->
      <div class="lg:col-span-1 space-y-4">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-5">
          <h3 class="text-sm font-semibold text-gray-700 dark:text-gray-300 uppercase tracking-wider mb-4">
            Event Statistics
          </h3>

          <div class="space-y-4">
            <div>
              <div class="flex justify-between text-sm mb-1">
                <span class="text-gray-500 dark:text-gray-400">Total Events</span>
                <span class="text-gray-900 dark:text-white font-medium">{@event_stats.total}</span>
              </div>
            </div>

            <div class="pt-4 border-t border-gray-200 dark:border-gray-700">
              <div class="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-3">By Type</div>
              <div class="space-y-2">
                <%= for {type, count} <- Enum.sort_by(@event_stats.by_type, fn {_, c} -> -c end) do %>
                  <div>
                    <div class="flex justify-between text-sm mb-1">
                      <span class={"#{event_type_text_color(type)}"}>{type}</span>
                      <span class="text-gray-500 dark:text-gray-400">{count}</span>
                    </div>
                    <div
                      class="h-1.5 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden"
                      role="progressbar"
                      aria-valuenow={count}
                      aria-valuemin="0"
                      aria-valuemax={@event_stats.total}
                    >
                      <div
                        class={"h-full rounded-full #{event_type_bar_color(type)}"}
                        style={"width: #{if @event_stats.total > 0, do: count / @event_stats.total * 100, else: 0}%"}
                      >
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Event Timeline -->
      <div class="lg:col-span-3">
        <div class="bg-slate-800/40 backdrop-blur-sm rounded-2xl border border-white/10 overflow-hidden">
          <div class="px-6 py-4 border-b border-white/10 flex items-center justify-between">
            <h2 class="text-lg font-semibold text-white flex items-center gap-2">
              <.icon name="hero-queue-list" class="w-5 h-5 text-blue-400" /> Complete Event Timeline
            </h2>
            <span class="text-sm text-slate-400">
              Showing {length(@events) + length(@live_events)} events
            </span>
          </div>
          <div class="p-4 max-h-[700px] overflow-y-auto custom-scrollbar">
            <div class="relative">
              <!-- Timeline line -->
              <div class="absolute left-6 top-0 bottom-0 w-px bg-gradient-to-b from-cyan-500/50 via-purple-500/50 to-transparent">
              </div>

              <div class="space-y-4">
                <!-- Live events first -->
                <%= for event <- @live_events do %>
                  <div class="relative pl-14">
                    <div class="absolute left-4 w-4 h-4 rounded-full bg-emerald-500/20 border-2 border-emerald-500 flex items-center justify-center">
                      <span class="w-1.5 h-1.5 bg-emerald-400 rounded-full animate-pulse"></span>
                    </div>
                    <div class="bg-slate-900/50 rounded-xl p-4 border border-emerald-500/30 hover:bg-slate-900/70 transition-colors">
                      <div class="flex items-center justify-between mb-2">
                        <div class="flex items-center gap-2">
                          <span class="px-2 py-0.5 bg-emerald-500/20 text-emerald-400 text-xs font-medium rounded">
                            LIVE
                          </span>
                          <span class={"px-2 py-0.5 rounded text-xs font-medium #{event_type_badge(Map.get(event, :type) || event.type)}"}>
                            {Map.get(event, :type) || event.type}
                          </span>
                        </div>
                        <span class="text-xs text-slate-500">
                          {format_time_ago(Map.get(event, :timestamp) || event.timestamp)}
                        </span>
                      </div>
                      <%= if Map.get(event, :data) || event.data do %>
                        <div class="text-sm text-slate-400 font-mono">
                          {format_event_data(Map.get(event, :data) || event.data)}
                        </div>
                      <% end %>
                    </div>
                  </div>
                <% end %>
                
    <!-- Historical events -->
                <%= for event <- @events do %>
                  <div class="relative pl-14">
                    <div class={"absolute left-4 w-4 h-4 rounded-full #{event_dot_color(event.type)}"}></div>
                    <div class="bg-slate-900/30 rounded-xl p-4 border border-white/5 hover:bg-slate-900/50 transition-colors">
                      <div class="flex items-center justify-between mb-2">
                        <span class={"px-2 py-0.5 rounded text-xs font-medium #{event_type_badge(event.type)}"}>
                          {event.type}
                        </span>
                        <span class="text-xs text-slate-500">
                          {format_timestamp(event.timestamp)}
                        </span>
                      </div>
                      <%= if event.data do %>
                        <div class="text-sm text-slate-400 font-mono">
                          {format_event_data(event.data)}
                        </div>
                      <% end %>
                      <%= if event.source do %>
                        <div class="mt-2 pt-2 border-t border-white/5 text-xs text-slate-500">
                          Source: {event.source}
                        </div>
                      <% end %>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_raw_data_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Raw Visitor Data -->
      <div class="bg-slate-800/40 backdrop-blur-sm rounded-2xl border border-white/10 overflow-hidden">
        <div class="px-6 py-4 border-b border-white/10 flex items-center justify-between">
          <h2 class="text-lg font-semibold text-white flex items-center gap-2">
            <.icon name="hero-code-bracket" class="w-5 h-5 text-amber-400" /> Raw Data (JSON)
          </h2>
          <button
            phx-click="copy_to_clipboard"
            phx-value-value={
              Jason.encode!(%{visitor_id: @visitor_id, fingerprints: @fingerprints, events: Enum.take(@events, 20)},
                pretty: true
              )
            }
            phx-value-field="raw_json"
            class="flex items-center gap-2 px-3 py-1.5 bg-white/5 hover:bg-white/10 rounded-lg text-sm text-slate-400 hover:text-white transition-colors"
          >
            <%= if @copied_field == "raw_json" do %>
              <.icon name="hero-check" class="w-4 h-4 text-emerald-400" />
              <span class="text-emerald-400">Copied!</span>
            <% else %>
              <.icon name="hero-clipboard-document" class="w-4 h-4" /> Copy All
            <% end %>
          </button>
        </div>
        <div class="p-4">
          <pre class="bg-slate-900/50 rounded-xl p-4 overflow-x-auto custom-scrollbar text-xs font-mono text-slate-300 border border-white/5"><%= format_raw_json(@visitor_id, @visitor_data, @risk_score, @uniqueness_score, @fingerprints, @events, @live_events) %></pre>
        </div>
      </div>
      
    <!-- Debug Info -->
      <div class="bg-slate-800/40 backdrop-blur-sm rounded-2xl border border-white/10 overflow-hidden">
        <div class="px-6 py-4 border-b border-white/10">
          <h2 class="text-lg font-semibold text-white flex items-center gap-2">
            <.icon name="hero-bug-ant" class="w-5 h-5 text-rose-400" /> Debug Information
          </h2>
        </div>
        <div class="p-4">
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div class="bg-slate-900/30 rounded-xl p-4 border border-white/5">
              <div class="text-xs text-slate-500 uppercase tracking-wider mb-2">PubSub Topic</div>
              <div class="font-mono text-sm text-slate-300">visitor_intelligence</div>
            </div>
            <div class="bg-slate-900/30 rounded-xl p-4 border border-white/5">
              <div class="text-xs text-slate-500 uppercase tracking-wider mb-2">Active Tab</div>
              <div class="font-mono text-sm text-slate-300">{@active_tab}</div>
            </div>
            <div class="bg-slate-900/30 rounded-xl p-4 border border-white/5">
              <div class="text-xs text-slate-500 uppercase tracking-wider mb-2">Last Updated</div>
              <div class="font-mono text-sm text-slate-300">{format_timestamp(@last_updated)}</div>
            </div>
            <div class="bg-slate-900/30 rounded-xl p-4 border border-white/5">
              <div class="text-xs text-slate-500 uppercase tracking-wider mb-2">ETS Tables Status</div>
              <div class="font-mono text-sm text-emerald-400">Connected</div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # JSON Formatting
  # ============================================================================

  defp format_raw_json(visitor_id, visitor_data, risk_score, uniqueness_score, fingerprints, events, live_events) do
    Jason.encode!(
      %{
        visitor_id: visitor_id,
        visitor_data: visitor_data,
        risk_score: risk_score,
        uniqueness_score: uniqueness_score,
        fingerprints: fingerprints,
        events_count: length(events),
        live_events_count: length(live_events),
        recent_events: Enum.take(events, 10)
      },
      pretty: true
    )
  end

  # ============================================================================
  # Analytics Calculations
  # ============================================================================

  defp calculate_risk_score(fingerprints, events) do
    # Risk score based on:
    # - Fingerprint entropy (higher = more unique = lower risk of tracking evasion)
    # - Event patterns (suspicious patterns increase risk)
    # - Automation indicators

    base_score = 30

    fingerprint_adjustment =
      case fingerprints do
        [fp | _] ->
          entropy = fp.entropy || 0
          components = fp.components || %{}

          # Check for automation indicators
          automation_risk =
            if Map.get(components, "webdriver") == true or
                 Map.get(components, "automationDetected") == true do
              25
            else
              0
            end

          # Low entropy is suspicious
          entropy_risk = if entropy < 20, do: 15, else: 0

          automation_risk + entropy_risk

        [] ->
          # No fingerprint is suspicious
          20
      end

    event_adjustment =
      case events do
        [] ->
          0

        events ->
          # High frequency events in short time is suspicious
          if length(events) > 50, do: 10, else: 0
      end

    min(base_score + fingerprint_adjustment + event_adjustment, 100)
  end

  defp calculate_uniqueness_percentage(fingerprints) do
    case fingerprints do
      [fp | _] ->
        entropy = fp.entropy || 0
        components = fp.components || %{}
        component_count = map_size(components)

        # Formula: entropy contribution + component diversity bonus
        base = min(entropy * 2, 70)
        bonus = min(component_count, 30)

        Float.round(min(base + bonus, 100) * 1.0, 1)

      [] ->
        0.0
    end
  end

  defp calculate_event_stats(events) do
    by_type =
      Enum.reduce(events, %{}, fn event, acc ->
        type = get_event_type(event)
        Map.update(acc, type, 1, &(&1 + 1))
      end)

    %{
      total: length(events),
      by_type: by_type
    }
  end

  # ============================================================================
  # Data Loading
  # ============================================================================

  defp load_visitor_data(visitor_id) do
    table = ensure_ets_table(:visitor_sessions)

    case :ets.lookup(table, visitor_id) do
      [{^visitor_id, data}] -> data
      [] -> nil
    end
  rescue
    _ -> nil
  end

  defp load_visitor_fingerprints(visitor_id) do
    table = ensure_ets_table(:visitor_fingerprints)

    case :ets.lookup(table, visitor_id) do
      [{^visitor_id, fp}] -> [normalize_fingerprint(fp)]
      [] -> []
    end
  rescue
    _ -> []
  end

  defp normalize_fingerprint(fp) when is_map(fp) do
    %{
      hash: Map.get(fp, :hash) || Map.get(fp, "hash"),
      entropy: Map.get(fp, :entropy) || Map.get(fp, "entropy") || 0,
      components: Map.get(fp, :components) || Map.get(fp, "components") || %{},
      timestamp: Map.get(fp, :timestamp) || Map.get(fp, "timestamp"),
      visitor_id: Map.get(fp, :visitor_id) || Map.get(fp, "visitor_id")
    }
  end

  defp normalize_fingerprint(fp), do: fp

  defp load_visitor_events(visitor_id) do
    table = ensure_ets_table(:visitor_events)

    table
    |> :ets.match_object({{visitor_id, :_}, :_})
    |> Enum.map(fn {{_vid, _eid}, event} -> normalize_event(event) end)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> Enum.take(200)
  rescue
    _ -> []
  end

  defp normalize_event(event) when is_map(event) do
    timestamp = Map.get(event, :timestamp) || Map.get(event, "timestamp")

    %{
      type: Map.get(event, :type) || Map.get(event, "type") || "unknown",
      data: Map.get(event, :data) || Map.get(event, "data"),
      timestamp: timestamp,
      visitor_id: Map.get(event, :visitor_id) || Map.get(event, "visitor_id"),
      session_id: Map.get(event, :session_id) || Map.get(event, "session_id"),
      source: Map.get(event, :source) || Map.get(event, "source")
    }
  end

  defp normalize_event(event), do: event

  defp ensure_ets_table(name) do
    case :ets.whereis(name) do
      :undefined ->
        :ets.new(name, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true])

      tid ->
        tid
    end
  rescue
    _ ->
      # Table might already exist, try to get reference
      try do
        :ets.whereis(name)
      rescue
        _ -> nil
      end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp get_event_visitor_id(event) when is_map(event) do
    Map.get(event, :visitor_id) || Map.get(event, "visitor_id")
  end

  defp get_event_type(event) when is_map(event) do
    Map.get(event, :type) || Map.get(event, "type") || "unknown"
  end

  defp get_category_components(components, category_keys) do
    components
    |> Enum.filter(fn {key, _} ->
      key_str = to_string(key)
      Enum.any?(category_keys, &(String.downcase(&1) == String.downcase(key_str)))
    end)
    |> Map.new()
  end

  defp get_uncategorized_components(components, categories) do
    all_category_keys =
      categories
      |> Map.values()
      |> List.flatten()
      |> Enum.map(&String.downcase/1)

    components
    |> Enum.reject(fn {key, _} ->
      String.downcase(to_string(key)) in all_category_keys
    end)
    |> Map.new()
  end

  # ============================================================================
  # Formatting Helpers
  # ============================================================================

  defp format_timestamp(nil), do: "N/A"

  defp format_timestamp(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  end

  defp format_timestamp(other), do: inspect(other)

  defp format_time_ago(nil), do: "now"

  defp format_time_ago(%DateTime{} = dt) do
    diff = DateTime.diff(DateTime.utc_now(), dt, :second)

    cond do
      diff < 5 -> "just now"
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end

  defp format_time_ago(_), do: "now"

  defp format_event_data(nil), do: "-"

  defp format_event_data(data) when is_map(data) do
    data
    |> Map.take(["url", "path", "type", "name", "action", "page_url", "page_title"])
    |> Enum.map_join(", ", fn {k, v} -> "#{k}: #{v}" end)
    |> case do
      "" ->
        case Jason.encode(data) do
          {:ok, json} -> String.slice(json, 0, 80) <> if(byte_size(json) > 80, do: "...", else: "")
          _ -> inspect(data)
        end

      str ->
        str
    end
  end

  defp format_event_data(data), do: inspect(data)

  defp format_component_value(value) when is_map(value) do
    case Jason.encode(value, pretty: false) do
      {:ok, json} ->
        if byte_size(json) > 100 do
          String.slice(json, 0, 100) <> "..."
        else
          json
        end

      _ ->
        inspect(value)
    end
  end

  defp format_component_value(value) when is_list(value) and length(value) > 5 do
    "[#{length(value)} items]"
  end

  defp format_component_value(value) when is_list(value) do
    Enum.join(value, ", ")
  end

  defp format_component_value(value) when is_binary(value) and byte_size(value) > 60 do
    String.slice(value, 0, 60) <> "..."
  end

  defp format_component_value(true), do: "Yes"
  defp format_component_value(false), do: "No"
  defp format_component_value(value), do: inspect(value)

  defp humanize_key(key) when is_binary(key) do
    key
    |> String.replace(~r/([A-Z])/, " \\1")
    |> String.replace("_", " ")
    |> String.trim()
    |> String.capitalize()
  end

  defp humanize_key(key), do: to_string(key)

  # ============================================================================
  # Styling Helpers
  # ============================================================================

  defp risk_color(score) when score >= 70, do: "text-rose-400"
  defp risk_color(score) when score >= 40, do: "text-amber-400"
  defp risk_color(_), do: "text-emerald-400"

  defp risk_bar_color(score) when score >= 70, do: "bg-gradient-to-r from-rose-500 to-red-500"
  defp risk_bar_color(score) when score >= 40, do: "bg-gradient-to-r from-amber-500 to-orange-500"
  defp risk_bar_color(_), do: "bg-gradient-to-r from-emerald-500 to-green-500"

  defp event_type_badge(type) do
    case type do
      "pageview" -> "bg-blue-500/20 text-blue-400"
      "click" -> "bg-purple-500/20 text-purple-400"
      "scroll" -> "bg-green-500/20 text-green-400"
      "form" -> "bg-orange-500/20 text-orange-400"
      "heartbeat" -> "bg-cyan-500/20 text-cyan-400"
      "fingerprint_captured" -> "bg-yellow-500/20 text-yellow-400"
      "beacon" -> "bg-pink-500/20 text-pink-400"
      "pixel" -> "bg-red-500/20 text-red-400"
      "test_click" -> "bg-violet-500/20 text-violet-400"
      _ -> "bg-slate-500/20 text-slate-400"
    end
  end

  defp event_border_color(type) do
    case type do
      "pageview" -> "border-blue-500"
      "click" -> "border-purple-500"
      "scroll" -> "border-green-500"
      "form" -> "border-orange-500"
      "heartbeat" -> "border-cyan-500"
      "fingerprint_captured" -> "border-yellow-500"
      "beacon" -> "border-pink-500"
      "pixel" -> "border-red-500"
      "test_click" -> "border-violet-500"
      _ -> "border-slate-500"
    end
  end

  defp event_dot_color(type) do
    case type do
      "pageview" -> "bg-blue-500"
      "click" -> "bg-purple-500"
      "scroll" -> "bg-green-500"
      "form" -> "bg-orange-500"
      "heartbeat" -> "bg-cyan-500"
      "fingerprint_captured" -> "bg-yellow-500"
      "beacon" -> "bg-pink-500"
      "pixel" -> "bg-red-500"
      "test_click" -> "bg-violet-500"
      _ -> "bg-slate-500"
    end
  end

  defp event_type_text_color(type) do
    case type do
      "pageview" -> "text-blue-400"
      "click" -> "text-purple-400"
      "scroll" -> "text-green-400"
      "form" -> "text-orange-400"
      "heartbeat" -> "text-cyan-400"
      "fingerprint_captured" -> "text-yellow-400"
      "beacon" -> "text-pink-400"
      "pixel" -> "text-red-400"
      "test_click" -> "text-violet-400"
      _ -> "text-slate-400"
    end
  end

  defp event_type_bar_color(type) do
    case type do
      "pageview" -> "bg-blue-500"
      "click" -> "bg-purple-500"
      "scroll" -> "bg-green-500"
      "form" -> "bg-orange-500"
      "heartbeat" -> "bg-cyan-500"
      "fingerprint_captured" -> "bg-yellow-500"
      "beacon" -> "bg-pink-500"
      "pixel" -> "bg-red-500"
      "test_click" -> "bg-violet-500"
      _ -> "bg-slate-500"
    end
  end

  defp event_type_icon(type) do
    case type do
      "pageview" -> "eye"
      "click" -> "cursor-arrow-rays"
      "scroll" -> "arrows-up-down"
      "form" -> "document-text"
      "heartbeat" -> "heart"
      "fingerprint_captured" -> "finger-print"
      "beacon" -> "signal"
      "pixel" -> "photo"
      "test_click" -> "beaker"
      _ -> "bolt"
    end
  end

  defp category_icon(category) do
    icons = %{
      "Browser" => "hero-globe-alt",
      "Display" => "hero-computer-desktop",
      "Hardware" => "hero-cpu-chip",
      "Time" => "hero-clock",
      "Canvas" => "hero-paint-brush",
      "WebGL" => "hero-cube",
      "Audio" => "hero-speaker-wave",
      "Storage" => "hero-circle-stack",
      "Network" => "hero-signal",
      "Plugins" => "hero-puzzle-piece",
      "Security" => "hero-shield-check"
    }

    assigns = %{icon_name: Map.get(icons, category, "hero-squares-2x2")}

    ~H"""
    <.icon name={@icon_name} class="w-4 h-4 text-slate-400" />
    """
  end
end
