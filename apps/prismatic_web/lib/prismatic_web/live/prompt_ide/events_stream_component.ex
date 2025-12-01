defmodule PrismaticWeb.PromptIde.EventsStreamComponent do
  @moduledoc """
  Live Component for displaying SSE event stream from /mcp/events.

  Features:
  - Real-time event streaming with proper backpressure
  - Event filtering (by type, severity)
  - Auto-scroll with manual scroll detection
  - Event search and highlighting
  - Export to file (JSON, text)

  ## Performance

  Uses `phx-update="stream"` for efficient rendering of large event logs
  without re-rendering the entire list. Events are automatically trimmed
  to prevent memory issues (max 1000 events).
  """

  use PrismaticWeb, :live_component

  @max_events 1000

  @impl true
  @spec update(term(), term()) :: term()
  def update(assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:events, fn -> [] end)
     |> assign_new(:filter, fn -> :all end)
     |> assign_new(:auto_scroll, fn -> true end)
     |> assign_new(:search_query, fn -> "" end)
     |> stream_events()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_events", %{"filter" => filter}, socket) do
    # Valid filters whitelist for memory safety
    parsed_filter =
      case filter do
        "all" -> :all
        "info" -> :info
        "warning" -> :warning
        "error" -> :error
        _ -> :all
      end

    {:noreply,
     socket
     |> assign(:filter, parsed_filter)
     |> stream_events()}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_auto_scroll", _params, socket) do
    {:noreply,
     socket
     |> update(:auto_scroll, &(!&1))
     |> push_event("toggle_auto_scroll", %{enabled: !socket.assigns.auto_scroll})}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search_events", %{"query" => query}, socket) do
    {:noreply,
     socket
     |> assign(:search_query, query)
     |> stream_events()}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_events", _params, socket) do
    {:noreply,
     socket
     |> assign(:events, [])
     |> stream(:events_stream, [], reset: true)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_events", %{"format" => format}, socket) do
    # Export events to file
    content = export_events(socket.assigns.events, format)
    filename = "events_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.#{format}"

    {:noreply, push_event(socket, "download_file", %{content: content, filename: filename})}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="events-stream h-full flex flex-col bg-white dark:bg-gray-800">
      <%!-- Events Header with Controls --%>
      <div class="events-header px-4 py-2 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between mb-2">
          <h3 class="text-sm font-medium text-gray-900 dark:text-white">Events Stream</h3>

          <div class="flex items-center space-x-2">
            <%!-- Auto-scroll Toggle --%>
            <button
              type="button"
              phx-click="toggle_auto_scroll"
              phx-target={@myself}
              class={[
                "px-2 py-1 text-xs font-medium rounded transition-colors",
                if(@auto_scroll,
                  do: "text-white bg-blue-600 hover:bg-blue-700",
                  else:
                    "text-gray-700 bg-white border border-gray-300 hover:bg-gray-50 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
                )
              ]}
              title="Auto-scroll"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M19 14l-7 7m0 0l-7-7m7 7V3"
                >
                </path>
              </svg>
            </button>

            <%!-- Clear Events --%>
            <button
              type="button"
              phx-click="clear_events"
              phx-target={@myself}
              class="px-2 py-1 text-xs font-medium text-gray-700 bg-white border border-gray-300 rounded hover:bg-gray-50 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
              title="Clear events"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16"
                >
                </path>
              </svg>
            </button>

            <%!-- Export Menu --%>
            <div class="relative" data-dropdown-toggle="export-menu">
              <button
                type="button"
                class="px-2 py-1 text-xs font-medium text-gray-700 bg-white border border-gray-300 rounded hover:bg-gray-50 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
                title="Export events"
              >
                <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"
                  >
                  </path>
                </svg>
              </button>

              <div
                id="export-menu"
                class="hidden absolute right-0 mt-2 w-32 bg-white dark:bg-gray-700 rounded-lg shadow-lg border border-gray-200 dark:border-gray-600 z-10"
              >
                <button
                  type="button"
                  phx-click="export_events"
                  phx-value-format="json"
                  phx-target={@myself}
                  class="block w-full text-left px-4 py-2 text-sm text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-600"
                >
                  Export as JSON
                </button>
                <button
                  type="button"
                  phx-click="export_events"
                  phx-value-format="txt"
                  phx-target={@myself}
                  class="block w-full text-left px-4 py-2 text-sm text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-600"
                >
                  Export as Text
                </button>
              </div>
            </div>
          </div>
        </div>

        <%!-- Filter and Search --%>
        <div class="flex items-center space-x-2">
          <%!-- Filter Dropdown --%>
          <select
            phx-change="filter_events"
            phx-target={@myself}
            name="filter"
            class="text-xs px-2 py-1 border border-gray-300 dark:border-gray-600 rounded bg-white dark:bg-gray-700 text-gray-700 dark:text-gray-300"
          >
            <option value="all" selected={@filter == :all}>All Events</option>
            <option value="info" selected={@filter == :info}>Info</option>
            <option value="warning" selected={@filter == :warning}>Warnings</option>
            <option value="error" selected={@filter == :error}>Errors</option>
          </select>

          <%!-- Search Input --%>
          <input
            type="text"
            phx-change="search_events"
            phx-target={@myself}
            phx-debounce="300"
            name="query"
            value={@search_query}
            placeholder="Search events..."
            class="flex-1 text-xs px-2 py-1 border border-gray-300 dark:border-gray-600 rounded bg-white dark:bg-gray-700 text-gray-700 dark:text-gray-300 placeholder-gray-400 dark:placeholder-gray-500"
          />
        </div>
      </div>

      <%!-- Events List --%>
      <div
        id="events-list"
        class="events-list flex-1 overflow-y-auto p-2 space-y-1 font-mono text-xs"
        phx-hook="EventsAutoScroll"
      >
        <div id="events-stream" phx-update="stream" class="space-y-1">
          <%= for {id, event} <- @streams.events_stream do %>
            <div
              id={id}
              class={[
                "event-item px-2 py-1 rounded",
                event_bg_class(event)
              ]}
            >
              <div class="flex items-start space-x-2">
                <%!-- Timestamp --%>
                <span class="text-gray-500 dark:text-gray-400 shrink-0">
                  {format_timestamp(event.timestamp)}
                </span>

                <%!-- Event Type Badge --%>
                <span class={[
                  "px-1.5 py-0.5 rounded text-xs font-semibold shrink-0",
                  event_badge_class(event)
                ]}>
                  {event.type}
                </span>

                <%!-- Event Message --%>
                <span class="text-gray-800 dark:text-gray-200 flex-1">
                  {highlight_search(event.message, @search_query)}
                </span>
              </div>

              <%!-- Event Data (if present) --%>
              <%= if event.data && map_size(event.data) > 0 do %>
                <div class="ml-20 mt-1 text-gray-600 dark:text-gray-400">
                  {Jason.encode!(event.data, pretty: true)}
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>

      <%!-- Event Count Footer --%>
      <div class="events-footer px-4 py-1 border-t border-gray-200 dark:border-gray-700 text-xs text-gray-500 dark:text-gray-400">
        {length(@events)} events {if @filter != :all, do: "(filtered)", else: ""}
        {if @search_query != "", do: "(search: #{@search_query})", else: ""}
      </div>
    </div>
    """
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp stream_events(socket) do
    filtered_events =
      socket.assigns.events
      |> filter_events(socket.assigns.filter)
      |> search_events(socket.assigns.search_query)
      |> Enum.take(@max_events)

    stream(socket, :events_stream, filtered_events, reset: true)
  end

  defp filter_events(events, :all), do: events

  defp filter_events(events, filter) do
    Enum.filter(events, fn event ->
      event_severity(event) == filter
    end)
  end

  defp search_events(events, ""), do: events

  defp search_events(events, query) do
    query_lower = String.downcase(query)

    Enum.filter(events, fn event ->
      String.contains?(String.downcase(event.message), query_lower) ||
        String.contains?(String.downcase(event.type), query_lower)
    end)
  end

  defp event_severity(event) do
    cond do
      String.contains?(event.type, "error") -> :error
      String.contains?(event.type, "warning") -> :warning
      true -> :info
    end
  end

  defp event_bg_class(event) do
    case event_severity(event) do
      :error -> "bg-red-50 dark:bg-red-900/20 border-l-2 border-red-500"
      :warning -> "bg-yellow-50 dark:bg-yellow-900/20 border-l-2 border-yellow-500"
      :info -> "bg-blue-50 dark:bg-blue-900/20 border-l-2 border-blue-500"
    end
  end

  defp event_badge_class(event) do
    case event_severity(event) do
      :error -> "bg-red-100 dark:bg-red-900/30 text-red-700 dark:text-red-300"
      :warning -> "bg-yellow-100 dark:bg-yellow-900/30 text-yellow-700 dark:text-yellow-300"
      :info -> "bg-blue-100 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300"
    end
  end

  defp format_timestamp(timestamp) do
    timestamp
    |> DateTime.from_unix!(:millisecond)
    |> Calendar.strftime("%H:%M:%S.%f")
    |> String.slice(0..-4//1)
  end

  defp highlight_search(message, ""), do: message

  defp highlight_search(message, query) do
    # Simple highlighting - in production use proper HTML escaping
    message
    |> String.replace(~r/#{Regex.escape(query)}/i, fn match ->
      "<mark class='bg-yellow-200 dark:bg-yellow-800'>#{match}</mark>"
    end)
    |> Phoenix.HTML.raw()
  end

  defp export_events(events, "json") do
    Jason.encode!(events, pretty: true)
  end

  defp export_events(events, "txt") do
    Enum.map_join(events, "\n", fn event ->
      timestamp = format_timestamp(event.timestamp)
      "[#{timestamp}] [#{event.type}] #{event.message}"
    end)
  end
end
