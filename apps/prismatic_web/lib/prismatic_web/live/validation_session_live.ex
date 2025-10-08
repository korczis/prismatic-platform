defmodule PrismaticWeb.ValidationSessionLive do
  @moduledoc """
  Individual Validation Session Detail LiveView.

  Provides detailed interface for monitoring individual validation sessions including:
  - Real-time session progress tracking
  - Agent coordination status
  - Step-by-step validation workflow
  - Result analysis and confidence scoring
  - Error handling and debugging
  - Session logs and telemetry
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Navigation

  @impl true
  def mount(%{"id" => session_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to session-specific events
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "validation:session:#{session_id}")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "validation:progress:#{session_id}")

      # Start periodic updates
      :timer.send_interval(1000, self(), :update_session_state)
    end

    socket =
      socket
      |> assign(:page_title, "Validation Session")
      |> assign(:current_page, :validation)
      |> assign(:session_id, session_id)
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "overview"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("cancel_session", _params, socket) do
    # Mock session cancellation
    socket =
      socket
      |> put_flash(:info, "Validation session cancelled")
      |> update(:session_data, fn session -> %{session | status: :cancelled} end)

    {:noreply, socket}
  end

  @impl true
  def handle_event("retry_step", %{"step_id" => step_id}, socket) do
    socket = put_flash(socket, :info, "Retrying validation step: #{step_id}")

    {:noreply, socket}
  end

  @impl true
  def handle_event("export_results", _params, socket) do
    socket = put_flash(socket, :success, "Validation results exported successfully")

    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  def handle_info(:update_session_state, socket) do
    socket =
      socket
      |> update_session_progress()
      |> update_agent_status()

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
          current_path={"/validation/sessions/#{@session_id}"}
          page_title={"Session: #{@session_id}"}
        />
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title={"🔬 Validation Session: #{@session_id}"}
          subtitle="Detailed monitoring and control for validation session"
        />
      </div>
      
    <!-- Session Status Bar -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-4">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <span class={[
                "inline-flex items-center px-3 py-1 rounded-full text-sm font-medium",
                case @session_data.status do
                  :running -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
                  :completed -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
                  :failed -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
                  :cancelled -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                  _ -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
                end
              ]}>
                {@session_data.status |> to_string() |> String.upcase()}
              </span>
              <div class="text-sm text-gray-600 dark:text-gray-400">
                Investigation: {@session_data.investigation_id} • Type: {@session_data.validation_type}
              </div>
            </div>
            <div class="flex items-center space-x-2">
              <%= if @session_data.status == :running do %>
                <button
                  phx-click="cancel_session"
                  class="px-4 py-2 border border-red-300 text-sm font-medium rounded-md text-red-700 bg-white hover:bg-red-50"
                >
                  Cancel Session
                </button>
              <% end %>
              <button
                phx-click="export_results"
                class="px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50"
              >
                Export Results
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
            <.tab_button tab="overview" active_tab={@active_tab} label="Overview" icon="🏠" />
            <.tab_button tab="workflow" active_tab={@active_tab} label="Workflow" icon="🔀" />
            <.tab_button tab="agents" active_tab={@active_tab} label="Agents" icon="🤖" />
            <.tab_button tab="results" active_tab={@active_tab} label="Results" icon="📋" />
            <.tab_button tab="logs" active_tab={@active_tab} label="Logs" icon="📝" />
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <%= case @active_tab do %>
            <% "overview" -> %>
              <.overview_tab {assigns} />
            <% "workflow" -> %>
              <.workflow_tab {assigns} />
            <% "agents" -> %>
              <.agents_tab {assigns} />
            <% "results" -> %>
              <.results_tab {assigns} />
            <% "logs" -> %>
              <.logs_tab {assigns} />
            <% _ -> %>
              <.overview_tab {assigns} />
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

  # Overview Tab
  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Session Progress -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Session Progress
        </h3>
        
    <!-- Progress Bar -->
        <div class="mb-6">
          <div class="flex items-center justify-between text-sm mb-2">
            <span class="text-gray-600 dark:text-gray-400">Overall Progress</span>
            <span class="font-medium text-gray-900 dark:text-white">{@session_data.progress}%</span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-4">
            <div
              class="bg-gradient-to-r from-blue-500 to-indigo-600 h-4 rounded-full transition-all duration-500"
              style={"width: #{@session_data.progress}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Session Metrics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.session_metric_card
            title="Duration"
            value={format_duration(@session_data.started_at)}
            icon="⏱️"
            color="blue"
          />
          <.session_metric_card
            title="Steps Completed"
            value={"#{@completed_steps}/#{@total_steps}"}
            icon="✅"
            color="green"
          />
          <.session_metric_card
            title="Active Agents"
            value={@active_agents_count}
            icon="🤖"
            color="purple"
          />
          <.session_metric_card
            title="Confidence"
            value={"#{Float.round(@current_confidence * 100, 1)}%"}
            icon="🎯"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Agent Status -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <%= for agent <- @agent_status do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
            <div class="flex items-center justify-between mb-4">
              <div class="flex items-center">
                <span class="text-2xl mr-3">{agent.icon}</span>
                <div>
                  <h4 class="text-lg font-medium text-gray-900 dark:text-white">
                    {agent.name}
                  </h4>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    {agent.type} validation
                  </p>
                </div>
              </div>
              <span class={[
                "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                case agent.status do
                  :working -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
                  :completed -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
                  :failed -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
                  :waiting -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
                  _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                end
              ]}>
                {agent.status |> to_string() |> String.upcase()}
              </span>
            </div>

            <div class="space-y-2">
              <div class="flex items-center justify-between text-sm">
                <span class="text-gray-500 dark:text-gray-400">Current Task:</span>
                <span class="font-medium text-gray-900 dark:text-white">{agent.current_task}</span>
              </div>
              <div class="flex items-center justify-between text-sm">
                <span class="text-gray-500 dark:text-gray-400">Progress:</span>
                <span class="font-medium text-gray-900 dark:text-white">{agent.progress}%</span>
              </div>
              <div class="flex items-center justify-between text-sm">
                <span class="text-gray-500 dark:text-gray-400">Confidence:</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {Float.round(agent.confidence * 100, 1)}%
                </span>
              </div>
            </div>
            
    <!-- Agent Progress Bar -->
            <div class="mt-4">
              <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
                <div
                  class="bg-gradient-to-r from-green-500 to-blue-600 h-2 rounded-full transition-all duration-300"
                  style={"width: #{agent.progress}%"}
                >
                </div>
              </div>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Recent Activity -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Recent Activity
        </h3>
        <div class="space-y-3 max-h-64 overflow-y-auto">
          <%= for activity <- @recent_activity do %>
            <div class="flex items-center space-x-3 p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <div class="flex-shrink-0">
                <span class="inline-flex items-center justify-center h-8 w-8 rounded-full bg-blue-100 dark:bg-blue-900">
                  <span class="text-sm font-medium text-blue-600 dark:text-blue-400">
                    {activity.agent_initial}
                  </span>
                </span>
              </div>
              <div class="flex-1 min-w-0">
                <p class="text-sm font-medium text-gray-900 dark:text-white">
                  {activity.message}
                </p>
                <p class="text-xs text-gray-500 dark:text-gray-400">
                  {activity.agent} • {format_timestamp(activity.timestamp)}
                </p>
              </div>
              <div class={[
                "text-xs px-2 py-1 rounded",
                case activity.level do
                  :info -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
                  :success -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
                  :warning -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
                  :error -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
                  _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                end
              ]}>
                {activity.level |> to_string() |> String.upcase()}
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Workflow Tab
  defp workflow_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Workflow Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Validation Workflow
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Step-by-step validation workflow execution
        </p>
        
    <!-- Workflow Steps -->
        <div class="space-y-4">
          <%= for {step, index} <- Enum.with_index(@workflow_steps) do %>
            <div class="flex items-center space-x-4">
              <!-- Step Number -->
              <div class={[
                "flex-shrink-0 w-8 h-8 rounded-full flex items-center justify-center text-sm font-medium",
                case step.status do
                  :completed -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
                  :running -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
                  :failed -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
                  :pending -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                  _ -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
                end
              ]}>
                {index + 1}
              </div>
              
    <!-- Step Content -->
              <div class="flex-1 min-w-0">
                <div class="flex items-center justify-between">
                  <h4 class="text-sm font-medium text-gray-900 dark:text-white">
                    {step.name}
                  </h4>
                  <div class="flex items-center space-x-2">
                    <span class="text-xs text-gray-500 dark:text-gray-400">
                      Agent: {step.agent}
                    </span>
                    <%= if step.status == :failed do %>
                      <button
                        phx-click="retry_step"
                        phx-value-step_id={step.id}
                        class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-xs"
                      >
                        Retry
                      </button>
                    <% end %>
                  </div>
                </div>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  {step.description}
                </p>
                <%= if step.status == :running do %>
                  <div class="mt-2">
                    <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-1">
                      <div
                        class="bg-blue-500 h-1 rounded-full transition-all duration-300"
                        style={"width: #{step.progress}%"}
                      >
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
              
    <!-- Step Status Icon -->
              <div class="flex-shrink-0">
                <%= case step.status do %>
                  <% :completed -> %>
                    <.icon name="hero-check-circle" class="w-5 h-5 text-green-500" />
                  <% :running -> %>
                    <div class="animate-spin rounded-full h-5 w-5 border-b-2 border-blue-500"></div>
                  <% :failed -> %>
                    <.icon name="hero-x-circle" class="w-5 h-5 text-red-500" />
                  <% :pending -> %>
                    <.icon name="hero-clock" class="w-5 h-5 text-gray-400" />
                  <% _ -> %>
                    <.icon name="hero-question-mark-circle" class="w-5 h-5 text-yellow-500" />
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Agents Tab
  defp agents_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Agent Coordination -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Agent Coordination Status
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div class="text-center">
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {@coordination_metrics.sync_rate}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Synchronization Rate</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {@coordination_metrics.consensus_rate}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Consensus Rate</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
              {@coordination_metrics.avg_response_time}ms
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Avg Response Time</div>
          </div>
        </div>
      </div>
      
    <!-- Detailed Agent Status -->
      <div class="space-y-4">
        <%= for agent <- @agent_status do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
            <div class="flex items-center justify-between mb-4">
              <div class="flex items-center">
                <span class="text-2xl mr-3">{agent.icon}</span>
                <div>
                  <h4 class="text-lg font-medium text-gray-900 dark:text-white">
                    {agent.name}
                  </h4>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    {agent.type} validation agent
                  </p>
                </div>
              </div>
              <span class={[
                "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                case agent.status do
                  :working -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
                  :completed -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
                  :failed -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
                  :waiting -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
                  _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                end
              ]}>
                {agent.status |> to_string() |> String.upcase()}
              </span>
            </div>
            
    <!-- Agent Details -->
            <div class="grid grid-cols-2 gap-4 text-sm">
              <div>
                <span class="text-gray-500 dark:text-gray-400">Current Task:</span>
                <p class="font-medium text-gray-900 dark:text-white">{agent.current_task}</p>
              </div>
              <div>
                <span class="text-gray-500 dark:text-gray-400">Progress:</span>
                <p class="font-medium text-gray-900 dark:text-white">{agent.progress}%</p>
              </div>
              <div>
                <span class="text-gray-500 dark:text-gray-400">Confidence:</span>
                <p class="font-medium text-gray-900 dark:text-white">
                  {Float.round(agent.confidence * 100, 1)}%
                </p>
              </div>
              <div>
                <span class="text-gray-500 dark:text-gray-400">Last Update:</span>
                <p class="font-medium text-gray-900 dark:text-white">
                  {format_timestamp(agent.last_update)}
                </p>
              </div>
            </div>
            
    <!-- Agent Progress -->
            <div class="mt-4">
              <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
                <div
                  class="bg-gradient-to-r from-green-500 to-blue-600 h-2 rounded-full transition-all duration-300"
                  style={"width: #{agent.progress}%"}
                >
                </div>
              </div>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Results Tab
  defp results_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Results Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Validation Results
        </h3>
        <%= if @session_data.status == :completed do %>
          <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
            <div class="text-center">
              <div class="text-3xl font-bold text-green-600 dark:text-green-400">
                {Float.round(@final_confidence * 100, 1)}%
              </div>
              <div class="text-sm text-gray-500 dark:text-gray-400">Overall Confidence</div>
            </div>
            <div class="text-center">
              <div class="text-3xl font-bold text-blue-600 dark:text-blue-400">
                {@consensus_score}%
              </div>
              <div class="text-sm text-gray-500 dark:text-gray-400">Agent Consensus</div>
            </div>
            <div class="text-center">
              <div class="text-3xl font-bold text-purple-600 dark:text-purple-400">
                {@validation_result |> to_string() |> String.upcase()}
              </div>
              <div class="text-sm text-gray-500 dark:text-gray-400">Final Result</div>
            </div>
          </div>
        <% else %>
          <div class="text-center py-8">
            <div class="text-gray-500 dark:text-gray-400">
              <p class="text-lg mb-2">Validation in progress</p>
              <p class="text-sm">Results will be available when the session completes</p>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Logs Tab
  defp logs_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Session Logs -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Session Logs
        </h3>
        <div class="bg-gray-900 text-green-400 p-4 rounded-lg font-mono text-sm max-h-96 overflow-y-auto">
          <%= for log <- @session_logs do %>
            <div class="mb-1">
              <span class="text-gray-500">[{format_log_timestamp(log.timestamp)}]</span>
              <span class={[
                case log.level do
                  :info -> "text-blue-400"
                  :success -> "text-green-400"
                  :warning -> "text-yellow-400"
                  :error -> "text-red-400"
                  _ -> "text-gray-400"
                end
              ]}>
                [{log.level |> to_string() |> String.upcase()}]
              </span>
              <span class="text-cyan-400">{log.agent}:</span>
              <span class="text-white">{log.message}</span>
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
    |> load_session_data()
    |> load_agent_status()
    |> load_workflow_steps()
    |> load_session_logs()
    |> load_coordination_metrics()
  end

  defp load_session_data(socket) do
    # Mock session data
    session_data = %{
      id: socket.assigns.session_id,
      investigation_id: "inv_123",
      validation_type: "comprehensive",
      workflow: "standard",
      status: :running,
      started_at: DateTime.add(DateTime.utc_now(), -1800, :second),
      progress: 65,
      agents_assigned: ["prolog", "lean4", "nabla"]
    }

    socket
    |> assign(:session_data, session_data)
    |> assign(:completed_steps, 4)
    |> assign(:total_steps, 6)
    |> assign(:active_agents_count, 3)
    |> assign(:current_confidence, 0.78)
  end

  defp load_agent_status(socket) do
    agents = [
      %{
        name: "Prolog Agent",
        type: "prolog",
        icon: "🔍",
        status: :working,
        current_task: "Logical consistency check",
        progress: 80,
        confidence: 0.85,
        last_update: DateTime.add(DateTime.utc_now(), -30, :second)
      },
      %{
        name: "Lean4 Agent",
        type: "lean4",
        icon: "📐",
        status: :completed,
        current_task: "Formal proof verification",
        progress: 100,
        confidence: 0.92,
        last_update: DateTime.add(DateTime.utc_now(), -300, :second)
      },
      %{
        name: "Nabla Agent",
        type: "nabla",
        icon: "∞",
        status: :working,
        current_task: "Confidence scoring",
        progress: 45,
        confidence: 0.67,
        last_update: DateTime.add(DateTime.utc_now(), -15, :second)
      }
    ]

    assign(socket, :agent_status, agents)
  end

  defp load_workflow_steps(socket) do
    steps = [
      %{
        id: "step_1",
        name: "Initialize Validation",
        description: "Prepare validation environment",
        status: :completed,
        agent: "orchestrator",
        progress: 100
      },
      %{
        id: "step_2",
        name: "Prolog Analysis",
        description: "Logical consistency validation",
        status: :completed,
        agent: "prolog",
        progress: 100
      },
      %{
        id: "step_3",
        name: "Lean4 Verification",
        description: "Formal proof verification",
        status: :completed,
        agent: "lean4",
        progress: 100
      },
      %{
        id: "step_4",
        name: "Nabla Confidence",
        description: "Confidence scoring and uncertainty analysis",
        status: :running,
        agent: "nabla",
        progress: 45
      },
      %{
        id: "step_5",
        name: "Result Aggregation",
        description: "Combine agent results",
        status: :pending,
        agent: "orchestrator",
        progress: 0
      },
      %{
        id: "step_6",
        name: "Final Validation",
        description: "Generate final validation report",
        status: :pending,
        agent: "orchestrator",
        progress: 0
      }
    ]

    assign(socket, :workflow_steps, steps)
  end

  defp load_session_logs(socket) do
    logs = [
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -30, :second),
        level: :info,
        agent: "prolog",
        message: "Logical consistency check in progress"
      },
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -60, :second),
        level: :success,
        agent: "lean4",
        message: "Formal proof verification completed successfully"
      },
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -90, :second),
        level: :info,
        agent: "nabla",
        message: "Starting confidence scoring analysis"
      },
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -120, :second),
        level: :info,
        agent: "orchestrator",
        message: "Validation session initialized"
      }
    ]

    assign(socket, :session_logs, logs)
  end

  defp load_coordination_metrics(socket) do
    metrics = %{
      sync_rate: 94.2,
      consensus_rate: 87.6,
      avg_response_time: 145
    }

    socket
    |> assign(:coordination_metrics, metrics)
    |> assign(:recent_activity, [
      %{
        agent: "prolog",
        agent_initial: "P",
        message: "Logical consistency check completed",
        timestamp: DateTime.add(DateTime.utc_now(), -45, :second),
        level: :success
      },
      %{
        agent: "nabla",
        agent_initial: "N",
        message: "Confidence scoring in progress",
        timestamp: DateTime.add(DateTime.utc_now(), -30, :second),
        level: :info
      }
    ])
    |> assign(:final_confidence, 0.89)
    |> assign(:consensus_score, 92)
    |> assign(:validation_result, :validated)
  end

  defp update_session_progress(socket) do
    # Simulate progress updates
    if socket.assigns.session_data.status == :running do
      new_progress = min(100, socket.assigns.session_data.progress + :rand.uniform(5))
      updated_session = %{socket.assigns.session_data | progress: new_progress}
      assign(socket, :session_data, updated_session)
    else
      socket
    end
  end

  defp update_agent_status(socket), do: socket

  defp format_duration(started_at) do
    diff = DateTime.diff(DateTime.utc_now(), started_at, :second)
    minutes = div(diff, 60)
    seconds = rem(diff, 60)
    "#{minutes}m #{seconds}s"
  end

  defp format_timestamp(datetime) do
    case DateTime.diff(DateTime.utc_now(), datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end

  defp format_log_timestamp(datetime) do
    datetime
    |> DateTime.to_time()
    |> Time.to_string()
    |> String.slice(0, 8)
  end

  # Component Functions

  defp session_metric_card(assigns) do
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
