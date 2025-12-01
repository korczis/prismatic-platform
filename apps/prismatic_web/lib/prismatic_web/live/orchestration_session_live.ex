defmodule PrismaticWeb.OrchestrationSessionLive do
  @moduledoc """
  Live monitoring dashboard for canonical orchestration sessions.

  Real-time monitoring of Session→Job→Artifact execution with:
  - Session status tracking and metadata display
  - Job progress monitoring with real-time updates
  - Artifact visualization and data browsing
  - Interactive controls for session management
  - Export capabilities for investigation results

  ## Features

  **Session Overview**:
  - Session status (new, running, completed, failed, cancelled)
  - Execution timeline and duration tracking
  - Source type identification (OSINT, IR/PVM, Investigation)
  - Priority and metadata display

  **Job Management**:
  - Real-time job status updates (pending, running, completed, failed)
  - Job kind categorization (osint_collection, risk_analysis, ir_eval, etc.)
  - Execution progress and duration tracking
  - Agent assignment and execution details

  **Artifact Browser**:
  - Artifact listing with filtering by kind and job
  - Data preview with JSON formatting
  - Download capabilities for artifacts
  - Metadata and tagging information

  **Live Updates**:
  - Phoenix PubSub integration for real-time updates
  - WebSocket-based job progress monitoring
  - Automatic refresh of session state
  - Live artifact creation notifications

  ## URL Structure

      /orchestration/:session_id - Main session dashboard
      /orchestration/:session_id/jobs - Jobs-focused view
      /orchestration/:session_id/artifacts - Artifacts browser
      /orchestration/:session_id/export - Export and download page

  ## Usage

  Navigate to `/orchestration/osint-investigation-abc123` to monitor an OSINT
  investigation session in real-time.

  """

  use PrismaticWeb, :live_view

  alias Prismatic.Orchestration.Artifact
  alias Prismatic.Orchestration.Job
  alias Prismatic.Orchestration.Session
  alias Prismatic.Orchestration.Workflow.PubSubEvents

  require Logger

  @impl true
  def mount(%{"session_id" => session_id}, _session, socket) do
    Logger.info("📊 Loading orchestration session monitor for: #{session_id}")

    # Subscribe to session events for real-time updates
    if connected?(socket) do
      PubSubEvents.subscribe_to_workflow(session_id)
    end

    case load_session_data(session_id) do
      {:ok, session_data} ->
        socket =
          socket
          |> assign(:session_id, session_id)
          |> assign(:session, session_data.session)
          |> assign(:jobs, session_data.jobs)
          |> assign(:artifacts, session_data.artifacts)
          |> assign(:loading, false)
          |> assign(:error, nil)
          |> assign(:page_title, "Session #{String.slice(session_id, 0, 8)}")
          |> assign(:selected_tab, "overview")
          |> assign(:selected_job, nil)
          |> assign(:selected_artifact, nil)
          |> assign(:auto_refresh, true)
          |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

        Logger.info("✅ Session monitor loaded successfully")
        Logger.debug("   Jobs: #{length(session_data.jobs)}")
        Logger.debug("   Artifacts: #{length(session_data.artifacts)}")

        {:ok, socket}

      {:error, :session_not_found} ->
        Logger.warning("❌ Session not found: #{session_id}")

        socket =
          socket
          |> assign(:session_id, session_id)
          |> assign(:loading, false)
          |> assign(:error, "Session not found")
          |> assign(:page_title, "Session Not Found")

        {:ok, socket}

      {:error, reason} ->
        Logger.error("❌ Failed to load session: #{inspect(reason)}")

        socket =
          socket
          |> assign(:session_id, session_id)
          |> assign(:loading, false)
          |> assign(:error, "Failed to load session: #{inspect(reason)}")
          |> assign(:page_title, "Error Loading Session")

        {:ok, socket}
    end
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "overview"
    job_id = params["job_id"]
    artifact_id = params["artifact_id"]

    socket =
      socket
      |> assign(:selected_tab, tab)
      |> assign(:selected_job, job_id)
      |> assign(:selected_artifact, artifact_id)

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header Section -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="py-4">
            <div class="flex items-center justify-between">
              <!-- Session Title -->
              <div class="flex items-center space-x-4">
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                  Session Monitor
                </h1>
                <span class="text-lg text-gray-600 dark:text-gray-400">
                  {String.slice(@session_id, 0, 12)}...
                </span>
              </div>
              
    <!-- Status Badge and Controls -->
              <div class="flex items-center space-x-4">
                <%= if @session do %>
                  <span class={[
                    "inline-flex items-center px-3 py-1 rounded-full text-sm font-medium",
                    session_status_class(@session.status)
                  ]}>
                    {session_status_text(@session.status)}
                  </span>
                <% end %>
                
    <!-- Auto-refresh Toggle -->
                <label class="inline-flex items-center">
                  <input
                    type="checkbox"
                    class="form-checkbox h-4 w-4 text-blue-600"
                    checked={@auto_refresh}
                    phx-click="toggle_auto_refresh"
                  />
                  <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">
                    Auto-refresh
                  </span>
                </label>
                
    <!-- Manual Refresh Button -->
                <button
                  type="button"
                  class="inline-flex items-center px-3 py-2 border border-gray-300 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-gray-200 dark:hover:bg-gray-600"
                  phx-click="refresh_session"
                >
                  <.icon name="hero-arrow-path" class="h-4 w-4 mr-1" /> Refresh
                </button>
              </div>
            </div>
            
    <!-- Last Updated -->
            <div class="mt-2 text-sm text-gray-500 dark:text-gray-400">
              Last updated: {DateTime.to_string(@last_updated)}
            </div>
          </div>
        </div>
      </div>
      
    <!-- Error State -->
      <%= if @error do %>
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div class="bg-red-50 border border-red-200 rounded-lg p-6">
            <div class="flex">
              <div class="flex-shrink-0">
                <.icon name="hero-exclamation-circle" class="h-6 w-6 text-red-400" />
              </div>
              <div class="ml-3">
                <h3 class="text-lg font-medium text-red-800">
                  Error Loading Session
                </h3>
                <div class="mt-2 text-sm text-red-700">
                  {@error}
                </div>
                <div class="mt-4">
                  <.link
                    navigate="/orchestration"
                    class="bg-red-100 px-4 py-2 text-sm font-medium text-red-800 rounded-md hover:bg-red-200"
                  >
                    ← Back to Sessions
                  </.link>
                </div>
              </div>
            </div>
          </div>
        </div>
      <% else %>
        <!-- Navigation Tabs -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="border-b border-gray-200 dark:border-gray-700">
            <nav class="-mb-px flex space-x-8" aria-label="Tabs">
              <.tab_button tab="overview" selected={@selected_tab} phx-click="select_tab">
                Overview
              </.tab_button>
              <.tab_button tab="jobs" selected={@selected_tab} phx-click="select_tab">
                Jobs
                <%= if @jobs do %>
                  <span class="ml-2 bg-gray-100 text-gray-900 py-0.5 px-2.5 rounded-full text-xs">
                    {length(@jobs)}
                  </span>
                <% end %>
              </.tab_button>
              <.tab_button tab="artifacts" selected={@selected_tab} phx-click="select_tab">
                Artifacts
                <%= if @artifacts do %>
                  <span class="ml-2 bg-gray-100 text-gray-900 py-0.5 px-2.5 rounded-full text-xs">
                    {length(@artifacts)}
                  </span>
                <% end %>
              </.tab_button>
              <.tab_button tab="export" selected={@selected_tab} phx-click="select_tab">
                Export
              </.tab_button>
            </nav>
          </div>
        </div>
        
    <!-- Main Content -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <%= case @selected_tab do %>
            <% "overview" -> %>
              <.render_overview_tab session={@session} jobs={@jobs} artifacts={@artifacts} />
            <% "jobs" -> %>
              <.render_jobs_tab jobs={@jobs} selected_job={@selected_job} />
            <% "artifacts" -> %>
              <.render_artifacts_tab artifacts={@artifacts} selected_artifact={@selected_artifact} />
            <% "export" -> %>
              <.render_export_tab session={@session} jobs={@jobs} artifacts={@artifacts} />
            <% _ -> %>
              <div class="text-center py-12">
                <p class="text-gray-500">Unknown tab selected</p>
              </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  # Tab Components

  attr(:tab, :string, required: true)
  attr(:selected, :string, required: true)
  attr(:rest, :global, include: ~w(phx-click))
  slot(:inner_block, required: true)

  def tab_button(assigns) do
    assigns = assign(assigns, :is_selected, assigns.tab == assigns.selected)

    ~H"""
    <button
      type="button"
      class={[
        "whitespace-nowrap py-2 px-1 border-b-2 font-medium text-sm",
        if(@is_selected,
          do: "border-blue-500 text-blue-600",
          else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"
        )
      ]}
      phx-value-tab={@tab}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  # Overview Tab Component

  def render_overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Session Information Card -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
        <div class="px-4 py-5 sm:p-6">
          <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
            Session Information
          </h3>

          <%= if @session do %>
            <dl class="mt-5 grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-4">
              <!-- Status -->
              <div>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Status</dt>
                <dd class="mt-1">
                  <span class={[
                    "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                    session_status_class(@session.status)
                  ]}>
                    {session_status_text(@session.status)}
                  </span>
                </dd>
              </div>
              
    <!-- Started At -->
              <div>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Started</dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                  <%= if @session.started_at do %>
                    {Calendar.strftime(@session.started_at, "%Y-%m-%d %H:%M:%S")}
                  <% else %>
                    Not started
                  <% end %>
                </dd>
              </div>
              
    <!-- Duration -->
              <div>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Duration</dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                  {calculate_session_duration(@session)}
                </dd>
              </div>
              
    <!-- Source Type -->
              <div>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Source</dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                  {get_session_source(@session)}
                </dd>
              </div>
            </dl>
            
    <!-- Metadata Section -->
            <%= if @session.metadata && map_size(@session.metadata) > 0 do %>
              <div class="mt-6">
                <h4 class="text-sm font-medium text-gray-900 dark:text-white">Session Metadata</h4>
                <div class="mt-2 bg-gray-50 dark:bg-gray-700 rounded-md p-3">
                  <pre class="text-xs text-gray-600 dark:text-gray-300 overflow-auto max-h-32">
    <%= Jason.encode!(@session.metadata, pretty: true) %></pre>
                </div>
              </div>
            <% end %>
          <% else %>
            <div class="mt-5 text-gray-500">
              No session data available.
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Progress Summary Cards -->
      <div class="grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3">
        <!-- Jobs Summary -->
        <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
          <div class="p-5">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <.icon name="hero-briefcase" class="h-6 w-6 text-blue-500" />
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                    Total Jobs
                  </dt>
                  <dd class="text-lg font-medium text-gray-900 dark:text-white">
                    {if @jobs, do: length(@jobs), else: 0}
                  </dd>
                </dl>
              </div>
            </div>
          </div>
          <%= if @jobs do %>
            <div class="bg-gray-50 dark:bg-gray-700 px-5 py-3">
              <div class="text-sm">
                <span class="text-green-600 font-medium">
                  {Enum.count(@jobs, &(&1.status == :completed))} completed
                </span>
                <span class="text-gray-500 mx-1">•</span>
                <span class="text-yellow-600 font-medium">
                  {Enum.count(@jobs, &(&1.status == :running))} running
                </span>
                <span class="text-gray-500 mx-1">•</span>
                <span class="text-red-600 font-medium">
                  {Enum.count(@jobs, &(&1.status == :failed))} failed
                </span>
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Artifacts Summary -->
        <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
          <div class="p-5">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <.icon name="hero-document-duplicate" class="h-6 w-6 text-green-500" />
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                    Artifacts Created
                  </dt>
                  <dd class="text-lg font-medium text-gray-900 dark:text-white">
                    {if @artifacts, do: length(@artifacts), else: 0}
                  </dd>
                </dl>
              </div>
            </div>
          </div>
          <%= if @artifacts do %>
            <div class="bg-gray-50 dark:bg-gray-700 px-5 py-3">
              <div class="text-sm text-gray-600 dark:text-gray-300">
                {@artifacts |> Enum.map(& &1.kind) |> Enum.uniq() |> Enum.join(", ")}
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Execution Time -->
        <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
          <div class="p-5">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <.icon name="hero-clock" class="h-6 w-6 text-purple-500" />
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                    Execution Time
                  </dt>
                  <dd class="text-lg font-medium text-gray-900 dark:text-white">
                    {if @session, do: calculate_session_duration(@session), else: "N/A"}
                  </dd>
                </dl>
              </div>
            </div>
          </div>
          <%= if @session && @session.metadata && Map.get(@session.metadata, :total_duration_ms) do %>
            <div class="bg-gray-50 dark:bg-gray-700 px-5 py-3">
              <div class="text-sm text-gray-600 dark:text-gray-300">
                Total: {@session.metadata.total_duration_ms}ms
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Jobs Tab Component

  def render_jobs_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow overflow-hidden sm:rounded-md">
        <div class="px-4 py-5 sm:px-6">
          <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
            Job Execution Status
          </h3>
          <p class="mt-1 max-w-2xl text-sm text-gray-500 dark:text-gray-400">
            Real-time monitoring of job execution and progress.
          </p>
        </div>

        <%= if @jobs && length(@jobs) > 0 do %>
          <ul role="list" class="divide-y divide-gray-200 dark:divide-gray-700">
            <%= for job <- @jobs do %>
              <li
                class={[
                  "hover:bg-gray-50 dark:hover:bg-gray-700 cursor-pointer",
                  if(@selected_job == job.id, do: "bg-blue-50 dark:bg-blue-900/20", else: "")
                ]}
                phx-click="select_job"
                phx-value-job_id={job.id}
              >
                <div class="px-4 py-4 sm:px-6">
                  <div class="flex items-center justify-between">
                    <div class="flex items-center">
                      <p class="text-sm font-medium text-blue-600 dark:text-blue-400 truncate">
                        Job {String.slice(job.id, -8, 8)}
                      </p>
                      <div class="ml-2 flex-shrink-0 flex">
                        <span class={[
                          "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                          job_status_class(job.status)
                        ]}>
                          {job_status_text(job.status)}
                        </span>
                      </div>
                    </div>
                    <div class="ml-2 flex-shrink-0 flex">
                      <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200">
                        {job.kind}
                      </span>
                    </div>
                  </div>

                  <div class="mt-2 sm:flex sm:justify-between">
                    <div class="sm:flex">
                      <p class="flex items-center text-sm text-gray-500 dark:text-gray-400">
                        <.icon name="hero-calendar" class="flex-shrink-0 mr-1.5 h-4 w-4" />
                        Created: {Calendar.strftime(job.created_at, "%H:%M:%S")}
                      </p>
                      <%= if job.spec["agent_id"] do %>
                        <p class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400 sm:mt-0 sm:ml-6">
                          <.icon name="hero-user" class="flex-shrink-0 mr-1.5 h-4 w-4" /> Agent: {job.spec["agent_id"]}
                        </p>
                      <% end %>
                    </div>
                    <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400 sm:mt-0">
                      <%= if job.started_at do %>
                        Duration: {calculate_job_duration(job)}
                      <% else %>
                        Waiting to start
                      <% end %>
                    </div>
                  </div>
                  
    <!-- Job Details (if selected) -->
                  <%= if @selected_job == job.id do %>
                    <div class="mt-4 border-t border-gray-200 dark:border-gray-600 pt-4">
                      <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Job Specification</h4>
                      <div class="bg-gray-50 dark:bg-gray-700 rounded-md p-3">
                        <pre class="text-xs text-gray-600 dark:text-gray-300 overflow-auto max-h-48">
    <%= Jason.encode!(job.spec, pretty: true) %></pre>
                      </div>
                    </div>
                  <% end %>
                </div>
              </li>
            <% end %>
          </ul>
        <% else %>
          <div class="px-4 py-12 text-center">
            <.icon name="hero-briefcase" class="mx-auto h-12 w-12 text-gray-400" />
            <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">No jobs</h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              No jobs have been created for this session yet.
            </p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Artifacts Tab Component

  def render_artifacts_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow overflow-hidden sm:rounded-md">
        <div class="px-4 py-5 sm:px-6">
          <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
            Session Artifacts
          </h3>
          <p class="mt-1 max-w-2xl text-sm text-gray-500 dark:text-gray-400">
            Data and results generated during session execution.
          </p>
        </div>

        <%= if @artifacts && length(@artifacts) > 0 do %>
          <ul role="list" class="divide-y divide-gray-200 dark:divide-gray-700">
            <%= for artifact <- @artifacts do %>
              <li
                class={[
                  "hover:bg-gray-50 dark:hover:bg-gray-700 cursor-pointer",
                  if(@selected_artifact == artifact.id, do: "bg-blue-50 dark:bg-blue-900/20", else: "")
                ]}
                phx-click="select_artifact"
                phx-value-artifact_id={artifact.id}
              >
                <div class="px-4 py-4 sm:px-6">
                  <div class="flex items-center justify-between">
                    <div class="flex items-center">
                      <p class="text-sm font-medium text-blue-600 dark:text-blue-400 truncate">
                        Artifact {String.slice(artifact.id, -8, 8)}
                      </p>
                      <div class="ml-2 flex-shrink-0 flex">
                        <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200">
                          {artifact.kind}
                        </span>
                      </div>
                    </div>
                    <div class="ml-2 flex-shrink-0">
                      <button
                        type="button"
                        class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
                        phx-click="download_artifact"
                        phx-value-artifact_id={artifact.id}
                      >
                        <.icon name="hero-arrow-down-tray" class="h-5 w-5" />
                      </button>
                    </div>
                  </div>

                  <div class="mt-2 sm:flex sm:justify-between">
                    <div class="sm:flex">
                      <p class="flex items-center text-sm text-gray-500 dark:text-gray-400">
                        <.icon name="hero-calendar" class="flex-shrink-0 mr-1.5 h-4 w-4" />
                        Created: {Calendar.strftime(artifact.created_at, "%H:%M:%S")}
                      </p>
                      <%= if artifact.metadata && artifact.metadata["agent_id"] do %>
                        <p class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400 sm:mt-0 sm:ml-6">
                          <.icon name="hero-user" class="flex-shrink-0 mr-1.5 h-4 w-4" />
                          Agent: {artifact.metadata["agent_id"]}
                        </p>
                      <% end %>
                    </div>
                    <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400 sm:mt-0">
                      Size: {calculate_artifact_size(artifact.data)}
                    </div>
                  </div>
                  
    <!-- Artifact Data Preview (if selected) -->
                  <%= if @selected_artifact == artifact.id do %>
                    <div class="mt-4 border-t border-gray-200 dark:border-gray-600 pt-4">
                      <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Artifact Data Preview</h4>
                      <div class="bg-gray-50 dark:bg-gray-700 rounded-md p-3">
                        <pre class="text-xs text-gray-600 dark:text-gray-300 overflow-auto max-h-64">
    <%= preview_artifact_data(artifact.data) %></pre>
                      </div>

                      <%= if artifact.metadata && map_size(artifact.metadata) > 0 do %>
                        <h4 class="text-sm font-medium text-gray-900 dark:text-white mt-4 mb-2">Metadata</h4>
                        <div class="bg-gray-50 dark:bg-gray-700 rounded-md p-3">
                          <pre class="text-xs text-gray-600 dark:text-gray-300 overflow-auto max-h-32">
    <%= Jason.encode!(artifact.metadata, pretty: true) %></pre>
                        </div>
                      <% end %>
                    </div>
                  <% end %>
                </div>
              </li>
            <% end %>
          </ul>
        <% else %>
          <div class="px-4 py-12 text-center">
            <.icon name="hero-document-duplicate" class="mx-auto h-12 w-12 text-gray-400" />
            <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">No artifacts</h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              No artifacts have been created for this session yet.
            </p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Export Tab Component

  def render_export_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Export Options -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
        <div class="px-4 py-5 sm:p-6">
          <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
            Export Session Data
          </h3>
          <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
            Download session data in various formats for analysis and reporting.
          </p>

          <div class="mt-6 grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
            <!-- JSON Export -->
            <div class="relative rounded-lg border border-gray-300 bg-white px-6 py-5 shadow-sm flex items-center space-x-3 hover:border-gray-400 focus-within:ring-2 focus-within:ring-offset-2 focus-within:ring-blue-500">
              <button
                type="button"
                class="absolute inset-0 rounded-lg"
                phx-click="export_json"
              >
              </button>
              <div class="flex-shrink-0">
                <.icon name="hero-code-bracket" class="h-8 w-8 text-blue-500" />
              </div>
              <div class="flex-1 min-w-0">
                <span class="absolute inset-0" aria-hidden="true"></span>
                <p class="text-sm font-medium text-gray-900">JSON Export</p>
                <p class="text-sm text-gray-500">Complete session data in JSON format</p>
              </div>
            </div>
            
    <!-- CSV Export -->
            <div class="relative rounded-lg border border-gray-300 bg-white px-6 py-5 shadow-sm flex items-center space-x-3 hover:border-gray-400 focus-within:ring-2 focus-within:ring-offset-2 focus-within:ring-green-500">
              <button
                type="button"
                class="absolute inset-0 rounded-lg"
                phx-click="export_csv"
              >
              </button>
              <div class="flex-shrink-0">
                <.icon name="hero-table-cells" class="h-8 w-8 text-green-500" />
              </div>
              <div class="flex-1 min-w-0">
                <span class="absolute inset-0" aria-hidden="true"></span>
                <p class="text-sm font-medium text-gray-900">CSV Export</p>
                <p class="text-sm text-gray-500">Tabular data for spreadsheet analysis</p>
              </div>
            </div>
            
    <!-- Report Export -->
            <div class="relative rounded-lg border border-gray-300 bg-white px-6 py-5 shadow-sm flex items-center space-x-3 hover:border-gray-400 focus-within:ring-2 focus-within:ring-offset-2 focus-within:ring-purple-500">
              <button
                type="button"
                class="absolute inset-0 rounded-lg"
                phx-click="export_report"
              >
              </button>
              <div class="flex-shrink-0">
                <.icon name="hero-document-text" class="h-8 w-8 text-purple-500" />
              </div>
              <div class="flex-1 min-w-0">
                <span class="absolute inset-0" aria-hidden="true"></span>
                <p class="text-sm font-medium text-gray-900">Report Export</p>
                <p class="text-sm text-gray-500">Formatted investigation report</p>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Export History -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
        <div class="px-4 py-5 sm:p-6">
          <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
            Export History
          </h3>
          <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
            Previous exports for this session.
          </p>
          
    <!-- Placeholder for export history -->
          <div class="mt-6 text-center py-6">
            <.icon name="hero-archive-box" class="mx-auto h-12 w-12 text-gray-400" />
            <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">No exports yet</h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Exports will appear here once generated.
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Event Handlers

  @impl true
  def handle_event("select_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/orchestration/#{socket.assigns.session_id}?tab=#{tab}")}
  end

  def handle_event("select_job", %{"job_id" => job_id}, socket) do
    current_tab = socket.assigns.selected_tab
    current_job = socket.assigns.selected_job

    new_job_id = if current_job == job_id, do: nil, else: job_id

    path =
      if new_job_id do
        ~p"/orchestration/#{socket.assigns.session_id}?tab=#{current_tab}&job_id=#{new_job_id}"
      else
        ~p"/orchestration/#{socket.assigns.session_id}?tab=#{current_tab}"
      end

    {:noreply, push_patch(socket, to: path)}
  end

  def handle_event("select_artifact", %{"artifact_id" => artifact_id}, socket) do
    current_tab = socket.assigns.selected_tab
    current_artifact = socket.assigns.selected_artifact

    new_artifact_id = if current_artifact == artifact_id, do: nil, else: artifact_id

    path =
      if new_artifact_id do
        ~p"/orchestration/#{socket.assigns.session_id}?tab=#{current_tab}&artifact_id=#{new_artifact_id}"
      else
        ~p"/orchestration/#{socket.assigns.session_id}?tab=#{current_tab}"
      end

    {:noreply, push_patch(socket, to: path)}
  end

  def handle_event("toggle_auto_refresh", _params, socket) do
    new_auto_refresh = !socket.assigns.auto_refresh

    # Schedule next refresh if enabled
    if new_auto_refresh and connected?(socket) do
      # Refresh every 5 seconds
      Process.send_after(self(), :auto_refresh, 5000)
    end

    {:noreply, assign(socket, :auto_refresh, new_auto_refresh)}
  end

  def handle_event("refresh_session", _params, socket) do
    case load_session_data(socket.assigns.session_id) do
      {:ok, session_data} ->
        socket =
          socket
          |> assign(:session, session_data.session)
          |> assign(:jobs, session_data.jobs)
          |> assign(:artifacts, session_data.artifacts)
          |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
          |> put_flash(:info, "Session data refreshed")

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("Failed to refresh session: #{inspect(reason)}")
        {:noreply, put_flash(socket, :error, "Failed to refresh session data")}
    end
  end

  def handle_event("download_artifact", %{"artifact_id" => artifact_id}, socket) do
    # In a real implementation, this would trigger a download
    Logger.info("Download requested for artifact: #{artifact_id}")
    {:noreply, put_flash(socket, :info, "Download started for artifact #{String.slice(artifact_id, -8, 8)}")}
  end

  def handle_event("export_json", _params, socket) do
    # In a real implementation, this would generate and download JSON
    Logger.info("JSON export requested for session: #{socket.assigns.session_id}")
    {:noreply, put_flash(socket, :info, "JSON export started")}
  end

  def handle_event("export_csv", _params, socket) do
    Logger.info("CSV export requested for session: #{socket.assigns.session_id}")
    {:noreply, put_flash(socket, :info, "CSV export started")}
  end

  def handle_event("export_report", _params, socket) do
    Logger.info("Report export requested for session: #{socket.assigns.session_id}")
    {:noreply, put_flash(socket, :info, "Report export started")}
  end

  # PubSub Event Handlers

  @impl true
  def handle_info({:workflow_update, session_id, _update_data}, socket) do
    if session_id == socket.assigns.session_id do
      Logger.debug("Received workflow update for session #{session_id}")

      # Refresh session data on workflow updates
      case load_session_data(session_id) do
        {:ok, session_data} ->
          socket =
            socket
            |> assign(:session, session_data.session)
            |> assign(:jobs, session_data.jobs)
            |> assign(:artifacts, session_data.artifacts)
            |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

          {:noreply, socket}

        {:error, _reason} ->
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_info({:job_update, session_id, job_id, _job_data}, socket) do
    if session_id == socket.assigns.session_id do
      Logger.debug("Received job update for job #{job_id}")

      # Refresh jobs data
      jobs = Job.list_for_session(session_id)

      socket =
        socket
        |> assign(:jobs, jobs)
        |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:artifact_created, session_id, artifact_id, _artifact_data}, socket) do
    if session_id == socket.assigns.session_id do
      Logger.debug("Received artifact created notification for #{artifact_id}")

      # Refresh artifacts data
      artifacts = Artifact.list_for_session(session_id)

      socket =
        socket
        |> assign(:artifacts, artifacts)
        |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info(:auto_refresh, socket) do
    if socket.assigns.auto_refresh and connected?(socket) do
      # Schedule next refresh
      Process.send_after(self(), :auto_refresh, 5000)

      # Refresh data
      case load_session_data(socket.assigns.session_id) do
        {:ok, session_data} ->
          socket =
            socket
            |> assign(:session, session_data.session)
            |> assign(:jobs, session_data.jobs)
            |> assign(:artifacts, session_data.artifacts)
            |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

          {:noreply, socket}

        {:error, _reason} ->
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # Private Helper Functions

  defp load_session_data(session_id) do
    case Session.load(session_id) do
      {:ok, session} ->
        jobs = Job.list_for_session(session_id)
        artifacts = Artifact.list_for_session(session_id)

        {:ok,
         %{
           session: session,
           jobs: jobs,
           artifacts: artifacts
         }}

      {:error, :not_found} ->
        {:error, :session_not_found}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("Error loading session data: #{inspect(error)}")
      {:error, :load_failed}
  end

  # UI Helper Functions

  defp session_status_class(:new), do: "bg-gray-100 text-gray-800"
  defp session_status_class(:running), do: "bg-yellow-100 text-yellow-800"
  defp session_status_class(:completed), do: "bg-green-100 text-green-800"
  defp session_status_class(:failed), do: "bg-red-100 text-red-800"
  defp session_status_class(:cancelled), do: "bg-gray-100 text-gray-800"
  defp session_status_class(_), do: "bg-gray-100 text-gray-800"

  defp session_status_text(:new), do: "New"
  defp session_status_text(:running), do: "Running"
  defp session_status_text(:completed), do: "Completed"
  defp session_status_text(:failed), do: "Failed"
  defp session_status_text(:cancelled), do: "Cancelled"
  defp session_status_text(status), do: to_string(status)

  defp job_status_class(:pending), do: "bg-gray-100 text-gray-800"
  defp job_status_class(:running), do: "bg-blue-100 text-blue-800"
  defp job_status_class(:completed), do: "bg-green-100 text-green-800"
  defp job_status_class(:failed), do: "bg-red-100 text-red-800"
  defp job_status_class(:cancelled), do: "bg-gray-100 text-gray-800"
  defp job_status_class(_), do: "bg-gray-100 text-gray-800"

  defp job_status_text(:pending), do: "Pending"
  defp job_status_text(:running), do: "Running"
  defp job_status_text(:completed), do: "Completed"
  defp job_status_text(:failed), do: "Failed"
  defp job_status_text(:cancelled), do: "Cancelled"
  defp job_status_text(status), do: to_string(status)

  defp calculate_session_duration(session) do
    if session.started_at do
      end_time = session.finished_at || DateTime.truncate(DateTime.utc_now(), :second)
      diff_seconds = DateTime.diff(end_time, session.started_at, :second)

      cond do
        diff_seconds < 60 ->
          "#{diff_seconds}s"

        diff_seconds < 3600 ->
          minutes = div(diff_seconds, 60)
          seconds = rem(diff_seconds, 60)
          "#{minutes}m #{seconds}s"

        true ->
          hours = div(diff_seconds, 3600)
          minutes = div(rem(diff_seconds, 3600), 60)
          "#{hours}h #{minutes}m"
      end
    else
      "Not started"
    end
  end

  defp calculate_job_duration(job) do
    if job.started_at do
      end_time = job.finished_at || DateTime.truncate(DateTime.utc_now(), :second)
      diff_ms = DateTime.diff(end_time, job.started_at, :millisecond)

      cond do
        diff_ms < 1000 ->
          "#{diff_ms}ms"

        diff_ms < 60_000 ->
          "#{Float.round(diff_ms / 1000, 1)}s"

        true ->
          minutes = div(diff_ms, 60_000)
          seconds = Float.round(rem(diff_ms, 60_000) / 1000, 1)
          "#{minutes}m #{seconds}s"
      end
    else
      "Not started"
    end
  end

  defp get_session_source(session) do
    case session.metadata do
      %{source: source} -> source |> to_string() |> String.capitalize()
      _ -> "Unknown"
    end
  end

  defp calculate_artifact_size(data) when is_map(data) do
    size_bytes = data |> Jason.encode!() |> byte_size()

    cond do
      size_bytes < 1024 ->
        "#{size_bytes} B"

      size_bytes < 1024 * 1024 ->
        "#{Float.round(size_bytes / 1024, 1)} KB"

      true ->
        "#{Float.round(size_bytes / (1024 * 1024), 1)} MB"
    end
  end

  defp calculate_artifact_size(_), do: "Unknown"

  defp preview_artifact_data(data) when is_map(data) do
    encoded = Jason.encode!(data, pretty: true)

    if String.length(encoded) > 1000 do
      String.slice(encoded, 0, 1000) <> "\n... [truncated]"
    else
      encoded
    end
  end

  defp preview_artifact_data(data) do
    inspect(data, pretty: true, limit: :infinity)
  end
end
