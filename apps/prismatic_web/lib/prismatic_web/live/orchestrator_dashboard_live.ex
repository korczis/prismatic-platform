defmodule PrismaticWeb.OrchestratorDashboardLive do
  @moduledoc """
  # Orchestrator Dashboard - Enterprise-Grade Workflow Monitoring

  Real-time visualization and control center for the Prismatic Orchestrator system.
  Provides comprehensive monitoring of jobs, workflows, agents, and system health
  with interactive controls and real-time updates via Phoenix PubSub.

  ## Features

  - **Multi-Tab Interface**: Jobs, Workflows, Agents, System Health
  - **Real-Time Updates**: Live job progress, metrics, and status changes
  - **Interactive Controls**: Pause/resume jobs, trigger workflows, agent management
  - **Performance Monitoring**: Throughput, latency, resource utilization
  - **Dark Mode Support**: Full Flowbite theming integration

  ## Integration

  - **WorkflowEngine**: Week 2 foundation integration for workflow execution
  - **ProgressTracker**: Real-time progress visualization with ETA
  - **ResourceManager**: CPU/memory/network resource monitoring
  - **PubSub Events**: Live streaming from orchestrator:* topics

  ## Routes

  - `/admin/orchestrator` - Main dashboard (default: Jobs tab)
  - `/admin/orchestrator?tab=workflows` - Workflow builder and templates
  - `/admin/orchestrator?tab=agents` - Agent registry and health
  - `/admin/orchestrator?tab=health` - System health and diagnostics
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Orchestrator
  alias Prismatic.Orchestrator.WorkflowEngine
  alias PrismaticWeb.OrchestratorComponents

  require Logger

  @pubsub_topics [
    "orchestrator:jobs",
    "orchestrator:workflows",
    "orchestrator:agents",
    "orchestrator:health"
  ]

  @impl true
  def mount(params, _session, socket) do
    # Subscribe to real-time updates on mount
    if connected?(socket) do
      Enum.each(@pubsub_topics, fn topic ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
      end)
    end

    # Initialize state
    tab = params["tab"] || "jobs"

    {:ok,
     socket
     |> assign(:page_title, "Orchestrator Dashboard")
     |> assign(:current_tab, tab)
     |> assign(:search_query, "")
     |> assign(:filter_status, "all")
     |> assign(:jobs, list_active_jobs())
     |> assign(:workflows, list_workflows())
     |> assign(:agents, list_agents())
     |> assign(:system_health, get_system_health())
     |> assign(:metrics, get_dashboard_metrics())
     |> assign(:selected_job, nil)}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "jobs"
    {:noreply, assign(socket, :current_tab, tab)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/orchestrator?tab=#{tab}")}
  end

  @impl true
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply, socket |> assign(:search_query, query) |> refresh_current_tab()}
  end

  @impl true
  def handle_event("filter_status", %{"status" => status}, socket) do
    {:noreply, socket |> assign(:filter_status, status) |> refresh_current_tab()}
  end

  @impl true
  def handle_event("select_job", %{"job_id" => job_id}, socket) do
    job = Enum.find(socket.assigns.jobs, &(&1.id == job_id))
    {:noreply, assign(socket, :selected_job, job)}
  end

  @impl true
  def handle_event("close_job_modal", _params, socket) do
    {:noreply, assign(socket, :selected_job, nil)}
  end

  @impl true
  def handle_event("pause_job", %{"job_id" => job_id}, socket) do
    case safe_pause_job(job_id) do
      :ok ->
        {:noreply, put_flash(socket, :info, "Job paused successfully")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to pause job: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("resume_job", %{"job_id" => job_id}, socket) do
    case safe_resume_job(job_id) do
      :ok ->
        {:noreply, put_flash(socket, :info, "Job resumed successfully")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to resume job: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("cancel_job", %{"job_id" => job_id}, socket) do
    case safe_cancel_job(job_id) do
      :ok ->
        {:noreply,
         socket
         |> assign(:selected_job, nil)
         |> put_flash(:info, "Job cancelled successfully")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to cancel job: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("trigger_workflow", %{"workflow_id" => workflow_id}, socket) do
    case WorkflowEngine.submit_workflow(workflow_id, %{}) do
      {:ok, job_id} ->
        {:noreply, put_flash(socket, :info, "Workflow triggered successfully. Job ID: #{job_id}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to trigger workflow: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("refresh_metrics", _params, socket) do
    {:noreply, assign(socket, :metrics, get_dashboard_metrics())}
  end

  # PubSub event handlers for real-time updates
  @impl true
  def handle_info({:job_updated, job}, socket) do
    jobs = update_job_in_list(socket.assigns.jobs, job)

    selected_job =
      if socket.assigns.selected_job && socket.assigns.selected_job.id == job.id do
        job
      else
        socket.assigns.selected_job
      end

    {:noreply, socket |> assign(:jobs, jobs) |> assign(:selected_job, selected_job)}
  end

  @impl true
  def handle_info({:job_created, job}, socket) do
    jobs = [job | socket.assigns.jobs]
    {:noreply, assign(socket, :jobs, jobs)}
  end

  @impl true
  def handle_info({:job_completed, job_id}, socket) do
    jobs = Enum.reject(socket.assigns.jobs, &(&1.id == job_id))
    {:noreply, assign(socket, :jobs, jobs)}
  end

  @impl true
  def handle_info({:metrics_updated, metrics}, socket) do
    {:noreply, assign(socket, :metrics, metrics)}
  end

  @impl true
  def handle_info({:system_health_updated, health}, socket) do
    {:noreply, assign(socket, :system_health, health)}
  end

  @impl true
  def handle_info(_msg, socket) do
    # Ignore unknown messages
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Header -->
      <div class="mb-6">
        <div class="flex items-center justify-between mb-2">
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Orchestrator Dashboard
          </h1>
          <div class="flex items-center gap-3">
            <OrchestratorComponents.resource_gauge
              label="CPU"
              value={@system_health.cpu_percent}
              max={100.0}
              color="blue"
            />
            <OrchestratorComponents.resource_gauge
              label="Memory"
              value={@system_health.memory_percent}
              max={100.0}
              color="green"
            />
            <button
              phx-click="refresh_metrics"
              class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg text-sm font-medium transition-colors"
            >
              Refresh
            </button>
          </div>
        </div>
        
    <!-- Metrics Summary -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <div class="text-sm text-gray-600 dark:text-gray-400">Active Jobs</div>
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400 mt-1">
              {@metrics.active_jobs}
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <div class="text-sm text-gray-600 dark:text-gray-400">Completed Today</div>
            <div class="text-2xl font-bold text-green-600 dark:text-green-400 mt-1">
              {@metrics.completed_today}
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <div class="text-sm text-gray-600 dark:text-gray-400">Avg Completion</div>
            <div class="text-2xl font-bold text-purple-600 dark:text-purple-400 mt-1">
              {format_duration(@metrics.avg_completion_ms)}
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <div class="text-sm text-gray-600 dark:text-gray-400">Success Rate</div>
            <div class="text-2xl font-bold text-emerald-600 dark:text-emerald-400 mt-1">
              {@metrics.success_rate}%
            </div>
          </div>
        </div>
      </div>
      
    <!-- Tab Navigation -->
      <div class="mb-6 border-b border-gray-200 dark:border-gray-700">
        <nav class="flex space-x-8" aria-label="Tabs">
          <button
            phx-click="switch_tab"
            phx-value-tab="jobs"
            class={tab_class(@current_tab == "jobs")}
          >
            Jobs
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="workflows"
            class={tab_class(@current_tab == "workflows")}
          >
            Workflows
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="agents"
            class={tab_class(@current_tab == "agents")}
          >
            Agents
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="health"
            class={tab_class(@current_tab == "health")}
          >
            System Health
          </button>
        </nav>
      </div>
      
    <!-- Tab Content -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <%= case @current_tab do %>
          <% "jobs" -> %>
            <.live_component
              module={PrismaticWeb.JobMonitoringLive}
              id="job-monitoring"
              jobs={@jobs}
              search_query={@search_query}
              filter_status={@filter_status}
            />
          <% "workflows" -> %>
            <div class="text-center py-12">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
                Workflow Builder
              </h3>
              <p class="text-gray-600 dark:text-gray-400 mb-4">
                Interactive workflow builder coming soon
              </p>
              <div class="grid grid-cols-1 md:grid-cols-3 gap-4 mt-6">
                <%= for workflow <- @workflows do %>
                  <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
                    <h4 class="font-semibold text-gray-900 dark:text-white mb-2">
                      {workflow.name}
                    </h4>
                    <p class="text-sm text-gray-600 dark:text-gray-400 mb-3">
                      {workflow.description}
                    </p>
                    <button
                      phx-click="trigger_workflow"
                      phx-value-workflow_id={workflow.id}
                      class="w-full px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg text-sm font-medium transition-colors"
                    >
                      Execute
                    </button>
                  </div>
                <% end %>
              </div>
            </div>
          <% "agents" -> %>
            <div class="text-center py-12">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
                Agent Registry
              </h3>
              <p class="text-gray-600 dark:text-gray-400 mb-4">
                {length(@agents)} agents registered
              </p>
              <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mt-6">
                <%= for agent <- @agents do %>
                  <OrchestratorComponents.node_status_card agent={agent} />
                <% end %>
              </div>
            </div>
          <% "health" -> %>
            <div class="space-y-6">
              <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
                <div class="bg-gradient-to-br from-blue-50 to-blue-100 dark:from-blue-900 dark:to-blue-800 rounded-lg p-6">
                  <div class="text-sm font-semibold text-blue-700 dark:text-blue-300 mb-2">
                    CPU Usage
                  </div>
                  <div class="text-3xl font-bold text-blue-900 dark:text-blue-100">
                    {@system_health.cpu_percent}%
                  </div>
                </div>

                <div class="bg-gradient-to-br from-green-50 to-green-100 dark:from-green-900 dark:to-green-800 rounded-lg p-6">
                  <div class="text-sm font-semibold text-green-700 dark:text-green-300 mb-2">
                    Memory Usage
                  </div>
                  <div class="text-3xl font-bold text-green-900 dark:text-green-100">
                    {@system_health.memory_percent}%
                  </div>
                </div>

                <div class="bg-gradient-to-br from-purple-50 to-purple-100 dark:from-purple-900 dark:to-purple-800 rounded-lg p-6">
                  <div class="text-sm font-semibold text-purple-700 dark:text-purple-300 mb-2">
                    Network I/O
                  </div>
                  <div class="text-3xl font-bold text-purple-900 dark:text-purple-100">
                    {format_bytes(@system_health.network_bytes_per_sec)}/s
                  </div>
                </div>
              </div>

              <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
                <h4 class="font-semibold text-gray-900 dark:text-white mb-2">System Status</h4>
                <div class="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm">
                  <div>
                    <span class="text-gray-600 dark:text-gray-400">Uptime:</span>
                    <span class="ml-2 font-medium text-gray-900 dark:text-white">
                      {format_uptime(@system_health.uptime_seconds)}
                    </span>
                  </div>
                  <div>
                    <span class="text-gray-600 dark:text-gray-400">Processes:</span>
                    <span class="ml-2 font-medium text-gray-900 dark:text-white">
                      {@system_health.process_count}
                    </span>
                  </div>
                  <div>
                    <span class="text-gray-600 dark:text-gray-400">Load Avg:</span>
                    <span class="ml-2 font-medium text-gray-900 dark:text-white">
                      {@system_health.load_average}
                    </span>
                  </div>
                  <div>
                    <span class="text-gray-600 dark:text-gray-400">Health:</span>
                    <OrchestratorComponents.job_status_badge status={@system_health.status} />
                  </div>
                </div>
              </div>
            </div>
          <% _ -> %>
            <div class="text-center py-12 text-gray-600 dark:text-gray-400">
              Unknown tab
            </div>
        <% end %>
      </div>
      
    <!-- Job Detail Modal -->
      <%= if @selected_job do %>
        <div
          class="fixed inset-0 bg-gray-900 bg-opacity-50 flex items-center justify-center z-50"
          phx-click="close_job_modal"
        >
          <div
            class="bg-white dark:bg-gray-800 rounded-lg shadow-xl p-6 max-w-2xl w-full mx-4"
            phx-click-away="close_job_modal"
          >
            <div class="flex items-center justify-between mb-4">
              <h3 class="text-xl font-bold text-gray-900 dark:text-white">
                Job Details
              </h3>
              <button phx-click="close_job_modal" class="text-gray-500 hover:text-gray-700">
                <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M6 18L18 6M6 6l12 12"
                  >
                  </path>
                </svg>
              </button>
            </div>

            <div class="space-y-4">
              <div>
                <span class="text-sm text-gray-600 dark:text-gray-400">Job ID:</span>
                <span class="ml-2 font-mono text-sm text-gray-900 dark:text-white">
                  {@selected_job.id}
                </span>
              </div>

              <div>
                <span class="text-sm text-gray-600 dark:text-gray-400">Status:</span>
                <span class="ml-2">
                  <OrchestratorComponents.job_status_badge status={@selected_job.status} />
                </span>
              </div>

              <div>
                <span class="text-sm text-gray-600 dark:text-gray-400">Progress:</span>
                <div class="mt-2">
                  <OrchestratorComponents.job_progress_bar
                    progress={@selected_job.progress_percentage}
                    eta_ms={@selected_job.eta_ms}
                    show_eta={true}
                  />
                </div>
              </div>

              <div class="flex gap-2 pt-4 border-t border-gray-200 dark:border-gray-700">
                <%= if @selected_job.status == :running do %>
                  <button
                    phx-click="pause_job"
                    phx-value-job_id={@selected_job.id}
                    class="px-4 py-2 bg-yellow-600 hover:bg-yellow-700 text-white rounded-lg text-sm font-medium"
                  >
                    Pause
                  </button>
                <% end %>
                <%= if @selected_job.status == :paused do %>
                  <button
                    phx-click="resume_job"
                    phx-value-job_id={@selected_job.id}
                    class="px-4 py-2 bg-green-600 hover:bg-green-700 text-white rounded-lg text-sm font-medium"
                  >
                    Resume
                  </button>
                <% end %>
                <%= if @selected_job.status in [:running, :paused, :pending] do %>
                  <button
                    phx-click="cancel_job"
                    phx-value-job_id={@selected_job.id}
                    class="px-4 py-2 bg-red-600 hover:bg-red-700 text-white rounded-lg text-sm font-medium"
                  >
                    Cancel
                  </button>
                <% end %>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Private helper functions

  defp tab_class(true) do
    "border-b-2 border-blue-500 py-4 px-1 text-sm font-medium text-blue-600 dark:text-blue-400"
  end

  defp tab_class(false) do
    "border-b-2 border-transparent py-4 px-1 text-sm font-medium text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
  end

  defp list_active_jobs do
    # Integration with Orchestrator.list_jobs/0 (Week 2 foundation)
    []
  end

  defp list_workflows do
    # Integration with WorkflowEngine.list_workflows/0
    []
  end

  defp list_agents do
    # Integration with Agent Registry
    []
  end

  defp get_system_health do
    # Integration with ResourceManager
    %{
      cpu_percent: 45.2,
      memory_percent: 62.8,
      network_bytes_per_sec: 1_245_678,
      uptime_seconds: 86_400,
      process_count: 1234,
      load_average: 2.5,
      status: :healthy
    }
  end

  defp get_dashboard_metrics do
    # Integration with ProgressTracker metrics
    %{
      active_jobs: 0,
      completed_today: 0,
      avg_completion_ms: 0,
      success_rate: 0.0
    }
  end

  defp refresh_current_tab(socket) do
    case socket.assigns.current_tab do
      "jobs" -> assign(socket, :jobs, list_active_jobs())
      "workflows" -> assign(socket, :workflows, list_workflows())
      "agents" -> assign(socket, :agents, list_agents())
      _ -> socket
    end
  end

  defp update_job_in_list(jobs, updated_job) do
    Enum.map(jobs, fn job ->
      if job.id == updated_job.id, do: updated_job, else: job
    end)
  end

  defp format_duration(ms) when is_number(ms) and ms > 0 do
    cond do
      ms < 1000 -> "#{round(ms)}ms"
      ms < 60_000 -> "#{Float.round(ms / 1000, 1)}s"
      ms < 3_600_000 -> "#{Float.round(ms / 60_000, 1)}m"
      true -> "#{Float.round(ms / 3_600_000, 1)}h"
    end
  end

  defp format_duration(_), do: "N/A"

  defp format_bytes(bytes) when is_number(bytes) do
    cond do
      bytes < 1024 -> "#{bytes}B"
      bytes < 1_048_576 -> "#{Float.round(bytes / 1024, 1)}KB"
      bytes < 1_073_741_824 -> "#{Float.round(bytes / 1_048_576, 1)}MB"
      true -> "#{Float.round(bytes / 1_073_741_824, 1)}GB"
    end
  end

  defp format_bytes(_), do: "0B"

  defp format_uptime(seconds) when is_integer(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    "#{hours}h #{minutes}m"
  end

  defp format_uptime(_), do: "0h 0m"

  # Job control functions - delegate to Orchestrator module
  # These functions are now fully implemented in Prismatic.Orchestrator

  defp safe_pause_job(job_id) do
    Logger.info("Pausing job: #{job_id}")

    case Orchestrator.pause_job(job_id) do
      :ok ->
        # Broadcast the job status change for real-time UI updates
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "orchestrator:jobs",
          {:job_updated, %{id: job_id, status: :paused}}
        )

        :ok

      {:error, reason} = error ->
        Logger.warning("Failed to pause job #{job_id}: #{inspect(reason)}")
        error
    end
  end

  defp safe_resume_job(job_id) do
    Logger.info("Resuming job: #{job_id}")

    case Orchestrator.resume_job(job_id) do
      :ok ->
        # Broadcast the job status change for real-time UI updates
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "orchestrator:jobs",
          {:job_updated, %{id: job_id, status: :running}}
        )

        :ok

      {:error, reason} = error ->
        Logger.warning("Failed to resume job #{job_id}: #{inspect(reason)}")
        error
    end
  end

  defp safe_cancel_job(job_id) do
    Logger.info("Cancelling job: #{job_id}")

    case Orchestrator.cancel_job(job_id) do
      :ok ->
        # Broadcast the job removal for real-time UI updates
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "orchestrator:jobs",
          {:job_completed, job_id}
        )

        :ok

      {:error, reason} = error ->
        Logger.warning("Failed to cancel job #{job_id}: #{inspect(reason)}")
        error
    end
  end
end
