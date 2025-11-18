defmodule PrismaticWeb.Mcp.BlackboardLive do
  @moduledoc """
  MCP Blackboard Coordination Dashboard.

  Provides comprehensive interface for Blackboard shared knowledge:
  - Frame-based organization (agents, tasks, coordination, shared_knowledge, artifacts, chat)
  - Real-time blackboard updates via PubSub
  - CRUD operations on blackboard entries
  - Priority and tag filtering
  - Search across frames
  """

  use PrismaticWeb, :live_view

  # Dependency injection for testability
  # In tests, this will be Prismatic.MCP.Tools.BlackboardMock
  # In production, this will be Prismatic.MCP.Tools.Blackboard
  alias Phoenix.LiveView.Socket

  require Logger

  @blackboard_tools Application.compile_env(
                      :prismatic_web,
                      :mcp_blackboard_tools,
                      Prismatic.MCP.Tools.Blackboard
                    )

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to blackboard events for real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:agents:all")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:tasks:all")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:coordination:all")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:shared_knowledge:all")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:artifacts:all")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:chat:all")

      # Schedule periodic refresh
      :timer.send_interval(15_000, self(), :refresh_blackboard)
    end

    socket =
      socket
      |> assign(:page_title, "MCP Blackboard")
      |> assign(:selected_frame, "agents")
      |> assign(:filter_priority, "all")
      |> assign(:search, "")
      |> load_frames()
      |> load_frame_entries("agents")

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    frame = Map.get(params, "frame", "agents")
    filter_priority = Map.get(params, "priority", "all")
    search = Map.get(params, "search", "")

    socket =
      socket
      |> assign(:selected_frame, frame)
      |> assign(:filter_priority, filter_priority)
      |> assign(:search, search)
      |> load_frame_entries(frame)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_frame", %{"frame" => frame}, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp/blackboard?frame=#{frame}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_priority", %{"priority" => priority}, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp/blackboard?priority=#{priority}")}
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
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("delete_entry", %{"frame" => frame, "key" => key}, socket) do
    case @blackboard_tools.execute_tool("blackboard.delete", %{
           "frame" => frame,
           "key" => key
         }) do
      {:ok, _result} ->
        {:noreply,
         socket
         |> load_frame_entries(socket.assigns.selected_frame)
         |> put_flash(:info, "Entry deleted: #{key}")}

      {:error, error} ->
        {:noreply, put_flash(socket, :error, "Delete failed: #{inspect(error)}")}
    end
  end

  @impl true
  def handle_info(:refresh_blackboard, socket) do
    {:noreply, load_frame_entries(socket, socket.assigns.selected_frame)}
  end

  @impl true
  def handle_info({:message_put, _event}, socket) do
    {:noreply, load_frame_entries(socket, socket.assigns.selected_frame)}
  end

  @impl true
  def handle_info({:message_deleted, _event}, socket) do
    {:noreply, load_frame_entries(socket, socket.assigns.selected_frame)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">MCP Blackboard</h1>
          <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
            Shared knowledge coordination across agents
          </p>
        </div>

        <div class="flex items-center space-x-3">
          <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200">
            {length(@entries)} entries
          </span>
        </div>
      </div>
      
    <!-- Frame Tabs -->
      <div class="border-b border-gray-200 dark:border-gray-700">
        <nav class="flex space-x-8" aria-label="Frames">
          <%= for frame <- @frames do %>
            <button
              phx-click="select_frame"
              phx-value-frame={frame}
              class={[
                "py-4 px-1 border-b-2 font-medium text-sm transition-colors",
                if(@selected_frame == frame,
                  do: "border-indigo-500 text-indigo-600 dark:text-indigo-400",
                  else:
                    "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                )
              ]}
            >
              {String.capitalize(frame)}
            </button>
          <% end %>
        </nav>
      </div>
      
    <!-- Filters -->
      <div class="flex flex-col sm:flex-row gap-4">
        <!-- Priority Filter -->
        <div class="flex-1">
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Filter by Priority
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
            Search Entries
          </label>
          <input
            type="text"
            phx-change="search"
            phx-debounce="300"
            name="search"
            value={@search}
            placeholder="Search by key or value..."
            class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-indigo-500 focus:border-indigo-500"
          />
        </div>
      </div>
      
    <!-- Entries Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        <%= for entry <- @filtered_entries do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-4">
            <div class="flex items-start justify-between mb-3">
              <div class="flex-1 min-w-0">
                <h3 class="font-semibold text-gray-900 dark:text-white text-sm truncate">
                  {entry["key"]}
                </h3>
                {render_priority_badge(entry["priority"])}
              </div>
              <button
                phx-click="delete_entry"
                phx-value-frame={@selected_frame}
                phx-value-key={entry["key"]}
                class="ml-2 text-red-600 hover:text-red-800 dark:text-red-400 dark:hover:text-red-300"
                title="Delete entry"
              >
                ×
              </button>
            </div>

            <div class="mb-3">
              <pre class="text-xs text-gray-600 dark:text-gray-400 bg-gray-50 dark:bg-gray-900 rounded p-2 overflow-x-auto max-h-32"><%= inspect(entry["value"], pretty: true, limit: 50) %></pre>
            </div>

            <%= if entry["tags"] && !Enum.empty?(entry["tags"]) do %>
              <div class="flex flex-wrap gap-1 mb-2">
                <%= for tag <- entry["tags"] do %>
                  <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200">
                    {tag}
                  </span>
                <% end %>
              </div>
            <% end %>

            <div class="text-xs text-gray-500 dark:text-gray-400">
              {format_timestamp(entry["timestamp"])}
            </div>
          </div>
        <% end %>
      </div>

      <%= if Enum.empty?(@filtered_entries) do %>
        <div class="text-center py-12">
          <p class="text-gray-500 dark:text-gray-400">No entries found in this frame</p>
        </div>
      <% end %>
    </div>
    """
  end

  ## Private Functions

  defp load_frames(socket) do
    case @blackboard_tools.execute_tool("blackboard.list_frames", %{}) do
      {:ok, %{"frames" => frames}} -> assign(socket, :frames, frames)
      _ -> assign(socket, :frames, [])
    end
  end

  defp load_frame_entries(socket, frame) do
    case @blackboard_tools.execute_tool("blackboard.query", %{
           "frame" => frame,
           "limit" => 100
         }) do
      {:ok, %{"results" => entries}} ->
        socket
        |> assign(:entries, entries)
        |> apply_filters()

      _ ->
        socket
        |> assign(:entries, [])
        |> apply_filters()
    end
  end

  defp apply_filters(socket) do
    entries = socket.assigns.entries
    filter_priority = socket.assigns.filter_priority
    search = socket.assigns.search

    filtered_entries =
      entries
      |> filter_by_priority(filter_priority)
      |> filter_by_search(search)

    assign(socket, :filtered_entries, filtered_entries)
  end

  defp filter_by_priority(entries, "all"), do: entries

  defp filter_by_priority(entries, priority) do
    priority_atom = String.to_existing_atom(priority)
    Enum.filter(entries, fn entry -> entry["priority"] == priority_atom end)
  end

  defp filter_by_search(entries, ""), do: entries

  defp filter_by_search(entries, search) do
    search_lower = String.downcase(search)

    Enum.filter(entries, fn entry ->
      String.contains?(String.downcase(entry["key"]), search_lower) ||
        String.contains?(String.downcase(inspect(entry["value"])), search_lower)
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

  defp format_timestamp(timestamp) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, datetime, _} -> Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
      _ -> timestamp
    end
  end

  defp format_timestamp(_), do: "Unknown"
end
