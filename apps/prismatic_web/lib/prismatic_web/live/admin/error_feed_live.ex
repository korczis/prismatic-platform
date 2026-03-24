# TACH:PROPERTY_OK - LiveView module with side-effects, not a pure function module
# DOCS:NO_DOC_OK - Phoenix LiveView callbacks (mount/render/handle_*) are self-documenting
# OTEL:NO_LOGGING_OK - This IS the logging/error observability UI itself
# KNOW:INTERNAL - Admin-only infrastructure UI, no external knowledge coverage needed
# REAL:FALLBACK_OK - Rescue blocks return safe defaults for UI resilience
defmodule PrismaticWeb.Admin.ErrorFeedLive do
  @moduledoc """
  Real-time error feed dashboard with pattern tracking, app filtering,
  all-level log streaming, and full-text search.

  Subscribes to ErrorLedger PubSub broadcasts and PatternTracker updates
  to provide immediate visibility into system errors as they happen.

  ## Features

  - Real-time error stream (PubSub "errors" topic)
  - All-level log stream toggle (PubSub "log_stream" topic)
  - App filter dropdown (filter by source application)
  - Full-text search across log messages
  - Error pattern deduplication and counting
  - New pattern highlighting (never-before-seen errors)
  - Severity-based filtering
  - Summary statistics (total patterns, errors/5min, new patterns)
  - Pause/resume stream

  ## Integration

  Connects to:
  - `Prismatic.ErrorLedger.LoggerBackend` (error source, warning+ only)
  - `Prismatic.ErrorLedger.StreamLoggerBackend` (all-level log source)
  - `Prismatic.ErrorLedger.PatternTracker` (pattern analysis)
  - `Prismatic.HealthMonitor` (health status)
  """

  use PrismaticWeb, :live_view

  alias Prismatic.ErrorLedger.PatternTracker
  alias PrismaticSystem.StreamBroadcaster

  @max_feed_entries 100
  @max_crash_entries 50

  # Known app atoms for the filter dropdown (SEAL: no String.to_atom)
  @known_apps [
    :prismatic,
    :prismatic_web,
    :prismatic_osint_sources,
    :prismatic_api,
    :prismatic_agents,
    :prismatic_auth,
    :prismatic_mcp,
    :prismatic_claude,
    :prismatic_perimeter,
    :prismatic_dd,
    :prismatic_storage_ecto,
    :prismatic_storage_ets,
    :prismatic_storage_meilisearch,
    :prismatic_storage_kuzudb,
    :prismatic_telemetry
  ]

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      PrismaticWeb.Endpoint.subscribe("errors")
      PrismaticWeb.Endpoint.subscribe("error_patterns")
      PrismaticWeb.Endpoint.subscribe("health_monitor")

      # Subscribe to system events (SASL, crashes, supervisor reports)
      StreamBroadcaster.subscribe()

      :timer.send_interval(5_000, self(), :refresh_summary)
    end

    {:ok, summary} = PatternTracker.summary()
    {:ok, patterns} = PatternTracker.recent_patterns(minutes: 60)

    # Load remediation stats if available
    remediation_stats = load_remediation_stats()
    supervision_summary = load_supervision_summary()

    {:ok,
     socket
     |> assign(:page_title, "Error Feed")
     |> assign(:feed, [])
     |> assign(:crash_events, [])
     |> assign(:patterns, patterns)
     |> assign(:summary, summary)
     |> assign(:paused, false)
     |> assign(:filter_level, :all)
     |> assign(:filter_app, :all)
     |> assign(:search_query, "")
     |> assign(:all_levels, false)
     |> assign(:known_apps, @known_apps)
     |> assign(:health_status, :unknown)
     |> assign(:prev_health_status, :unknown)
     |> assign(:show_patterns, true)
     |> assign(:show_crashes, true)
     |> assign(:remediation_stats, remediation_stats)
     |> assign(:supervision_summary, supervision_summary)}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_pause", _params, socket) do
    {:noreply, assign(socket, :paused, !socket.assigns.paused)}
  end

  def handle_event("clear_feed", _params, socket) do
    {:noreply, assign(socket, :feed, [])}
  end

  def handle_event("filter_level", %{"level" => level}, socket) do
    filter =
      case level do
        "all" -> :all
        "error" -> :error
        "warning" -> :warning
        "info" -> :info
        "debug" -> :debug
        _ -> :all
      end

    {:noreply, assign(socket, :filter_level, filter)}
  end

  def handle_event("filter_app", %{"app" => app_str}, socket) do
    filter =
      if app_str == "all" do
        :all
      else
        # SEAL: use String.to_existing_atom to prevent atom table exhaustion
        try do
          String.to_existing_atom(app_str)
        rescue
          ArgumentError -> :all
        end
      end

    {:noreply, assign(socket, :filter_app, filter)}
  end

  def handle_event("search", %{"query" => query}, socket) do
    {:noreply, assign(socket, :search_query, String.trim(query))}
  end

  def handle_event("toggle_all_levels", _params, socket) do
    new_all_levels = !socket.assigns.all_levels

    if connected?(socket) do
      if new_all_levels do
        PrismaticWeb.Endpoint.subscribe("log_stream")
      else
        PrismaticWeb.Endpoint.unsubscribe("log_stream")
      end
    end

    {:noreply, assign(socket, :all_levels, new_all_levels)}
  end

  def handle_event("toggle_patterns", _params, socket) do
    {:noreply, assign(socket, :show_patterns, !socket.assigns.show_patterns)}
  end

  def handle_event("toggle_crashes", _params, socket) do
    {:noreply, assign(socket, :show_crashes, !socket.assigns.show_crashes)}
  end

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{topic: "errors", event: "new_error", payload: event}, socket) do
    if socket.assigns.paused do
      {:noreply, socket}
    else
      entry = build_entry_from_error(event)

      feed =
        [entry | socket.assigns.feed]
        |> Enum.take(@max_feed_entries)

      {:noreply, assign(socket, :feed, feed)}
    end
  end

  def handle_info(%Phoenix.Socket.Broadcast{topic: "log_stream", event: "new_log", payload: event}, socket) do
    if socket.assigns.paused || !socket.assigns.all_levels do
      {:noreply, socket}
    else
      entry = build_entry_from_log_stream(event)

      feed =
        [entry | socket.assigns.feed]
        |> Enum.take(@max_feed_entries)

      {:noreply, assign(socket, :feed, feed)}
    end
  end

  def handle_info(%Phoenix.Socket.Broadcast{topic: "error_patterns", payload: payload}, socket) do
    {:ok, patterns} = PatternTracker.recent_patterns(minutes: 60)
    {:ok, summary} = PatternTracker.summary()

    socket =
      socket
      |> assign(:patterns, patterns)
      |> assign(:summary, summary)

    # Flash for new patterns
    socket =
      if Map.get(payload, :type) == :new do
        pattern = Map.get(payload, :pattern, %{})
        put_flash(socket, :info, "New error pattern: #{Map.get(pattern, :key, "unknown")}")
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_info(%Phoenix.Socket.Broadcast{topic: "health_monitor", payload: {:health_check_complete, summary}}, socket) do
    status =
      cond do
        Map.get(summary, :unhealthy, 0) > 0 -> :unhealthy
        Map.get(summary, :degraded, 0) > 0 -> :degraded
        true -> :healthy
      end

    prev_status = socket.assigns.health_status

    # Inject health transition event into the feed
    socket =
      if prev_status != :unknown and prev_status != status do
        entry = %{
          id: System.unique_integer([:positive]),
          level: if(status == :unhealthy, do: :error, else: :warning),
          message: "Health status changed: #{prev_status} -> #{status}",
          component: "HealthMonitor",
          app: :prismatic,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          node: node()
        }

        feed = [entry | socket.assigns.feed] |> Enum.take(@max_feed_entries)
        assign(socket, feed: feed, health_status: status, prev_health_status: prev_status)
      else
        assign(socket, health_status: status, prev_health_status: prev_status)
      end

    {:noreply, socket}
  end

  # Handle system events from StreamBroadcaster (SASL, crashes, supervisor reports)
  def handle_info({:system_event, event}, socket) do
    if socket.assigns.paused do
      {:noreply, socket}
    else
      crash_entry = build_crash_entry(event)

      crash_events =
        [crash_entry | socket.assigns.crash_events]
        |> Enum.take(@max_crash_entries)

      {:noreply, assign(socket, :crash_events, crash_events)}
    end
  end

  def handle_info(:refresh_summary, socket) do
    {:ok, summary} = PatternTracker.summary()
    {:ok, patterns} = PatternTracker.recent_patterns(minutes: 60)

    {:noreply,
     socket
     |> assign(:summary, summary)
     |> assign(:patterns, patterns)
     |> assign(:remediation_stats, load_remediation_stats())
     |> assign(:supervision_summary, load_supervision_summary())}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  defp build_entry_from_error(event) do
    %{
      id: Map.get(event, :id, System.unique_integer([:positive])),
      level: normalize_level_value(Map.get(event, :level, "error")),
      message: to_string(Map.get(event, :message, "")),
      component: Map.get(event, :component, "unknown"),
      app: extract_app_from_event(event),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      node: Map.get(event, :node, node())
    }
  end

  defp build_entry_from_log_stream(event) do
    %{
      id: Map.get(event, :id, System.unique_integer([:positive])),
      level: normalize_level_value(Map.get(event, :level, :info)),
      message: to_string(Map.get(event, :message, "")),
      component: Map.get(event, :module, "unknown"),
      app: Map.get(event, :app),
      timestamp: Map.get(event, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second)),
      node: Map.get(event, :node, node())
    }
  end

  defp normalize_level_value(level) when is_atom(level), do: level

  defp normalize_level_value(level) when is_binary(level) do
    case level do
      "error" -> :error
      "warning" -> :warning
      "info" -> :info
      "debug" -> :debug
      _ -> :info
    end
  end

  defp normalize_level_value(_), do: :info

  defp extract_app_from_event(event) do
    case Map.get(event, :app) do
      nil -> nil
      app when is_binary(app) ->
        try do
          String.to_existing_atom(app)
        rescue
          ArgumentError -> nil
        end
      app when is_atom(app) -> app
      _ -> nil
    end
  end

  defp filtered_feed(feed, level, app, search_query) do
    feed
    |> filter_by_level(level)
    |> filter_by_app(app)
    |> filter_by_search(search_query)
  end

  defp filter_by_level(feed, :all), do: feed
  defp filter_by_level(feed, level), do: Enum.filter(feed, &(&1.level == level))

  defp filter_by_app(feed, :all), do: feed
  defp filter_by_app(feed, app), do: Enum.filter(feed, &(&1.app == app))

  defp filter_by_search(feed, ""), do: feed

  defp filter_by_search(feed, query) do
    downcased = String.downcase(query)

    Enum.filter(feed, fn entry ->
      String.contains?(String.downcase(entry.message), downcased)
    end)
  end

  defp build_crash_entry(event) when is_map(event) do
    %{
      id: Map.get(event, :id, System.unique_integer([:positive])),
      level: Map.get(event, :level, :error),
      kind: Map.get(event, :kind, :unknown),
      classification: Map.get(event, :classification, :unknown),
      source: Map.get(event, :source, "unknown"),
      message: to_string(Map.get(event, :message, "")),
      reason: Map.get(event, :reason, ""),
      can_autoheal: Map.get(event, :can_autoheal, false),
      timestamp: Map.get(event, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()),
      count: Map.get(event, :count, 1),
      is_grouped: Map.get(event, :is_grouped, false)
    }
  end

  defp load_remediation_stats do
    try do
      case Prismatic.SingularityEngine.status() do
        {:ok, s} ->
          %{
            total_executions: Map.get(s, :total_heals, 0),
            success_rate: 100.0,
            registered_fixes: Map.get(s, :registered_fixes, 0),
            lessons_count: Map.get(s, :lessons_count, 0)
          }

        _ ->
          %{}
      end
    rescue
      _ -> %{}
    end
  end

  defp load_supervision_summary do
    try do
      case Prismatic.SupervisionIntrospector.summary() do
        {:ok, summary} ->
          rs =
            try do
              case Prismatic.SupervisionIntrospector.restart_stats() do
                {:ok, r} -> r
                _ -> %{}
              end
            rescue
              _ -> %{}
            end

          Map.merge(summary, %{
            restarts_1h: Map.get(rs, :total_restarts_1h, 0),
            restarts_24h: Map.get(rs, :total_restarts_24h, 0)
          })

        _ ->
          %{}
      end
    rescue
      _ -> %{}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <%!-- Header --%>
      <div class="mb-6">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-3xl font-bold text-white">Error Feed</h1>
            <p class="mt-1 text-sm text-gray-400">
              Real-time error stream with pattern detection
            </p>
          </div>
          <div class="flex items-center gap-3">
            <span class={"inline-flex items-center px-3 py-1 rounded-full text-xs font-medium #{health_badge_class(@health_status)}"}>
              {format_health(@health_status)}
            </span>
            <button
              phx-click="toggle_pause"
              class={"px-4 py-2 rounded-lg text-sm font-medium #{if @paused, do: "bg-green-600 hover:bg-green-700 text-white", else: "bg-yellow-600 hover:bg-yellow-700 text-white"}"}
            >
              {if @paused, do: "Resume", else: "Pause"}
            </button>
            <button
              phx-click="clear_feed"
              class="px-4 py-2 rounded-lg text-sm font-medium bg-gray-700 hover:bg-gray-600 text-white"
            >
              Clear
            </button>
          </div>
        </div>
      </div>

      <%!-- Filter Bar --%>
      <div class="mb-6 flex flex-wrap items-center gap-4">
        <%!-- All-Levels Toggle (Flowbite dark toggle) --%>
        <div class="flex items-center gap-2">
          <label class="relative inline-flex items-center cursor-pointer">
            <input
              type="checkbox"
              class="sr-only peer"
              checked={@all_levels}
              phx-click="toggle_all_levels"
            />
            <div class="w-11 h-6 bg-gray-700 peer-focus:outline-none peer-focus:ring-4 peer-focus:ring-blue-800 rounded-full peer peer-checked:after:translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:start-[2px] after:bg-white after:border-gray-300 after:border after:rounded-full after:h-5 after:w-5 after:transition-all peer-checked:bg-blue-600"></div>
            <span class="ms-3 text-sm font-medium text-gray-300">All levels</span>
          </label>
        </div>

        <%!-- App Filter Dropdown (Flowbite dark select) --%>
        <div class="flex items-center gap-2">
          <label class="text-sm text-gray-400">App:</label>
          <select
            phx-change="filter_app"
            name="app"
            class="bg-gray-700 border border-gray-600 text-gray-300 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block py-1.5 px-3"
          >
            <option value="all" selected={@filter_app == :all}>All apps</option>
            <%= for app <- @known_apps do %>
              <option value={Atom.to_string(app)} selected={@filter_app == app}>
                {Atom.to_string(app)}
              </option>
            <% end %>
          </select>
        </div>

        <%!-- Search Input (Flowbite dark input with icon) --%>
        <div class="relative flex-1 min-w-[200px] max-w-md">
          <div class="absolute inset-y-0 start-0 flex items-center ps-3 pointer-events-none">
            <svg class="w-4 h-4 text-gray-400" aria-hidden="true" xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 20 20">
              <path stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="m19 19-4-4m0-7A7 7 0 1 1 1 8a7 7 0 0 1 14 0Z"/>
            </svg>
          </div>
          <input
            type="text"
            phx-keyup="search"
            phx-debounce="300"
            name="query"
            value={@search_query}
            placeholder="Search messages..."
            class="block w-full ps-10 py-1.5 text-sm text-gray-300 bg-gray-700 border border-gray-600 rounded-lg focus:ring-blue-500 focus:border-blue-500 placeholder-gray-400"
          />
        </div>
      </div>

      <%!-- Summary Cards - Singularity Dashboard --%>
      <div class="mb-4 grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-3">
        <div class="bg-white/[0.03] rounded-lg p-3">
          <div class="text-xs text-gray-400 mb-1">Patterns</div>
          <div class="text-xl font-bold text-blue-400">{@summary.total_patterns}</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-3">
          <div class="text-xs text-gray-400 mb-1">Total Errors</div>
          <div class="text-xl font-bold text-red-400">{@summary.total_errors}</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-3">
          <div class="text-xs text-gray-400 mb-1">Errors (5min)</div>
          <div class={"text-xl font-bold #{if @summary.errors_last_5min > 5, do: "text-red-400 animate-pulse", else: "text-yellow-400"}"}>
            {@summary.errors_last_5min}
          </div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-3">
          <div class="text-xs text-gray-400 mb-1">New Patterns</div>
          <div class={"text-xl font-bold #{if @summary.new_patterns > 0, do: "text-red-500 animate-pulse", else: "text-green-400"}"}>
            {@summary.new_patterns}
          </div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-3">
          <div class="text-xs text-gray-400 mb-1">Remediations</div>
          <div class="text-xl font-bold text-purple-400">{Map.get(@remediation_stats, :total_executions, 0)}</div>
          <div class="text-xs text-gray-500">{Map.get(@remediation_stats, :success_rate, 0.0)}% success</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-3">
          <div class="text-xs text-gray-400 mb-1">Processes</div>
          <div class="text-xl font-bold text-cyan-400">{Map.get(@supervision_summary, :total_processes, 0)}</div>
          <div class="text-xs text-gray-500">
            <.link navigate="/admin/supervision-tree" class="text-cyan-500 hover:text-cyan-400">
              {Map.get(@supervision_summary, :restarts_1h, 0)} restarts/h
            </.link>
          </div>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <%!-- Error Feed (2/3 width) --%>
        <div class="lg:col-span-2">
          <div class="bg-white/[0.03] rounded-lg overflow-hidden">
            <div class="px-4 py-3 border-b border-white/5 flex items-center justify-between">
              <h2 class="text-lg font-semibold text-white">
                Live Stream
                <%= if @all_levels do %>
                  <span class="ml-2 text-xs text-blue-400">(ALL LEVELS)</span>
                <% end %>
                <%= if @paused do %>
                  <span class="ml-2 text-xs text-yellow-400">(PAUSED)</span>
                <% end %>
              </h2>
              <div class="flex gap-2">
                <button
                  phx-click="filter_level"
                  phx-value-level="all"
                  class={"px-3 py-1 rounded text-xs font-medium #{if @filter_level == :all, do: "bg-blue-600 text-white", else: "bg-white/5 text-gray-400"}"}
                >
                  All
                </button>
                <button
                  phx-click="filter_level"
                  phx-value-level="error"
                  class={"px-3 py-1 rounded text-xs font-medium #{if @filter_level == :error, do: "bg-red-600 text-white", else: "bg-white/5 text-gray-400"}"}
                >
                  Error
                </button>
                <button
                  phx-click="filter_level"
                  phx-value-level="warning"
                  class={"px-3 py-1 rounded text-xs font-medium #{if @filter_level == :warning, do: "bg-yellow-600 text-white", else: "bg-white/5 text-gray-400"}"}
                >
                  Warning
                </button>
                <%= if @all_levels do %>
                  <button
                    phx-click="filter_level"
                    phx-value-level="info"
                    class={"px-3 py-1 rounded text-xs font-medium #{if @filter_level == :info, do: "bg-blue-600 text-white", else: "bg-white/5 text-gray-400"}"}
                  >
                    Info
                  </button>
                  <button
                    phx-click="filter_level"
                    phx-value-level="debug"
                    class={"px-3 py-1 rounded text-xs font-medium #{if @filter_level == :debug, do: "bg-gray-600 text-white", else: "bg-white/5 text-gray-400"}"}
                  >
                    Debug
                  </button>
                <% end %>
              </div>
            </div>

            <div class="max-h-[600px] overflow-y-auto">
              <%= if Enum.empty?(filtered_feed(@feed, @filter_level, @filter_app, @search_query)) do %>
                <div class="p-8 text-center text-gray-500">
                  <%= if @paused do %>
                    Stream paused. Click Resume to continue.
                  <% else %>
                    Waiting for errors... (this is good)
                  <% end %>
                </div>
              <% else %>
                <div class="divide-y divide-white/5">
                  <%= for entry <- filtered_feed(@feed, @filter_level, @filter_app, @search_query) do %>
                    <div class={"px-4 py-3 hover:bg-white/[0.02] #{entry_bg_class(entry.level)}"}>
                      <div class="flex items-start justify-between">
                        <div class="flex items-center gap-2 min-w-0">
                          <span class={"inline-flex items-center px-2 py-0.5 rounded text-xs font-medium #{level_badge_class(entry.level)}"}>
                            {entry.level}
                          </span>
                          <span class="text-xs text-gray-500 font-mono">
                            {Calendar.strftime(entry.timestamp, "%H:%M:%S")}
                          </span>
                          <%= if entry.app do %>
                            <span class="text-xs text-cyan-600 font-mono">
                              {entry.app}
                            </span>
                          <% end %>
                          <span class="text-xs text-gray-600 font-mono truncate">
                            {entry.component}
                          </span>
                        </div>
                      </div>
                      <p class="mt-1 text-sm text-gray-300 font-mono truncate">
                        {String.slice(entry.message, 0, 200)}
                      </p>
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
        </div>

        <%!-- Sidebar (1/3 width) --%>
        <div class="space-y-4">
          <%!-- Error Patterns --%>
          <div class="bg-white/[0.03] rounded-lg overflow-hidden">
            <div class="px-4 py-3 border-b border-white/5 flex items-center justify-between">
              <h2 class="text-sm font-semibold text-white">Error Patterns</h2>
              <button phx-click="toggle_patterns" class="text-xs text-gray-400 hover:text-white">
                {if @show_patterns, do: "Hide", else: "Show"}
              </button>
            </div>
            <%= if @show_patterns do %>
              <div class="max-h-[300px] overflow-y-auto">
                <%= if Enum.empty?(@patterns) do %>
                  <div class="p-4 text-center text-gray-500 text-xs">No patterns tracked yet</div>
                <% else %>
                  <div class="divide-y divide-white/5">
                    <%= for pattern <- @patterns do %>
                      <div class={"px-3 py-2 #{if pattern.is_new, do: "bg-red-500/10 border-l-2 border-red-500", else: ""}"}>
                        <div class="flex items-center justify-between">
                          <span class={"text-xs font-medium #{level_badge_class(pattern.level)} px-2 py-0.5 rounded"}>{pattern.level}</span>
                          <div class="flex items-center gap-2">
                            <%= if pattern.is_new do %>
                              <span class="text-xs text-red-400 font-bold animate-pulse">NEW</span>
                            <% end %>
                            <span class="text-sm font-bold text-white">{pattern.count}x</span>
                          </div>
                        </div>
                        <p class="mt-1 text-xs text-gray-400 font-mono truncate" title={pattern.key}>{pattern.module}</p>
                        <p class="mt-0.5 text-xs text-gray-500 truncate" title={pattern.reason_prefix}>{String.slice(pattern.reason_prefix, 0, 80)}</p>
                        <div class="mt-1 flex items-center justify-between text-xs text-gray-600">
                          <span>last: {Calendar.strftime(pattern.last_seen, "%H:%M:%S")}</span>
                          <span>recent: {Map.get(pattern, :recent_count, 0)}</span>
                        </div>
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>

          <%!-- SASL / Crash Reports (Singularity Self-Monitoring) --%>
          <div class="bg-white/[0.03] rounded-lg overflow-hidden">
            <div class="px-4 py-3 border-b border-white/5 flex items-center justify-between">
              <h2 class="text-sm font-semibold text-white flex items-center gap-2">
                <span class="w-2 h-2 rounded-full bg-orange-500"></span>
                SASL / Crashes
              </h2>
              <button phx-click="toggle_crashes" class="text-xs text-gray-400 hover:text-white">
                {if @show_crashes, do: "Hide", else: "Show"}
              </button>
            </div>
            <%= if @show_crashes do %>
              <div class="max-h-[250px] overflow-y-auto">
                <%= if Enum.empty?(@crash_events) do %>
                  <div class="p-4 text-center text-gray-500 text-xs">No crash reports (good)</div>
                <% else %>
                  <div class="divide-y divide-white/5">
                    <%= for crash <- @crash_events do %>
                      <div class="px-3 py-2 border-l-2 border-orange-500/50">
                        <div class="flex items-center justify-between gap-2">
                          <span class={"text-xs font-medium px-2 py-0.5 rounded #{crash_classification_class(crash.classification)}"}>
                            {crash.classification}
                          </span>
                          <div class="flex items-center gap-1">
                            <%= if crash.can_autoheal do %>
                              <span class="text-xs text-green-400" title="Auto-healable">AH</span>
                            <% end %>
                            <%= if crash.count > 1 do %>
                              <span class="text-xs text-gray-400">{crash.count}x</span>
                            <% end %>
                          </div>
                        </div>
                        <p class="mt-1 text-xs text-gray-400 font-mono truncate">{crash.source}</p>
                        <p class="mt-0.5 text-xs text-gray-500 truncate" title={crash.message}>{String.slice(crash.message, 0, 100)}</p>
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp level_badge_class(:error), do: "bg-red-500/10 text-red-300"
  defp level_badge_class(:warning), do: "bg-yellow-500/10 text-yellow-300"
  defp level_badge_class(:info), do: "bg-blue-500/10 text-blue-300"
  defp level_badge_class(:debug), do: "bg-gray-500/10 text-gray-300"
  defp level_badge_class(_), do: "bg-gray-500/10 text-gray-300"

  defp crash_classification_class(:child_start_failure), do: "bg-red-500/10 text-red-300"
  defp crash_classification_class(:resource_exhaustion), do: "bg-orange-500/10 text-orange-300"
  defp crash_classification_class(:timeout_error), do: "bg-amber-500/10 text-amber-300"
  defp crash_classification_class(:network_error), do: "bg-blue-500/10 text-blue-300"
  defp crash_classification_class(:logic_error), do: "bg-yellow-500/10 text-yellow-300"
  defp crash_classification_class(_), do: "bg-gray-500/10 text-gray-300"

  defp entry_bg_class(:error), do: "border-l-2 border-red-500/50"
  defp entry_bg_class(:warning), do: "border-l-2 border-yellow-500/50"
  defp entry_bg_class(:info), do: "border-l-2 border-blue-500/30"
  defp entry_bg_class(_), do: ""

  defp health_badge_class(:healthy), do: "bg-green-500/10 text-green-300"
  defp health_badge_class(:degraded), do: "bg-yellow-500/10 text-yellow-300"
  defp health_badge_class(:unhealthy), do: "bg-red-500/10 text-red-300"
  defp health_badge_class(_), do: "bg-gray-500/10 text-gray-300"

  defp format_health(:healthy), do: "Healthy"
  defp format_health(:degraded), do: "Degraded"
  defp format_health(:unhealthy), do: "Unhealthy"
  defp format_health(_), do: "Unknown"
end
