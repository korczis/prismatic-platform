defmodule PrismaticWeb.Mcp.EventsLive do
  @moduledoc """
  MCP Real-Time Event Stream Dashboard.

  Provides comprehensive interface for MCP event monitoring:
  - Real-time event stream via Phoenix PubSub
  - Event filtering by type and priority
  - Event search and filtering
  - Pause/resume stream capability
  - Export event logs
  """

  use PrismaticWeb, :live_view

  require Logger

  @max_events 100

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to all MCP event topics
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:executions")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:tools")
    end

    socket =
      socket
      |> assign(:page_title, "MCP Events")
      |> assign(:filter_type, "all")
      |> assign(:filter_priority, "all")
      |> assign(:search, "")
      |> assign(:paused, false)
      |> assign(:events, [])
      |> assign(:filtered_events, [])

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    filter_type = Map.get(params, "type", "all")
    filter_priority = Map.get(params, "priority", "all")
    search = Map.get(params, "search", "")

    socket =
      socket
      |> assign(:filter_type, filter_type)
      |> assign(:filter_priority, filter_priority)
      |> assign(:search, search)
      |> apply_filters()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_type", %{"type" => type}, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp/events?type=#{type}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_priority", %{"priority" => priority}, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp/events?priority=#{priority}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"search" => search}, socket) do
    {:noreply,
     socket
     |> assign(:search, search)
     |> apply_filters()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_pause", _params, socket) do
    paused = !socket.assigns.paused

    {:noreply,
     socket
     |> assign(:paused, paused)
     |> put_flash(:info, if(paused, do: "Stream paused", else: "Stream resumed"))}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_events", _params, socket) do
    {:noreply,
     socket
     |> assign(:events, [])
     |> apply_filters()
     |> put_flash(:info, "Events cleared")}
  end

  @impl true
  def handle_info(event, socket) when is_tuple(event) do
    # Handle MCP PubSub events
    if socket.assigns.paused do
      {:noreply, socket}
    else
      event_data = create_event_from_pubsub(event)
      handle_new_event(socket, event_data)
    end
  end

  defp handle_new_event(socket, event) do
    events = [event | socket.assigns.events]
    # Keep only last @max_events
    events = Enum.take(events, @max_events)

    {:noreply,
     socket
     |> assign(:events, events)
     |> apply_filters()}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">MCP Event Stream</h1>
          <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
            Real-time event monitoring from all MCP servers
          </p>
        </div>

        <div class="flex items-center space-x-3">
          <!-- Pause/Resume Button -->
          <button
            phx-click="toggle_pause"
            class={[
              "px-4 py-2 text-sm font-medium rounded-lg focus:outline-none focus:ring-2",
              if(@paused,
                do: "text-white bg-green-600 hover:bg-green-700 focus:ring-green-500",
                else: "text-white bg-yellow-600 hover:bg-yellow-700 focus:ring-yellow-500"
              )
            ]}
          >
            {if @paused, do: "▶ Resume", else: "⏸ Pause"}
          </button>
          <!-- Clear Button -->
          <button
            phx-click="clear_events"
            class="px-4 py-2 text-sm font-medium text-white bg-red-600 hover:bg-red-700 rounded-lg focus:outline-none focus:ring-2 focus:ring-red-500"
          >
            Clear
          </button>
          <!-- Event Count Badge -->
          <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
            {length(@events)} events
          </span>
        </div>
      </div>
      
    <!-- Filters -->
      <div class="flex flex-col sm:flex-row gap-4">
        <!-- Type Filter -->
        <div class="flex-1">
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Event Type
          </label>
          <select
            phx-change="filter_type"
            name="type"
            class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Types</option>
            <option value="system">System</option>
            <option value="agent">Agent</option>
            <option value="coordination">Coordination</option>
            <option value="execution">Execution</option>
            <option value="tool">Tool</option>
          </select>
        </div>
        
    <!-- Priority Filter -->
        <div class="flex-1">
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Priority
          </label>
          <select
            phx-change="filter_priority"
            name="priority"
            class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Priorities</option>
            <option value="critical">Critical</option>
            <option value="high">High</option>
            <option value="normal">Normal</option>
            <option value="low">Low</option>
          </select>
        </div>
        
    <!-- Search -->
        <div class="flex-1">
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Search Events
          </label>
          <input
            type="text"
            phx-change="search"
            phx-debounce="300"
            name="search"
            value={@search}
            placeholder="Search by message or data..."
            class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-indigo-500 focus:border-indigo-500"
          />
        </div>
      </div>
      
    <!-- Event Stream -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="max-h-[600px] overflow-y-auto">
          <%= if Enum.empty?(@filtered_events) do %>
            <div class="text-center py-12">
              <p class="text-gray-500 dark:text-gray-400">
                {if @paused, do: "Stream paused", else: "Waiting for events..."}
              </p>
            </div>
          <% else %>
            <div class="divide-y divide-gray-200 dark:divide-gray-700">
              <%= for event <- @filtered_events do %>
                <div class="p-4 hover:bg-gray-50 dark:hover:bg-gray-700">
                  <div class="flex items-start justify-between mb-2">
                    <div class="flex items-center space-x-3">
                      {render_priority_badge(event.priority)}
                      <span class="text-sm font-medium text-gray-900 dark:text-white">
                        {event.type}
                      </span>
                    </div>
                    <span class="text-xs text-gray-500 dark:text-gray-400">
                      {format_timestamp(event.timestamp)}
                    </span>
                  </div>
                  <p class="text-sm text-gray-600 dark:text-gray-400 mb-2">
                    {event.message}
                  </p>
                  <%= if event.data do %>
                    <pre class="text-xs text-gray-500 dark:text-gray-400 bg-gray-50 dark:bg-gray-900 rounded p-2 overflow-x-auto"><%= inspect(event.data, pretty: true) %></pre>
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

  ## Private Functions

  defp create_event_from_pubsub(event) do
    {type, message, data} =
      case event do
        {:tool_executed, data} -> {:tool, "Tool executed", data}
        {:execution_completed, data} -> {:execution, "Execution completed", data}
        {:server_health_update, data} -> {:system, "Server health update", data}
        {:agent_status_change, data} -> {:agent, "Agent status changed", data}
        _ -> {:system, "Unknown event", event}
      end

    %{
      id: generate_event_id(),
      type: type,
      priority: :normal,
      message: message,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp apply_filters(socket) do
    events = socket.assigns.events
    filter_type = socket.assigns.filter_type
    filter_priority = socket.assigns.filter_priority
    search = socket.assigns.search

    filtered_events =
      events
      |> filter_by_type(filter_type)
      |> filter_by_priority(filter_priority)
      |> filter_by_search(search)

    assign(socket, :filtered_events, filtered_events)
  end

  defp filter_by_type(events, "all"), do: events

  defp filter_by_type(events, type) do
    type_atom = String.to_existing_atom(type)
    Enum.filter(events, fn event -> event.type == type_atom end)
  end

  defp filter_by_priority(events, "all"), do: events

  defp filter_by_priority(events, priority) do
    priority_atom = String.to_existing_atom(priority)
    Enum.filter(events, fn event -> event.priority == priority_atom end)
  end

  defp filter_by_search(events, ""), do: events

  defp filter_by_search(events, search) do
    search_lower = String.downcase(search)

    Enum.filter(events, fn event ->
      String.contains?(String.downcase(event.message), search_lower) ||
        (event.data && String.contains?(String.downcase(inspect(event.data)), search_lower))
    end)
  end

  defp render_priority_badge(priority) do
    {badge_class, priority_text} =
      case priority do
        :critical -> {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200", "Critical"}
        :high -> {"bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200", "High"}
        :normal -> {"bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200", "Normal"}
        :low -> {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200", "Low"}
        _ -> {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200", "Unknown"}
      end

    Phoenix.HTML.raw("""
    <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium #{badge_class}">
      #{priority_text}
    </span>
    """)
  end

  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%H:%M:%S")
  end

  defp generate_event_id do
    "evt_" <> (8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end
end
