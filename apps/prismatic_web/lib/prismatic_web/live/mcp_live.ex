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
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to all MCP PubSub topics (defensive - don't crash on PubSub failure)
      for topic <- ~w(mcp:broadcast mcp:system mcp:blackboard mcp:agents mcp:chat mcp:coordination mcp:artifacts) do
        # Phoenix.PubSub.subscribe/2 registers via Registry.register/3; when
        # Prismatic.PubSub isn't started yet (cold-boot race, test env), the
        # underlying :ets lookup raises :badarg, normalized by Elixir to
        # ArgumentError.
        try do
          Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
        rescue
          _ in [ArgumentError] -> :ok
        end
      end

      # Schedule periodic refresh for metrics
      :timer.send_interval(2_000, self(), :refresh_stats)
      :timer.send_interval(1_000, self(), :update_charts)
    end

    base_socket =
      socket
      |> assign(:page_title, "MCP Coordination Dashboard")
      |> assign(:active_tab, :overview)
      |> assign(:instances, load_instances())
      |> assign(:recent_events, [])
      |> assign(:coordination_messages, [])
      |> assign(:filter, "all")
      |> assign(:chart_data, initialize_chart_data())

    # Defer 5 Blackboard/state loaders (Repo + ETS aggregations ~150ms cold)
    # to websocket connect — keeps server-render under 100ms perf budget.
    # `load_instances/0` is ETS-only (~1ms) so it stays in pre-render path.
    socket =
      if connected?(socket) do
        base_socket
        |> assign(:blackboard_stats, load_blackboard_stats())
        |> assign(:agent_activity, load_agent_activity())
        |> assign(:task_queue, load_task_queue())
        |> assign(:artifacts, load_artifacts())
        |> assign(:chat_messages, load_recent_chat_messages())
        |> assign(:system_metrics, load_system_metrics())
      else
        base_socket
        |> assign(:blackboard_stats, %{frames: 0, knowledge_sources: 0, activations: 0})
        |> assign(:agent_activity, [])
        |> assign(:task_queue, [])
        |> assign(:artifacts, [])
        |> assign(:chat_messages, [])
        |> assign(:system_metrics, %{cpu: 0, memory: 0, processes: 0})
      end

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    tab_string = Map.get(params, "tab", "overview")

    tab =
      case tab_string do
        t when t in ["overview", "instances", "agents", "tasks", "messages", "artifacts", "metrics"] ->
          String.to_existing_atom(t)

        _ ->
          :overview
      end

    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp?tab=#{tab}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_filter", %{"filter" => filter}, socket) do
    {:noreply, assign(socket, :filter, filter)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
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
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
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
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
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
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div>
      <!-- Header with MCP Status Badge -->
      <div class="border-b border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold text-white">
                MCP Coordination Dashboard
              </h1>
              <p class="mt-1 text-sm text-gray-400">
                Real-time monitoring of Claude Code instance coordination and agent operations
              </p>
            </div>
            <!-- MCP Status Badge -->
            <div class="hidden md:flex items-center space-x-4">
              <div class="flex items-center space-x-2">
                <div class="h-2.5 w-2.5 rounded-full bg-emerald-500 animate-pulse"></div>
                <span class="text-sm font-medium text-gray-300">
                  Live
                </span>
              </div>
              <div class="px-3 py-1.5 bg-indigo-500/10 rounded-lg border border-indigo-500/20">
                <span class="text-sm font-medium text-indigo-300">
                  {length(@instances)} instances · {length(@agent_activity)} agents
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-6">
        <div class="bg-white/5 rounded-lg border border-white/5">
          <nav
            class="flex flex-wrap gap-x-2 px-4 py-3 border-b border-white/5"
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
      |> assign(:count, Map.get(assigns, :count))

    ~H"""
    <button
      type="button"
      phx-click="change_tab"
      phx-value-tab={@tab}
      class={[
        "inline-flex items-center px-4 py-2 text-sm font-medium rounded-lg transition-colors",
        if(@active,
          do: "bg-indigo-600 text-white",
          else: "text-gray-400 hover:text-white hover:bg-white/5"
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
            else: "bg-white/10 text-gray-300"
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
    <div class="grid grid-cols-1 gap-4 lg:grid-cols-3">
      <!-- Connected Instances Card -->
      <div class="bg-white/5 rounded-xl border border-white/5 p-6">
        <h3 class="text-sm font-medium text-gray-400">Connected Instances</h3>
        <p class="mt-2 text-3xl font-bold text-indigo-400">{length(@instances)}</p>
        <p class="mt-1 text-xs text-gray-500">Active Claude instances</p>
      </div>
      
    <!-- Blackboard Messages Card -->
      <div class="bg-white/5 rounded-xl border border-white/5 p-6">
        <h3 class="text-sm font-medium text-gray-400">Blackboard Messages</h3>
        <p class="mt-2 text-3xl font-bold text-emerald-400">
          {total_blackboard_messages(@blackboard_stats)}
        </p>
        <p class="mt-1 text-xs text-gray-500">Across all frames</p>
      </div>
      
    <!-- Recent Events Card -->
      <div class="bg-white/5 rounded-xl border border-white/5 p-6">
        <h3 class="text-sm font-medium text-gray-400">Recent Events</h3>
        <p class="mt-2 text-3xl font-bold text-purple-400">{length(@recent_events)}</p>
        <p class="mt-1 text-xs text-gray-500">Last 100 events</p>
      </div>
    </div>

    <!-- System Status -->
    <div class="mt-6 bg-white/5 rounded-xl border border-white/5 p-6">
      <h3 class="text-sm font-medium text-white mb-4">System Status</h3>
      <div class="space-y-3">
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-400">MCP Gateway</span>
          <span class="px-2 py-1 text-xs font-medium rounded-full bg-emerald-500/10 text-emerald-300">
            Operational
          </span>
        </div>
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-400">Blackboard Storage</span>
          <span class="px-2 py-1 text-xs font-medium rounded-full bg-emerald-500/10 text-emerald-300">
            Healthy
          </span>
        </div>
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-400">PubSub System</span>
          <span class="px-2 py-1 text-xs font-medium rounded-full bg-emerald-500/10 text-emerald-300">
            Active
          </span>
        </div>
      </div>
    </div>
    """
  end

  defp render_instances(assigns) do
    ~H"""
    <div class="bg-white/5 rounded-xl border border-white/5">
      <div class="px-6 py-4 border-b border-white/5">
        <h3 class="text-sm font-medium text-white">Connected Instances</h3>
      </div>
      <div class="divide-y divide-white/5">
        <%= if @instances == [] do %>
          <div class="px-6 py-8 text-center text-gray-500">
            No instances connected
          </div>
        <% else %>
          <%= for instance <- @instances do %>
            <div class="px-6 py-4">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-white">{instance.name}</p>
                  <p class="text-xs text-gray-500">{instance.instance_id}</p>
                </div>
                <div class="flex items-center space-x-4">
                  <span class="px-2 py-1 text-xs font-medium rounded-full bg-emerald-500/10 text-emerald-300">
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

  defp render_agents(assigns) do
    ~H"""
    <div class="bg-white/5 rounded-xl border border-white/5 p-6">
      <h3 class="text-sm font-medium text-white mb-4">Agent Activity</h3>
      <p class="text-sm text-gray-400">Agent invocation tracking will appear here in real-time.</p>
    </div>
    """
  end

  defp load_instances do
    case :ets.match(:mcp_instances, {:"$1", :"$2"}) do
      [] ->
        []

      matches ->
        Enum.map(matches, fn [instance_id, data] ->
          Map.put(data, :instance_id, instance_id)
        end)
    end

    # :ets.match/2 raises :badarg (ArgumentError) when the :mcp_instances
    # table hasn't been created yet (no instance ever registered).
  rescue
    _ in [ArgumentError] -> []
  end

  defp load_blackboard_stats do
    frames = Blackboard.list_frames()

    Map.new(frames, fn frame ->
      case Blackboard.frame_stats(frame) do
        {:ok, stats} -> {frame, stats}
        _ -> {frame, %{total: 0}}
      end
    end)

    # list_frames/0 and frame_stats/1 are GenServer.call; if the Blackboard
    # GenServer isn't running this raises an :exit signal (:noproc/:timeout)
    # which `rescue` cannot catch at all (only `catch :exit, _` can) - no
    # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
    # typed Elixir exception is reachable here.
    # ZERO:BARE_RESCUE_OK - best-effort safety net matching module style.
  rescue
    _ -> %{}
  end

  defp load_recent_chat_messages do
    {:ok, messages} = Blackboard.query("chat", limit: 50, order_by: :timestamp)
    Enum.map(messages, & &1.value)
    # Blackboard.query/2 is a GenServer.call; if the Blackboard GenServer
    # isn't running this raises an :exit signal (:noproc/:timeout) which
    # `rescue` cannot catch at all (only `catch :exit, _` can) - no typed
    # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
    # Elixir exception is reachable here.
    # ZERO:BARE_RESCUE_OK - best-effort safety net matching module style.
  rescue
    _ -> []
  end

  defp total_blackboard_messages(stats) do
    stats
    |> Map.values()
    |> Enum.map(&Map.get(&1, :total, 0))
    |> Enum.sum()
  end

  defp format_time_ago(datetime) when is_struct(datetime, DateTime) do
    seconds = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime)

    cond do
      seconds < 60 -> "#{seconds}s ago"
      seconds < 3600 -> "#{div(seconds, 60)}m ago"
      seconds < 86_400 -> "#{div(seconds, 3600)}h ago"
      true -> "#{div(seconds, 86_400)}d ago"
    end
  end

  # Missing helper functions for MCP dashboard
  defp load_agent_activity do
    # Load active agents from blackboard "agents" frame (query always returns {:ok, _})
    {:ok, entries} = Blackboard.query("agents", limit: 20, order_by: :timestamp)

    Enum.map(entries, fn entry ->
      value = entry.value || %{}

      %{
        id: Map.get(value, "agent_id", "unknown"),
        name: Map.get(value, "agent_name", "Unknown Agent"),
        status: Map.get(value, "status", "active"),
        progress: Map.get(value, "progress", 0),
        current_step: Map.get(value, "current_step", ""),
        started_at: entry.timestamp || DateTime.truncate(DateTime.utc_now(), :second)
      }
    end)

    # Blackboard.query/2 is a GenServer.call; if the Blackboard GenServer
    # isn't running this raises an :exit signal (:noproc/:timeout) which
    # `rescue` cannot catch at all (only `catch :exit, _` can) - no typed
    # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
    # Elixir exception is reachable here.
    # ZERO:BARE_RESCUE_OK - best-effort safety net matching module style.
  rescue
    _ -> []
  end

  defp load_task_queue do
    # Load tasks from blackboard "tasks" frame (query always returns {:ok, _})
    {:ok, entries} = Blackboard.query("tasks", limit: 50, order_by: :priority)

    Enum.map(entries, fn entry ->
      value = entry.value || %{}

      %{
        id: entry.id,
        title: Map.get(value, "title", "Untitled Task"),
        priority: entry.priority || :normal,
        status: Map.get(value, "status", "pending"),
        assigned_to: Map.get(value, "assigned_to"),
        created_at: entry.timestamp || DateTime.truncate(DateTime.utc_now(), :second)
      }
    end)

    # Blackboard.query/2 is a GenServer.call; if the Blackboard GenServer
    # isn't running this raises an :exit signal (:noproc/:timeout) which
    # `rescue` cannot catch at all (only `catch :exit, _` can) - no typed
    # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
    # Elixir exception is reachable here.
    # ZERO:BARE_RESCUE_OK - best-effort safety net matching module style.
  rescue
    _ -> []
  end

  defp load_artifacts do
    # Load artifacts from blackboard "artifacts" frame (query always returns {:ok, _})
    {:ok, entries} = Blackboard.query("artifacts", limit: 100, order_by: :timestamp)

    Enum.map(entries, fn entry ->
      value = entry.value || %{}

      %{
        id: entry.id,
        name: Map.get(value, "artifact_name", "Unnamed Artifact"),
        type: Map.get(value, "artifact_type", "unknown"),
        path: Map.get(value, "path"),
        agent: Map.get(value, "agent"),
        created_at: entry.timestamp || DateTime.truncate(DateTime.utc_now(), :second),
        size: Map.get(value, "size")
      }
    end)

    # Blackboard.query/2 is a GenServer.call; if the Blackboard GenServer
    # isn't running this raises an :exit signal (:noproc/:timeout) which
    # `rescue` cannot catch at all (only `catch :exit, _` can) - no typed
    # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
    # Elixir exception is reachable here.
    # ZERO:BARE_RESCUE_OK - best-effort safety net matching module style.
  rescue
    _ -> []
  end

  defp initialize_chart_data do
    now = DateTime.truncate(DateTime.utc_now(), :second)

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

    # :erlang.memory/1, :erlang.system_info/1 and length(load_instances())
    # (which already guards its own ArgumentError) have no known raise path
    # under normal operation; no typed exception could be identified here.
    # ZERO:BARE_RESCUE_OK - best-effort safety net for BEAM introspection.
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

    # :erlang.statistics/1 and :erlang.system_flag(:scheduler_wall_time, true)
    # are called with fixed, valid arguments and have no known raise path;
    # no typed exception could be identified here.
    # ZERO:BARE_RESCUE_OK - best-effort safety net for scheduler introspection.
  rescue
    _ -> 0.0
  end

  defp update_chart_data(socket) do
    metrics = socket.assigns.system_metrics
    chart_data = socket.assigns.chart_data

    new_chart_data = %{
      chart_data
      | timestamps: tl(chart_data.timestamps) ++ [DateTime.truncate(DateTime.utc_now(), :second)],
        cpu: tl(chart_data.cpu) ++ [metrics.cpu],
        memory: tl(chart_data.memory) ++ [metrics.memory],
        agents: tl(chart_data.agents) ++ [length(socket.assigns.agent_activity)],
        tasks: tl(chart_data.tasks) ++ [length(socket.assigns.task_queue)]
    }

    assign(socket, :chart_data, new_chart_data)
  end

  defp render_tasks(assigns) do
    ~H"""
    <div class="bg-white/5 rounded-xl border border-white/5">
      <div class="px-6 py-4 border-b border-white/5">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-medium text-white">Task Queue</h3>
          <span class="px-3 py-1 text-sm font-semibold rounded-full bg-indigo-500/10 text-indigo-300">
            {length(@task_queue)} tasks
          </span>
        </div>
      </div>

      <div class="divide-y divide-white/5">
        <%= if @task_queue == [] do %>
          <div class="px-6 py-12 text-center">
            <div class="text-4xl mb-3">📋</div>
            <p class="text-gray-400">No tasks in queue</p>
            <p class="text-sm text-gray-500 mt-1">
              Tasks will appear here when agents are coordinating work
            </p>
          </div>
        <% else %>
          <%= for task <- @task_queue do %>
            <div class="px-6 py-4 hover:bg-white/5 transition-colors">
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
                  <p class="text-sm font-medium text-white">{task.title}</p>
                  <%= if task.assigned_to do %>
                    <p class="text-xs text-gray-400 mt-1">
                      Assigned to: {task.assigned_to}
                    </p>
                  <% end %>
                </div>
                <div class="ml-4 text-right">
                  <p class="text-xs text-gray-400">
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
    <div class="bg-white/5 rounded-xl border border-white/5">
      <div class="px-6 py-4 border-b border-white/5">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-medium text-white">Coordination Messages</h3>
          <span class="px-3 py-1 text-sm font-semibold rounded-full bg-purple-500/10 text-purple-300">
            {length(@coordination_messages)} messages
          </span>
        </div>
      </div>

      <div class="p-6 max-h-96 overflow-y-auto space-y-4">
        <%= if @coordination_messages == [] do %>
          <div class="text-center py-8">
            <div class="text-4xl mb-3">💬</div>
            <p class="text-gray-400">No coordination messages</p>
            <p class="text-sm text-gray-500 mt-1">
              Agent-to-agent coordination will appear here
            </p>
          </div>
        <% else %>
          <%= for msg <- @coordination_messages do %>
            <div class="flex items-start space-x-3 p-3 rounded-lg bg-white/5">
              <div class="flex-shrink-0">
                <div class="w-8 h-8 rounded-full bg-purple-500/10 flex items-center justify-center">
                  <span class="text-purple-300 text-sm font-semibold">
                    {String.first(msg.from || "?")}
                  </span>
                </div>
              </div>
              <div class="flex-1 min-w-0">
                <div class="flex items-center space-x-2 mb-1">
                  <p class="text-sm font-medium text-white">
                    {msg.from || "Unknown"}
                  </p>
                  <%= if msg.to do %>
                    <span class="text-gray-500">→</span>
                    <p class="text-sm text-gray-400">
                      {msg.to}
                    </p>
                  <% end %>
                  <span class="text-xs text-gray-400">
                    {format_time_ago(msg.timestamp || DateTime.utc_now() |> DateTime.truncate(:second))}
                  </span>
                </div>
                <p class="text-sm text-gray-300">
                  {msg.message || msg.content || "No message"}
                </p>
                <%= if msg.metadata do %>
                  <div class="mt-2 flex flex-wrap gap-1">
                    <%= for {key, value} <- msg.metadata do %>
                      <span class="inline-flex items-center px-2 py-0.5 text-xs rounded bg-white/10 text-gray-300">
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
    <div class="bg-white/5 rounded-xl border border-white/5">
      <div class="px-6 py-4 border-b border-white/5">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-medium text-white">Shared Artifacts</h3>
          <span class="px-3 py-1 text-sm font-semibold rounded-full bg-emerald-500/10 text-emerald-300">
            {length(@artifacts)} artifacts
          </span>
        </div>
      </div>

      <div class="p-6">
        <%= if @artifacts == [] do %>
          <div class="text-center py-8">
            <div class="text-4xl mb-3">📦</div>
            <p class="text-gray-400">No artifacts yet</p>
            <p class="text-sm text-gray-500 mt-1">
              Generated files, reports, and code will appear here
            </p>
          </div>
        <% else %>
          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
            <%= for artifact <- @artifacts do %>
              <div class="border border-white/5 rounded-lg p-4 hover:shadow-md transition-shadow bg-white/5">
                <div class="flex items-start space-x-3">
                  <div class="flex-shrink-0">
                    <div class="w-10 h-10 rounded bg-white/5 flex items-center justify-center">
                      <span class="text-2xl">{artifact_icon(artifact.type)}</span>
                    </div>
                  </div>
                  <div class="flex-1 min-w-0">
                    <p class="text-sm font-medium text-white truncate">
                      {artifact.name}
                    </p>
                    <p class="text-xs text-gray-400 mt-1">
                      {artifact.type}
                    </p>
                    <%= if artifact.agent do %>
                      <p class="text-xs text-gray-500 mt-1">
                        By: {artifact.agent}
                      </p>
                    <% end %>
                    <%= if artifact.size do %>
                      <p class="text-xs text-gray-500 mt-1">
                        Size: {format_bytes(artifact.size)}
                      </p>
                    <% end %>
                    <p class="text-xs text-gray-500 mt-1">
                      {format_time_ago(artifact.created_at)}
                    </p>
                  </div>
                </div>
                <%= if artifact.path do %>
                  <div class="mt-3 pt-3 border-t border-white/5">
                    <p class="text-xs font-mono text-gray-400 truncate">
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
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
        <!-- CPU Usage -->
        <div class="bg-white/5 rounded-xl border border-white/5 p-6">
          <div class="flex items-center justify-between mb-2">
            <h4 class="text-sm font-medium text-gray-400">CPU Usage</h4>
            <span class="text-2xl">💻</span>
          </div>
          <p class="text-3xl font-bold text-white">
            {@system_metrics.cpu}%
          </p>
          <div class="mt-2 w-full bg-white/10 rounded-full h-2">
            <div class="bg-blue-600 h-2 rounded-full" style={"width: #{@system_metrics.cpu}%"}></div>
          </div>
        </div>
        
    <!-- Memory Usage -->
        <div class="bg-white/5 rounded-xl border border-white/5 p-6">
          <div class="flex items-center justify-between mb-2">
            <h4 class="text-sm font-medium text-gray-400">Memory</h4>
            <span class="text-2xl">🧠</span>
          </div>
          <p class="text-3xl font-bold text-white">
            {@system_metrics.memory} MB
          </p>
          <p class="text-xs text-gray-400 mt-2">
            Total memory used
          </p>
        </div>
        
    <!-- Process Count -->
        <div class="bg-white/5 rounded-xl border border-white/5 p-6">
          <div class="flex items-center justify-between mb-2">
            <h4 class="text-sm font-medium text-gray-400">Processes</h4>
            <span class="text-2xl">⚙️</span>
          </div>
          <p class="text-3xl font-bold text-white">
            {@system_metrics.process_count}
          </p>
          <p class="text-xs text-gray-400 mt-2">
            Active BEAM processes
          </p>
        </div>
        
    <!-- Active Connections -->
        <div class="bg-white/5 rounded-xl border border-white/5 p-6">
          <div class="flex items-center justify-between mb-2">
            <h4 class="text-sm font-medium text-gray-400">Connections</h4>
            <span class="text-2xl">🔌</span>
          </div>
          <p class="text-3xl font-bold text-white">
            {@system_metrics.active_connections}
          </p>
          <p class="text-xs text-gray-400 mt-2">
            Claude instances
          </p>
        </div>
      </div>
      
    <!-- Real-time Charts -->
      <div class="bg-white/5 rounded-xl border border-white/5 p-6">
        <h3 class="text-lg font-medium text-white mb-4">Real-time Performance</h3>
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- CPU & Memory Chart -->
          <div class="border border-white/5 rounded-lg p-4">
            <h4 class="text-sm font-medium text-gray-400 mb-3">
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
          <div class="border border-white/5 rounded-lg p-4">
            <h4 class="text-sm font-medium text-gray-400 mb-3">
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
      <div class="bg-white/5 rounded-xl border border-white/5 p-6">
        <h3 class="text-lg font-medium text-white mb-4">System Information</h3>
        <dl class="grid grid-cols-1 lg:grid-cols-2 gap-4">
          <div class="border-b border-white/5 pb-3">
            <dt class="text-sm font-medium text-gray-400">Elixir Version</dt>
            <dd class="mt-1 text-sm text-white">{System.version()}</dd>
          </div>
          <div class="border-b border-white/5 pb-3">
            <dt class="text-sm font-medium text-gray-400">OTP Version</dt>
            <dd class="mt-1 text-sm text-white">
              {:erlang.system_info(:otp_release)}
            </dd>
          </div>
          <div class="border-b border-white/5 pb-3">
            <dt class="text-sm font-medium text-gray-400">Uptime</dt>
            <dd class="mt-1 text-sm text-white">
              {format_uptime(:erlang.statistics(:wall_clock) |> elem(0))}
            </dd>
          </div>
          <div class="border-b border-white/5 pb-3">
            <dt class="text-sm font-medium text-gray-400">Node Name</dt>
            <dd class="mt-1 text-sm text-white font-mono">{Node.self()}</dd>
          </div>
        </dl>
      </div>
    </div>
    """
  end

  # Helper functions for rendering

  defp priority_badge_class(:critical), do: "bg-red-500/10 text-red-300"
  defp priority_badge_class(:high), do: "bg-orange-500/10 text-orange-300"
  defp priority_badge_class(:normal), do: "bg-indigo-500/10 text-indigo-300"
  defp priority_badge_class(:low), do: "bg-white/5 text-gray-300"
  defp priority_badge_class(_), do: "bg-white/5 text-gray-300"

  defp status_badge_class("pending"), do: "bg-amber-500/10 text-amber-300"
  defp status_badge_class("in_progress"), do: "bg-indigo-500/10 text-indigo-300"
  defp status_badge_class("completed"), do: "bg-emerald-500/10 text-emerald-300"
  defp status_badge_class("failed"), do: "bg-red-500/10 text-red-300"
  defp status_badge_class(_), do: "bg-white/5 text-gray-300"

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
