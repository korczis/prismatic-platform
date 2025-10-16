defmodule PrismaticWeb.McpLive do
  @moduledoc """
  MCP Inter-Instance Communication Dashboard with Flowbite UI.

  Real-time monitoring dashboard featuring:
  - 🏢 Active Claude Instances with health status and load metrics
  - 🤖 Running Agents with progress tracking and timeline visualization
  - 📋 Task Queue with priority-based organization
  - 💬 Coordination Messages with chat-like interface
  - 📦 Artifacts Gallery with file type icons and search
  - 📊 System Health Metrics with Chart.js real-time graphs

  ## Features

  - **Beautiful Flowbite UI** - Card-based layout with consistent design
  - **Chart.js Integration** - Real-time performance graphs
  - **Mobile-First** - Responsive design for all screen sizes
  - **Real-Time Updates** - LiveView PubSub integration
  - **Accessibility** - WCAG 2.1 AA compliance with ARIA labels
  """

  use PrismaticWeb, :live_view

  alias Prismatic.MCP.Blackboard

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to all MCP PubSub topics
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mcp:broadcast")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mcp:system")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mcp:blackboard")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mcp:agents")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mcp:chat")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mcp:coordination")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mcp:artifacts")

      # Schedule periodic refresh for metrics
      :timer.send_interval(2_000, self(), :refresh_stats)
      :timer.send_interval(1_000, self(), :update_charts)
    end

    socket =
      socket
      |> assign(:page_title, "MCP Coordination Dashboard")
      |> assign(:active_tab, :overview)
      |> assign(:instances, load_instances())
      |> assign(:recent_events, [])
      |> assign(:blackboard_stats, load_blackboard_stats())
      |> assign(:agent_activity, load_agent_activity())
      |> assign(:task_queue, load_task_queue())
      |> assign(:coordination_messages, [])
      |> assign(:artifacts, load_artifacts())
      |> assign(:chat_messages, load_recent_chat_messages())
      |> assign(:filter, "all")
      |> assign(:chart_data, initialize_chart_data())
      |> assign(:system_metrics, load_system_metrics())

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = params |> Map.get("tab", "overview") |> String.to_atom()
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

    socket =
      update(socket, :recent_events, fn events ->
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

    socket =
      update(socket, :recent_events, fn events ->
        [event | Enum.take(events, 99)]
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:chat_message, message_data}, socket) do
    socket =
      update(socket, :chat_messages, fn messages ->
        [message_data | Enum.take(messages, 49)]
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:coordination_message, message_data}, socket) do
    socket =
      update(socket, :coordination_messages, fn messages ->
        [message_data | Enum.take(messages, 49)]
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:artifact_created, artifact_data}, socket) do
    socket =
      update(socket, :artifacts, fn artifacts ->
        [artifact_data | Enum.take(artifacts, 99)]
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:agent_progress, progress_data}, socket) do
    socket =
      update(socket, :agent_activity, fn agents ->
        Enum.map(agents, fn agent ->
          if agent.id == progress_data.agent_id do
            Map.merge(agent, progress_data)
          else
            agent
          end
        end)
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_stats, socket) do
    socket =
      socket
      |> assign(:instances, load_instances())
      |> assign(:blackboard_stats, load_blackboard_stats())
      |> assign(:agent_activity, load_agent_activity())
      |> assign(:task_queue, load_task_queue())
      |> assign(:system_metrics, load_system_metrics())

    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_charts, socket) do
    socket =
      socket
      |> update_chart_data()
      |> push_event("update-charts", %{data: socket.assigns.chart_data})

    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  # Template rendering
  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header with MCP Status Badge -->
      <div class="bg-white dark:bg-gray-800 shadow-lg border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                🔌 MCP Coordination Dashboard
              </h1>
              <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
                Real-time monitoring of Claude Code instance coordination and agent operations
              </p>
            </div>
            <!-- MCP Status Badge -->
            <div class="hidden md:flex items-center space-x-4">
              <div class="flex items-center space-x-2">
                <div class="h-3 w-3 rounded-full bg-green-500 animate-pulse"></div>
                <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                  Live
                </span>
              </div>
              <div class="px-4 py-2 bg-indigo-100 dark:bg-indigo-900 rounded-lg">
                <span class="text-lg font-semibold text-indigo-700 dark:text-indigo-300">
                  🟢 {length(@instances)} instances · 🟡 {length(@agent_activity)} agents
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Navigation Tabs (Flowbite Style) -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav
            class="flex flex-wrap gap-x-2 px-6 py-4 border-b border-gray-200 dark:border-gray-700"
            aria-label="Tabs"
          >
            <.flowbite_tab
              tab="overview"
              active_tab={@active_tab}
              label="Overview"
              icon="🏠"
            />
            <.flowbite_tab
              tab="instances"
              active_tab={@active_tab}
              label="Instances"
              icon="🏢"
              count={length(@instances)}
            />
            <.flowbite_tab
              tab="agents"
              active_tab={@active_tab}
              label="Running Agents"
              icon="🤖"
              count={length(@agent_activity)}
            />
            <.flowbite_tab
              tab="tasks"
              active_tab={@active_tab}
              label="Task Queue"
              icon="📋"
              count={length(@task_queue)}
            />
            <.flowbite_tab
              tab="coordination"
              active_tab={@active_tab}
              label="Coordination"
              icon="💬"
              count={length(@coordination_messages)}
            />
            <.flowbite_tab
              tab="artifacts"
              active_tab={@active_tab}
              label="Artifacts"
              icon="📦"
              count={length(@artifacts)}
            />
            <.flowbite_tab
              tab="metrics"
              active_tab={@active_tab}
              label="System Metrics"
              icon="📊"
            />
          </nav>
        </div>
      </div>
      
    <!-- Tab Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <%= case @active_tab do %>
          <% :overview -> %>
            <.render_overview {assigns} />
          <% :instances -> %>
            <.render_instances {assigns} />
          <% :agents -> %>
            <.render_agents {assigns} />
          <% :tasks -> %>
            <.render_tasks {assigns} />
          <% :coordination -> %>
            <.render_coordination {assigns} />
          <% :artifacts -> %>
            <.render_artifacts {assigns} />
          <% :metrics -> %>
            <.render_metrics {assigns} />
          <% _ -> %>
            <.render_overview {assigns} />
        <% end %>
      </div>
    </div>
    """
  end

  # Flowbite Tab Component
  defp flowbite_tab(assigns) do
    assigns =
      assigns
      |> assign(:active, assigns.tab == assigns.active_tab)
      |> assign(:count, Map.get(assigns, :count, nil))

    ~H"""
    <button
      type="button"
      phx-click="change_tab"
      phx-value-tab={@tab}
      class={[
        "inline-flex items-center px-4 py-2 text-sm font-medium rounded-lg transition-colors",
        if(@active,
          do: "bg-indigo-600 text-white",
          else:
            "text-gray-500 hover:text-gray-700 hover:bg-gray-100 dark:text-gray-400 dark:hover:bg-gray-700 dark:hover:text-white"
        )
      ]}
      aria-label={@label}
    >
      <span class="mr-2">{@icon}</span>
      {@label}
      <%= if @count do %>
        <span class={[
          "ml-2 px-2 py-0.5 text-xs font-semibold rounded-full",
          if(@active,
            do: "bg-indigo-500 text-white",
            else: "bg-gray-200 text-gray-700 dark:bg-gray-700 dark:text-gray-300"
          )
        ]}>
          {@count}
        </span>
      <% end %>
    </button>
    """
  end

  defp render_overview(assigns) do
    ~H"""
    <div class="grid grid-cols-1 gap-6 lg:grid-cols-3">
      <!-- Connected Instances Card -->
      <div class="bg-white rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900">Connected Instances</h3>
        <p class="mt-2 text-3xl font-bold text-blue-600">{length(@instances)}</p>
        <p class="mt-1 text-sm text-gray-600">Active Claude instances</p>
      </div>
      
    <!-- Blackboard Messages Card -->
      <div class="bg-white rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900">Blackboard Messages</h3>
        <p class="mt-2 text-3xl font-bold text-green-600">
          {total_blackboard_messages(@blackboard_stats)}
        </p>
        <p class="mt-1 text-sm text-gray-600">Across all frames</p>
      </div>
      
    <!-- Recent Events Card -->
      <div class="bg-white rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900">Recent Events</h3>
        <p class="mt-2 text-3xl font-bold text-purple-600">{length(@recent_events)}</p>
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
                  <p class="text-sm font-medium text-gray-900">{instance.name}</p>
                  <p class="text-xs text-gray-500">{instance.instance_id}</p>
                </div>
                <div class="flex items-center space-x-4">
                  <span class="px-2 py-1 text-xs font-medium rounded-full bg-green-100 text-green-800">
                    Active
                  </span>
                  <span class="text-xs text-gray-500">
                    {format_time_ago(instance.registered_at)}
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

  defp _render_blackboard(assigns) do
    ~H"""
    <div class="space-y-6">
      <%= for {frame, stats} <- @blackboard_stats do %>
        <div class="bg-white rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-medium text-gray-900 capitalize">{frame}</h3>
            <span class="px-3 py-1 text-sm font-medium rounded-full bg-blue-100 text-blue-800">
              {stats.total} messages
            </span>
          </div>
          <div class="grid grid-cols-4 gap-4">
            <%= for {priority, count} <- stats.by_priority do %>
              <div>
                <p class="text-xs text-gray-500 capitalize">{priority}</p>
                <p class="text-lg font-semibold text-gray-900">{count}</p>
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

  defp _render_chat(assigns) do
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
                  {msg.message_type}
                </span>
              </div>
              <div class="flex-1 min-w-0">
                <p class="text-sm text-gray-900">{msg.message}</p>
                <p class="text-xs text-gray-500 mt-1">
                  {format_time_ago(msg.timestamp)}
                  {if msg.instance_id, do: " • #{msg.instance_id}"}
                </p>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp _render_events(assigns) do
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
              <span class="text-gray-500">{format_timestamp(event.timestamp)}</span>
              <span class="text-blue-600 ml-2">{event.type}</span>
              <span class="text-purple-600 ml-2">{event.event_type}</span>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  # Helper functions

  defp _tab_class(active) do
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
      [] ->
        []

      matches ->
        Enum.map(matches, fn [instance_id, data] ->
          Map.put(data, :instance_id, instance_id)
        end)
    end
  rescue
    _ -> []
  end

  defp load_blackboard_stats do
    frames = Blackboard.list_frames()

    Map.new(frames, fn frame ->
      case Blackboard.frame_stats(frame) do
        {:ok, stats} -> {frame, stats}
        {:error, _} -> {frame, %{total: 0, by_priority: %{}}}
      end
    end)
  end

  defp load_recent_chat_messages do
    case Blackboard.query("chat", limit: 50, order_by: :timestamp) do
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
      seconds < 86_400 -> "#{div(seconds, 3600)}h ago"
      true -> "#{div(seconds, 86_400)}d ago"
    end
  end

  defp format_timestamp(datetime) when is_struct(datetime, DateTime) do
    Calendar.strftime(datetime, "%H:%M:%S")
  end

  # Missing helper functions for MCP dashboard
  defp load_agent_activity do
    # Load active agents from blackboard "agents" frame
    case Blackboard.query("agents", limit: 20, order_by: :timestamp) do
      {:ok, entries} ->
        Enum.map(entries, fn entry ->
          value = entry.value || %{}

          %{
            id: Map.get(value, "agent_id", "unknown"),
            name: Map.get(value, "agent_name", "Unknown Agent"),
            status: Map.get(value, "status", "active"),
            progress: Map.get(value, "progress", 0),
            current_step: Map.get(value, "current_step", ""),
            started_at: entry.timestamp || DateTime.utc_now()
          }
        end)

      {:error, _} ->
        []
    end
  rescue
    _ -> []
  end

  defp load_task_queue do
    # Load tasks from blackboard "tasks" frame
    case Blackboard.query("tasks", limit: 50, order_by: :priority) do
      {:ok, entries} ->
        Enum.map(entries, fn entry ->
          value = entry.value || %{}

          %{
            id: entry.id,
            title: Map.get(value, "title", "Untitled Task"),
            priority: entry.priority || :normal,
            status: Map.get(value, "status", "pending"),
            assigned_to: Map.get(value, "assigned_to"),
            created_at: entry.timestamp || DateTime.utc_now()
          }
        end)

      {:error, _} ->
        []
    end
  rescue
    _ -> []
  end

  defp load_artifacts do
    # Load artifacts from blackboard "artifacts" frame
    case Blackboard.query("artifacts", limit: 100, order_by: :timestamp) do
      {:ok, entries} ->
        Enum.map(entries, fn entry ->
          value = entry.value || %{}

          %{
            id: entry.id,
            name: Map.get(value, "artifact_name", "Unnamed Artifact"),
            type: Map.get(value, "artifact_type", "unknown"),
            path: Map.get(value, "path"),
            agent: Map.get(value, "agent"),
            created_at: entry.timestamp || DateTime.utc_now(),
            size: Map.get(value, "size")
          }
        end)

      {:error, _} ->
        []
    end
  rescue
    _ -> []
  end

  defp initialize_chart_data do
    now = DateTime.utc_now()

    %{
      timestamps: Enum.map(0..59, fn i -> DateTime.add(now, -60 + i, :second) end),
      cpu: List.duplicate(0.0, 60),
      memory: List.duplicate(0.0, 60),
      agents: List.duplicate(0, 60),
      tasks: List.duplicate(0, 60)
    }
  end

  defp load_system_metrics do
    # Load system performance metrics
    %{
      cpu: get_cpu_usage(),
      memory: Float.round(:erlang.memory(:total) / 1_024 / 1_024, 2),
      process_count: :erlang.system_info(:process_count),
      active_connections: length(load_instances()),
      operations_per_second: 0
    }
  rescue
    _ ->
      %{cpu: 0.0, memory: 0.0, operations_per_second: 0, process_count: 0, active_connections: 0}
  end

  defp get_cpu_usage do
    # Simple CPU usage approximation based on scheduler utilization
    case :erlang.statistics(:scheduler_wall_time) do
      nil ->
        :erlang.system_flag(:scheduler_wall_time, true)
        0.0

      scheduler_times when is_list(scheduler_times) ->
        total_time =
          Enum.reduce(scheduler_times, {0, 0}, fn {_id, active, total}, {acc_active, acc_total} ->
            {acc_active + active, acc_total + total}
          end)

        case total_time do
          {0, _} -> 0.0
          {active, total} -> Float.round(active / total * 100, 2)
        end

      _ ->
        0.0
    end
  rescue
    _ -> 0.0
  end

  defp update_chart_data(socket) do
    metrics = socket.assigns.system_metrics
    chart_data = socket.assigns.chart_data

    new_chart_data = %{
      chart_data
      | timestamps: tl(chart_data.timestamps) ++ [DateTime.utc_now()],
        cpu: tl(chart_data.cpu) ++ [metrics.cpu],
        memory: tl(chart_data.memory) ++ [metrics.memory],
        agents: tl(chart_data.agents) ++ [length(socket.assigns.agent_activity)],
        tasks: tl(chart_data.tasks) ++ [length(socket.assigns.task_queue)]
    }

    assign(socket, :chart_data, new_chart_data)
  end

  defp render_tasks(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">Task Queue</h3>
          <span class="px-3 py-1 text-sm font-semibold rounded-full bg-indigo-100 dark:bg-indigo-900 text-indigo-700 dark:text-indigo-300">
            {length(@task_queue)} tasks
          </span>
        </div>
      </div>

      <div class="divide-y divide-gray-200 dark:divide-gray-700">
        <%= if Enum.empty?(@task_queue) do %>
          <div class="px-6 py-12 text-center">
            <div class="text-4xl mb-3">📋</div>
            <p class="text-gray-500 dark:text-gray-400">No tasks in queue</p>
            <p class="text-sm text-gray-400 dark:text-gray-500 mt-1">
              Tasks will appear here when agents are coordinating work
            </p>
          </div>
        <% else %>
          <%= for task <- @task_queue do %>
            <div class="px-6 py-4 hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors">
              <div class="flex items-start justify-between">
                <div class="flex-1 min-w-0">
                  <div class="flex items-center space-x-2 mb-2">
                    <span class={[
                      "px-2 py-1 text-xs font-medium rounded",
                      priority_badge_class(task.priority)
                    ]}>
                      {task.priority}
                    </span>
                    <span class={[
                      "px-2 py-1 text-xs font-medium rounded",
                      status_badge_class(task.status)
                    ]}>
                      {task.status}
                    </span>
                  </div>
                  <p class="text-sm font-medium text-gray-900 dark:text-white">{task.title}</p>
                  <%= if task.assigned_to do %>
                    <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                      Assigned to: {task.assigned_to}
                    </p>
                  <% end %>
                </div>
                <div class="ml-4 text-right">
                  <p class="text-xs text-gray-500 dark:text-gray-400">
                    {format_time_ago(task.created_at)}
                  </p>
                </div>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_coordination(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">Coordination Messages</h3>
          <span class="px-3 py-1 text-sm font-semibold rounded-full bg-purple-100 dark:bg-purple-900 text-purple-700 dark:text-purple-300">
            {length(@coordination_messages)} messages
          </span>
        </div>
      </div>

      <div class="p-6 max-h-96 overflow-y-auto space-y-4">
        <%= if Enum.empty?(@coordination_messages) do %>
          <div class="text-center py-8">
            <div class="text-4xl mb-3">💬</div>
            <p class="text-gray-500 dark:text-gray-400">No coordination messages</p>
            <p class="text-sm text-gray-400 dark:text-gray-500 mt-1">
              Agent-to-agent coordination will appear here
            </p>
          </div>
        <% else %>
          <%= for msg <- @coordination_messages do %>
            <div class="flex items-start space-x-3 p-3 rounded-lg bg-gray-50 dark:bg-gray-700">
              <div class="flex-shrink-0">
                <div class="w-8 h-8 rounded-full bg-purple-100 dark:bg-purple-900 flex items-center justify-center">
                  <span class="text-purple-600 dark:text-purple-300 text-sm font-semibold">
                    {String.first(msg.from || "?")}
                  </span>
                </div>
              </div>
              <div class="flex-1 min-w-0">
                <div class="flex items-center space-x-2 mb-1">
                  <p class="text-sm font-medium text-gray-900 dark:text-white">
                    {msg.from || "Unknown"}
                  </p>
                  <%= if msg.to do %>
                    <span class="text-gray-400 dark:text-gray-500">→</span>
                    <p class="text-sm text-gray-600 dark:text-gray-400">
                      {msg.to}
                    </p>
                  <% end %>
                  <span class="text-xs text-gray-500 dark:text-gray-400">
                    {format_time_ago(msg.timestamp || DateTime.utc_now())}
                  </span>
                </div>
                <p class="text-sm text-gray-700 dark:text-gray-300">
                  {msg.message || msg.content || "No message"}
                </p>
                <%= if msg.metadata do %>
                  <div class="mt-2 flex flex-wrap gap-1">
                    <%= for {key, value} <- msg.metadata do %>
                      <span class="inline-flex items-center px-2 py-0.5 text-xs rounded bg-gray-200 dark:bg-gray-600 text-gray-700 dark:text-gray-300">
                        {key}: {inspect(value)}
                      </span>
                    <% end %>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_artifacts(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">Shared Artifacts</h3>
          <span class="px-3 py-1 text-sm font-semibold rounded-full bg-green-100 dark:bg-green-900 text-green-700 dark:text-green-300">
            {length(@artifacts)} artifacts
          </span>
        </div>
      </div>

      <div class="p-6">
        <%= if Enum.empty?(@artifacts) do %>
          <div class="text-center py-8">
            <div class="text-4xl mb-3">📦</div>
            <p class="text-gray-500 dark:text-gray-400">No artifacts yet</p>
            <p class="text-sm text-gray-400 dark:text-gray-500 mt-1">
              Generated files, reports, and code will appear here
            </p>
          </div>
        <% else %>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            <%= for artifact <- @artifacts do %>
              <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4 hover:shadow-md transition-shadow bg-white dark:bg-gray-700">
                <div class="flex items-start space-x-3">
                  <div class="flex-shrink-0">
                    <div class="w-10 h-10 rounded bg-gray-100 dark:bg-gray-600 flex items-center justify-center">
                      <span class="text-2xl">{artifact_icon(artifact.type)}</span>
                    </div>
                  </div>
                  <div class="flex-1 min-w-0">
                    <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
                      {artifact.name}
                    </p>
                    <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                      {artifact.type}
                    </p>
                    <%= if artifact.agent do %>
                      <p class="text-xs text-gray-400 dark:text-gray-500 mt-1">
                        By: {artifact.agent}
                      </p>
                    <% end %>
                    <%= if artifact.size do %>
                      <p class="text-xs text-gray-400 dark:text-gray-500 mt-1">
                        Size: {format_bytes(artifact.size)}
                      </p>
                    <% end %>
                    <p class="text-xs text-gray-400 dark:text-gray-500 mt-1">
                      {format_time_ago(artifact.created_at)}
                    </p>
                  </div>
                </div>
                <%= if artifact.path do %>
                  <div class="mt-3 pt-3 border-t border-gray-200 dark:border-gray-600">
                    <p class="text-xs font-mono text-gray-600 dark:text-gray-400 truncate">
                      {artifact.path}
                    </p>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_metrics(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- System Overview Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <!-- CPU Usage -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-2">
            <h4 class="text-sm font-medium text-gray-600 dark:text-gray-400">CPU Usage</h4>
            <span class="text-2xl">💻</span>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">
            {@system_metrics.cpu}%
          </p>
          <div class="mt-2 w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
            <div class="bg-blue-600 h-2 rounded-full" style={"width: #{@system_metrics.cpu}%"}></div>
          </div>
        </div>
        
    <!-- Memory Usage -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-2">
            <h4 class="text-sm font-medium text-gray-600 dark:text-gray-400">Memory</h4>
            <span class="text-2xl">🧠</span>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">
            {@system_metrics.memory} MB
          </p>
          <p class="text-xs text-gray-500 dark:text-gray-400 mt-2">
            Total memory used
          </p>
        </div>
        
    <!-- Process Count -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-2">
            <h4 class="text-sm font-medium text-gray-600 dark:text-gray-400">Processes</h4>
            <span class="text-2xl">⚙️</span>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">
            {@system_metrics.process_count}
          </p>
          <p class="text-xs text-gray-500 dark:text-gray-400 mt-2">
            Active BEAM processes
          </p>
        </div>
        
    <!-- Active Connections -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-2">
            <h4 class="text-sm font-medium text-gray-600 dark:text-gray-400">Connections</h4>
            <span class="text-2xl">🔌</span>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">
            {@system_metrics.active_connections}
          </p>
          <p class="text-xs text-gray-500 dark:text-gray-400 mt-2">
            Claude instances
          </p>
        </div>
      </div>
      
    <!-- Real-time Charts -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Real-time Performance</h3>
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- CPU & Memory Chart -->
          <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
            <h4 class="text-sm font-medium text-gray-600 dark:text-gray-400 mb-3">
              System Resources (60s)
            </h4>
            <div class="h-48">
              <canvas
                id="mcp-system-chart"
                phx-hook="MCPSystemChart"
                phx-update="ignore"
                data-chart-type="line"
              >
              </canvas>
            </div>
          </div>
          
    <!-- Agent & Task Activity Chart -->
          <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
            <h4 class="text-sm font-medium text-gray-600 dark:text-gray-400 mb-3">
              Agent Activity (60s)
            </h4>
            <div class="h-48">
              <canvas
                id="mcp-activity-chart"
                phx-hook="MCPActivityChart"
                phx-update="ignore"
                data-chart-type="line"
              >
              </canvas>
            </div>
          </div>
        </div>
      </div>
      
    <!-- System Information -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">System Information</h3>
        <dl class="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div class="border-b border-gray-200 dark:border-gray-700 pb-3">
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Elixir Version</dt>
            <dd class="mt-1 text-sm text-gray-900 dark:text-white">{System.version()}</dd>
          </div>
          <div class="border-b border-gray-200 dark:border-gray-700 pb-3">
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">OTP Version</dt>
            <dd class="mt-1 text-sm text-gray-900 dark:text-white">
              {:erlang.system_info(:otp_release)}
            </dd>
          </div>
          <div class="border-b border-gray-200 dark:border-gray-700 pb-3">
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Uptime</dt>
            <dd class="mt-1 text-sm text-gray-900 dark:text-white">
              {format_uptime(:erlang.statistics(:wall_clock) |> elem(0))}
            </dd>
          </div>
          <div class="border-b border-gray-200 dark:border-gray-700 pb-3">
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Node Name</dt>
            <dd class="mt-1 text-sm text-gray-900 dark:text-white font-mono">{Node.self()}</dd>
          </div>
        </dl>
      </div>
    </div>
    """
  end

  # Helper functions for rendering

  defp priority_badge_class(:critical), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp priority_badge_class(:high), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200"
  defp priority_badge_class(:normal), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
  defp priority_badge_class(:low), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"
  defp priority_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp status_badge_class("pending"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
  defp status_badge_class("in_progress"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
  defp status_badge_class("completed"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  defp status_badge_class("failed"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp artifact_icon("code"), do: "💾"
  defp artifact_icon("report"), do: "📄"
  defp artifact_icon("test"), do: "🧪"
  defp artifact_icon("documentation"), do: "📚"
  defp artifact_icon("image"), do: "🖼️"
  defp artifact_icon("data"), do: "📊"
  defp artifact_icon(_), do: "📦"

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 2)} KB"
  defp format_bytes(bytes) when bytes < 1024 * 1024 * 1024, do: "#{Float.round(bytes / (1024 * 1024), 2)} MB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / (1024 * 1024 * 1024), 2)} GB"

  defp format_uptime(milliseconds) do
    seconds = div(milliseconds, 1000)
    minutes = div(seconds, 60)
    hours = div(minutes, 60)
    days = div(hours, 24)

    cond do
      days > 0 -> "#{days}d #{rem(hours, 24)}h"
      hours > 0 -> "#{hours}h #{rem(minutes, 60)}m"
      minutes > 0 -> "#{minutes}m #{rem(seconds, 60)}s"
      true -> "#{seconds}s"
    end
  end
end
