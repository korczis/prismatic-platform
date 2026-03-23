# TACH:PROPERTY_OK - LiveView module with side-effects, not a pure function module
# DOCS:NO_DOC_OK - Phoenix LiveView callbacks (mount/render/handle_*) are self-documenting
# OTEL:NO_LOGGING_OK - This IS the logging/error observability UI itself
# KNOW:INTERNAL - Admin-only infrastructure UI, no external knowledge coverage needed
defmodule PrismaticWeb.Admin.ErrorFeedLive do
  @moduledoc """
  Real-time error feed dashboard with pattern tracking.

  Subscribes to ErrorLedger PubSub broadcasts and PatternTracker updates
  to provide immediate visibility into system errors as they happen.

  ## Features

  - Real-time error stream (PubSub "errors" topic)
  - Error pattern deduplication and counting
  - New pattern highlighting (never-before-seen errors)
  - Severity-based filtering
  - Summary statistics (total patterns, errors/5min, new patterns)
  - Pause/resume stream

  ## Integration

  Connects to:
  - `Prismatic.ErrorLedger.LoggerBackend` (error source)
  - `Prismatic.ErrorLedger.PatternTracker` (pattern analysis)
  - `Prismatic.HealthMonitor` (health status)
  """

  use PrismaticWeb, :live_view

  alias Prismatic.ErrorLedger.PatternTracker

  @max_feed_entries 100

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      PrismaticWeb.Endpoint.subscribe("errors")
      PrismaticWeb.Endpoint.subscribe("error_patterns")
      PrismaticWeb.Endpoint.subscribe("health_monitor")

      :timer.send_interval(5_000, self(), :refresh_summary)
    end

    {:ok, summary} = PatternTracker.summary()
    {:ok, patterns} = PatternTracker.recent_patterns(minutes: 60)

    {:ok,
     socket
     |> assign(:page_title, "Error Feed")
     |> assign(:feed, [])
     |> assign(:patterns, patterns)
     |> assign(:summary, summary)
     |> assign(:paused, false)
     |> assign(:filter_level, :all)
     |> assign(:health_status, :unknown)
     |> assign(:show_patterns, true)}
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
      end

    {:noreply, assign(socket, :filter_level, filter)}
  end

  def handle_event("toggle_patterns", _params, socket) do
    {:noreply, assign(socket, :show_patterns, !socket.assigns.show_patterns)}
  end

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{topic: "errors", event: "new_error", payload: event}, socket) do
    if socket.assigns.paused do
      {:noreply, socket}
    else
      entry = %{
        id: Map.get(event, :id, System.unique_integer([:positive])),
        level: Map.get(event, :level, :error),
        message: to_string(Map.get(event, :message, "")),
        component: Map.get(event, :component, "unknown"),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        node: Map.get(event, :node, node())
      }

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

    {:noreply, assign(socket, :health_status, status)}
  end

  def handle_info(:refresh_summary, socket) do
    {:ok, summary} = PatternTracker.summary()
    {:ok, patterns} = PatternTracker.recent_patterns(minutes: 60)

    {:noreply,
     socket
     |> assign(:summary, summary)
     |> assign(:patterns, patterns)}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  defp filtered_feed(feed, :all), do: feed
  defp filtered_feed(feed, level), do: Enum.filter(feed, &(&1.level == level))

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

      <%!-- Summary Cards --%>
      <div class="mb-6 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="text-sm text-gray-400 mb-1">Error Patterns</div>
          <div class="text-2xl font-bold text-blue-400">{@summary.total_patterns}</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="text-sm text-gray-400 mb-1">Total Errors</div>
          <div class="text-2xl font-bold text-red-400">{@summary.total_errors}</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="text-sm text-gray-400 mb-1">Errors (5min)</div>
          <div class="text-2xl font-bold text-yellow-400">{@summary.errors_last_5min}</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="text-sm text-gray-400 mb-1">New Patterns</div>
          <div class={"text-2xl font-bold #{if @summary.new_patterns > 0, do: "text-red-500 animate-pulse", else: "text-green-400"}"}>
            {@summary.new_patterns}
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
              </div>
            </div>

            <div class="max-h-[600px] overflow-y-auto">
              <%= if Enum.empty?(filtered_feed(@feed, @filter_level)) do %>
                <div class="p-8 text-center text-gray-500">
                  <%= if @paused do %>
                    Stream paused. Click Resume to continue.
                  <% else %>
                    Waiting for errors... (this is good)
                  <% end %>
                </div>
              <% else %>
                <div class="divide-y divide-white/5">
                  <%= for entry <- filtered_feed(@feed, @filter_level) do %>
                    <div class={"px-4 py-3 hover:bg-white/[0.02] #{entry_bg_class(entry.level)}"}>
                      <div class="flex items-start justify-between">
                        <div class="flex items-center gap-2 min-w-0">
                          <span class={"inline-flex items-center px-2 py-0.5 rounded text-xs font-medium #{level_badge_class(entry.level)}"}>
                            {entry.level}
                          </span>
                          <span class="text-xs text-gray-500 font-mono">
                            {Calendar.strftime(entry.timestamp, "%H:%M:%S")}
                          </span>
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

        <%!-- Pattern Sidebar (1/3 width) --%>
        <div>
          <div class="bg-white/[0.03] rounded-lg overflow-hidden">
            <div class="px-4 py-3 border-b border-white/5 flex items-center justify-between">
              <h2 class="text-lg font-semibold text-white">Error Patterns</h2>
              <button
                phx-click="toggle_patterns"
                class="text-xs text-gray-400 hover:text-white"
              >
                {if @show_patterns, do: "Hide", else: "Show"}
              </button>
            </div>

            <%= if @show_patterns do %>
              <div class="max-h-[600px] overflow-y-auto">
                <%= if Enum.empty?(@patterns) do %>
                  <div class="p-6 text-center text-gray-500">
                    No patterns tracked yet
                  </div>
                <% else %>
                  <div class="divide-y divide-white/5">
                    <%= for pattern <- @patterns do %>
                      <div class={"px-4 py-3 #{if pattern.is_new, do: "bg-red-500/10 border-l-2 border-red-500", else: ""}"}>
                        <div class="flex items-center justify-between">
                          <span class={"text-xs font-medium #{level_badge_class(pattern.level)} px-2 py-0.5 rounded"}>
                            {pattern.level}
                          </span>
                          <div class="flex items-center gap-2">
                            <%= if pattern.is_new do %>
                              <span class="text-xs text-red-400 font-bold animate-pulse">NEW</span>
                            <% end %>
                            <span class="text-sm font-bold text-white">
                              {pattern.count}x
                            </span>
                          </div>
                        </div>
                        <p class="mt-1 text-xs text-gray-400 font-mono truncate" title={pattern.key}>
                          {pattern.module}
                        </p>
                        <p class="mt-0.5 text-xs text-gray-500 truncate" title={pattern.reason_prefix}>
                          {String.slice(pattern.reason_prefix, 0, 80)}
                        </p>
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
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp level_badge_class(:error), do: "bg-red-500/10 text-red-300"
  defp level_badge_class(:warning), do: "bg-yellow-500/10 text-yellow-300"
  defp level_badge_class(:info), do: "bg-blue-500/10 text-blue-300"
  defp level_badge_class(_), do: "bg-gray-500/10 text-gray-300"

  defp entry_bg_class(:error), do: "border-l-2 border-red-500/50"
  defp entry_bg_class(:warning), do: "border-l-2 border-yellow-500/50"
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
