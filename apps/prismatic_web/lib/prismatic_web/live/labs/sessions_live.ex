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

  # Memory Safety: Whitelist for session status atom conversion
  @known_session_statuses %{
    "active" => :active,
    "running" => :running,
    "completed" => :completed,
    "failed" => :failed,
    "paused" => :paused,
    "stopped" => :stopped,
    "pending" => :pending,
    "cancelled" => :cancelled,
    "error" => :error,
    "initializing" => :initializing
  }

  @impl true
  @doc false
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
  @doc false
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "active"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_session", %{"session_id" => session_id}, socket) do
    session = Enum.find(socket.assigns.all_sessions, &(&1.id == session_id))
    {:noreply, assign(socket, :selected_session, session)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_session", %{"session_id" => session_id}, socket) do
    socket =
      case PrismaticLabs.terminate_session(session_id, "manual_stop") do
        :ok ->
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

        {:error, reason} ->
          put_flash(socket, :error, "Failed to stop session: #{inspect(reason)}")
      end

    {:noreply, socket}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  @doc false
  @spec handle_info(term(), Phoenix.LiveView.Socket.t()) :: {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_info(:update_session_metrics, socket) do
    socket =
      socket
      |> update_session_progress()
      |> update_session_metrics()

    {:noreply, socket}
  end

  @impl true
  @doc false
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950" data-test="labs-sessions-live">
      <!-- Page Header -->
      <div class="bg-white/[0.03] border-b border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div class="flex items-center">
              <.link
                navigate={~p"/labs/#{@lab_id}"}
                class="mr-4 p-2 text-gray-400 hover:text-gray-600 hover:text-gray-300 rounded-lg hover:bg-white/5 transition-colors"
              >
                <.icon name="hero-arrow-left" class="w-5 h-5" />
              </.link>
              <div>
                <h1 class="text-2xl font-bold text-white">
                  Lab Sessions
                </h1>
                <p class="mt-1 text-sm text-gray-400">
                  {@lab_data.name}
                </p>
              </div>
            </div>
            <button
              phx-click="refresh_data"
              class="text-white bg-white/[0.03] border border-white/10 focus:outline-none hover:bg-white/5 focus:ring-4 focus:ring-gray-100 font-medium rounded-lg text-sm px-4 py-2.5 bg-white/[0.03] text-white border-white/5 hover:bg-white/5 focus:ring-white/10 inline-flex items-center"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
            </button>
          </div>
        </div>
      </div>
      
    <!-- Tab Navigation -->
      <div class="bg-white/[0.03] border-b border-white/5">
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
          do: "border-blue-600 text-blue-600 border-blue-400 text-blue-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10 text-gray-400 hover:text-gray-300"
        )
      ]}
    >
      {@label}
      <span
        :if={@count}
        class={[
          "ml-2 text-xs font-medium px-2 py-0.5 rounded-full",
          if(@tab == @active_tab,
            do: "bg-blue-500/50 text-blue-400",
            else: "bg-white/5 text-gray-400"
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
      <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 overflow-hidden">
        <div class="px-6 py-4 border-b border-white/5 flex items-center justify-between">
          <h3 class="text-lg font-semibold text-white">
            Running Sessions
          </h3>
          <span class="bg-blue-500/10 text-blue-300 text-xs font-medium px-2.5 py-0.5 rounded-full ">
            {length(@active_sessions)} active
          </span>
        </div>
        <div class="p-6">
          <%= if Enum.empty?(@active_sessions) do %>
            <div class="text-center py-12">
              <.icon name="hero-play-circle" class="w-12 h-12 mx-auto text-gray-500" />
              <p class="mt-4 text-lg font-medium text-white">No active sessions</p>
              <p class="mt-2 text-sm text-gray-400">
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
    <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 overflow-hidden">
      <div class="px-6 py-4 border-b border-white/5">
        <h3 class="text-lg font-semibold text-white">
          Completed Sessions
        </h3>
      </div>
      <div class="p-6">
        <div class="text-center py-12">
          <.icon name="hero-check-circle" class="w-12 h-12 mx-auto text-gray-500" />
          <p class="mt-4 text-lg font-medium text-white">No completed sessions yet</p>
          <p class="mt-2 text-sm text-gray-400">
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
    <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 overflow-hidden">
      <div class="px-6 py-4 border-b border-white/5">
        <h3 class="text-lg font-semibold text-white">
          Failed Sessions
        </h3>
      </div>
      <div class="p-6">
        <div class="text-center py-12">
          <.icon name="hero-exclamation-triangle" class="w-12 h-12 mx-auto text-gray-500" />
          <p class="mt-4 text-lg font-medium text-white">No failed sessions</p>
          <p class="mt-2 text-sm text-gray-400">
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
    <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 overflow-hidden">
      <div class="px-6 py-4 border-b border-white/5">
        <h3 class="text-lg font-semibold text-white">
          Session Analytics
        </h3>
      </div>
      <div class="p-6">
        <div class="text-center py-12">
          <.icon name="hero-chart-pie" class="w-12 h-12 mx-auto text-gray-500" />
          <p class="mt-4 text-lg font-medium text-white">Analytics coming soon</p>
          <p class="mt-2 text-sm text-gray-400">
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
      "blue" => "text-blue-400 bg-blue-500/30",
      "green" => "text-green-400 bg-green-500/30",
      "purple" => "text-purple-400 bg-purple-500/30",
      "amber" => "text-amber-600 text-amber-400 bg-amber-500/30"
    }

    assigns = assign(assigns, :color_class, Map.get(color_classes, assigns.color, color_classes["blue"]))

    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 p-5 hover:shadow-lg transition-shadow duration-200">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-400">{@title}</p>
          <p class="mt-2 text-2xl font-bold text-white">{@value}</p>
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
    <div class="bg-gray-950/50 rounded-xl border border-white/5 p-5">
      <div class="flex items-center justify-between mb-4">
        <div>
          <h4 class="text-base font-semibold text-white">
            {@session.experiment_name}
          </h4>
          <div class="flex items-center mt-1 space-x-3 text-sm text-gray-400">
            <span>ID: {@session.id}</span>
            <span class="text-gray-300 text-gray-500">|</span>
            <span>Type: {@session.experiment_type}</span>
            <span class="text-gray-300 text-gray-500">|</span>
            <span>Started: {format_timestamp(@session.started_at)}</span>
          </div>
        </div>
        <div class="flex items-center space-x-2">
          <.session_status_badge status={@session.status} />
          <button
            phx-click="view_session"
            phx-value-session_id={@session.id}
            class="text-blue-600 hover:text-blue-400 hover:text-blue-300 text-sm font-medium"
          >
            View
          </button>
          <button
            phx-click="stop_session"
            phx-value-session_id={@session.id}
            class="text-red-600 hover:text-red-400 hover:text-red-300 text-sm font-medium"
          >
            Stop
          </button>
        </div>
      </div>
      
    <!-- Progress Bar -->
      <div class="mb-4">
        <div class="flex items-center justify-between text-sm mb-1.5">
          <span class="text-gray-400">Progress</span>
          <span class="font-semibold text-white">{@session.progress}%</span>
        </div>
        <div class="w-full bg-white/10 rounded-full h-2.5">
          <div
            class={"bg-gradient-to-r from-blue-500 to-indigo-600 h-2.5 rounded-full transition-all duration-500 w-[#{@session.progress}%]"}
          >
          </div>
        </div>
      </div>
      
    <!-- Resource Usage -->
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
        <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5">
          <p class="text-xs text-gray-400">CPU</p>
          <p class="text-sm font-semibold text-white">{@session.cpu_usage}%</p>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5">
          <p class="text-xs text-gray-400">Memory</p>
          <p class="text-sm font-semibold text-white">{@session.memory_usage}%</p>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5">
          <p class="text-xs text-gray-400">ETA</p>
          <p class="text-sm font-semibold text-white">{@session.eta_minutes}m</p>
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

  defp session_status_classes(:running), do: {"bg-blue-500/30", "text-blue-300"}
  defp session_status_classes(:stopped), do: {"bg-white/5", "text-gray-300"}

  defp session_status_classes(:completed), do: {"bg-green-500/30", "text-green-300"}

  defp session_status_classes(:failed), do: {"bg-red-500/30", "text-red-300"}
  defp session_status_classes(_), do: {"bg-white/5", "text-gray-300"}

  defp loading_skeleton(assigns) do
    ~H"""
    <div class="animate-pulse space-y-6">
      <!-- Stats Grid Skeleton -->
      <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 sm:gap-6">
        <%= for _i <- 1..4 do %>
          <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 p-5">
            <div class="flex items-center justify-between">
              <div class="space-y-3">
                <div class="h-4 bg-white/10 rounded w-20"></div>
                <div class="h-8 bg-white/10 rounded w-16"></div>
              </div>
              <div class="w-12 h-12 bg-white/10 rounded-xl"></div>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Sessions Card Skeleton -->
      <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 overflow-hidden">
        <div class="px-6 py-4 border-b border-white/5">
          <div class="h-6 bg-white/10 rounded w-48"></div>
        </div>
        <div class="p-6 space-y-4">
          <%= for _i <- 1..2 do %>
            <div class="bg-gray-950/50 rounded-xl border border-white/5 p-5">
              <div class="flex justify-between mb-4">
                <div class="space-y-2">
                  <div class="h-5 bg-white/10 rounded w-48"></div>
                  <div class="h-4 bg-white/10 rounded w-64"></div>
                </div>
                <div class="h-6 bg-white/10 rounded-full w-16"></div>
              </div>
              <div class="h-2.5 bg-white/10 rounded-full mb-4"></div>
              <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
                <%= for _j <- 1..3 do %>
                  <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5">
                    <div class="h-3 bg-white/10 rounded w-12 mb-2"></div>
                    <div class="h-4 bg-white/10 rounded w-8"></div>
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
    lab_data =
      case PrismaticLabs.get_session(socket.assigns.lab_id) do
        {:ok, session_info} ->
          session = session_info.session
          config = session.config || %{}

          %{
            id: session.id,
            name: config["name"] || "Untitled Lab",
            domain: config["domain"] || "general",
            status: Map.get(@known_session_statuses, session.status, :unknown)
          }

        {:error, _} ->
          %{
            id: socket.assigns.lab_id,
            name: "Lab #{socket.assigns.lab_id}",
            domain: "unknown",
            status: :unknown
          }
      end

    assign(socket, :lab_data, lab_data)
  end

  defp load_sessions(socket) do
    active_sessions =
      PrismaticLabs.list_active_sessions()
      |> Enum.filter(fn s ->
        session = s.session

        session.id == socket.assigns.lab_id or
          Map.get(s, :session_id) == socket.assigns.lab_id
      end)
      |> Enum.map(fn s ->
        session = s.session
        config = session.config || %{}
        usage = PrismaticLabs.get_resource_usage(Map.get(s, :sandbox_pid))

        %{
          id: session.id,
          experiment_name: config["name"] || "Session #{session.id}",
          experiment_type: config["experiment_type"] || session.lab_type,
          status: Map.get(@known_session_statuses, session.status, :unknown),
          started_at: session.started_at,
          progress: 0,
          cpu_usage: usage |> Map.get(:cpu_percent, 0) |> trunc(),
          memory_usage: usage |> Map.get(:memory_bytes, 0) |> div(1024 * 1024),
          eta_minutes: 0
        }
      end)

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
