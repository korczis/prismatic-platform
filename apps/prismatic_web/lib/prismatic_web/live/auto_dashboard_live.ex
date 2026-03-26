defmodule PrismaticWeb.AutoDashboardLive do
  @moduledoc """
  Auto Development Loop Dashboard LiveView.

  Real-time monitoring and control dashboard for the autonomous GitLab
  issue development loop. Shows current work item, queue, history,
  and real-time progress log.

  ## PubSub Subscriptions

  - `auto:status` - Coordinator status changes
  - `auto:work_item` - Current work item updates
  - `auto:queue` - Queue changes
  - `auto:history` - History updates
  - `auto:progress` - Real-time progress log entries

  ## Routes

  - `/hub/auto` - Main dashboard (index)
  - `/hub/auto/:tab` - Tab-specific view (overview, queue, history, log)
  """

  use PrismaticWeb, :live_view

  require Logger

  alias Prismatic.Auto.Coordinator

  @refresh_interval 5000
  @pubsub_topics ["auto:status", "auto:work_item", "auto:queue", "auto:history", "auto:progress"]

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Enum.each(@pubsub_topics, &Phoenix.PubSub.subscribe(Prismatic.PubSub, &1))
      :timer.send_interval(@refresh_interval, self(), :refresh_data)
      Logger.info("[AutoDashboardLive] Connected - subscribed to auto:* topics")
    end

    state = fetch_coordinator_state()

    socket =
      socket
      |> assign(:page_title, "Auto Development Loop")
      |> assign(:active_tab, "overview")
      |> assign(:status, Map.get(state, :status, :idle))
      |> assign(:current_item, Map.get(state, :current_item))
      |> assign(:queue, Map.get(state, :queue, []))
      |> assign(:history, Map.get(state, :history, []))
      |> assign(:progress_log, [])
      |> assign(:cycle_count, Map.get(state, :cycle_count, 0))
      |> assign(:error_count, Map.get(state, :error_count, 0))
      |> assign(:last_sync_at, Map.get(state, :last_sync_at))
      |> assign(:has_gitlab_token, Map.get(state, :has_gitlab_token, false))

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"tab" => tab}, _uri, socket) when tab in ["overview", "queue", "history", "log"] do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, :active_tab, "overview")}
  end

  # ============================================================================
  # EVENT HANDLERS
  # ============================================================================

  @impl true
  def handle_event("start_loop", _params, socket) do
    case Coordinator.start_loop() do
      :ok -> {:noreply, assign(socket, :status, :running)}
      {:error, :already_running} -> {:noreply, socket}
    end
  end

  def handle_event("stop_loop", _params, socket) do
    Coordinator.stop_loop()
    {:noreply, assign(socket, :status, :stopping)}
  end

  def handle_event("pause_loop", _params, socket) do
    Coordinator.pause_loop()
    {:noreply, assign(socket, :status, :paused)}
  end

  def handle_event("refresh_queue", _params, socket) do
    case Coordinator.refresh_queue() do
      {:ok, count} ->
        {:noreply, put_flash(socket, :info, "Refreshed: #{count} issues in queue")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Refresh failed: #{inspect(reason)}")}
    end
  end

  def handle_event("skip_current", _params, socket) do
    Coordinator.skip_current()
    {:noreply, socket}
  end

  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/hub/auto/#{tab}")}
  end

  # ============================================================================
  # PUBSUB HANDLERS
  # ============================================================================

  @impl true
  def handle_info({:auto_status_changed, data}, socket) do
    {:noreply,
     socket
     |> assign(:status, data.status)
     |> assign(:cycle_count, data.cycle_count)
     |> assign(:error_count, data.error_count)
     |> assign(:last_sync_at, data.last_sync_at)}
  end

  def handle_info({:work_item_updated, item}, socket) do
    {:noreply, assign(socket, :current_item, item)}
  end

  def handle_info({:queue_updated, queue}, socket) do
    {:noreply, assign(socket, :queue, queue)}
  end

  def handle_info({:history_updated, history}, socket) do
    {:noreply, assign(socket, :history, history)}
  end

  def handle_info({:progress_log, entry}, socket) do
    log = [entry | Enum.take(socket.assigns.progress_log, 99)]
    {:noreply, assign(socket, :progress_log, log)}
  end

  def handle_info(:refresh_data, socket) do
    state = fetch_coordinator_state()

    {:noreply,
     socket
     |> assign(:status, Map.get(state, :status, socket.assigns.status))
     |> assign(:cycle_count, Map.get(state, :cycle_count, socket.assigns.cycle_count))
     |> assign(:error_count, Map.get(state, :error_count, socket.assigns.error_count))}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  # ============================================================================
  # RENDER
  # ============================================================================

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-white p-6">
      <!-- Header -->
      <div class="flex items-center justify-between mb-6">
        <div>
          <h1 class="text-2xl font-bold text-white">Auto Development Loop</h1>
          <p class="text-sm text-gray-400">Autonomous GitLab issue processing</p>
        </div>
        <div class="flex items-center gap-3">
          <%= render_status_badge(assigns) %>
          <%= render_controls(assigns) %>
        </div>
      </div>

      <!-- Stats Bar -->
      <div class="grid grid-cols-2 md:grid-cols-5 gap-4 mb-6">
        <div class="bg-gray-900 border border-gray-700 rounded-lg p-4">
          <p class="text-xs text-gray-400 uppercase">Status</p>
          <p class="text-lg font-bold"><%= status_text(@status) %></p>
        </div>
        <div class="bg-gray-900 border border-gray-700 rounded-lg p-4">
          <p class="text-xs text-gray-400 uppercase">Cycles</p>
          <p class="text-lg font-bold"><%= @cycle_count %></p>
        </div>
        <div class="bg-gray-900 border border-gray-700 rounded-lg p-4">
          <p class="text-xs text-gray-400 uppercase">Queue</p>
          <p class="text-lg font-bold"><%= length(@queue) %></p>
        </div>
        <div class="bg-gray-900 border border-gray-700 rounded-lg p-4">
          <p class="text-xs text-gray-400 uppercase">Completed</p>
          <p class="text-lg font-bold text-green-400"><%= Enum.count(@history, &(&1.status == :completed)) %></p>
        </div>
        <div class="bg-gray-900 border border-gray-700 rounded-lg p-4">
          <p class="text-xs text-gray-400 uppercase">Errors</p>
          <p class="text-lg font-bold text-red-400"><%= @error_count %></p>
        </div>
      </div>

      <!-- GitLab Token Warning -->
      <%= if not @has_gitlab_token do %>
        <div class="bg-yellow-900/30 border border-yellow-600 rounded-lg p-4 mb-6">
          <p class="text-yellow-200 font-medium">GITLAB_TOKEN not configured</p>
          <p class="text-sm text-yellow-300">Set GITLAB_TOKEN environment variable to enable GitLab issue fetching.</p>
        </div>
      <% end %>

      <!-- Tab Navigation -->
      <div class="flex gap-1 mb-6 border-b border-gray-700">
        <.tab_button tab="overview" active={@active_tab} />
        <.tab_button tab="queue" active={@active_tab} />
        <.tab_button tab="history" active={@active_tab} />
        <.tab_button tab="log" active={@active_tab} />
      </div>

      <!-- Tab Content -->
      <div>
        <%= case @active_tab do %>
          <% "overview" -> %>
            <%= render_overview(assigns) %>
          <% "queue" -> %>
            <%= render_queue_tab(assigns) %>
          <% "history" -> %>
            <%= render_history_tab(assigns) %>
          <% "log" -> %>
            <%= render_log_tab(assigns) %>
          <% _ -> %>
            <%= render_overview(assigns) %>
        <% end %>
      </div>
    </div>
    """
  end

  # ============================================================================
  # COMPONENT RENDERERS
  # ============================================================================

  defp render_status_badge(assigns) do
    ~H"""
    <span class={[
      "px-3 py-1 rounded-full text-sm font-medium",
      status_badge_class(@status)
    ]}>
      <%= status_text(@status) %>
    </span>
    """
  end

  defp render_controls(assigns) do
    ~H"""
    <div class="flex gap-2">
      <%= if @status == :idle or @status == :paused do %>
        <button phx-click="start_loop" class="px-4 py-2 bg-green-600 hover:bg-green-700 text-white rounded-lg text-sm font-medium">
          Start
        </button>
      <% end %>
      <%= if @status == :running do %>
        <button phx-click="pause_loop" class="px-4 py-2 bg-yellow-600 hover:bg-yellow-700 text-white rounded-lg text-sm font-medium">
          Pause
        </button>
        <button phx-click="stop_loop" class="px-4 py-2 bg-red-600 hover:bg-red-700 text-white rounded-lg text-sm font-medium">
          Stop
        </button>
      <% end %>
      <button phx-click="refresh_queue" class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg text-sm font-medium">
        Refresh
      </button>
    </div>
    """
  end

  defp render_overview(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <!-- Current Work Item -->
      <div class="bg-gray-900 border border-gray-700 rounded-lg p-6">
        <h2 class="text-lg font-semibold mb-4 text-gray-200">Current Work Item</h2>
        <%= if @current_item do %>
          <div class="space-y-3">
            <div class="flex items-center gap-2">
              <%= render_priority_badge(Map.get(@current_item, :priority, :medium)) %>
              <span class="text-white font-medium"><%= @current_item.title %></span>
            </div>
            <div class="text-sm text-gray-400">
              <span>Issue #<%= @current_item.gitlab_iid %></span>
              <span class="mx-2">|</span>
              <span class={phase_color(@current_item.status)}>
                <%= phase_text(@current_item.status) %>
              </span>
            </div>
            <%= if @current_item.branch_name do %>
              <p class="text-xs text-gray-500 font-mono"><%= @current_item.branch_name %></p>
            <% end %>
            <%= if @current_item.gitlab_url do %>
              <a href={@current_item.gitlab_url} target="_blank" class="text-blue-400 hover:text-blue-300 text-sm">
                View on GitLab &rarr;
              </a>
            <% end %>
            <button phx-click="skip_current" class="text-sm text-yellow-400 hover:text-yellow-300">
              Skip this item
            </button>
          </div>
        <% else %>
          <p class="text-gray-500 italic">No item in progress</p>
        <% end %>
      </div>

      <!-- Recent Progress -->
      <div class="bg-gray-900 border border-gray-700 rounded-lg p-6">
        <h2 class="text-lg font-semibold mb-4 text-gray-200">Recent Progress</h2>
        <div class="space-y-2 max-h-64 overflow-y-auto">
          <%= if @progress_log == [] do %>
            <p class="text-gray-500 italic">No activity yet</p>
          <% else %>
            <%= for entry <- Enum.take(@progress_log, 10) do %>
              <div class="flex items-start gap-2 text-sm">
                <span class="text-gray-500 font-mono text-xs whitespace-nowrap">
                  <%= format_time(entry.timestamp) %>
                </span>
                <span class={["text-xs px-1.5 py-0.5 rounded", phase_badge_class(entry.status)]}>
                  <%= entry.status %>
                </span>
                <span class="text-gray-300"><%= entry.message %></span>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>

      <!-- Queue Preview -->
      <div class="bg-gray-900 border border-gray-700 rounded-lg p-6">
        <h2 class="text-lg font-semibold mb-4 text-gray-200">
          Queue (<%= length(@queue) %> items)
        </h2>
        <div class="space-y-2">
          <%= if @queue == [] do %>
            <p class="text-gray-500 italic">Queue empty</p>
          <% else %>
            <%= for item <- Enum.take(@queue, 5) do %>
              <div class="flex items-center gap-2 text-sm">
                <%= render_priority_badge(item.priority) %>
                <span class="text-gray-300 truncate"><%= item.title %></span>
                <span class="text-gray-500 text-xs">#<%= item.gitlab_iid %></span>
              </div>
            <% end %>
            <%= if length(@queue) > 5 do %>
              <p class="text-gray-500 text-sm">... and <%= length(@queue) - 5 %> more</p>
            <% end %>
          <% end %>
        </div>
      </div>

      <!-- History Preview -->
      <div class="bg-gray-900 border border-gray-700 rounded-lg p-6">
        <h2 class="text-lg font-semibold mb-4 text-gray-200">
          Recent History (<%= length(@history) %> items)
        </h2>
        <div class="space-y-2">
          <%= if @history == [] do %>
            <p class="text-gray-500 italic">No completed items yet</p>
          <% else %>
            <%= for item <- Enum.take(@history, 5) do %>
              <div class="flex items-center gap-2 text-sm">
                <%= render_status_icon(item.status) %>
                <span class="text-gray-300 truncate"><%= item.title %></span>
                <span class="text-gray-500 text-xs">#<%= item.gitlab_iid %></span>
                <%= if item.commit_sha do %>
                  <span class="text-gray-500 font-mono text-xs"><%= String.slice(item.commit_sha, 0, 7) %></span>
                <% end %>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_queue_tab(assigns) do
    ~H"""
    <div class="bg-gray-900 border border-gray-700 rounded-lg">
      <div class="p-4 border-b border-gray-700 flex items-center justify-between">
        <h2 class="text-lg font-semibold text-gray-200">Issue Queue</h2>
        <button phx-click="refresh_queue" class="text-sm text-blue-400 hover:text-blue-300">
          Refresh from GitLab
        </button>
      </div>
      <div class="divide-y divide-gray-800">
        <%= if @queue == [] do %>
          <div class="p-8 text-center text-gray-500">
            <p class="text-lg">Queue is empty</p>
            <p class="text-sm mt-2">Click "Refresh from GitLab" to fetch eligible issues</p>
          </div>
        <% else %>
          <%= for {item, idx} <- Enum.with_index(@queue) do %>
            <div class="p-4 hover:bg-gray-800/50">
              <div class="flex items-center gap-3">
                <span class="text-gray-500 text-sm w-6"><%= idx + 1 %>.</span>
                <%= render_priority_badge(item.priority) %>
                <div class="flex-1 min-w-0">
                  <p class="text-white font-medium truncate"><%= item.title %></p>
                  <p class="text-sm text-gray-400">
                    #<%= item.gitlab_iid %>
                    <%= if item.labels != [] do %>
                      <span class="mx-1">|</span>
                      <%= for label <- Enum.take(item.labels || [], 3) do %>
                        <span class="text-xs bg-gray-700 text-gray-300 px-1.5 py-0.5 rounded mr-1"><%= label %></span>
                      <% end %>
                    <% end %>
                  </p>
                </div>
                <%= if item.gitlab_url do %>
                  <a href={item.gitlab_url} target="_blank" class="text-blue-400 hover:text-blue-300 text-sm">
                    GitLab
                  </a>
                <% end %>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_history_tab(assigns) do
    ~H"""
    <div class="bg-gray-900 border border-gray-700 rounded-lg">
      <div class="p-4 border-b border-gray-700">
        <h2 class="text-lg font-semibold text-gray-200">Completed Items</h2>
      </div>
      <div class="divide-y divide-gray-800">
        <%= if @history == [] do %>
          <div class="p-8 text-center text-gray-500">
            <p>No completed items yet</p>
          </div>
        <% else %>
          <%= for item <- @history do %>
            <div class="p-4 hover:bg-gray-800/50">
              <div class="flex items-center gap-3">
                <%= render_status_icon(item.status) %>
                <div class="flex-1 min-w-0">
                  <p class="text-white font-medium truncate"><%= item.title %></p>
                  <div class="flex items-center gap-2 text-sm text-gray-400">
                    <span>#<%= item.gitlab_iid %></span>
                    <%= if item.commit_sha do %>
                      <span class="font-mono text-xs bg-gray-800 px-1.5 py-0.5 rounded"><%= String.slice(item.commit_sha, 0, 7) %></span>
                    <% end %>
                    <%= if item.branch_name do %>
                      <span class="text-xs text-gray-500"><%= item.branch_name %></span>
                    <% end %>
                    <%= if duration = Prismatic.Auto.WorkItem.duration(item) do %>
                      <span class="text-xs"><%= div(duration, 60) %>m <%= rem(duration, 60) %>s</span>
                    <% end %>
                  </div>
                </div>
                <%= if item.error do %>
                  <span class="text-red-400 text-xs max-w-xs truncate"><%= item.error %></span>
                <% end %>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_log_tab(assigns) do
    ~H"""
    <div class="bg-gray-900 border border-gray-700 rounded-lg">
      <div class="p-4 border-b border-gray-700">
        <h2 class="text-lg font-semibold text-gray-200">Progress Log</h2>
      </div>
      <div class="p-4 font-mono text-sm max-h-[600px] overflow-y-auto">
        <%= if @progress_log == [] do %>
          <p class="text-gray-500">Waiting for activity...</p>
        <% else %>
          <%= for entry <- @progress_log do %>
            <div class="flex items-start gap-3 py-1">
              <span class="text-gray-500 text-xs whitespace-nowrap">
                <%= format_time(entry.timestamp) %>
              </span>
              <span class={["text-xs px-1.5 py-0.5 rounded whitespace-nowrap", phase_badge_class(entry.status)]}>
                <%= entry.status %>
              </span>
              <span class="text-gray-300">
                #<%= entry.gitlab_iid %> - <%= entry.message %>
              </span>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  # ============================================================================
  # HELPER COMPONENTS
  # ============================================================================

  defp tab_button(assigns) do
    ~H"""
    <button
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={[
        "px-4 py-2 text-sm font-medium border-b-2 -mb-px",
        if(@tab == @active, do: "text-blue-400 border-blue-400", else: "text-gray-400 border-transparent hover:text-gray-300")
      ]}
    >
      <%= String.capitalize(@tab) %>
    </button>
    """
  end

  defp render_priority_badge(priority) do
    assigns = %{priority: priority}

    ~H"""
    <span class={[
      "text-xs px-1.5 py-0.5 rounded font-medium",
      priority_badge_class(@priority)
    ]}>
      <%= priority_text(@priority) %>
    </span>
    """
  end

  defp render_status_icon(status) do
    assigns = %{status: status}

    ~H"""
    <span class={[
      "w-5 h-5 flex items-center justify-center rounded-full text-xs",
      status_icon_class(@status)
    ]}>
      <%= status_icon(@status) %>
    </span>
    """
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp fetch_coordinator_state do
    try do
      Coordinator.get_state()
    rescue
      e in [ArgumentError, RuntimeError] ->
        Logger.warning("[AutoDashboardLive] Coordinator unavailable: #{Exception.message(e)}")
        %{}
    catch
      :exit, {:noproc, _} ->
        Logger.debug("[AutoDashboardLive] Coordinator not started yet")
        %{}
    end
  end

  defp status_text(:idle), do: "Idle"
  defp status_text(:running), do: "Running"
  defp status_text(:paused), do: "Paused"
  defp status_text(:stopping), do: "Stopping"
  defp status_text(_), do: "Unknown"

  defp status_badge_class(:idle), do: "bg-gray-700 text-gray-300"
  defp status_badge_class(:running), do: "bg-green-900 text-green-300"
  defp status_badge_class(:paused), do: "bg-yellow-900 text-yellow-300"
  defp status_badge_class(:stopping), do: "bg-red-900 text-red-300"
  defp status_badge_class(_), do: "bg-gray-700 text-gray-300"

  defp priority_text(:critical), do: "P0"
  defp priority_text(:high), do: "P1"
  defp priority_text(:medium), do: "P2"
  defp priority_text(:low), do: "P3"
  defp priority_text(_), do: "P?"

  defp priority_badge_class(:critical), do: "bg-red-900 text-red-300"
  defp priority_badge_class(:high), do: "bg-yellow-900 text-yellow-300"
  defp priority_badge_class(:medium), do: "bg-blue-900 text-blue-300"
  defp priority_badge_class(:low), do: "bg-green-900 text-green-300"
  defp priority_badge_class(_), do: "bg-gray-700 text-gray-300"

  defp phase_color(:analyzing), do: "text-cyan-400"
  defp phase_color(:implementing), do: "text-purple-400"
  defp phase_color(:testing), do: "text-yellow-400"
  defp phase_color(:committing), do: "text-orange-400"
  defp phase_color(:syncing), do: "text-blue-400"
  defp phase_color(:completed), do: "text-green-400"
  defp phase_color(:failed), do: "text-red-400"
  defp phase_color(_), do: "text-gray-400"

  defp phase_text(:queued), do: "Queued"
  defp phase_text(:picked), do: "Picked"
  defp phase_text(:analyzing), do: "Analyzing..."
  defp phase_text(:implementing), do: "Implementing..."
  defp phase_text(:testing), do: "Testing..."
  defp phase_text(:committing), do: "Committing..."
  defp phase_text(:syncing), do: "Syncing to GitLab..."
  defp phase_text(:completed), do: "Completed"
  defp phase_text(:failed), do: "Failed"
  defp phase_text(:skipped), do: "Skipped"
  defp phase_text(_), do: "Unknown"

  defp phase_badge_class(:analyzing), do: "bg-cyan-900/50 text-cyan-300"
  defp phase_badge_class(:implementing), do: "bg-purple-900/50 text-purple-300"
  defp phase_badge_class(:testing), do: "bg-yellow-900/50 text-yellow-300"
  defp phase_badge_class(:committing), do: "bg-orange-900/50 text-orange-300"
  defp phase_badge_class(:syncing), do: "bg-blue-900/50 text-blue-300"
  defp phase_badge_class(:completed), do: "bg-green-900/50 text-green-300"
  defp phase_badge_class(:failed), do: "bg-red-900/50 text-red-300"
  defp phase_badge_class(_), do: "bg-gray-800 text-gray-400"

  defp status_icon(:completed), do: "V"
  defp status_icon(:failed), do: "X"
  defp status_icon(:skipped), do: "-"
  defp status_icon(_), do: "?"

  defp status_icon_class(:completed), do: "bg-green-900 text-green-400"
  defp status_icon_class(:failed), do: "bg-red-900 text-red-400"
  defp status_icon_class(:skipped), do: "bg-gray-700 text-gray-400"
  defp status_icon_class(_), do: "bg-gray-700 text-gray-400"

  defp format_time(nil), do: "--:--:--"

  defp format_time(%DateTime{} = dt) do
    Calendar.strftime(dt, "%H:%M:%S")
  end

  defp format_time(_), do: "--:--:--"
end
