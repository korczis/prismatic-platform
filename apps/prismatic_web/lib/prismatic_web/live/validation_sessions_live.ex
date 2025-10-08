defmodule PrismaticWeb.ValidationSessionsLive do
  @moduledoc """
  Validation Sessions Management LiveView.

  Provides comprehensive interface for managing validation sessions including:
  - Session creation and monitoring
  - Real-time session progress tracking
  - Session result analysis
  - Agent coordination status
  - Performance metrics
  - Session history and analytics
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Navigation

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to validation session events
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "validation:sessions")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "validation:progress")

      # Start periodic updates
      :timer.send_interval(2000, self(), :update_session_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Validation Sessions")
      |> assign(:current_page, :validation)
      |> assign(:active_tab, "active")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:show_create_modal, false)
      |> assign(:selected_session, nil)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "active"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("show_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, true)}
  end

  @impl true
  def handle_event("hide_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, false)}
  end

  @impl true
  def handle_event("create_session", %{"session" => session_params}, socket) do
    session_id = "val_session_#{System.unique_integer()}"

    # Mock session creation
    new_session = %{
      id: session_id,
      investigation_id: session_params["investigation_id"],
      validation_type: session_params["validation_type"],
      workflow: session_params["workflow"],
      status: :running,
      started_at: DateTime.utc_now(),
      progress: 0,
      agents_assigned: ["prolog", "lean4", "nabla"],
      estimated_duration: 300
    }

    socket =
      socket
      |> put_flash(:info, "Validation session created: #{session_id}")
      |> assign(:show_create_modal, false)
      |> update(:active_sessions, fn sessions -> [new_session | sessions] end)

    {:noreply, socket}
  end

  @impl true
  def handle_event("cancel_session", %{"session_id" => session_id}, socket) do
    socket =
      socket
      |> put_flash(:info, "Validation session cancelled: #{session_id}")
      |> update(:active_sessions, fn sessions ->
        Enum.reject(sessions, &(&1.id == session_id))
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_event("view_session", %{"session_id" => session_id}, socket) do
    {:noreply, push_navigate(socket, to: "/validation/sessions/#{session_id}")}
  end

  @impl true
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
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <.auto_breadcrumb
          current_page={:validation}
          current_path="/validation/sessions"
          page_title="Validation Sessions"
        />
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="🔄 Validation Sessions"
          subtitle="Monitor and manage tri-modal validation sessions across all investigations"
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
      
    <!-- Create Session Modal -->
      <%= if @show_create_modal do %>
        <.create_session_modal {assigns} />
      <% end %>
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
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Active Validation Sessions
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Monitor currently running validation sessions
            </p>
          </div>
          <button
            phx-click="show_create_modal"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700"
          >
            <.icon name="hero-plus" class="w-4 h-4 mr-2" /> New Session
          </button>
        </div>
        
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
            title="Agents Working"
            value={@agents_working}
            icon="🤖"
            color="purple"
          />
          <.session_stat_card
            title="Est. Completion"
            value={"#{@est_completion_minutes}m"}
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
                <p class="text-lg mb-2">No active validation sessions</p>
                <p class="text-sm">Create a new session to start validation</p>
              </div>
            </div>
          <% else %>
            <div class="space-y-4">
              <%= for session <- @active_sessions do %>
                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-3">
                    <div>
                      <h5 class="text-sm font-medium text-gray-900 dark:text-white">
                        {session.id}
                      </h5>
                      <p class="text-xs text-gray-500 dark:text-gray-400">
                        Investigation: {session.investigation_id} • Type: {session.validation_type}
                      </p>
                      <p class="text-xs text-gray-500 dark:text-gray-400">
                        Started: {format_timestamp(session.started_at)} • Workflow: {session.workflow}
                      </p>
                    </div>
                    <div class="flex items-center space-x-2">
                      <span class={[
                        "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                        case session.status do
                          :running ->
                            "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

                          :completed ->
                            "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

                          :failed ->
                            "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

                          _ ->
                            "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                        end
                      ]}>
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
                        phx-click="cancel_session"
                        phx-value-session_id={session.id}
                        class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300 text-sm"
                      >
                        Cancel
                      </button>
                    </div>
                  </div>
                  
    <!-- Progress Bar -->
                  <div class="mb-3">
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
                  
    <!-- Agent Status -->
                  <div class="flex items-center space-x-4">
                    <%= for agent <- session.agents_assigned do %>
                      <div class="flex items-center space-x-1">
                        <span class="w-2 h-2 bg-green-500 rounded-full"></span>
                        <span class="text-xs text-gray-600 dark:text-gray-400">{agent}</span>
                      </div>
                    <% end %>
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
          Completed Validation Sessions
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Review completed validation sessions and their results
        </p>
        
    <!-- Completed Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.session_stat_card
            title="Completed Today"
            value={@completed_today}
            icon="✅"
            color="green"
          />
          <.session_stat_card
            title="Success Rate"
            value={"#{@success_rate}%"}
            icon="🎯"
            color="blue"
          />
          <.session_stat_card
            title="Avg Duration"
            value={"#{@avg_duration}m"}
            icon="⏱️"
            color="purple"
          />
          <.session_stat_card
            title="Total Completed"
            value={@total_completed}
            icon="📋"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Completed Sessions List -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h4 class="text-base font-medium text-gray-900 dark:text-white">Recent Completions</h4>
        </div>
        <div class="p-6">
          <div class="space-y-4">
            <%= for session <- @completed_sessions do %>
              <div class="flex items-center justify-between p-4 bg-green-50 dark:bg-green-900/20 rounded-lg border border-green-200 dark:border-green-700">
                <div>
                  <h5 class="text-sm font-medium text-gray-900 dark:text-white">
                    {session.id}
                  </h5>
                  <p class="text-xs text-gray-500 dark:text-gray-400">
                    Investigation: {session.investigation_id} • Type: {session.validation_type}
                  </p>
                  <p class="text-xs text-gray-500 dark:text-gray-400">
                    Completed: {format_timestamp(session.completed_at)} •
                    Duration: {session.duration_minutes}m •
                    Confidence: {Float.round(session.confidence * 100, 1)}%
                  </p>
                </div>
                <div class="flex items-center space-x-2">
                  <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300">
                    {session.result |> to_string() |> String.upcase()}
                  </span>
                  <button
                    phx-click="view_session"
                    phx-value-session_id={session.id}
                    class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm"
                  >
                    View Results
                  </button>
                </div>
              </div>
            <% end %>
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
          Failed Validation Sessions
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Analyze failed sessions and troubleshoot issues
        </p>
        
    <!-- Failed Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.session_stat_card
            title="Failed Today"
            value={@failed_today}
            icon="❌"
            color="red"
          />
          <.session_stat_card
            title="Failure Rate"
            value={"#{@failure_rate}%"}
            icon="📉"
            color="orange"
          />
          <.session_stat_card
            title="Most Common Error"
            value="Timeout"
            icon="⚠️"
            color="yellow"
          />
          <.session_stat_card
            title="Total Failed"
            value={@total_failed}
            icon="📊"
            color="gray"
          />
        </div>
      </div>
      
    <!-- Failed Sessions List -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h4 class="text-base font-medium text-gray-900 dark:text-white">Recent Failures</h4>
        </div>
        <div class="p-6">
          <%= if Enum.empty?(@failed_sessions) do %>
            <div class="text-center py-8">
              <div class="text-gray-500 dark:text-gray-400">
                <p class="text-lg mb-2">No failed sessions</p>
                <p class="text-sm">All validation sessions completed successfully</p>
              </div>
            </div>
          <% else %>
            <div class="space-y-4">
              <%= for session <- @failed_sessions do %>
                <div class="flex items-center justify-between p-4 bg-red-50 dark:bg-red-900/20 rounded-lg border border-red-200 dark:border-red-700">
                  <div>
                    <h5 class="text-sm font-medium text-gray-900 dark:text-white">
                      {session.id}
                    </h5>
                    <p class="text-xs text-gray-500 dark:text-gray-400">
                      Investigation: {session.investigation_id} • Type: {session.validation_type}
                    </p>
                    <p class="text-xs text-red-600 dark:text-red-400">
                      Error: {session.error_message}
                    </p>
                  </div>
                  <div class="flex items-center space-x-2">
                    <button
                      phx-click="view_session"
                      phx-value-session_id={session.id}
                      class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm"
                    >
                      Debug
                    </button>
                    <button class="text-green-600 hover:text-green-900 dark:text-green-400 dark:hover:text-green-300 text-sm">
                      Retry
                    </button>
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

  # Modal Components

  defp create_session_modal(assigns) do
    ~H"""
    <div
      class="fixed inset-0 z-50 overflow-y-auto"
      aria-labelledby="modal-title"
      role="dialog"
      aria-modal="true"
    >
      <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
        <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true">
        </div>
        <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
          <div class="p-6">
            <div class="flex items-center justify-between mb-4">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                Create Validation Session
              </h3>
              <button
                phx-click="hide_create_modal"
                class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
              >
                <.icon name="hero-x-mark" class="w-5 h-5" />
              </button>
            </div>
            <form phx-submit="create_session">
              <div class="space-y-4">
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Investigation ID
                  </label>
                  <input
                    type="text"
                    name="session[investigation_id]"
                    required
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                    placeholder="e.g., inv_123"
                  />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Validation Type
                  </label>
                  <select
                    name="session[validation_type]"
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                  >
                    <option value="comprehensive">Comprehensive</option>
                    <option value="logical_consistency">Logical Consistency</option>
                    <option value="formal_proof">Formal Proof</option>
                    <option value="epistemic_analysis">Epistemic Analysis</option>
                  </select>
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Workflow
                  </label>
                  <select
                    name="session[workflow]"
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                  >
                    <option value="standard">Standard Validation</option>
                    <option value="expedited">Expedited Validation</option>
                    <option value="thorough">Thorough Validation</option>
                    <option value="custom">Custom Workflow</option>
                  </select>
                </div>
                <div class="flex justify-end space-x-3">
                  <button
                    type="button"
                    phx-click="hide_create_modal"
                    class="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    class="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
                  >
                    Create Session
                  </button>
                </div>
              </div>
            </form>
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
    |> load_active_sessions()
    |> load_completed_sessions()
    |> load_failed_sessions()
    |> load_session_metrics()
  end

  defp load_active_sessions(socket) do
    sessions = [
      %{
        id: "val_session_001",
        investigation_id: "inv_123",
        validation_type: "comprehensive",
        workflow: "standard",
        status: :running,
        started_at: DateTime.add(DateTime.utc_now(), -1800, :second),
        progress: 65,
        agents_assigned: ["prolog", "lean4", "nabla"],
        estimated_duration: 300
      },
      %{
        id: "val_session_002",
        investigation_id: "inv_124",
        validation_type: "logical_consistency",
        workflow: "expedited",
        status: :running,
        started_at: DateTime.add(DateTime.utc_now(), -900, :second),
        progress: 35,
        agents_assigned: ["prolog", "nabla"],
        estimated_duration: 180
      }
    ]

    socket
    |> assign(:active_sessions, sessions)
    |> assign(:active_sessions_count, length(sessions))
  end

  defp load_completed_sessions(socket) do
    sessions = [
      %{
        id: "val_session_completed_001",
        investigation_id: "inv_120",
        validation_type: "comprehensive",
        workflow: "standard",
        status: :completed,
        completed_at: DateTime.add(DateTime.utc_now(), -3600, :second),
        duration_minutes: 8,
        confidence: 0.92,
        result: :validated
      }
    ]

    socket
    |> assign(:completed_sessions, sessions)
    |> assign(:completed_today, 12)
    |> assign(:total_completed, 156)
  end

  defp load_failed_sessions(socket) do
    sessions = [
      %{
        id: "val_session_failed_001",
        investigation_id: "inv_121",
        validation_type: "formal_proof",
        workflow: "thorough",
        status: :failed,
        failed_at: DateTime.add(DateTime.utc_now(), -7200, :second),
        error_message: "Agent timeout - lean4 agent unresponsive"
      }
    ]

    socket
    |> assign(:failed_sessions, sessions)
    |> assign(:failed_today, 2)
    |> assign(:total_failed, 8)
  end

  defp load_session_metrics(socket) do
    socket
    |> assign(:avg_progress, 50)
    |> assign(:agents_working, 6)
    |> assign(:est_completion_minutes, 12)
    |> assign(:success_rate, 94.2)
    |> assign(:avg_duration, 8.5)
    |> assign(:failure_rate, 5.8)
  end

  defp update_session_progress(socket) do
    # Update progress for active sessions
    updated_sessions =
      Enum.map(socket.assigns.active_sessions, fn session ->
        if session.status == :running do
          new_progress = min(100, session.progress + :rand.uniform(10))
          %{session | progress: new_progress}
        else
          session
        end
      end)

    assign(socket, :active_sessions, updated_sessions)
  end

  defp update_session_metrics(socket), do: socket

  defp format_timestamp(datetime) do
    case DateTime.diff(DateTime.utc_now(), datetime, :second) do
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
                  "orange" -> "text-orange-600 dark:text-orange-400"
                  "gray" -> "text-gray-600 dark:text-gray-400"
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
