# TACH:PROPERTY_OK - LiveView module with side-effects, not a pure function module
# DOCS:NO_DOC_OK - Phoenix LiveView callbacks are self-documenting
# OTEL:NO_LOGGING_OK - This IS the error observability UI itself
# KNOW:INTERNAL - Admin-only infrastructure UI
# REAL:FALLBACK_OK - Rescue blocks return safe defaults for UI resilience
defmodule PrismaticWeb.Admin.ErrorIntelligenceLive do
  @moduledoc """
  Error Intelligence dashboard for real-time frontend/runtime error monitoring.

  Provides operators with:
  - Real-time incident stream via PubSub
  - Severity/source/status/route filtering
  - Incident detail with stack traces and context
  - One-click acknowledge/resolve/ignore actions
  - Summary statistics and trend indicators
  - Auto-remediation status

  ## PubSub Integration

  Subscribes to `"error_intelligence"` for real-time incident updates.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.CoreComponents, except: [stat_card: 1]

  alias Phoenix.LiveView.Socket
  alias Prismatic.ErrorIntelligence

  @pubsub_topic "error_intelligence"
  @refresh_interval_ms 15_000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      PrismaticWeb.Endpoint.subscribe(@pubsub_topic)
      :timer.send_interval(@refresh_interval_ms, self(), :refresh_stats)
    end

    {:ok, incidents} = ErrorIntelligence.list_incidents(%{limit: 50})
    stats = safe_summary_stats()
    severity_counts = safe_severity_counts()
    source_counts = safe_source_counts()

    {:ok,
     socket
     |> assign(:page_title, "Error Intelligence")
     |> assign(:incidents, incidents)
     |> assign(:stats, stats)
     |> assign(:severity_counts, severity_counts)
     |> assign(:source_counts, source_counts)
     |> assign(:selected_incident, nil)
     |> assign(:filter_status, :open)
     |> assign(:filter_severity, :all)
     |> assign(:filter_source, :all)
     |> assign(:search_query, "")
     |> assign(:show_detail, false)}
  end

  @impl true
  def handle_info(:refresh_stats, socket) do
    stats = safe_summary_stats()
    severity_counts = safe_severity_counts()
    source_counts = safe_source_counts()

    {:noreply,
     socket
     |> assign(:stats, stats)
     |> assign(:severity_counts, severity_counts)
     |> assign(:source_counts, source_counts)}
  end

  def handle_info(%Phoenix.Socket.Broadcast{event: "incident_update", payload: payload}, socket) do
    # Refresh incident list on real-time update
    {:ok, incidents} = ErrorIntelligence.list_incidents(current_filters(socket))

    socket =
      socket
      |> assign(:incidents, incidents)
      |> maybe_flash_new_incident(payload)

    {:noreply, socket}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  # ── LiveView Events from Browser ─────────────────────────────

  @impl true
  def handle_event("error_intelligence_batch", %{"events" => events}, socket) when is_list(events) do
    for event <- Enum.take(events, 50) do
      Prismatic.ErrorIntelligence.IngestionServer.ingest(event)
    end

    {:noreply, socket}
  end

  def handle_event("filter_status", %{"status" => status}, socket) do
    filter = safe_atom(status, [:open, :acknowledged, :resolved, :ignored, :all])
    {:ok, incidents} = ErrorIntelligence.list_incidents(build_filters(socket, status: filter))

    {:noreply,
     socket
     |> assign(:filter_status, filter)
     |> assign(:incidents, incidents)
     |> assign(:selected_incident, nil)
     |> assign(:show_detail, false)}
  end

  def handle_event("filter_severity", %{"severity" => severity}, socket) do
    filter = safe_atom(severity, [:critical, :high, :medium, :low, :noisy, :all])
    {:ok, incidents} = ErrorIntelligence.list_incidents(build_filters(socket, severity: filter))

    {:noreply,
     socket
     |> assign(:filter_severity, filter)
     |> assign(:incidents, incidents)}
  end

  def handle_event("filter_source", %{"source" => source}, socket) do
    filter =
      safe_atom(source, [
        :frontend_js,
        :liveview,
        :service_worker,
        :network,
        :ui_wiring,
        :backend_surface,
        :security,
        :unknown,
        :all
      ])

    {:ok, incidents} = ErrorIntelligence.list_incidents(build_filters(socket, source: filter))

    {:noreply,
     socket
     |> assign(:filter_source, filter)
     |> assign(:incidents, incidents)}
  end

  def handle_event("search", %{"query" => query}, socket) do
    {:ok, incidents} = ErrorIntelligence.list_incidents(build_filters(socket, search: query))

    {:noreply,
     socket
     |> assign(:search_query, query)
     |> assign(:incidents, incidents)}
  end

  def handle_event("select_incident", %{"id" => id}, socket) do
    case ErrorIntelligence.get_incident_with_events(id) do
      {:ok, incident} ->
        {:noreply,
         socket
         |> assign(:selected_incident, incident)
         |> assign(:show_detail, true)}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Incident not found")}
    end
  end

  def handle_event("close_detail", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_detail, false)
     |> assign(:selected_incident, nil)}
  end

  def handle_event("update_status", %{"id" => id, "status" => status}, socket) do
    new_status = safe_atom(status, [:acknowledged, :resolved, :ignored])

    case ErrorIntelligence.update_incident_status(id, new_status) do
      {:ok, _incident} ->
        {:ok, incidents} = ErrorIntelligence.list_incidents(current_filters(socket))

        {:noreply,
         socket
         |> assign(:incidents, incidents)
         |> assign(:show_detail, false)
         |> assign(:selected_incident, nil)
         |> put_flash(:info, "Incident #{status}")}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to update incident")}
    end
  end

  def handle_event("refresh", _params, socket) do
    {:ok, incidents} = ErrorIntelligence.list_incidents(current_filters(socket))
    stats = safe_summary_stats()

    {:noreply,
     socket
     |> assign(:incidents, incidents)
     |> assign(:stats, stats)}
  end

  # ── Render ───────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-4 space-y-6">
      <!-- Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Error Intelligence</h1>
          <p class="text-sm text-gray-500 dark:text-gray-400">
            Real-time frontend & runtime error monitoring
          </p>
        </div>
        <button
          phx-click="refresh"
          class="px-4 py-2 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
        >
          Refresh
        </button>
      </div>
      
    <!-- Summary Stats -->
      <div class="grid grid-cols-2 gap-4 md:grid-cols-4">
        <.stat_card label="Open" value={@stats.total_open} color="red" />
        <.stat_card label="Acknowledged" value={@stats.total_acknowledged} color="yellow" />
        <.stat_card label="Resolved (24h)" value={@stats.total_resolved_24h} color="green" />
        <.stat_card label="Events (24h)" value={@stats.events_24h} color="blue" />
      </div>
      
    <!-- Severity Breakdown -->
      <div class="flex flex-wrap gap-2">
        <.severity_badge
          :for={{severity, count} <- @severity_counts}
          severity={severity}
          count={count}
        />
      </div>
      
    <!-- Filters -->
      <div class="flex flex-wrap items-center gap-3 p-4 bg-gray-50 dark:bg-gray-800 rounded-lg">
        <div>
          <label class="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1">Status</label>
          <select
            phx-change="filter_status"
            name="status"
            class="bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 text-gray-900 dark:text-white text-sm rounded-lg p-2"
          >
            <option value="open" selected={@filter_status == :open}>Open</option>
            <option value="acknowledged" selected={@filter_status == :acknowledged}>Acknowledged</option>
            <option value="resolved" selected={@filter_status == :resolved}>Resolved</option>
            <option value="ignored" selected={@filter_status == :ignored}>Ignored</option>
            <option value="all" selected={@filter_status == :all}>All</option>
          </select>
        </div>

        <div>
          <label class="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1">Severity</label>
          <select
            phx-change="filter_severity"
            name="severity"
            class="bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 text-gray-900 dark:text-white text-sm rounded-lg p-2"
          >
            <option value="all" selected={@filter_severity == :all}>All</option>
            <option value="critical" selected={@filter_severity == :critical}>Critical</option>
            <option value="high" selected={@filter_severity == :high}>High</option>
            <option value="medium" selected={@filter_severity == :medium}>Medium</option>
            <option value="low" selected={@filter_severity == :low}>Low</option>
            <option value="noisy" selected={@filter_severity == :noisy}>Noisy</option>
          </select>
        </div>

        <div>
          <label class="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1">Source</label>
          <select
            phx-change="filter_source"
            name="source"
            class="bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 text-gray-900 dark:text-white text-sm rounded-lg p-2"
          >
            <option value="all" selected={@filter_source == :all}>All</option>
            <option value="frontend_js" selected={@filter_source == :frontend_js}>Frontend JS</option>
            <option value="liveview" selected={@filter_source == :liveview}>LiveView</option>
            <option value="service_worker" selected={@filter_source == :service_worker}>Service Worker</option>
            <option value="network" selected={@filter_source == :network}>Network</option>
            <option value="ui_wiring" selected={@filter_source == :ui_wiring}>UI Wiring</option>
            <option value="backend_surface" selected={@filter_source == :backend_surface}>Backend</option>
          </select>
        </div>

        <div class="flex-1 min-w-[200px]">
          <label class="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1">Search</label>
          <input
            type="text"
            phx-change="search"
            phx-debounce="300"
            name="query"
            value={@search_query}
            placeholder="Search error messages..."
            class="w-full bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 text-gray-900 dark:text-white text-sm rounded-lg p-2"
          />
        </div>
      </div>
      
    <!-- Incident List -->
      <div class="space-y-2">
        <div
          :for={incident <- @incidents}
          phx-click="select_incident"
          phx-value-id={incident.id}
          class={"p-4 rounded-lg border cursor-pointer hover:bg-gray-50 dark:hover:bg-gray-800 transition-colors #{incident_border_class(incident.severity)}"}
        >
          <div class="flex items-start justify-between gap-4">
            <div class="flex-1 min-w-0">
              <div class="flex items-center gap-2 mb-1">
                <.severity_pill severity={incident.severity} />
                <.source_pill source={incident.source} />
                <span class="text-xs text-gray-400">
                  {incident.count} occurrences
                </span>
              </div>
              <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
                {String.slice(incident.sample_message || "No message", 0, 200)}
              </p>
              <div class="flex items-center gap-4 mt-1 text-xs text-gray-500 dark:text-gray-400">
                <span :if={incident.route}>
                  {incident.route}
                </span>
                <span>
                  Cause: {incident.probable_cause}
                </span>
                <span>
                  Last: {format_time(incident.last_seen_at)}
                </span>
              </div>
            </div>
            <div class="flex items-center gap-1">
              <span
                :if={incident.auto_fix_available}
                class="px-2 py-0.5 text-xs font-medium text-green-800 bg-green-100 rounded-full dark:bg-green-900 dark:text-green-300"
              >
                Auto-fix
              </span>
              <.status_badge status={incident.status} />
            </div>
          </div>
        </div>

        <div :if={@incidents == []} class="p-8 text-center text-gray-500 dark:text-gray-400">
          No incidents found matching current filters.
        </div>
      </div>
      
    <!-- Detail Panel (Slide-over) -->
      <div
        :if={@show_detail && @selected_incident}
        class="fixed inset-0 z-50 overflow-hidden"
        phx-click="close_detail"
      >
        <div class="absolute inset-0 bg-gray-500 bg-opacity-75 dark:bg-gray-900 dark:bg-opacity-75"></div>
        <div class="absolute inset-y-0 right-0 flex max-w-2xl" phx-click-away="close_detail">
          <div class="w-screen max-w-2xl bg-white dark:bg-gray-800 shadow-xl overflow-y-auto" phx-click="">
            <div class="p-6 space-y-6">
              <!-- Detail Header -->
              <div class="flex items-start justify-between">
                <div>
                  <div class="flex items-center gap-2 mb-2">
                    <.severity_pill severity={@selected_incident.severity} />
                    <.source_pill source={@selected_incident.source} />
                    <.status_badge status={@selected_incident.status} />
                  </div>
                  <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
                    Incident Detail
                  </h2>
                </div>
                <button
                  phx-click="close_detail"
                  class="p-1 text-gray-400 hover:text-gray-500 dark:hover:text-gray-300"
                >
                  <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                  </svg>
                </button>
              </div>
              
    <!-- Message -->
              <div>
                <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-1">Error Message</h3>
                <pre class="p-3 text-sm bg-gray-50 dark:bg-gray-900 rounded-lg overflow-x-auto whitespace-pre-wrap break-words text-gray-900 dark:text-gray-100"><%= @selected_incident.sample_message %></pre>
              </div>
              
    <!-- Stack Trace -->
              <div :if={@selected_incident.sample_stack}>
                <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-1">Stack Trace</h3>
                <pre class="p-3 text-xs bg-gray-50 dark:bg-gray-900 rounded-lg overflow-x-auto max-h-64 overflow-y-auto whitespace-pre-wrap break-words text-gray-700 dark:text-gray-300"><%= @selected_incident.sample_stack %></pre>
              </div>
              
    <!-- Metadata -->
              <div class="grid grid-cols-2 gap-4 text-sm">
                <div>
                  <span class="text-gray-500 dark:text-gray-400">Fingerprint:</span>
                  <span class="ml-1 font-mono text-xs text-gray-700 dark:text-gray-300">
                    {String.slice(@selected_incident.fingerprint, 0, 16)}...
                  </span>
                </div>
                <div>
                  <span class="text-gray-500 dark:text-gray-400">Count:</span>
                  <span class="ml-1 font-semibold text-gray-900 dark:text-white">{@selected_incident.count}</span>
                </div>
                <div>
                  <span class="text-gray-500 dark:text-gray-400">Route:</span>
                  <span class="ml-1 text-gray-700 dark:text-gray-300">{@selected_incident.route || "N/A"}</span>
                </div>
                <div>
                  <span class="text-gray-500 dark:text-gray-400">Cause:</span>
                  <span class="ml-1 text-gray-700 dark:text-gray-300">{@selected_incident.probable_cause}</span>
                </div>
                <div>
                  <span class="text-gray-500 dark:text-gray-400">First seen:</span>
                  <span class="ml-1 text-gray-700 dark:text-gray-300">{format_time(@selected_incident.first_seen_at)}</span>
                </div>
                <div>
                  <span class="text-gray-500 dark:text-gray-400">Last seen:</span>
                  <span class="ml-1 text-gray-700 dark:text-gray-300">{format_time(@selected_incident.last_seen_at)}</span>
                </div>
              </div>
              
    <!-- Suggested Fix -->
              <div
                :if={@selected_incident.suggested_fix}
                class="p-4 bg-blue-50 dark:bg-blue-900/30 border border-blue-200 dark:border-blue-800 rounded-lg"
              >
                <h3 class="text-sm font-medium text-blue-800 dark:text-blue-200 mb-1">Suggested Fix</h3>
                <p class="text-sm text-blue-700 dark:text-blue-300">{@selected_incident.suggested_fix}</p>
              </div>
              
    <!-- Evidence -->
              <div :if={@selected_incident.evidence != %{}}>
                <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-1">Evidence</h3>
                <dl class="text-xs space-y-1">
                  <div :for={{key, value} <- @selected_incident.evidence} class="flex gap-2">
                    <dt class="font-medium text-gray-500 dark:text-gray-400 min-w-[120px]">{key}:</dt>
                    <dd class="text-gray-700 dark:text-gray-300 break-all">{inspect(value)}</dd>
                  </div>
                </dl>
              </div>
              
    <!-- Recent Events -->
              <div :if={@selected_incident.events && @selected_incident.events != []}>
                <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">
                  Recent Events ({length(@selected_incident.events)})
                </h3>
                <div class="space-y-2 max-h-48 overflow-y-auto">
                  <div
                    :for={event <- Enum.take(@selected_incident.events, 10)}
                    class="p-2 text-xs bg-gray-50 dark:bg-gray-900 rounded border border-gray-200 dark:border-gray-700"
                  >
                    <div class="flex justify-between">
                      <span class="text-gray-500">{event.route || "N/A"}</span>
                      <span class="text-gray-400">{format_time(event.occurred_at)}</span>
                    </div>
                    <p class="mt-1 text-gray-700 dark:text-gray-300 truncate">{String.slice(event.message, 0, 150)}</p>
                  </div>
                </div>
              </div>
              
    <!-- Actions -->
              <div class="flex gap-2 pt-4 border-t border-gray-200 dark:border-gray-700">
                <button
                  :if={@selected_incident.status in [:open]}
                  phx-click="update_status"
                  phx-value-id={@selected_incident.id}
                  phx-value-status="acknowledged"
                  class="px-4 py-2 text-sm font-medium text-yellow-800 bg-yellow-100 rounded-lg hover:bg-yellow-200 dark:bg-yellow-900/50 dark:text-yellow-200 dark:hover:bg-yellow-900/70"
                >
                  Acknowledge
                </button>
                <button
                  :if={@selected_incident.status in [:open, :acknowledged]}
                  phx-click="update_status"
                  phx-value-id={@selected_incident.id}
                  phx-value-status="resolved"
                  class="px-4 py-2 text-sm font-medium text-green-800 bg-green-100 rounded-lg hover:bg-green-200 dark:bg-green-900/50 dark:text-green-200 dark:hover:bg-green-900/70"
                >
                  Resolve
                </button>
                <button
                  :if={@selected_incident.status in [:open, :acknowledged]}
                  phx-click="update_status"
                  phx-value-id={@selected_incident.id}
                  phx-value-status="ignored"
                  class="px-4 py-2 text-sm font-medium text-gray-600 bg-gray-100 rounded-lg hover:bg-gray-200 dark:bg-gray-700 dark:text-gray-300 dark:hover:bg-gray-600"
                >
                  Ignore
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ── Components ─────────────────────────────────────────────────

  defp stat_card(assigns) do
    color_classes = %{
      "red" => "text-red-600 dark:text-red-400",
      "yellow" => "text-yellow-600 dark:text-yellow-400",
      "green" => "text-green-600 dark:text-green-400",
      "blue" => "text-blue-600 dark:text-blue-400"
    }

    assigns = assign(assigns, :color_class, Map.get(color_classes, assigns.color, ""))

    ~H"""
    <div class="p-4 bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-lg">
      <p class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">{@label}</p>
      <p class={"text-2xl font-bold #{@color_class}"}>{@value}</p>
    </div>
    """
  end

  defp severity_badge(assigns) do
    ~H"""
    <span class={"inline-flex items-center px-2 py-0.5 text-xs font-medium rounded-full #{severity_badge_class(@severity)}"}>
      {@severity}: {@count}
    </span>
    """
  end

  defp severity_pill(assigns) do
    ~H"""
    <span class={"inline-flex items-center px-2 py-0.5 text-xs font-medium rounded-full #{severity_badge_class(@severity)}"}>
      {@severity}
    </span>
    """
  end

  defp source_pill(assigns) do
    ~H"""
    <span class="inline-flex items-center px-2 py-0.5 text-xs font-medium text-blue-800 bg-blue-100 rounded-full dark:bg-blue-900 dark:text-blue-300">
      {format_source(@source)}
    </span>
    """
  end

  defp status_badge(assigns) do
    ~H"""
    <span class={"inline-flex items-center px-2 py-0.5 text-xs font-medium rounded-full #{status_badge_class(@status)}"}>
      {@status}
    </span>
    """
  end

  # ── Helpers ────────────────────────────────────────────────────

  @spec severity_badge_class(atom()) :: String.t()
  defp severity_badge_class(:critical), do: "text-red-800 bg-red-100 dark:bg-red-900 dark:text-red-300"
  defp severity_badge_class(:high), do: "text-orange-800 bg-orange-100 dark:bg-orange-900 dark:text-orange-300"
  defp severity_badge_class(:medium), do: "text-yellow-800 bg-yellow-100 dark:bg-yellow-900 dark:text-yellow-300"
  defp severity_badge_class(:low), do: "text-gray-800 bg-gray-100 dark:bg-gray-700 dark:text-gray-300"
  defp severity_badge_class(:noisy), do: "text-gray-600 bg-gray-50 dark:bg-gray-800 dark:text-gray-400"
  defp severity_badge_class(_), do: "text-gray-800 bg-gray-100 dark:bg-gray-700 dark:text-gray-300"

  @spec status_badge_class(atom()) :: String.t()
  defp status_badge_class(:open), do: "text-red-800 bg-red-100 dark:bg-red-900 dark:text-red-300"
  defp status_badge_class(:acknowledged), do: "text-yellow-800 bg-yellow-100 dark:bg-yellow-900 dark:text-yellow-300"
  defp status_badge_class(:resolved), do: "text-green-800 bg-green-100 dark:bg-green-900 dark:text-green-300"
  defp status_badge_class(:ignored), do: "text-gray-600 bg-gray-50 dark:bg-gray-800 dark:text-gray-400"
  defp status_badge_class(_), do: "text-gray-800 bg-gray-100 dark:bg-gray-700 dark:text-gray-300"

  @spec incident_border_class(atom()) :: String.t()
  defp incident_border_class(:critical), do: "border-red-300 dark:border-red-700 bg-red-50/50 dark:bg-red-900/10"
  defp incident_border_class(:high), do: "border-orange-300 dark:border-orange-700"
  defp incident_border_class(:medium), do: "border-yellow-300 dark:border-yellow-700"
  defp incident_border_class(_), do: "border-gray-200 dark:border-gray-700"

  @spec format_source(atom()) :: String.t()
  defp format_source(:frontend_js), do: "JS"
  defp format_source(:service_worker), do: "SW"
  defp format_source(:ui_wiring), do: "UI"
  defp format_source(:backend_surface), do: "Backend"
  defp format_source(source), do: source |> to_string() |> String.replace("_", " ")

  @spec format_time(DateTime.t() | nil) :: String.t()
  defp format_time(nil), do: "N/A"

  defp format_time(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_time(_), do: "N/A"

  @spec safe_atom(String.t(), [atom()]) :: atom()
  defp safe_atom(value, allowed) do
    atom = String.to_existing_atom(value)
    if atom in allowed, do: atom, else: List.first(allowed)
  rescue
    ArgumentError -> List.first(allowed)
  end

  @spec current_filters(Socket.t()) :: map()
  defp current_filters(socket) do
    build_filters(socket, %{})
  end

  @spec build_filters(Socket.t(), keyword() | map()) :: map()
  defp build_filters(socket, overrides) do
    overrides = Map.new(overrides)

    base = %{
      status: Map.get(overrides, :status, socket.assigns.filter_status),
      severity: Map.get(overrides, :severity, socket.assigns.filter_severity),
      source: Map.get(overrides, :source, socket.assigns.filter_source),
      search: Map.get(overrides, :search, socket.assigns.search_query),
      limit: 50
    }

    base
    |> maybe_drop(:status, :all)
    |> maybe_drop(:severity, :all)
    |> maybe_drop(:source, :all)
    |> maybe_drop(:search, "")
  end

  @spec maybe_drop(map(), atom(), term()) :: map()
  defp maybe_drop(map, key, drop_value) do
    if Map.get(map, key) == drop_value, do: Map.delete(map, key), else: map
  end

  @spec maybe_flash_new_incident(Socket.t(), map()) :: Socket.t()
  defp maybe_flash_new_incident(socket, %{type: :new, incident: incident}) do
    if incident.severity in [:critical, :high] do
      put_flash(
        socket,
        :error,
        "New #{incident.severity} incident: #{String.slice(incident.sample_message || "", 0, 80)}"
      )
    else
      socket
    end
  end

  defp maybe_flash_new_incident(socket, _), do: socket

  @spec safe_summary_stats() :: map()
  defp safe_summary_stats do
    ErrorIntelligence.summary_stats()
  rescue
    _e -> %{total_open: 0, total_acknowledged: 0, total_resolved_24h: 0, events_24h: 0}
  end

  @spec safe_severity_counts() :: map()
  defp safe_severity_counts do
    ErrorIntelligence.incident_counts_by_severity()
  rescue
    _e -> %{}
  end

  @spec safe_source_counts() :: map()
  defp safe_source_counts do
    ErrorIntelligence.incident_counts_by_source()
  rescue
    _e -> %{}
  end
end
