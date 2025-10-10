defmodule PrismaticWeb.McpLive do
  @moduledoc """
  MCP Inter-Instance Communication Dashboard.

  Real-time monitoring of:
  - Connected Claude instances
  - Blackboard messages across all frames
  - Agent invocations and status
  - Chat messages for transparency
  - PubSub event stream

  ## Features

  - Live instance health monitoring with heartbeat
  - Real-time event feed with filtering
  - Blackboard frame visualization
  - Agent activity tracking
  - Chat message stream
  """

  use PrismaticWeb, :live_view
  require Logger

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to all MCP PubSub topics
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:broadcast")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:blackboard")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:chat")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")

      # Schedule periodic refresh
      :timer.send_interval(5_000, self(), :refresh_stats)
    end

    socket =
      socket
      |> assign(:page_title, "MCP Dashboard")
      |> assign(:active_tab, :overview)
      |> assign(:instances, load_instances())
      |> assign(:recent_events, [])
      |> assign(:blackboard_stats, load_blackboard_stats())
      |> assign(:agent_activity, [])
      |> assign(:chat_messages, load_recent_chat_messages())
      |> assign(:filter, "all")

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = Map.get(params, "tab", "overview") |> String.to_atom()
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp?tab=#{tab}")}
  end

  @impl true
  def handle_event("change_filter", %{"filter" => filter}, socket) do
    {:noreply, assign(socket, :filter, filter)}
  end

  @impl true
  def handle_event("clear_events", _params, socket) do
    {:noreply, assign(socket, :recent_events, [])}
  end

  # PubSub event handlers
  @impl true
  def handle_info({:blackboard_event, event_type, data}, socket) do
    event = %{
      type: :blackboard,
      event_type: event_type,
      data: data,
      timestamp: DateTime.utc_now()
    }

    socket = update(socket, :recent_events, fn events ->
      [event | Enum.take(events, 99)]
    end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:pubsub_event, event_type, data}, socket) do
    event = %{
      type: :pubsub,
      event_type: event_type,
      data: data,
      timestamp: DateTime.utc_now()
    }

    socket = update(socket, :recent_events, fn events ->
      [event | Enum.take(events, 99)]
    end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:chat_message, message_data}, socket) do
    socket = update(socket, :chat_messages, fn messages ->
      [message_data | Enum.take(messages, 49)]
    end)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_stats, socket) do
    socket =
      socket
      |> assign(:instances, load_instances())
      |> assign(:blackboard_stats, load_blackboard_stats())

    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  # Template rendering
  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50">
      <!-- Header -->
      <div class="bg-white shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
          <h1 class="text-3xl font-bold text-gray-900">
            MCP Inter-Instance Communication
          </h1>
          <p class="mt-1 text-sm text-gray-600">
            Real-time monitoring of Claude instance coordination
          </p>
        </div>
      </div>

      <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-6">
        <div class="border-b border-gray-200">
          <nav class="-mb-px flex space-x-8" aria-label="Tabs">
            <button
              phx-click="change_tab"
              phx-value-tab="overview"
              class={tab_class(@active_tab == :overview)}
            >
              Overview
            </button>
            <button
              phx-click="change_tab"
              phx-value-tab="instances"
              class={tab_class(@active_tab == :instances)}
            >
              Instances (<%= length(@instances) %>)
            </button>
            <button
              phx-click="change_tab"
              phx-value-tab="blackboard"
              class={tab_class(@active_tab == :blackboard)}
            >
              Blackboard
            </button>
            <button
              phx-click="change_tab"
              phx-value-tab="agents"
              class={tab_class(@active_tab == :agents)}
            >
              Agents
            </button>
            <button
              phx-click="change_tab"
              phx-value-tab="chat"
              class={tab_class(@active_tab == :chat)}
            >
              Chat (<%= length(@chat_messages) %>)
            </button>
            <button
              phx-click="change_tab"
              phx-value-tab="events"
              class={tab_class(@active_tab == :events)}
            >
              Events (<%= length(@recent_events) %>)
            </button>
          </nav>
        </div>
      </div>

      <!-- Tab Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <%= case @active_tab do %>
          <% :overview -> %>
            <%= render_overview(assigns) %>
          <% :instances -> %>
            <%= render_instances(assigns) %>
          <% :blackboard -> %>
            <%= render_blackboard(assigns) %>
          <% :agents -> %>
            <%= render_agents(assigns) %>
          <% :chat -> %>
            <%= render_chat(assigns) %>
          <% :events -> %>
            <%= render_events(assigns) %>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_overview(assigns) do
    ~H"""
    <div class="grid grid-cols-1 gap-6 lg:grid-cols-3">
      <!-- Connected Instances Card -->
      <div class="bg-white rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900">Connected Instances</h3>
        <p class="mt-2 text-3xl font-bold text-blue-600"><%= length(@instances) %></p>
        <p class="mt-1 text-sm text-gray-600">Active Claude instances</p>
      </div>

      <!-- Blackboard Messages Card -->
      <div class="bg-white rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900">Blackboard Messages</h3>
        <p class="mt-2 text-3xl font-bold text-green-600">
          <%= total_blackboard_messages(@blackboard_stats) %>
        </p>
        <p class="mt-1 text-sm text-gray-600">Across all frames</p>
      </div>

      <!-- Recent Events Card -->
      <div class="bg-white rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900">Recent Events</h3>
        <p class="mt-2 text-3xl font-bold text-purple-600"><%= length(@recent_events) %></p>
        <p class="mt-1 text-sm text-gray-600">Last 100 events</p>
      </div>
    </div>

    <!-- System Status -->
    <div class="mt-6 bg-white rounded-lg shadow p-6">
      <h3 class="text-lg font-medium text-gray-900 mb-4">System Status</h3>
      <div class="space-y-3">
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-600">MCP Gateway</span>
          <span class="px-2 py-1 text-xs font-medium rounded-full bg-green-100 text-green-800">
            Operational
          </span>
        </div>
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-600">Blackboard Storage</span>
          <span class="px-2 py-1 text-xs font-medium rounded-full bg-green-100 text-green-800">
            Healthy
          </span>
        </div>
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-600">PubSub System</span>
          <span class="px-2 py-1 text-xs font-medium rounded-full bg-green-100 text-green-800">
            Active
          </span>
        </div>
      </div>
    </div>
    """
  end

  defp render_instances(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow">
      <div class="px-6 py-4 border-b border-gray-200">
        <h3 class="text-lg font-medium text-gray-900">Connected Instances</h3>
      </div>
      <div class="divide-y divide-gray-200">
        <%= if Enum.empty?(@instances) do %>
          <div class="px-6 py-8 text-center text-gray-500">
            No instances connected
          </div>
        <% else %>
          <%= for instance <- @instances do %>
            <div class="px-6 py-4">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-900"><%= instance.name %></p>
                  <p class="text-xs text-gray-500"><%= instance.instance_id %></p>
                </div>
                <div class="flex items-center space-x-4">
                  <span class="px-2 py-1 text-xs font-medium rounded-full bg-green-100 text-green-800">
                    Active
                  </span>
                  <span class="text-xs text-gray-500">
                    <%= format_time_ago(instance.registered_at) %>
                  </span>
                </div>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_blackboard(assigns) do
    ~H"""
    <div class="space-y-6">
      <%= for {frame, stats} <- @blackboard_stats do %>
        <div class="bg-white rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-medium text-gray-900 capitalize"><%= frame %></h3>
            <span class="px-3 py-1 text-sm font-medium rounded-full bg-blue-100 text-blue-800">
              <%= stats.total %> messages
            </span>
          </div>
          <div class="grid grid-cols-4 gap-4">
            <%= for {priority, count} <- stats.by_priority do %>
              <div>
                <p class="text-xs text-gray-500 capitalize"><%= priority %></p>
                <p class="text-lg font-semibold text-gray-900"><%= count %></p>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_agents(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow p-6">
      <h3 class="text-lg font-medium text-gray-900 mb-4">Agent Activity</h3>
      <p class="text-sm text-gray-600">Agent invocation tracking will appear here in real-time.</p>
    </div>
    """
  end

  defp render_chat(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow">
      <div class="px-6 py-4 border-b border-gray-200">
        <h3 class="text-lg font-medium text-gray-900">Chat Messages</h3>
      </div>
      <div class="h-96 overflow-y-auto p-6 space-y-3">
        <%= if Enum.empty?(@chat_messages) do %>
          <div class="text-center text-gray-500 py-8">
            No chat messages yet
          </div>
        <% else %>
          <%= for msg <- @chat_messages do %>
            <div class="flex items-start space-x-3">
              <div class="flex-shrink-0">
                <span class={"px-2 py-1 text-xs font-medium rounded-full #{message_type_class(msg.message_type)}"}>
                  <%= msg.message_type %>
                </span>
              </div>
              <div class="flex-1 min-w-0">
                <p class="text-sm text-gray-900"><%= msg.message %></p>
                <p class="text-xs text-gray-500 mt-1">
                  <%= format_time_ago(msg.timestamp) %>
                  <%= if msg.instance_id, do: " • #{msg.instance_id}" %>
                </p>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_events(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow">
      <div class="px-6 py-4 border-b border-gray-200 flex items-center justify-between">
        <h3 class="text-lg font-medium text-gray-900">Event Stream</h3>
        <button
          phx-click="clear_events"
          class="px-3 py-1 text-sm font-medium text-red-600 hover:text-red-700"
        >
          Clear
        </button>
      </div>
      <div class="h-96 overflow-y-auto p-6 space-y-2">
        <%= if Enum.empty?(@recent_events) do %>
          <div class="text-center text-gray-500 py-8">
            Waiting for events...
          </div>
        <% else %>
          <%= for event <- @recent_events do %>
            <div class="text-xs font-mono bg-gray-50 p-2 rounded">
              <span class="text-gray-500"><%= format_timestamp(event.timestamp) %></span>
              <span class="text-blue-600 ml-2"><%= event.type %></span>
              <span class="text-purple-600 ml-2"><%= event.event_type %></span>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  # Helper functions

  defp tab_class(active) do
    base = "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"

    if active do
      base <> " border-blue-500 text-blue-600"
    else
      base <> " border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"
    end
  end

  defp message_type_class("system"), do: "bg-blue-100 text-blue-800"
  defp message_type_class("agent"), do: "bg-purple-100 text-purple-800"
  defp message_type_class("error"), do: "bg-red-100 text-red-800"
  defp message_type_class("info"), do: "bg-green-100 text-green-800"
  defp message_type_class(_), do: "bg-gray-100 text-gray-800"

  defp load_instances do
    case :ets.match(:mcp_instances, {:"$1", :"$2"}) do
      [] -> []
      matches ->
        Enum.map(matches, fn [instance_id, data] ->
          Map.put(data, :instance_id, instance_id)
        end)
    end
  rescue
    _ -> []
  end

  defp load_blackboard_stats do
    frames = Prismatic.MCP.Blackboard.list_frames()

    Enum.map(frames, fn frame ->
      case Prismatic.MCP.Blackboard.frame_stats(frame) do
        {:ok, stats} -> {frame, stats}
        {:error, _} -> {frame, %{total: 0, by_priority: %{}}}
      end
    end)
    |> Map.new()
  end

  defp load_recent_chat_messages do
    case Prismatic.MCP.Blackboard.query("chat", limit: 50, order_by: :timestamp) do
      {:ok, messages} -> Enum.map(messages, & &1.value)
      {:error, _} -> []
    end
  end

  defp total_blackboard_messages(stats) do
    stats
    |> Map.values()
    |> Enum.map(& &1.total)
    |> Enum.sum()
  end

  defp format_time_ago(datetime) when is_struct(datetime, DateTime) do
    seconds = DateTime.diff(DateTime.utc_now(), datetime)

    cond do
      seconds < 60 -> "#{seconds}s ago"
      seconds < 3600 -> "#{div(seconds, 60)}m ago"
      seconds < 86400 -> "#{div(seconds, 3600)}h ago"
      true -> "#{div(seconds, 86400)}d ago"
    end
  end

  defp format_timestamp(datetime) when is_struct(datetime, DateTime) do
    Calendar.strftime(datetime, "%H:%M:%S")
  end
end
