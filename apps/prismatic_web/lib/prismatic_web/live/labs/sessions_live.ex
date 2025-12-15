defmodule PrismaticWeb.Labs.SessionsLive do
  @moduledoc """
  Labs Sessions LiveView.

  Provides interface for managing lab experiment sessions including:
  - Session monitoring and control
  - Real-time experiment progress tracking
  - Session result analysis
  - Performance metrics
  - Session history and logs
  - Resource utilization per session
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => lab_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to lab session events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "labs:sessions:#{lab_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "labs:experiments:#{lab_id}")

      # Start periodic updates
      :timer.send_interval(2000, self(), :update_session_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Lab Sessions")
      |> assign(:current_page, :labs)
      |> assign(:lab_id, lab_id)
      |> assign(:active_tab, "active")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:selected_session, nil)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "active"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_session", %{"session_id" => session_id}, socket) do
    session = Enum.find(socket.assigns.all_sessions, &(&1.id == session_id))
    {:noreply, assign(socket, :selected_session, session)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_session", %{"session_id" => session_id}, socket) do
    socket =
      socket
      |> put_flash(:info, "Session stopped: #{session_id}")
      |> update(:active_sessions, fn sessions ->
        Enum.map(sessions, fn session ->
          if session.id == session_id do
            %{session | status: :stopped}
          else
            session
          end
        end)
      end)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  def handle_info(:update_session_metrics, socket) do
    socket =
      socket
      |> update_session_progress()
      |> update_session_metrics()

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900" data-test="labs-sessions-live">
      <!-- Page Header -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div class="flex items-center">
              <.link
                navigate={~p"/labs/#{@lab_id}"}
                class="mr-4 p-2 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700 transition-colors"
              >
                <.icon name="hero-arrow-left" class="w-5 h-5" />
              </.link>
              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                  Lab Sessions
                </h1>
                <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                  {@lab_data.name}
                </p>
              </div>
            </div>
            <button
              phx-click="refresh_data"
              class="text-gray-900 bg-white border border-gray-300 focus:outline-none hover:bg-gray-100 focus:ring-4 focus:ring-gray-100 font-medium rounded-lg text-sm px-4 py-2.5 dark:bg-gray-800 dark:text-white dark:border-gray-600 dark:hover:bg-gray-700 dark:focus:ring-gray-700 inline-flex items-center"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
            </button>
          </div>
        </div>
      </div>
      
    <!-- Tab Navigation -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8" aria-label="Tabs">
            <.tab_button tab="active" active_tab={@active_tab} label="Active Sessions" count={@active_sessions_count} />
            <.tab_button tab="completed" active_tab={@active_tab} label="Completed" count={0} />
            <.tab_button tab="failed" active_tab={@active_tab} label="Failed" count={0} />
            <.tab_button tab="analytics" active_tab={@active_tab} label="Analytics" />
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= if @loading do %>
          <.loading_skeleton />
        <% else %>
          <%= case @active_tab do %>
            <% "active" -> %>
              <.active_sessions_tab {assigns} />
            <% "completed" -> %>
              <.completed_sessions_tab {assigns} />
            <% "failed" -> %>
              <.failed_sessions_tab {assigns} />
            <% "analytics" -> %>
              <.analytics_tab {assigns} />
            <% _ -> %>
              <.active_sessions_tab {assigns} />
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  # Tab Components

  defp tab_button(assigns) do
    assigns = assign_new(assigns, :count, fn -> nil end)

    ~H"""
    <button
      type="button"
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={[
        "py-4 px-1 border-b-2 text-sm font-medium transition-colors inline-flex items-center",
        if(@tab == @active_tab,
          do: "border-blue-600 text-blue-600 dark:border-blue-400 dark:text-blue-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
    >
      {@label}
      <span
        :if={@count}
        class={[
          "ml-2 text-xs font-medium px-2 py-0.5 rounded-full",
          if(@tab == @active_tab,
            do: "bg-blue-100 text-blue-600 dark:bg-blue-900/50 dark:text-blue-400",
            else: "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-400"
          )
        ]}
      >
        {@count}
      </span>
    </button>
    """
  end

  # Active Sessions Tab
  defp active_sessions_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Stats Cards -->
      <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 sm:gap-6">
        <.session_metric_card
          title="Active Sessions"
          value={@active_sessions_count}
          icon="hero-play-circle"
          color="blue"
        />
        <.session_metric_card
          title="Avg Progress"
          value={"#{@avg_progress}%"}
          icon="hero-chart-bar"
          color="green"
        />
        <.session_metric_card
          title="CPU Usage"
          value={"#{@resource_usage.cpu}%"}
          icon="hero-cpu-chip"
          color="purple"
        />
        <.session_metric_card
          title="Est. Completion"
          value={"#{@est_completion_hours}h"}
          icon="hero-clock"
          color="amber"
        />
      </div>
      
    <!-- Sessions List -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 flex items-center justify-between">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            Running Sessions
          </h3>
          <span class="bg-blue-100 text-blue-800 text-xs font-medium px-2.5 py-0.5 rounded-full dark:bg-blue-900 dark:text-blue-300">
            {length(@active_sessions)} active
          </span>
        </div>
        <div class="p-6">
          <%= if Enum.empty?(@active_sessions) do %>
            <div class="text-center py-12">
              <.icon name="hero-play-circle" class="w-12 h-12 mx-auto text-gray-400 dark:text-gray-500" />
              <p class="mt-4 text-lg font-medium text-gray-900 dark:text-white">No active sessions</p>
              <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
                Start experiments from the lab dashboard to create sessions
              </p>
            </div>
          <% else %>
            <div class="space-y-4">
              <%= for session <- @active_sessions do %>
                <.session_card session={session} lab_id={@lab_id} />
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Completed Sessions Tab
  defp completed_sessions_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 overflow-hidden">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          Completed Sessions
        </h3>
      </div>
      <div class="p-6">
        <div class="text-center py-12">
          <.icon name="hero-check-circle" class="w-12 h-12 mx-auto text-gray-400 dark:text-gray-500" />
          <p class="mt-4 text-lg font-medium text-gray-900 dark:text-white">No completed sessions yet</p>
          <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
            Completed session history and results will appear here
          </p>
        </div>
      </div>
    </div>
    """
  end

  # Failed Sessions Tab
  defp failed_sessions_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 overflow-hidden">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          Failed Sessions
        </h3>
      </div>
      <div class="p-6">
        <div class="text-center py-12">
          <.icon name="hero-exclamation-triangle" class="w-12 h-12 mx-auto text-gray-400 dark:text-gray-500" />
          <p class="mt-4 text-lg font-medium text-gray-900 dark:text-white">No failed sessions</p>
          <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
            Failed session debugging and analysis will appear here
          </p>
        </div>
      </div>
    </div>
    """
  end

  # Analytics Tab
  defp analytics_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 overflow-hidden">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          Session Analytics
        </h3>
      </div>
      <div class="p-6">
        <div class="text-center py-12">
          <.icon name="hero-chart-pie" class="w-12 h-12 mx-auto text-gray-400 dark:text-gray-500" />
          <p class="mt-4 text-lg font-medium text-gray-900 dark:text-white">Analytics coming soon</p>
          <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
            Detailed performance metrics and trends will be available here
          </p>
        </div>
      </div>
    </div>
    """
  end

  # Component Functions

  defp session_metric_card(assigns) do
    color_classes = %{
      "blue" => "text-blue-600 dark:text-blue-400 bg-blue-100 dark:bg-blue-900/30",
      "green" => "text-green-600 dark:text-green-400 bg-green-100 dark:bg-green-900/30",
      "purple" => "text-purple-600 dark:text-purple-400 bg-purple-100 dark:bg-purple-900/30",
      "amber" => "text-amber-600 dark:text-amber-400 bg-amber-100 dark:bg-amber-900/30"
    }

    assigns = assign(assigns, :color_class, Map.get(color_classes, assigns.color, color_classes["blue"]))

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 p-5 hover:shadow-lg transition-shadow duration-200">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">{@title}</p>
          <p class="mt-2 text-2xl font-bold text-gray-900 dark:text-white">{@value}</p>
        </div>
        <div class={["p-3 rounded-xl", @color_class]}>
          <.icon name={@icon} class="w-6 h-6" />
        </div>
      </div>
    </div>
    """
  end

  defp session_card(assigns) do
    ~H"""
    <div class="bg-gray-50 dark:bg-gray-900/50 rounded-xl border border-gray-200 dark:border-gray-700 p-5">
      <div class="flex items-center justify-between mb-4">
        <div>
          <h4 class="text-base font-semibold text-gray-900 dark:text-white">
            {@session.experiment_name}
          </h4>
          <div class="flex items-center mt-1 space-x-3 text-sm text-gray-500 dark:text-gray-400">
            <span>ID: {@session.id}</span>
            <span class="text-gray-300 dark:text-gray-600">|</span>
            <span>Type: {@session.experiment_type}</span>
            <span class="text-gray-300 dark:text-gray-600">|</span>
            <span>Started: {format_timestamp(@session.started_at)}</span>
          </div>
        </div>
        <div class="flex items-center space-x-2">
          <.session_status_badge status={@session.status} />
          <button
            phx-click="view_session"
            phx-value-session_id={@session.id}
            class="text-blue-600 hover:text-blue-800 dark:text-blue-400 dark:hover:text-blue-300 text-sm font-medium"
          >
            View
          </button>
          <button
            phx-click="stop_session"
            phx-value-session_id={@session.id}
            class="text-red-600 hover:text-red-800 dark:text-red-400 dark:hover:text-red-300 text-sm font-medium"
          >
            Stop
          </button>
        </div>
      </div>
      
    <!-- Progress Bar -->
      <div class="mb-4">
        <div class="flex items-center justify-between text-sm mb-1.5">
          <span class="text-gray-600 dark:text-gray-400">Progress</span>
          <span class="font-semibold text-gray-900 dark:text-white">{@session.progress}%</span>
        </div>
        <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2.5">
          <div
            class="bg-gradient-to-r from-blue-500 to-indigo-600 h-2.5 rounded-full transition-all duration-500"
            style={"width: #{@session.progress}%"}
          >
          </div>
        </div>
      </div>
      
    <!-- Resource Usage -->
      <div class="grid grid-cols-3 gap-4">
        <div class="bg-white dark:bg-gray-800 rounded-lg p-3 border border-gray-200 dark:border-gray-700">
          <p class="text-xs text-gray-500 dark:text-gray-400">CPU</p>
          <p class="text-sm font-semibold text-gray-900 dark:text-white">{@session.cpu_usage}%</p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg p-3 border border-gray-200 dark:border-gray-700">
          <p class="text-xs text-gray-500 dark:text-gray-400">Memory</p>
          <p class="text-sm font-semibold text-gray-900 dark:text-white">{@session.memory_usage}%</p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg p-3 border border-gray-200 dark:border-gray-700">
          <p class="text-xs text-gray-500 dark:text-gray-400">ETA</p>
          <p class="text-sm font-semibold text-gray-900 dark:text-white">{@session.eta_minutes}m</p>
        </div>
      </div>
    </div>
    """
  end

  defp session_status_badge(assigns) do
    {bg_class, text_class} = session_status_classes(assigns.status)

    assigns =
      assigns
      |> assign(:bg_class, bg_class)
      |> assign(:text_class, text_class)

    ~H"""
    <span class={["inline-flex items-center px-2.5 py-1 rounded-full text-xs font-medium uppercase", @bg_class, @text_class]}>
      {@status |> to_string()}
    </span>
    """
  end

  defp session_status_classes(:running), do: {"bg-blue-100 dark:bg-blue-900/30", "text-blue-800 dark:text-blue-300"}
  defp session_status_classes(:stopped), do: {"bg-gray-100 dark:bg-gray-700", "text-gray-800 dark:text-gray-300"}

  defp session_status_classes(:completed),
    do: {"bg-green-100 dark:bg-green-900/30", "text-green-800 dark:text-green-300"}

  defp session_status_classes(:failed), do: {"bg-red-100 dark:bg-red-900/30", "text-red-800 dark:text-red-300"}
  defp session_status_classes(_), do: {"bg-gray-100 dark:bg-gray-700", "text-gray-800 dark:text-gray-300"}

  defp loading_skeleton(assigns) do
    ~H"""
    <div class="animate-pulse space-y-6">
      <!-- Stats Grid Skeleton -->
      <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 sm:gap-6">
        <%= for _i <- 1..4 do %>
          <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 p-5">
            <div class="flex items-center justify-between">
              <div class="space-y-3">
                <div class="h-4 bg-gray-200 dark:bg-gray-700 rounded w-20"></div>
                <div class="h-8 bg-gray-200 dark:bg-gray-700 rounded w-16"></div>
              </div>
              <div class="w-12 h-12 bg-gray-200 dark:bg-gray-700 rounded-xl"></div>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Sessions Card Skeleton -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <div class="h-6 bg-gray-200 dark:bg-gray-700 rounded w-48"></div>
        </div>
        <div class="p-6 space-y-4">
          <%= for _i <- 1..2 do %>
            <div class="bg-gray-50 dark:bg-gray-900/50 rounded-xl border border-gray-200 dark:border-gray-700 p-5">
              <div class="flex justify-between mb-4">
                <div class="space-y-2">
                  <div class="h-5 bg-gray-200 dark:bg-gray-700 rounded w-48"></div>
                  <div class="h-4 bg-gray-200 dark:bg-gray-700 rounded w-64"></div>
                </div>
                <div class="h-6 bg-gray-200 dark:bg-gray-700 rounded-full w-16"></div>
              </div>
              <div class="h-2.5 bg-gray-200 dark:bg-gray-700 rounded-full mb-4"></div>
              <div class="grid grid-cols-3 gap-4">
                <%= for _j <- 1..3 do %>
                  <div class="bg-white dark:bg-gray-800 rounded-lg p-3 border border-gray-200 dark:border-gray-700">
                    <div class="h-3 bg-gray-200 dark:bg-gray-700 rounded w-12 mb-2"></div>
                    <div class="h-4 bg-gray-200 dark:bg-gray-700 rounded w-8"></div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp load_initial_data(socket) do
    socket
    |> assign(:loading, false)
    |> assign(:error, nil)
    |> load_lab_data()
    |> load_sessions()
    |> load_session_metrics()
  end

  defp load_lab_data(socket) do
    # Mock lab data
    lab_data = %{
      id: socket.assigns.lab_id,
      name: "Advanced OSINT Cognitive Model",
      domain: "osint",
      status: :active
    }

    assign(socket, :lab_data, lab_data)
  end

  defp load_sessions(socket) do
    active_sessions = [
      %{
        id: "session_001",
        experiment_name: "OSINT Entity Recognition Training",
        experiment_type: "training",
        status: :running,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-3600, :second),
        progress: 65,
        cpu_usage: 78,
        memory_usage: 45,
        eta_minutes: 45
      },
      %{
        id: "session_002",
        experiment_name: "Model Evaluation Run",
        experiment_type: "evaluation",
        status: :running,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-1800, :second),
        progress: 30,
        cpu_usage: 45,
        memory_usage: 32,
        eta_minutes: 90
      }
    ]

    socket
    |> assign(:active_sessions, active_sessions)
    |> assign(:all_sessions, active_sessions)
    |> assign(:active_sessions_count, length(active_sessions))
  end

  defp load_session_metrics(socket) do
    socket
    |> assign(:avg_progress, 47)
    |> assign(:resource_usage, %{cpu: 62, memory: 38, storage: 15})
    |> assign(:est_completion_hours, 2.5)
  end

  defp update_session_progress(socket) do
    # Update progress for active sessions
    updated_sessions =
      Enum.map(socket.assigns.active_sessions, fn session ->
        if session.status == :running do
          new_progress = min(100, session.progress + :rand.uniform(5))
          %{session | progress: new_progress}
        else
          session
        end
      end)

    assign(socket, :active_sessions, updated_sessions)
  end

  defp update_session_metrics(socket), do: socket

  defp format_timestamp(datetime) do
    diff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> Calendar.strftime(datetime, "%b %d, %H:%M")
    end
  end
end
