defmodule PrismaticWeb.Labs.VisitorIntelligenceDemoLive do
  @moduledoc """
  Demo page for Visitor Intelligence tracking.

  This page demonstrates:
  - Browser fingerprinting (Panopticlick-style)
  - Evercookie-style persistent tracking
  - Real-time event collection
  - One-pixel tracking

  Opens in a new window from the Labs tile to allow
  simultaneous viewing of real-time connections.
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    # Generate session-side visitor ID for initial display
    visitor_id =
      "v_#{:microsecond |> System.system_time() |> Integer.to_string(36)}_#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"

    # Subscribe to people intelligence updates if connected
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "people_intelligence:updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:#{visitor_id}")
    end

    {:ok,
     socket
     |> assign(:page_title, "Visitor Intelligence Demo")
     |> assign(:tracker_loaded, false)
     |> assign(:fingerprint, nil)
     |> assign(:visitor_id, visitor_id)
     |> assign(:session_id, "s_#{:microsecond |> System.system_time() |> Integer.to_string(36)}")
     |> assign(:events_sent, 0)
     |> assign(:api_base, "")
     # New assigns for enhanced features
     |> assign(:company_intelligence, %{})
     |> assign(:role_inference, %{})
     |> assign(:candidate_shortlist, [])
     |> assign(:people_data, %{})
     |> assign(:active_panel, :overview)}
  end

  @impl true
  # Handle both camelCase (JavaScript) and snake_case (Elixir) visitor ID keys
  def handle_event("tracker_ready", %{"visitorId" => visitor_id, "fingerprint" => fingerprint}, socket) do
    handle_tracker_ready_with_fingerprint(visitor_id, fingerprint, socket)
  end

  def handle_event("tracker_ready", %{"visitor_id" => visitor_id, "fingerprint" => fingerprint}, socket) do
    handle_tracker_ready_with_fingerprint(visitor_id, fingerprint, socket)
  end

  def handle_event("tracker_ready", %{"visitorId" => visitor_id}, socket) do
    handle_tracker_ready_without_fingerprint(visitor_id, socket)
  end

  def handle_event("tracker_ready", %{"visitor_id" => visitor_id}, socket) do
    handle_tracker_ready_without_fingerprint(visitor_id, socket)
  end

  # Handle case when only fingerprint is provided (error case)
  def handle_event("tracker_ready", %{"fingerprint" => _fingerprint}, socket) do
    {:noreply, assign(socket, :tracker_loaded, true)}
  end

  def handle_event("event_sent", _params, socket) do
    {:noreply, assign(socket, :events_sent, socket.assigns.events_sent + 1)}
  end

  def handle_event("send_test_event", _params, socket) do
    # Send test event via API
    visitor_id = socket.assigns.visitor_id
    session_id = socket.assigns.session_id

    Task.start(fn ->
      HTTPoison.post(
        "http://localhost:4000/api/v1/visitor-intelligence/beacon",
        Jason.encode!(%{
          visitor_id: visitor_id,
          session_id: session_id,
          event_type: "test_click",
          page_url: "/labs/visitor-intelligence/demo",
          timestamp: DateTime.to_iso8601(DateTime.utc_now())
        }),
        [{"Content-Type", "application/json"}]
      )
    end)

    {:noreply, assign(socket, :events_sent, socket.assigns.events_sent + 1)}
  end

  # New event handlers for enhanced panels
  def handle_event("switch_panel", %{"panel" => panel}, socket) do
    panel_atom = String.to_existing_atom(panel)

    # Load data for the selected panel
    socket =
      case panel_atom do
        :company -> load_company_intelligence(socket)
        :roles -> load_role_inference(socket)
        :candidates -> load_candidate_shortlist(socket)
        _ -> socket
      end

    {:noreply, assign(socket, :active_panel, panel_atom)}
  end

  def handle_event("refresh_company_data", _params, socket) do
    {:noreply, load_company_intelligence(socket)}
  end

  def handle_event("infer_role", _params, socket) do
    {:noreply, perform_role_inference(socket)}
  end

  def handle_event("generate_shortlist", %{"role" => role}, socket) do
    {:noreply, generate_candidate_shortlist(socket, role)}
  end

  def handle_event("score_candidate", %{"candidate_id" => id}, socket) do
    {:noreply, score_candidate(socket, id)}
  end

  # PubSub handlers for real-time updates
  @impl true
  def handle_info({:people_intelligence, :company_update, data}, socket) do
    {:noreply, assign(socket, :company_intelligence, data)}
  end

  def handle_info({:people_intelligence, :role_update, data}, socket) do
    {:noreply, assign(socket, :role_inference, data)}
  end

  def handle_info({:people_intelligence, :candidate_update, data}, socket) do
    candidates =
      [data | socket.assigns.candidate_shortlist]
      |> Enum.uniq_by(& &1.id)
      |> Enum.take(20)

    {:noreply, assign(socket, :candidate_shortlist, candidates)}
  end

  # Helper functions for tracker_ready event handling
  defp handle_tracker_ready_with_fingerprint(visitor_id, fingerprint, socket) do
    {:noreply,
     socket
     |> assign(:tracker_loaded, true)
     |> assign(:visitor_id, visitor_id)
     |> assign(:fingerprint, fingerprint)}
  end

  defp handle_tracker_ready_without_fingerprint(visitor_id, socket) do
    {:noreply,
     socket
     |> assign(:tracker_loaded, true)
     |> assign(:visitor_id, visitor_id)}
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
              <span class="text-gray-900 dark:text-white font-medium">Visitor Intelligence Demo</span>
            </li>
          </ol>
        </div>
      </nav>
      
    <!-- Header -->
      <header class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 py-6 sm:px-6 lg:px-8">
          <div class="flex items-center justify-between flex-wrap gap-4">
            <div class="flex items-center gap-4">
              <div class="p-3 bg-cyan-100 dark:bg-cyan-900/30 rounded-xl">
                <.icon name="hero-user-group" class="w-8 h-8 text-cyan-600 dark:text-cyan-400" />
              </div>
              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Visitor Intelligence Demo</h1>
                <p class="text-gray-500 dark:text-gray-400 text-sm">Real-time tracking demonstration</p>
              </div>
            </div>
            <div class="flex items-center gap-4">
              <%= if @tracker_loaded do %>
                <span
                  class="flex items-center gap-2 px-4 py-2 bg-green-100 dark:bg-green-900/30 rounded-lg text-green-700 dark:text-green-400 border border-green-200 dark:border-green-800"
                  role="status"
                  aria-live="polite"
                >
                  <span class="w-2 h-2 bg-green-500 rounded-full animate-pulse" aria-hidden="true"></span> Tracker Active
                </span>
              <% else %>
                <span
                  class="flex items-center gap-2 px-4 py-2 bg-yellow-100 dark:bg-yellow-900/30 rounded-lg text-yellow-700 dark:text-yellow-400 border border-yellow-200 dark:border-yellow-800"
                  role="status"
                  aria-live="polite"
                >
                  <span class="w-2 h-2 bg-yellow-500 rounded-full animate-pulse" aria-hidden="true"></span>
                  Loading Tracker...
                </span>
              <% end %>
            </div>
          </div>
        </div>
      </header>
      
    <!-- Main Content -->
      <main class="max-w-7xl mx-auto px-4 py-8 sm:px-6 lg:px-8">
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- Left Column: Status -->
          <div class="space-y-6">
            <!-- Visitor ID Card -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4 flex items-center gap-2">
                <.icon name="hero-identification" class="w-5 h-5 text-cyan-600 dark:text-cyan-400" /> Visitor Identity
              </h2>
              <div class="space-y-4">
                <div>
                  <label class="text-sm font-medium text-gray-700 dark:text-gray-300" for="visitor-id">Visitor ID</label>
                  <div
                    id="visitor-id"
                    class="mt-1 font-mono text-sm text-cyan-700 dark:text-cyan-300 bg-gray-100 dark:bg-gray-900/50 px-4 py-3 rounded-lg break-all border border-gray-200 dark:border-gray-700"
                  >
                    {@visitor_id || "Generating..."}
                  </div>
                </div>
                <div class="grid grid-cols-2 gap-4">
                  <div class="bg-gray-50 dark:bg-gray-900/50 rounded-lg p-4 text-center border border-gray-200 dark:border-gray-700">
                    <div class="text-3xl font-bold text-cyan-600 dark:text-cyan-400">{@events_sent}</div>
                    <div class="text-sm text-gray-500 dark:text-gray-400 mt-1">Events Sent</div>
                  </div>
                  <div class="bg-gray-50 dark:bg-gray-900/50 rounded-lg p-4 text-center border border-gray-200 dark:border-gray-700">
                    <div class="text-3xl font-bold text-green-600 dark:text-green-400">
                      {if @tracker_loaded, do: "Active", else: "..."}
                    </div>
                    <div class="text-sm text-gray-500 dark:text-gray-400 mt-1">Session Status</div>
                  </div>
                </div>
              </div>
            </div>
            
    <!-- Fingerprint Card -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4 flex items-center gap-2">
                <.icon name="hero-finger-print" class="w-5 h-5 text-cyan-600 dark:text-cyan-400" /> Browser Fingerprint
              </h2>
              <%= if @fingerprint do %>
                <div class="space-y-4">
                  <div>
                    <label class="text-sm font-medium text-gray-700 dark:text-gray-300">Fingerprint Hash</label>
                    <div class="mt-1 font-mono text-xs text-cyan-700 dark:text-cyan-300 bg-gray-100 dark:bg-gray-900/50 px-4 py-3 rounded-lg break-all border border-gray-200 dark:border-gray-700">
                      {if @fingerprint && is_map(@fingerprint), do: @fingerprint["hash"], else: "N/A"}
                    </div>
                  </div>
                  <div>
                    <label class="text-sm font-medium text-gray-700 dark:text-gray-300">Entropy Score</label>
                    <div class="mt-1 flex items-center gap-3">
                      <div
                        class="flex-1 bg-gray-200 dark:bg-gray-700 rounded-full h-3"
                        role="progressbar"
                        aria-valuenow={if(@fingerprint && is_map(@fingerprint), do: @fingerprint["entropy"] || 0, else: 0)}
                        aria-valuemin="0"
                        aria-valuemax="50"
                      >
                        <div
                          class="bg-gradient-to-r from-cyan-500 to-green-500 h-3 rounded-full transition-all duration-500"
                          style={"width: #{min((if(@fingerprint && is_map(@fingerprint), do: @fingerprint["entropy"] || 0, else: 0)) * 2, 100)}%"}
                        >
                        </div>
                      </div>
                      <span class="text-cyan-600 dark:text-cyan-400 font-mono text-sm">
                        {if(@fingerprint && is_map(@fingerprint), do: @fingerprint["entropy"] || 0, else: 0)} bits
                      </span>
                    </div>
                  </div>
                </div>
              <% else %>
                <div class="text-center py-8">
                  <div
                    class="animate-spin w-8 h-8 border-2 border-cyan-500 border-t-transparent rounded-full mx-auto mb-4"
                    role="status"
                    aria-label="Loading fingerprint"
                  >
                  </div>
                  <p class="text-gray-500 dark:text-gray-400">Generating fingerprint...</p>
                </div>
              <% end %>
            </div>
            
    <!-- Storage Status -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4 flex items-center gap-2">
                <.icon name="hero-circle-stack" class="w-5 h-5 text-cyan-600 dark:text-cyan-400" /> Evercookie Storage
              </h2>
              <div class="grid grid-cols-2 gap-3" id="storage-status" role="list" aria-label="Storage status">
                <div
                  class="flex items-center gap-2 bg-gray-50 dark:bg-gray-900/50 px-3 py-2 rounded-lg border border-gray-200 dark:border-gray-700"
                  role="listitem"
                >
                  <span class="w-2 h-2 rounded-full bg-gray-400" id="storage-local" aria-hidden="true"></span>
                  <span class="text-sm text-gray-700 dark:text-gray-300">localStorage</span>
                </div>
                <div
                  class="flex items-center gap-2 bg-gray-50 dark:bg-gray-900/50 px-3 py-2 rounded-lg border border-gray-200 dark:border-gray-700"
                  role="listitem"
                >
                  <span class="w-2 h-2 rounded-full bg-gray-400" id="storage-session" aria-hidden="true"></span>
                  <span class="text-sm text-gray-700 dark:text-gray-300">sessionStorage</span>
                </div>
                <div
                  class="flex items-center gap-2 bg-gray-50 dark:bg-gray-900/50 px-3 py-2 rounded-lg border border-gray-200 dark:border-gray-700"
                  role="listitem"
                >
                  <span class="w-2 h-2 rounded-full bg-gray-400" id="storage-cookie" aria-hidden="true"></span>
                  <span class="text-sm text-gray-700 dark:text-gray-300">Cookie</span>
                </div>
                <div
                  class="flex items-center gap-2 bg-gray-50 dark:bg-gray-900/50 px-3 py-2 rounded-lg border border-gray-200 dark:border-gray-700"
                  role="listitem"
                >
                  <span class="w-2 h-2 rounded-full bg-gray-400" id="storage-indexeddb" aria-hidden="true"></span>
                  <span class="text-sm text-gray-700 dark:text-gray-300">IndexedDB</span>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Right Column: Fingerprint Details -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4 flex items-center gap-2">
              <.icon name="hero-cpu-chip" class="w-5 h-5 text-cyan-600 dark:text-cyan-400" /> Fingerprint Components
            </h2>
            <%= if @fingerprint && is_map(@fingerprint) && @fingerprint["components"] do %>
              <div
                class="space-y-4 max-h-[600px] overflow-y-auto pr-2"
                style="scrollbar-width: thin; scrollbar-color: rgb(6 182 212 / 0.3) transparent;"
              >
                <%= for {category, data} <- categorize_components(@fingerprint["components"]) do %>
                  <div class="bg-gray-50 dark:bg-gray-900/50 rounded-lg p-4 border border-gray-200 dark:border-gray-700">
                    <h3 class="text-sm font-semibold text-cyan-600 dark:text-cyan-400 mb-3 uppercase tracking-wide">
                      {category}
                    </h3>
                    <div class="space-y-2">
                      <%= for {key, value} <- data do %>
                        <div class="flex justify-between items-start gap-4 text-sm">
                          <span class="text-gray-500 dark:text-gray-400 shrink-0">{humanize_key(key)}</span>
                          <span class="text-gray-900 dark:text-gray-200 font-mono text-xs text-right break-all">
                            {format_value(value)}
                          </span>
                        </div>
                      <% end %>
                    </div>
                  </div>
                <% end %>
              </div>
            <% else %>
              <div class="text-center py-16">
                <div class="animate-pulse">
                  <.icon name="hero-cpu-chip" class="w-16 h-16 text-gray-400 dark:text-gray-600 mx-auto mb-4" />
                  <p class="text-gray-500 dark:text-gray-400">Collecting browser information...</p>
                </div>
              </div>
            <% end %>
          </div>
        </div>
        
    <!-- Action Buttons -->
        <div class="mt-8 flex flex-wrap gap-4 justify-center">
          <button
            type="button"
            phx-click="send_test_event"
            class="px-6 py-3 bg-cyan-600 hover:bg-cyan-700 text-white rounded-lg font-medium transition-colors flex items-center gap-2 focus:ring-4 focus:ring-cyan-300 dark:focus:ring-cyan-800 focus:outline-none"
            aria-label="Send test event to the tracker"
          >
            <.icon name="hero-paper-airplane" class="w-5 h-5" /> Send Test Event
          </button>
          <a
            href="/labs"
            target="_parent"
            class="px-6 py-3 bg-gray-200 dark:bg-gray-700 hover:bg-gray-300 dark:hover:bg-gray-600 text-gray-700 dark:text-gray-300 rounded-lg font-medium transition-colors flex items-center gap-2 focus:ring-4 focus:ring-gray-300 dark:focus:ring-gray-600 focus:outline-none"
          >
            <.icon name="hero-arrow-left" class="w-5 h-5" /> Back to Labs
          </a>
        </div>
      </main>
      
    <!-- Tracker Script Container with Phoenix Hook -->
      <div
        id="visitor-tracker-hook"
        phx-hook="VisitorTrackerHook"
        phx-update="ignore"
        data-api-base={@api_base}
        class="visitor-intelligence-tracker"
      >
        <!-- Embedded JavaScript Tracker -->
        <script type="text/javascript" src="/api/v1/visitor-intelligence/tracker.js" async defer>
        </script>
      </div>
      
    <!-- Inline tracker initialization -->
      <script>
        (function() {
          // Simple tracker implementation that communicates with LiveView
          const storageKey = 'pvi_visitor_id';
          const sessionKey = 'pvi_session_id';

          // Generate or retrieve visitor ID
          function getOrCreateVisitorId() {
            let visitorId = localStorage.getItem(storageKey);
            if (!visitorId) {
              visitorId = 'v_' + Date.now().toString(36) + '_' + Math.random().toString(36).substr(2, 9);
              try { localStorage.setItem(storageKey, visitorId); } catch(e) {}
              try { sessionStorage.setItem(storageKey, visitorId); } catch(e) {}
              document.cookie = 'pvi_id=' + visitorId + '; path=/; max-age=31536000; SameSite=Lax';
            }
            return visitorId;
          }

          function getOrCreateSessionId() {
            let sessionId = sessionStorage.getItem(sessionKey);
            if (!sessionId) {
              sessionId = 's_' + Date.now().toString(36) + '_' + Math.random().toString(36).substr(2, 9);
              sessionStorage.setItem(sessionKey, sessionId);
            }
            return sessionId;
          }

          // EFF Panopticlick-style Font Detection
          async function detectFonts() {
            const testFonts = [
              'Arial', 'Arial Black', 'Arial Narrow', 'Arial Unicode MS',
              'Calibri', 'Cambria', 'Comic Sans MS', 'Consolas', 'Courier New',
              'Georgia', 'Helvetica', 'Impact', 'Lucida Console', 'Lucida Sans Unicode',
              'Microsoft Sans Serif', 'Palatino', 'Tahoma', 'Times New Roman', 'Trebuchet MS',
              'Verdana', 'Monaco', 'Menlo', 'Ubuntu', 'DejaVu Sans', 'Liberation Sans'
            ];

            const availableFonts = [];
            const canvas = document.createElement('canvas');
            const ctx = canvas.getContext('2d');
            canvas.width = 60; canvas.height = 20;

            const testString = 'mmmmmmmmmmlli';
            const defaultWidth = {};

            // Measure with default fonts first
            const defaults = ['monospace', 'sans-serif', 'serif'];
            for (const defaultFont of defaults) {
              ctx.font = '72px ' + defaultFont;
              defaultWidth[defaultFont] = ctx.measureText(testString).width;
            }

            // Test each font
            for (const font of testFonts) {
              for (const defaultFont of defaults) {
                ctx.font = '72px "' + font + '", ' + defaultFont;
                if (ctx.measureText(testString).width !== defaultWidth[defaultFont]) {
                  availableFonts.push(font);
                  break;
                }
              }
            }

            return availableFonts.sort();
          }

          // EFF Panopticlick-style Plugin Detection
          function getPluginDetails() {
            const plugins = [];
            if (navigator.plugins) {
              for (let i = 0; i < navigator.plugins.length; i++) {
                const plugin = navigator.plugins[i];
                const mimeTypes = [];
                for (let j = 0; j < plugin.length; j++) {
                  mimeTypes.push(plugin[j].type);
                }
                plugins.push({
                  name: plugin.name,
                  description: plugin.description,
                  filename: plugin.filename,
                  mimeTypes: mimeTypes
                });
              }
            }
            return plugins;
          }

          // AudioContext Fingerprinting (EFF Category: Audio Context)
          function getAudioFingerprint() {
            try {
              const audioCtx = new (window.AudioContext || window.webkitAudioContext)();
              const oscillator = audioCtx.createOscillator();
              const analyser = audioCtx.createAnalyser();
              const gain = audioCtx.createGain();
              const scriptProcessor = audioCtx.createScriptProcessor(4096, 1, 1);

              oscillator.type = 'triangle';
              oscillator.frequency.value = 10000;

              gain.gain.value = 0;
              oscillator.connect(analyser);
              analyser.connect(scriptProcessor);
              scriptProcessor.connect(gain);
              gain.connect(audioCtx.destination);

              oscillator.start(0);

              return {
                sampleRate: audioCtx.sampleRate,
                state: audioCtx.state,
                maxChannelCount: audioCtx.destination.maxChannelCount,
                numberOfInputs: audioCtx.destination.numberOfInputs,
                numberOfOutputs: audioCtx.destination.numberOfOutputs,
                channelCount: audioCtx.destination.channelCount
              };
            } catch (e) {
              return 'unavailable';
            }
          }

          // EFF Panopticlick-style entropy calculation
          function calculatePanoptclickEntropy(components) {
            let totalEntropy = 0;

            // Entropy weights based on EFF Panopticlick research
            const entropyWeights = {
              userAgent: 8.77,               // High entropy - very identifying
              screen: 4.83,                  // Screen resolution entropy
              timezone: 3.04,                // Timezone entropy
              plugins: 15.4,                 // Very high entropy - plugin lists vary greatly
              fonts: 13.9,                   // Very high entropy - font availability varies
              canvas: 5.73,                  // Canvas rendering differences
              webgl: 8.1,                    // WebGL parameters entropy
              audioContext: 4.12,            // Audio context entropy
              language: 0.15,                // Language is fairly common
              platform: 0.83,               // Platform has some entropy
              doNotTrack: 0.42,              // DNT header entropy
              touchSupport: 0.96,            // Touch support entropy
              cookiesEnabled: 0.01,          // Almost everyone has cookies enabled
              localStorage: 0.01,            // Almost everyone has localStorage
              hardwareConcurrency: 2.15,     // CPU cores vary moderately
              deviceMemory: 1.12             // Memory varies but not hugely
            };

            // Calculate entropy for each component
            if (components.userAgent) {
              totalEntropy += entropyWeights.userAgent;
            }

            if (components.screen) {
              // Screen resolution contributes significant entropy
              const screenFingerprint = `${components.screen.width}x${components.screen.height}x${components.screen.colorDepth}x${components.screen.pixelRatio}`;
              if (screenFingerprint !== '1920x1080x24x1') { // Common resolution
                totalEntropy += entropyWeights.screen;
              }
            }

            if (components.timezone && components.timezone !== 'America/New_York') {
              totalEntropy += entropyWeights.timezone;
            }

            if (components.plugins && Array.isArray(components.plugins)) {
              // Plugin entropy based on uniqueness of plugin combination
              totalEntropy += Math.min(entropyWeights.plugins, components.plugins.length * 0.8);
            }

            if (components.fonts && Array.isArray(components.fonts)) {
              // Font entropy based on available font count
              const uniqueFonts = components.fonts.length;
              totalEntropy += Math.min(entropyWeights.fonts, uniqueFonts * 0.5);
            }

            if (components.canvas && components.canvas !== 'unavailable') {
              totalEntropy += entropyWeights.canvas;
            }

            if (components.webgl && components.webgl !== 'unavailable' && typeof components.webgl === 'object') {
              // WebGL entropy based on unique GPU/driver combinations
              if (components.webgl.renderer && components.webgl.renderer !== 'masked') {
                totalEntropy += entropyWeights.webgl;
              } else {
                totalEntropy += entropyWeights.webgl * 0.3; // Reduced entropy for masked renderer
              }
            }

            if (components.audioContext && components.audioContext !== 'unavailable') {
              totalEntropy += entropyWeights.audioContext;
            }

            // Add smaller entropy contributions
            if (components.hardwareConcurrency && components.hardwareConcurrency > 4) {
              totalEntropy += entropyWeights.hardwareConcurrency;
            }

            if (components.deviceMemory && components.deviceMemory > 4) {
              totalEntropy += entropyWeights.deviceMemory;
            }

            // Additional entropy for rare combinations
            if (components.touchSupport && components.platform &&
                (components.platform.includes('Win') || components.platform.includes('Mac'))) {
              totalEntropy += entropyWeights.touchSupport; // Touch on desktop is unusual
            }

            return Math.round(totalEntropy * 100) / 100; // Round to 2 decimal places
          }

          // EFF Panopticlick-style comprehensive fingerprinting
          async function collectFingerprint() {
            const components = {
              // Basic Browser Info (EFF Panopticlick Category: HTTP Headers)
              userAgent: navigator.userAgent,
              acceptHeader: 'text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8',
              language: navigator.language,
              languages: navigator.languages ? Array.from(navigator.languages) : [navigator.language],
              platform: navigator.platform,
              doNotTrack: navigator.doNotTrack,
              cookiesEnabled: navigator.cookieEnabled,

              // Hardware Characteristics (EFF Category: System)
              hardwareConcurrency: navigator.hardwareConcurrency || 'unknown',
              deviceMemory: navigator.deviceMemory || 'unknown',
              maxTouchPoints: navigator.maxTouchPoints || 0,

              // Timezone & Locale (EFF Category: Timezone)
              timezone: Intl.DateTimeFormat().resolvedOptions().timeZone,
              timezoneOffset: new Date().getTimezoneOffset(),
              locale: Intl.DateTimeFormat().resolvedOptions().locale,

              // Screen & Display (EFF Category: Screen Size and Color Depth)
              screen: {
                width: screen.width,
                height: screen.height,
                availWidth: screen.availWidth,
                availHeight: screen.availHeight,
                colorDepth: screen.colorDepth,
                pixelDepth: screen.pixelDepth || screen.colorDepth,
                pixelRatio: window.devicePixelRatio,
                orientation: screen.orientation ? screen.orientation.type : 'unknown'
              },

              // Input Methods (EFF Category: System)
              touchSupport: 'ontouchstart' in window || navigator.maxTouchPoints > 0,
              webdriver: navigator.webdriver || false,

              // Storage Capabilities (EFF Category: Supercookies)
              localStorage: !!window.localStorage,
              sessionStorage: !!window.sessionStorage,
              indexedDB: !!window.indexedDB,
              webSQL: !!window.openDatabase,
              globalStorage: !!window.globalStorage
            };

            // Font Detection (EFF Category: Browser Plugin Details)
            components.fonts = await detectFonts();

            // Plugin Detection (EFF Category: Browser Plugin Details)
            components.plugins = getPluginDetails();

            // AudioContext Fingerprinting (EFF Category: Audio Context)
            components.audioContext = getAudioFingerprint();

            // Enhanced Canvas fingerprint (EFF Panopticlick-style)
            try {
              const canvas = document.createElement('canvas');
              const ctx = canvas.getContext('2d');
              canvas.width = 280; canvas.height = 60;

              // Complex rendering to detect anti-aliasing differences
              ctx.textBaseline = 'alphabetic';
              ctx.fillStyle = '#f60';
              ctx.fillRect(125, 1, 62, 20);

              ctx.fillStyle = '#069';
              ctx.font = '11pt Arial';
              ctx.fillText('Cwm fjordbank glyphs vext quiz', 2, 15);

              ctx.fillStyle = 'rgba(102, 204, 0, 0.2)';
              ctx.font = '18pt Arial';
              ctx.fillText('Cwm fjordbank glyphs vext quiz', 4, 45);

              // Additional geometric shapes
              ctx.globalCompositeOperation = 'multiply';
              ctx.fillStyle = 'rgb(255,0,255)';
              ctx.beginPath();
              ctx.arc(50, 50, 20, 0, Math.PI * 2, true);
              ctx.closePath();
              ctx.fill();

              ctx.fillStyle = 'rgb(0,255,255)';
              ctx.beginPath();
              ctx.arc(100, 50, 20, 0, Math.PI * 2, true);
              ctx.closePath();
              ctx.fill();

              components.canvas = canvas.toDataURL();
            } catch (e) {
              components.canvas = 'unavailable';
            }

            // Enhanced WebGL fingerprint (EFF Panopticlick-style)
            try {
              const canvas = document.createElement('canvas');
              const gl = canvas.getContext('webgl') || canvas.getContext('experimental-webgl');
              if (gl) {
                const debugInfo = gl.getExtension('WEBGL_debug_renderer_info');
                const webglInfo = {
                  vendor: gl.getParameter(gl.VENDOR),
                  version: gl.getParameter(gl.VERSION),
                  shadingLanguageVersion: gl.getParameter(gl.SHADING_LANGUAGE_VERSION),
                  renderer: debugInfo ? gl.getParameter(debugInfo.UNMASKED_RENDERER_WEBGL) : 'masked',
                  unmaskedVendor: debugInfo ? gl.getParameter(debugInfo.UNMASKED_VENDOR_WEBGL) : 'masked',

                  // Additional WebGL parameters
                  antialias: gl.getContextAttributes().antialias,
                  blueBits: gl.getParameter(gl.BLUE_BITS),
                  depthBits: gl.getParameter(gl.DEPTH_BITS),
                  greenBits: gl.getParameter(gl.GREEN_BITS),
                  redBits: gl.getParameter(gl.RED_BITS),
                  stencilBits: gl.getParameter(gl.STENCIL_BITS),
                  desynchronized: gl.getContextAttributes().desynchronized,
                  maxAnisotropy: (() => {
                    const ext = gl.getExtension('EXT_texture_filter_anisotropic') ||
                               gl.getExtension('WEBKIT_EXT_texture_filter_anisotropic') ||
                               gl.getExtension('MOZ_EXT_texture_filter_anisotropic');
                    return ext ? gl.getParameter(ext.MAX_TEXTURE_MAX_ANISOTROPY_EXT) : null;
                  })(),
                  maxCombinedTextureImageUnits: gl.getParameter(gl.MAX_COMBINED_TEXTURE_IMAGE_UNITS),
                  maxCubeMapTextureSize: gl.getParameter(gl.MAX_CUBE_MAP_TEXTURE_SIZE),
                  maxFragmentUniformVectors: gl.getParameter(gl.MAX_FRAGMENT_UNIFORM_VECTORS),
                  maxRenderbufferSize: gl.getParameter(gl.MAX_RENDERBUFFER_SIZE),
                  maxTextureImageUnits: gl.getParameter(gl.MAX_TEXTURE_IMAGE_UNITS),
                  maxTextureSize: gl.getParameter(gl.MAX_TEXTURE_SIZE),
                  maxVaryingVectors: gl.getParameter(gl.MAX_VARYING_VECTORS),
                  maxVertexAttribs: gl.getParameter(gl.MAX_VERTEX_ATTRIBS),
                  maxVertexTextureImageUnits: gl.getParameter(gl.MAX_VERTEX_TEXTURE_IMAGE_UNITS),
                  maxVertexUniformVectors: gl.getParameter(gl.MAX_VERTEX_UNIFORM_VECTORS),
                  maxViewportDims: gl.getParameter(gl.MAX_VIEWPORT_DIMS),

                  // WebGL Extensions
                  extensions: gl.getSupportedExtensions() || []
                };
                components.webgl = webglInfo;
              } else {
                components.webgl = 'unavailable';
              }
            } catch (e) {
              components.webgl = 'unavailable';
            }

            // Generate hash
            const hashStr = JSON.stringify(components);
            const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(hashStr));
            const hashArray = Array.from(new Uint8Array(hash));
            const hashHex = hashArray.map(b => b.toString(16).padStart(2, '0')).join('');

            // EFF Panopticlick-style entropy calculation
            const entropy = calculatePanoptclickEntropy(components);

            return {
              hash: hashHex.slice(0, 32),
              components: components,
              entropy: entropy,
              uniquenessScore: Math.min(100, entropy * 1.2), // Convert to 0-100 scale
              panoptclickEquivalent: entropy > 18 ? 'Unique' : entropy > 12 ? 'Nearly unique' : 'Not unique'
            };
          }

          // Update storage status UI
          function updateStorageStatus() {
            try {
              const hasLocal = localStorage.getItem(storageKey) !== null;
              document.getElementById('storage-local').className =
                'w-2 h-2 rounded-full ' + (hasLocal ? 'bg-green-400' : 'bg-gray-600');
            } catch (e) {
              document.getElementById('storage-local').className = 'w-2 h-2 rounded-full bg-red-400';
            }

            try {
              const hasSession = sessionStorage.getItem(storageKey) !== null;
              document.getElementById('storage-session').className =
                'w-2 h-2 rounded-full ' + (hasSession ? 'bg-green-400' : 'bg-gray-600');
            } catch (e) {
              document.getElementById('storage-session').className = 'w-2 h-2 rounded-full bg-red-400';
            }

            const hasCookie = document.cookie.includes('pvi_id=');
            document.getElementById('storage-cookie').className =
              'w-2 h-2 rounded-full ' + (hasCookie ? 'bg-green-400' : 'bg-gray-600');

            if (window.indexedDB) {
              const request = indexedDB.open('PrismaticVisitorDB', 1);
              request.onsuccess = function() {
                document.getElementById('storage-indexeddb').className = 'w-2 h-2 rounded-full bg-green-400';
              };
              request.onerror = function() {
                document.getElementById('storage-indexeddb').className = 'w-2 h-2 rounded-full bg-red-400';
              };
            } else {
              document.getElementById('storage-indexeddb').className = 'w-2 h-2 rounded-full bg-gray-600';
            }
          }

          // Initialize
          async function init() {
            const visitorId = getOrCreateVisitorId();
            const sessionId = getOrCreateSessionId();
            const fingerprint = await collectFingerprint();

            // Store in window for hook access
            window.__visitorData = {
              visitorId: visitorId,
              sessionId: sessionId,
              fingerprint: fingerprint
            };

            // Trigger Phoenix hook update
            const hookEl = document.getElementById('visitor-tracker-hook');
            if (hookEl && hookEl._phxHook) {
              hookEl._phxHook.trackerReady(visitorId, fingerprint);
            } else {
              // Dispatch custom event for hook
              hookEl.dispatchEvent(new CustomEvent('tracker-ready', {
                detail: { visitorId, fingerprint }
              }));
            }

            updateStorageStatus();

            // Send beacon to API
            try {
              fetch('/api/v1/visitor-intelligence/beacon', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({
                  visitor_id: visitorId,
                  session_id: sessionId,
                  event_type: 'pageview',
                  page_url: window.location.href,
                  page_title: document.title,
                  fingerprint_hash: fingerprint.hash
                })
              });
            } catch (e) {
              console.warn('Beacon failed:', e);
            }

            // Store fingerprint
            try {
              fetch('/api/v1/visitor-intelligence/fingerprint', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({
                  visitor_id: visitorId,
                  hash: fingerprint.hash,
                  components: fingerprint.components,
                  entropy: fingerprint.entropy
                })
              });
            } catch (e) {
              console.warn('Fingerprint storage failed:', e);
            }
          }

          // Run when DOM ready
          if (document.readyState === 'loading') {
            document.addEventListener('DOMContentLoaded', init);
          } else {
            init();
          }
        })();
      </script>
    </div>
    """
  end

  # Categorize fingerprint components for display
  defp categorize_components(components) when is_map(components) do
    # EFF Panopticlick-style categories with entropy indicators
    categories = %{
      "HTTP Headers & Browser" => %{
        keys: ["userAgent", "acceptHeader", "language", "languages", "platform", "doNotTrack", "cookiesEnabled"],
        entropy: "High (8.77 bits)"
      },
      "Screen Size & Color Depth" => %{
        keys: ["screen"],
        entropy: "Medium (4.83 bits)"
      },
      "Timezone" => %{
        keys: ["timezone", "timezoneOffset", "locale"],
        entropy: "Medium (3.04 bits)"
      },
      "Browser Plugin Details" => %{
        keys: ["plugins", "fonts"],
        entropy: "Very High (15.4 + 13.9 bits)"
      },
      "Canvas Fingerprinting" => %{
        keys: ["canvas"],
        entropy: "Medium-High (5.73 bits)"
      },
      "WebGL Fingerprinting" => %{
        keys: ["webgl"],
        entropy: "High (8.1 bits)"
      },
      "Audio Context" => %{
        keys: ["audioContext"],
        entropy: "Medium (4.12 bits)"
      },
      "System Information" => %{
        keys: ["hardwareConcurrency", "deviceMemory", "touchSupport", "maxTouchPoints"],
        entropy: "Low-Medium (2.15 bits)"
      },
      "Supercookies & Storage" => %{
        keys: ["localStorage", "sessionStorage", "indexedDB", "webSQL", "globalStorage"],
        entropy: "Very Low (0.01 bits)"
      },
      "Uniqueness Metrics" => %{
        keys: ["entropy", "uniquenessScore", "panoptclickEquivalent"],
        entropy: "Calculated"
      }
    }

    # Get all known keys
    all_known_keys =
      categories
      |> Enum.flat_map(fn {_category, %{keys: keys}} -> keys end)
      |> MapSet.new()

    # Categorized components
    categorized =
      categories
      |> Enum.map(fn {category, %{keys: keys, entropy: entropy}} ->
        data =
          keys
          |> Enum.filter(&Map.has_key?(components, &1))
          |> Enum.map(&{&1, Map.get(components, &1)})

        # Include entropy information in the category header
        category_with_entropy = "#{category} — #{entropy}"
        {category_with_entropy, data}
      end)
      |> Enum.reject(fn {_category, data} -> Enum.empty?(data) end)

    # Uncategorized components
    uncategorized_data =
      Enum.reject(components, fn {key, _value} -> MapSet.member?(all_known_keys, key) end)

    # Add uncategorized section if there are any uncategorized components
    if Enum.empty?(uncategorized_data) do
      categorized
    else
      categorized ++ [{"Other Components — Test Data", uncategorized_data}]
    end
  end

  defp categorize_components(_), do: []

  defp humanize_key(key) when is_binary(key) do
    key
    |> String.replace(~r/([A-Z])/, " \\1")
    |> String.trim()
    |> String.capitalize()
  end

  defp humanize_key(key), do: to_string(key)

  defp format_value(value) when is_map(value) do
    value
    |> Jason.encode!(pretty: false)
    |> String.slice(0, 100)
    |> Kernel.<>(if byte_size(Jason.encode!(value)) > 100, do: "...", else: "")
  end

  defp format_value(value) when is_list(value) and length(value) > 5 do
    "[#{length(value)} items]"
  end

  defp format_value(value) when is_list(value) do
    # Handle list of maps (e.g., plugins) differently
    if Enum.all?(value, &is_map/1) do
      "[#{length(value)} items]"
    else
      # Only join if all items can be converted to string safely
      try do
        Enum.map_join(value, ", ", &to_string/1)
      rescue
        _ -> "[#{length(value)} items]"
      end
    end
  end

  defp format_value(value) when is_binary(value) and byte_size(value) > 50 do
    String.slice(value, 0, 50) <> "..."
  end

  defp format_value(value), do: inspect(value)

  # Enhanced panel helper functions

  defp load_company_intelligence(socket) do
    _visitor_id = socket.assigns.visitor_id

    # Mock company intelligence data - would connect to real enrichment service
    company_data = %{
      domain: "techcorp.com",
      name: "TechCorp Industries",
      industry: "Software Development",
      employee_count: 500,
      revenue: "$50M - $100M",
      technologies: ["React", "Node.js", "AWS", "PostgreSQL"],
      recent_visitors: [
        %{name: "John Smith", title: "CTO", visits: 5, last_seen: "2 hours ago"},
        %{name: "Jane Doe", title: "VP Engineering", visits: 3, last_seen: "1 day ago"},
        %{name: "Bob Wilson", title: "Senior Developer", visits: 8, last_seen: "3 hours ago"}
      ],
      hunter_io_data: %{
        pattern: "{first}.{last}@techcorp.com",
        confidence: 0.85,
        verified_emails: 42
      },
      clearbit_data: %{
        description: "Leading provider of enterprise software solutions",
        founded: 2015,
        location: "San Francisco, CA",
        social: %{
          linkedin: "linkedin.com/company/techcorp",
          twitter: "@techcorp"
        }
      }
    }

    assign(socket, :company_intelligence, company_data)
  end

  defp load_role_inference(socket) do
    _fingerprint = socket.assigns.fingerprint

    # Mock role inference data
    role_data = %{
      primary_role: %{
        role: "Engineering Manager",
        confidence: 0.78,
        signals: [
          "Viewed technical documentation",
          "Spent 15 min on API docs",
          "Downloaded SDK",
          "Visited pricing page"
        ]
      },
      secondary_roles: [
        %{role: "Technical Lead", confidence: 0.65},
        %{role: "Solutions Architect", confidence: 0.52}
      ],
      behavior_patterns: %{
        technical_interest: 0.85,
        decision_maker: 0.72,
        budget_authority: 0.68
      },
      department: "Engineering",
      seniority: "Manager/Director"
    }

    assign(socket, :role_inference, role_data)
  end

  defp load_candidate_shortlist(socket) do
    # Mock candidate shortlist data
    candidates = [
      %{
        id: "cand_001",
        name: "Alice Johnson",
        title: "Senior Software Engineer",
        company: "TechCorp",
        email: "alice.johnson@techcorp.com",
        score: 0.92,
        match_reasons: [
          "Strong technical background",
          "5+ years relevant experience",
          "Active GitHub contributor"
        ],
        engagement: %{
          page_views: 12,
          session_duration: "25 min",
          last_visit: "2 hours ago"
        }
      },
      %{
        id: "cand_002",
        name: "David Chen",
        title: "Engineering Manager",
        company: "StartupXYZ",
        email: "dchen@startupxyz.io",
        score: 0.87,
        match_reasons: [
          "Leadership experience",
          "Full-stack expertise",
          "Previously hired similar roles"
        ],
        engagement: %{
          page_views: 8,
          session_duration: "18 min",
          last_visit: "1 day ago"
        }
      },
      %{
        id: "cand_003",
        name: "Sarah Martinez",
        title: "DevOps Engineer",
        company: "CloudCo",
        email: "smartinez@cloudco.com",
        score: 0.75,
        match_reasons: [
          "Cloud infrastructure expert",
          "Kubernetes certified",
          "Viewed multiple case studies"
        ],
        engagement: %{
          page_views: 6,
          session_duration: "12 min",
          last_visit: "3 days ago"
        }
      }
    ]

    assign(socket, :candidate_shortlist, candidates)
  end

  defp perform_role_inference(socket) do
    # Simulate role inference processing
    Process.send_after(
      self(),
      {:people_intelligence, :role_update,
       %{
         updated_at: DateTime.utc_now(),
         confidence_increased: true
       }},
      500
    )

    assign(socket, :role_inference, Map.put(socket.assigns.role_inference, :inferring, true))
  end

  defp generate_candidate_shortlist(socket, _role) do
    # Simulate shortlist generation
    socket
    |> load_candidate_shortlist()
    |> assign(:generating_shortlist, true)
  end

  defp score_candidate(socket, candidate_id) do
    # Update candidate score
    updated_candidates =
      Enum.map(socket.assigns.candidate_shortlist, fn candidate ->
        if candidate.id == candidate_id do
          Map.put(candidate, :score, Float.round(:rand.uniform() * 0.3 + 0.7, 2))
        else
          candidate
        end
      end)

    assign(socket, :candidate_shortlist, updated_candidates)
  end
end
