defmodule PrismaticWeb.ValidationOrchestratorLive do
  @moduledoc """
  Validation Orchestrator Dashboard LiveView.

  Provides comprehensive interface for managing the tri-modal validation system including:
  - Validation session monitoring and management
  - Prolog, Lean4, and Nabla agent coordination
  - Workflow definition and execution
  - Result aggregation and analysis
  - Performance metrics and health monitoring
  - Error recovery and fallback strategies
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Navigation

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to validation events
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "validation:orchestrator")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "validation:sessions")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "validation:agents")

      # Start periodic updates
      :timer.send_interval(5000, self(), :update_validation_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Validation Orchestrator")
      |> assign(:current_page, :validation)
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
    route =
      case tab do
        "sessions" -> ~p"/validation/sessions"
        "agents" -> ~p"/validation/agents"
        "workflows" -> ~p"/validation/workflows"
        "results" -> ~p"/validation/results"
        "performance" -> ~p"/validation/performance"
        _ -> ~p"/validation"
      end

    {:noreply, push_patch(socket, to: route)}
  end

  @impl true
  def handle_event(
        "start_validation",
        %{"investigation_id" => investigation_id, "validation_type" => validation_type},
        socket
      ) do
    # Mock validation start
    session_id = "val_session_#{System.unique_integer()}"

    socket =
      socket
      |> put_flash(:info, "Validation session started: #{session_id}")
      |> update(:active_sessions, fn sessions ->
        [
          %{
            id: session_id,
            investigation_id: investigation_id,
            validation_type: validation_type,
            status: :running,
            started_at: DateTime.utc_now(),
            progress: 0
          }
          | sessions
        ]
      end)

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
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  def handle_info(:update_validation_metrics, socket) do
    socket =
      socket
      |> update_validation_metrics()
      |> update_agent_health()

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
          current_path="/validation"
          page_title="Validation Orchestrator"
        />
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="🔬 Validation Orchestrator Dashboard"
          subtitle="Tri-modal validation system with Prolog, Lean4, and Nabla agents"
        />
      </div>
      
    <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
            <.tab_button tab="overview" active_tab={@active_tab} label="Overview" icon="🏠" />
            <.tab_button tab="sessions" active_tab={@active_tab} label="Sessions" icon="🔄" />
            <.tab_button tab="agents" active_tab={@active_tab} label="Agents" icon="🤖" />
            <.tab_button tab="workflows" active_tab={@active_tab} label="Workflows" icon="🔀" />
            <.tab_button tab="results" active_tab={@active_tab} label="Results" icon="📋" />
            <.tab_button tab="performance" active_tab={@active_tab} label="Performance" icon="📊" />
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
            <% "sessions" -> %>
              <.sessions_tab {assigns} />
            <% "agents" -> %>
              <.agents_tab {assigns} />
            <% "workflows" -> %>
              <.workflows_tab {assigns} />
            <% "results" -> %>
              <.results_tab {assigns} />
            <% "performance" -> %>
              <.performance_tab {assigns} />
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
      <!-- Validation System Status -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.validation_stat_card
          title="System Status"
          value={@orchestrator_status |> to_string() |> String.upcase()}
          icon="🟢"
          color="green"
          subtitle="Tri-modal validation ready"
        />
        <.validation_stat_card
          title="Active Sessions"
          value={@active_sessions_count}
          icon="🔄"
          color="blue"
          subtitle={"#{@completed_sessions} completed"}
        />
        <.validation_stat_card
          title="Validation Agents"
          value={@validation_agents_count}
          icon="🤖"
          color="indigo"
          subtitle={"#{@healthy_agents}/#{@validation_agents_count} healthy"}
        />
        <.validation_stat_card
          title="Success Rate"
          value={"#{@validation_success_rate}%"}
          icon="✅"
          color="purple"
          subtitle={"#{@total_validations} total"}
        />
      </div>
      
    <!-- Agent Health Status -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <.agent_health_card
          agent_name="Prolog Agent"
          agent_type="prolog"
          status={@agent_health.prolog}
          icon="🔍"
          color="blue"
        />
        <.agent_health_card
          agent_name="Lean4 Agent"
          agent_type="lean4"
          status={@agent_health.lean4}
          icon="📐"
          color="green"
        />
        <.agent_health_card
          agent_name="Nabla Agent"
          agent_type="nabla"
          status={@agent_health.nabla}
          icon="∞"
          color="purple"
        />
      </div>
      
    <!-- Quick Start Validation -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Quick Start Validation
        </h3>
        <form phx-submit="start_validation" class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                Investigation ID
              </label>
              <input
                type="text"
                name="investigation_id"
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
                name="validation_type"
                class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
              >
                <option value="comprehensive">Comprehensive</option>
                <option value="logical_consistency">Logical Consistency</option>
                <option value="formal_proof">Formal Proof</option>
                <option value="epistemic_analysis">Epistemic Analysis</option>
              </select>
            </div>
          </div>
          <div class="flex justify-end">
            <button
              type="submit"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700"
            >
              <.icon name="hero-play" class="w-4 h-4 mr-2" /> Start Validation
            </button>
          </div>
        </form>
      </div>
      
    <!-- Recent Validation Results -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Recent Validation Results
        </h3>
        <div class="space-y-4">
          <%= for result <- @recent_results do %>
            <div class="flex items-center justify-between p-4 border border-gray-200 dark:border-gray-700 rounded-lg">
              <div>
                <h4 class="text-sm font-medium text-gray-900 dark:text-white">
                  {result.investigation_id} - {result.validation_type}
                </h4>
                <p class="text-xs text-gray-500 dark:text-gray-400">
                  Confidence: {Float.round(result.combined_confidence * 100, 1)}% •
                  Duration: {result.execution_time_ms}ms
                </p>
              </div>
              <div class="flex items-center space-x-2">
                <span class={[
                  "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                  case result.overall_status do
                    :validated ->
                      "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

                    :requires_review ->
                      "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

                    :failed ->
                      "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

                    _ ->
                      "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                  end
                ]}>
                  {result.overall_status |> to_string() |> String.upcase()}
                </span>
                <button
                  type="button"
                  class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm"
                >
                  View Details
                </button>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Sessions Tab
  defp sessions_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Sessions Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Validation Sessions
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Monitor active and completed validation sessions
            </p>
          </div>
          <button
            type="button"
            phx-click="refresh_data"
            class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
          </button>
        </div>
        
    <!-- Sessions Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.validation_stat_card
            title="Active Sessions"
            value={@active_sessions_count}
            icon="🔄"
            color="blue"
          />
          <.validation_stat_card
            title="Completed Today"
            value={@completed_today}
            icon="✅"
            color="green"
          />
          <.validation_stat_card
            title="Failed Sessions"
            value={@failed_sessions}
            icon="❌"
            color="red"
          />
          <.validation_stat_card
            title="Avg Duration"
            value={"#{@avg_session_duration}m"}
            icon="⏱️"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Active Sessions -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h4 class="text-base font-medium text-gray-900 dark:text-white">Active Sessions</h4>
        </div>
        <div class="p-6">
          <%= if Enum.empty?(@active_sessions) do %>
            <div class="text-center py-8">
              <div class="text-gray-500 dark:text-gray-400">
                <p class="text-lg mb-2">No active validation sessions</p>
                <p class="text-sm">Start a new validation from the overview tab</p>
              </div>
            </div>
          <% else %>
            <div class="space-y-4">
              <%= for session <- @active_sessions do %>
                <div class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div>
                    <h5 class="text-sm font-medium text-gray-900 dark:text-white">
                      {session.id}
                    </h5>
                    <p class="text-xs text-gray-500 dark:text-gray-400">
                      Investigation: {session.investigation_id} • Type: {session.validation_type}
                    </p>
                    <p class="text-xs text-gray-500 dark:text-gray-400">
                      Started: {format_timestamp(session.started_at)} • Progress: {session.progress}%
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
                      phx-click="cancel_session"
                      phx-value-session_id={session.id}
                      class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300 text-sm"
                    >
                      Cancel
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

  # Agents Tab
  defp agents_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Validation Agents Overview -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <.detailed_agent_card
          agent_name="Prolog Validation Agent"
          agent_type="prolog"
          status={@agent_health.prolog}
          capabilities={["logical_inference", "fact_validation", "consistency_checking"]}
          metrics={@agent_metrics.prolog}
          icon="🔍"
          color="blue"
        />
        <.detailed_agent_card
          agent_name="Lean4 Verification Agent"
          agent_type="lean4"
          status={@agent_health.lean4}
          capabilities={["formal_proof", "theorem_verification", "type_checking"]}
          metrics={@agent_metrics.lean4}
          icon="📐"
          color="green"
        />
        <.detailed_agent_card
          agent_name="Nabla Confidence Agent"
          agent_type="nabla"
          status={@agent_health.nabla}
          capabilities={["confidence_scoring", "uncertainty_tracking", "bayesian_inference"]}
          metrics={@agent_metrics.nabla}
          icon="∞"
          color="purple"
        />
      </div>
      
    <!-- Agent Coordination Status -->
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
              {@coordination_metrics.avg_coordination_time}ms
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Avg Coordination Time</div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Workflows Tab
  defp workflows_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Workflows Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Validation Workflows
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Predefined validation workflows for different investigation types
        </p>
        
    <!-- Workflow Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.validation_stat_card
            title="Available Workflows"
            value={@workflows_count}
            icon="🔀"
            color="blue"
          />
          <.validation_stat_card
            title="Custom Workflows"
            value={@custom_workflows}
            icon="⚙️"
            color="green"
          />
          <.validation_stat_card
            title="Most Used"
            value="Comprehensive"
            icon="⭐"
            color="purple"
          />
          <.validation_stat_card
            title="Avg Steps"
            value={@avg_workflow_steps}
            icon="📋"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Workflow Definitions -->
      <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
        <%= for workflow <- @available_workflows do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
            <div class="flex items-start justify-between mb-4">
              <div>
                <h4 class="text-lg font-medium text-gray-900 dark:text-white">
                  {workflow.name}
                </h4>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  {workflow.description}
                </p>
              </div>
              <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
                {workflow.execution_strategy}
              </span>
            </div>
            
    <!-- Workflow Steps -->
            <div class="space-y-2">
              <h5 class="text-sm font-medium text-gray-700 dark:text-gray-300">Validation Steps:</h5>
              <%= for step <- workflow.steps do %>
                <div class="flex items-center justify-between text-sm">
                  <span class="text-gray-600 dark:text-gray-400">
                    {step.agent} - {step.task_type}
                  </span>
                  <span class={[
                    "px-2 py-0.5 rounded text-xs",
                    case step.priority do
                      :critical -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
                      :high -> "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
                      :normal -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
                      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                    end
                  ]}>
                    {step.priority |> to_string() |> String.upcase()}
                  </span>
                </div>
              <% end %>
            </div>

            <div class="mt-4 flex items-center justify-between">
              <div class="text-xs text-gray-500 dark:text-gray-400">
                Timeout: {div(workflow.timeout_ms, 60000)}m • Min Confidence: {workflow.min_confidence}
              </div>
              <button
                type="button"
                class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm"
              >
                Edit
              </button>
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
        <div class="text-center py-8">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-2">Results interface coming soon</p>
            <p class="text-sm">Detailed validation results and analysis will be available here</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Performance Tab
  defp performance_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Performance Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Validation Performance
        </h3>
        <div class="text-center py-8">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-2">Performance analytics coming soon</p>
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
    |> load_orchestrator_status()
    |> load_validation_sessions()
    |> load_agent_health()
    |> load_workflows()
    |> load_recent_results()
    |> load_performance_data()
  end

  defp load_orchestrator_status(socket) do
    socket
    |> assign(:orchestrator_status, :healthy)
    |> assign(:active_sessions_count, 2)
    |> assign(:completed_sessions, 45)
    |> assign(:validation_agents_count, 3)
    |> assign(:healthy_agents, 3)
    |> assign(:validation_success_rate, 94.2)
    |> assign(:total_validations, 156)
  end

  defp load_validation_sessions(socket) do
    sessions = [
      %{
        id: "val_session_001",
        investigation_id: "inv_123",
        validation_type: "comprehensive",
        status: :running,
        started_at: DateTime.add(DateTime.utc_now(), -1800, :second),
        progress: 65
      }
    ]

    socket
    |> assign(:active_sessions, sessions)
    |> assign(:completed_today, 12)
    |> assign(:failed_sessions, 2)
    |> assign(:avg_session_duration, 8.5)
  end

  defp load_agent_health(socket) do
    agent_health = %{
      prolog: :healthy,
      lean4: :healthy,
      nabla: :healthy
    }

    agent_metrics = %{
      prolog: %{validations: 45, avg_time: 2.3, success_rate: 96.2},
      lean4: %{validations: 23, avg_time: 8.7, success_rate: 91.3},
      nabla: %{validations: 67, avg_time: 1.8, success_rate: 98.5}
    }

    coordination_metrics = %{
      sync_rate: 94.2,
      consensus_rate: 87.6,
      avg_coordination_time: 145
    }

    socket
    |> assign(:agent_health, agent_health)
    |> assign(:agent_metrics, agent_metrics)
    |> assign(:coordination_metrics, coordination_metrics)
  end

  defp load_workflows(socket) do
    workflows = [
      %{
        name: "comprehensive_validation",
        description: "Complete tri-modal validation pipeline",
        execution_strategy: "parallel",
        steps: [
          %{agent: "prolog", task_type: "validate_investigation", priority: :critical},
          %{agent: "lean4", task_type: "verify_investigation", priority: :critical},
          %{agent: "nabla", task_type: "validate_investigation", priority: :critical}
        ],
        timeout_ms: 1_500_000,
        min_confidence: 0.8
      },
      %{
        name: "osint_validation",
        description: "Standard OSINT validation pipeline",
        execution_strategy: "sequential",
        steps: [
          %{agent: "prolog", task_type: "validate_investigation", priority: :high},
          %{agent: "nabla", task_type: "validate_investigation", priority: :high}
        ],
        timeout_ms: 600_000,
        min_confidence: 0.7
      }
    ]

    socket
    |> assign(:available_workflows, workflows)
    |> assign(:workflows_count, length(workflows))
    |> assign(:custom_workflows, 1)
    |> assign(:avg_workflow_steps, 3)
  end

  defp load_recent_results(socket) do
    results = [
      %{
        investigation_id: "inv_123",
        validation_type: "comprehensive",
        overall_status: :validated,
        combined_confidence: 0.92,
        execution_time_ms: 4500
      }
    ]

    assign(socket, :recent_results, results)
  end

  defp load_performance_data(socket) do
    socket
  end

  defp update_validation_metrics(socket), do: socket
  defp update_agent_health(socket), do: socket

  defp format_timestamp(datetime) do
    case DateTime.diff(DateTime.utc_now(), datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end

  # Component Functions

  defp agent_health_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <span class="text-2xl mr-3">{@icon}</span>
          <div>
            <h4 class="text-lg font-medium text-gray-900 dark:text-white">
              {@agent_name}
            </h4>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              {@agent_type} validation
            </p>
          </div>
        </div>
        <span class={[
          "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
          case @status do
            :healthy -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
            :degraded -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
            :unhealthy -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
            _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
          end
        ]}>
          {@status |> to_string() |> String.upcase()}
        </span>
      </div>
      <div class="text-center">
        <div class="text-sm text-gray-500 dark:text-gray-400">
          Ready for validation tasks
        </div>
      </div>
    </div>
    """
  end

  defp detailed_agent_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <span class="text-2xl mr-3">{@icon}</span>
          <div>
            <h4 class="text-lg font-medium text-gray-900 dark:text-white">
              {@agent_name}
            </h4>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              {@agent_type} validation
            </p>
          </div>
        </div>
        <span class={[
          "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
          case @status do
            :healthy -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
            :degraded -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
            :unhealthy -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
            _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
          end
        ]}>
          {@status |> to_string() |> String.upcase()}
        </span>
      </div>
      
    <!-- Capabilities -->
      <div class="mb-4">
        <h5 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">Capabilities</h5>
        <div class="space-y-1">
          <%= for capability <- @capabilities do %>
            <div class="text-xs text-gray-600 dark:text-gray-400">
              • {capability}
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Metrics -->
      <div class="grid grid-cols-3 gap-2 text-center">
        <div>
          <div class="text-sm font-medium text-gray-900 dark:text-white">
            {@metrics.validations}
          </div>
          <div class="text-xs text-gray-500 dark:text-gray-400">Validations</div>
        </div>
        <div>
          <div class="text-sm font-medium text-gray-900 dark:text-white">
            {@metrics.avg_time}s
          </div>
          <div class="text-xs text-gray-500 dark:text-gray-400">Avg Time</div>
        </div>
        <div>
          <div class="text-sm font-medium text-gray-900 dark:text-white">
            {@metrics.success_rate}%
          </div>
          <div class="text-xs text-gray-500 dark:text-gray-400">Success</div>
        </div>
      </div>
    </div>
    """
  end

  # Validation Stat Card Component
  defp validation_stat_card(assigns) do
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
                  "indigo" -> "text-indigo-600 dark:text-indigo-400"
                  "red" -> "text-red-600 dark:text-red-400"
                  _ -> "text-gray-900 dark:text-white"
                end
              ]}>
                {@value}
              </dd>
              <%= if assigns[:subtitle] do %>
                <dd class="text-sm text-gray-500 dark:text-gray-400">
                  {@subtitle}
                </dd>
              <% end %>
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
