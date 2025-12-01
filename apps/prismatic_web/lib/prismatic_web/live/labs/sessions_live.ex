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
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:labs}
          current_path={"/labs/#{@lab_id}/sessions"}
          page_title="Lab Sessions"
        /> --%>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title={"🔬 Lab Sessions: #{@lab_data.name}"}
          subtitle="Monitor and manage experiment sessions for this lab"
        />
      </div>
      
    <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
            <.tab_button tab="active" active_tab={@active_tab} label="Active Sessions" icon="🔄" />
            <.tab_button tab="completed" active_tab={@active_tab} label="Completed" icon="✅" />
            <.tab_button tab="failed" active_tab={@active_tab} label="Failed" icon="❌" />
            <.tab_button tab="analytics" active_tab={@active_tab} label="Analytics" icon="📊" />
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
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
    ~H"""
    <button
      type="button"
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={[
        "border-b-2 py-3 px-1 text-sm font-medium transition-colors whitespace-nowrap inline-flex items-center",
        if(@tab == @active_tab,
          do: "border-indigo-600 text-indigo-600 dark:border-indigo-400 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
      aria-current={if @tab == @active_tab, do: "page", else: false}
    >
      <span class="mr-2">{@icon}</span>
      {@label}
    </button>
    """
  end

  # Active Sessions Tab
  defp active_sessions_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Sessions Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Active Experiment Sessions
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Monitor currently running experiment sessions in this lab
        </p>
        
    <!-- Session Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.session_stat_card
            title="Active Sessions"
            value={@active_sessions_count}
            icon="🔄"
            color="blue"
          />
          <.session_stat_card
            title="Avg Progress"
            value={"#{@avg_progress}%"}
            icon="📊"
            color="green"
          />
          <.session_stat_card
            title="CPU Usage"
            value={"#{@resource_usage.cpu}%"}
            icon="💻"
            color="purple"
          />
          <.session_stat_card
            title="Est. Completion"
            value={"#{@est_completion_hours}h"}
            icon="⏱️"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Active Sessions List -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h4 class="text-base font-medium text-gray-900 dark:text-white">Running Sessions</h4>
        </div>
        <div class="p-6">
          <%= if Enum.empty?(@active_sessions) do %>
            <div class="text-center py-8">
              <div class="text-gray-500 dark:text-gray-400">
                <p class="text-lg mb-2">No active sessions</p>
                <p class="text-sm">Start experiments from the lab dashboard to create sessions</p>
              </div>
            </div>
          <% else %>
            <div class="space-y-4">
              <%= for session <- @active_sessions do %>
                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-3">
                    <div>
                      <h5 class="text-sm font-medium text-gray-900 dark:text-white">
                        {session.experiment_name}
                      </h5>
                      <p class="text-xs text-gray-500 dark:text-gray-400">
                        Session: {session.id} • Type: {session.experiment_type}
                      </p>
                      <p class="text-xs text-gray-500 dark:text-gray-400">
                        Started: {format_timestamp(session.started_at)}
                      </p>
                    </div>
                    <div class="flex items-center space-x-2">
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
                        {session.status |> to_string() |> String.upcase()}
                      </span>
                      <button
                        phx-click="view_session"
                        phx-value-session_id={session.id}
                        class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm"
                      >
                        View
                      </button>
                      <button
                        phx-click="stop_session"
                        phx-value-session_id={session.id}
                        class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300 text-sm"
                      >
                        Stop
                      </button>
                    </div>
                  </div>
                  
    <!-- Progress Bar -->
                  <div class="mb-2">
                    <div class="flex items-center justify-between text-sm mb-1">
                      <span class="text-gray-600 dark:text-gray-400">Progress</span>
                      <span class="font-medium text-gray-900 dark:text-white">
                        {session.progress}%
                      </span>
                    </div>
                    <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
                      <div
                        class="bg-gradient-to-r from-blue-500 to-indigo-600 h-2 rounded-full transition-all duration-500"
                        style={"width: #{session.progress}%"}
                      >
                      </div>
                    </div>
                  </div>
                  
    <!-- Resource Usage -->
                  <div class="grid grid-cols-3 gap-4 text-xs text-gray-500 dark:text-gray-400">
                    <div>CPU: {session.cpu_usage}%</div>
                    <div>Memory: {session.memory_usage}%</div>
                    <div>ETA: {session.eta_minutes}m</div>
                  </div>
                </div>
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
    <div class="space-y-6">
      <!-- Completed Sessions Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Completed Sessions
        </h3>
        <div class="text-center py-8">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-2">Completed sessions history coming soon</p>
            <p class="text-sm">Historical session data and results will be available here</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Failed Sessions Tab
  defp failed_sessions_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Failed Sessions Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Failed Sessions
        </h3>
        <div class="text-center py-8">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-2">Failed sessions analysis coming soon</p>
            <p class="text-sm">Failed session debugging and analysis will be available here</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Analytics Tab
  defp analytics_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Analytics Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Session Analytics
        </h3>
        <div class="text-center py-8">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-2">Session analytics coming soon</p>
            <p class="text-sm">Detailed performance metrics and trends will be available here</p>
          </div>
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
    case DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end

  # Component Functions

  defp session_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <span class="text-2xl">{@icon}</span>
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                {@title}
              </dt>
              <dd class={[
                "text-lg font-medium",
                case @color do
                  "green" -> "text-green-600 dark:text-green-400"
                  "blue" -> "text-blue-600 dark:text-blue-400"
                  "purple" -> "text-purple-600 dark:text-purple-400"
                  "yellow" -> "text-yellow-600 dark:text-yellow-400"
                  "red" -> "text-red-600 dark:text-red-400"
                  _ -> "text-gray-900 dark:text-white"
                end
              ]}>
                {@value}
              </dd>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Loading Spinner
  defp loading_spinner(assigns) do
    ~H"""
    <div class="flex justify-center items-center h-64">
      <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
    </div>
    """
  end
end
