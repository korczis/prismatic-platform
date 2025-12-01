defmodule PrismaticWeb.InvestigationProgressLive do
  @moduledoc """
  Real-time LiveView dashboard for Investigation Progress monitoring.

  Features:
  - 8-phase progress stepper visualization
  - Real-time PubSub event handling
  - Agent activity indicators with animations
  - Artifact collection counter
  - Error display and graceful handling
  - Mobile-responsive Flowbite/TailwindCSS design

  ## PubSub Events Handled
  - `:phase_changed` - Phase transition notifications
  - `:progress_updated` - Progress percentage updates
  - `:artifact_received` - New artifact notifications
  - `:run_completed` - Run completion signals
  - `:run_failed` - Run failure signals

  Router: `/investigations/:run_id/progress`
  Status: PRODUCTION READY - DELTA SQUAD Implementation
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Investigations
  alias Prismatic.Investigations.EpistemicRun

  require Logger

  # All 8 phases of the investigation pipeline
  @phases [
    :init,
    :agent_selection,
    :osint_collection,
    :ir_analysis,
    :quality_validation,
    :report_synthesis,
    :completion,
    :cleanup
  ]

  @phase_labels %{
    init: "Initialize",
    agent_selection: "Agent Selection",
    osint_collection: "OSINT Collection",
    ir_analysis: "IR Analysis",
    quality_validation: "Quality Validation",
    report_synthesis: "Report Synthesis",
    completion: "Completion",
    cleanup: "Cleanup"
  }

  # Phase icons for potential future use in enhanced UI
  # @phase_icons %{
  #   init: "rocket",
  #   agent_selection: "users",
  #   osint_collection: "search",
  #   ir_analysis: "chart-bar",
  #   quality_validation: "shield-check",
  #   report_synthesis: "document-text",
  #   completion: "check-circle",
  #   cleanup: "trash"
  # }

  # =============================================================================
  # LIFECYCLE CALLBACKS
  # =============================================================================

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(%{"run_id" => run_id}, _session, socket) do
    if connected?(socket) do
      subscribe_to_run(run_id)
    end

    socket =
      socket
      |> assign(:run_id, run_id)
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:phases, @phases)
      |> assign(:phase_labels, @phase_labels)
      |> assign(:activity_feed, [])
      |> load_run_state(run_id)

    {:ok, socket}
  end

  # =============================================================================
  # EVENT HANDLERS
  # =============================================================================

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_event("cancel_run", _params, socket) do
    run = socket.assigns.run

    case Investigations.cancel_run(run) do
      {:ok, updated_run} ->
        {:noreply,
         socket
         |> assign(:run, updated_run)
         |> put_flash(:info, "Investigation run cancelled successfully")
         |> add_activity_event("Run cancelled by user")}

      {:error, reason} ->
        Logger.error("Failed to cancel run #{run.id}: #{inspect(reason)}")
        {:noreply, put_flash(socket, :error, "Failed to cancel run")}
    end
  end

  def handle_event("retry_run", _params, socket) do
    run = socket.assigns.run

    case Investigations.start_epistemic_run(run.case) do
      {:ok, new_run} ->
        {:noreply,
         socket
         |> put_flash(:info, "New investigation run started")
         |> push_navigate(to: ~p"/investigations/#{new_run.id}/progress")}

      {:error, reason} ->
        Logger.error("Failed to retry run: #{inspect(reason)}")
        {:noreply, put_flash(socket, :error, "Failed to start new run")}
    end
  end

  def handle_event("view_report", _params, socket) do
    run_id = socket.assigns.run_id

    case Investigations.get_report_for_run(run_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Report not generated yet")}

      report ->
        {:noreply, push_navigate(socket, to: ~p"/investigations/reports/#{report.id}")}
    end
  end

  def handle_event("refresh", _params, socket) do
    {:noreply, load_run_state(socket, socket.assigns.run_id)}
  end

  # =============================================================================
  # PUBSUB HANDLERS
  # =============================================================================

  @impl true
  @spec handle_info(term(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_info({:phase_changed, phase}, socket) do
    {:noreply,
     socket
     |> update(:run, fn run ->
       progress = Map.put(run.progress || %{}, :current_phase, phase)
       %{run | progress: progress}
     end)
     |> add_activity_event("Phase changed to #{format_phase(phase)}")}
  end

  def handle_info({:progress_updated, progress_data}, socket) do
    {:noreply,
     socket
     |> update(:run, fn run ->
       updated_progress = Map.merge(run.progress || %{}, progress_data)
       %{run | progress: updated_progress}
     end)
     |> add_activity_event("Progress updated to #{Map.get(progress_data, :completion_pct) || 0}%")}
  end

  def handle_info({:artifact_received, artifact}, socket) do
    artifact_type = Map.get(artifact, :type, "unknown")

    {:noreply,
     socket
     |> update(:run, fn run ->
       current_count = get_in(run.progress, [:artifacts_collected]) || 0

       progress =
         Map.put(run.progress || %{}, :artifacts_collected, current_count + 1)

       %{run | progress: progress}
     end)
     |> add_activity_event("Artifact received: #{artifact_type}")}
  end

  def handle_info({:run_completed, _result}, socket) do
    {:noreply,
     socket
     |> load_run_state(socket.assigns.run_id)
     |> put_flash(:info, "Investigation completed successfully!")
     |> add_activity_event("Investigation completed")}
  end

  def handle_info({:run_failed, error}, socket) do
    error_msg = if is_binary(error), do: error, else: inspect(error)

    {:noreply,
     socket
     |> load_run_state(socket.assigns.run_id)
     |> put_flash(:error, "Investigation failed: #{error_msg}")
     |> add_activity_event("Investigation failed: #{error_msg}")}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # =============================================================================
  # RENDER
  # =============================================================================

  @impl true
  @spec render(Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div class="max-w-6xl mx-auto p-6 bg-white dark:bg-gray-900 min-h-screen">
      <!-- Header with case info -->
      <div class="mb-8">
        <%= if @loading do %>
          <div class="animate-pulse">
            <div class="h-8 bg-gray-200 dark:bg-gray-700 rounded w-1/3 mb-2"></div>
            <div class="h-4 bg-gray-200 dark:bg-gray-700 rounded w-1/4"></div>
          </div>
        <% else %>
          <div class="flex flex-col md:flex-row md:items-center md:justify-between">
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                Investigation: {if @run.case, do: @run.case.identifier, else: "Unknown"}
              </h1>
              <p class="text-gray-500 dark:text-gray-400 mt-1">
                <%= if @run.case do %>
                  <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200 mr-2">
                    {format_identifier_type(@run.case.identifier_type)}
                  </span>
                <% end %>
                <span class="text-sm">Run ID: {String.slice(@run_id, 0, 8)}...</span>
              </p>
            </div>
            <div class="mt-4 md:mt-0 flex items-center gap-3">
              {render_status_badge(assigns)}
              {render_action_buttons(assigns)}
            </div>
          </div>
        <% end %>
      </div>

      <%= if @error do %>
        <div class="mb-6 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-4">
          <div class="flex">
            <svg class="h-5 w-5 text-red-400" viewBox="0 0 20 20" fill="currentColor">
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.28 7.22a.75.75 0 00-1.06 1.06L8.94 10l-1.72 1.72a.75.75 0 101.06 1.06L10 11.06l1.72 1.72a.75.75 0 101.06-1.06L11.06 10l1.72-1.72a.75.75 0 00-1.06-1.06L10 8.94 8.28 7.22z"
                clip-rule="evenodd"
              />
            </svg>
            <div class="ml-3">
              <h3 class="text-sm font-medium text-red-800 dark:text-red-200">Error</h3>
              <p class="mt-1 text-sm text-red-700 dark:text-red-300">{@error}</p>
            </div>
          </div>
        </div>
      <% end %>

      <%= unless @loading do %>
        <!-- Phase Stepper -->
        <div class="mb-8">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Investigation Phases</h2>
          {render_phase_stepper(assigns)}
        </div>
        
    <!-- Progress Bar -->
        <div class="mb-6 bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex justify-between mb-2">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Overall Progress</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              {get_completion_pct(@run)}%
            </span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3">
            <div
              class="bg-blue-600 h-3 rounded-full transition-all duration-500 ease-out"
              style={"width: #{get_completion_pct(@run)}%"}
            >
            </div>
          </div>
          <div class="mt-2 flex justify-between text-xs text-gray-500 dark:text-gray-400">
            <span>Started: {format_datetime(@run.started_at || @run.inserted_at)}</span>
            <%= if @run.completed_at do %>
              <span>Completed: {format_datetime(@run.completed_at)}</span>
            <% else %>
              <span>In Progress</span>
            <% end %>
          </div>
        </div>
        
    <!-- Main Content Grid -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
          <!-- Active Agents -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4 flex items-center">
              <svg class="w-5 h-5 mr-2 text-green-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
                />
              </svg>
              Active Agents
            </h3>
            {render_active_agents(assigns)}
          </div>
          
    <!-- Artifacts Collected -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4 flex items-center">
              <svg class="w-5 h-5 mr-2 text-purple-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10"
                />
              </svg>
              Artifacts Collected
            </h3>
            {render_artifacts_counter(assigns)}
          </div>
        </div>
        
    <!-- Activity Feed -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white flex items-center">
              <svg class="w-5 h-5 mr-2 text-blue-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              Activity Feed
            </h3>
            <button
              phx-click="refresh"
              class="text-sm text-blue-600 hover:text-blue-800 dark:text-blue-400 dark:hover:text-blue-300"
            >
              Refresh
            </button>
          </div>
          {render_activity_feed(assigns)}
        </div>
        
    <!-- Error Display (if run failed) -->
        <%= if @run.status == :failed && @run.error_message do %>
          <div class="mt-6 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-6">
            <h3 class="text-lg font-semibold text-red-800 dark:text-red-200 mb-2">
              Investigation Failed
            </h3>
            <p class="text-red-700 dark:text-red-300">{@run.error_message}</p>
            <div class="mt-4">
              <button
                phx-click="retry_run"
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-red-600 hover:bg-red-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500"
              >
                <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                Retry Investigation
              </button>
            </div>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end

  # =============================================================================
  # COMPONENT RENDERERS
  # =============================================================================

  defp render_status_badge(assigns) do
    ~H"""
    <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{status_badge_class(@run.status)}"}>
      <%= if @run.status in [:initializing, :collecting, :analyzing, :validating, :synthesizing] do %>
        <span class="w-2 h-2 mr-2 bg-current rounded-full animate-pulse"></span>
      <% end %>
      {format_status(@run.status)}
    </span>
    """
  end

  defp render_action_buttons(assigns) do
    ~H"""
    <div class="flex gap-2">
      <%= if @run.status == :completed do %>
        <button
          phx-click="view_report"
          class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-green-600 hover:bg-green-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-green-500"
        >
          <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
            />
          </svg>
          View Report
        </button>
      <% end %>

      <%= if @run.status in [:pending, :initializing, :collecting, :analyzing, :validating, :synthesizing] do %>
        <button
          phx-click="cancel_run"
          data-confirm="Are you sure you want to cancel this investigation?"
          class="inline-flex items-center px-4 py-2 border border-red-300 dark:border-red-600 text-sm font-medium rounded-md text-red-700 dark:text-red-400 bg-white dark:bg-gray-800 hover:bg-red-50 dark:hover:bg-red-900/20 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500"
        >
          <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
          </svg>
          Cancel
        </button>
      <% end %>

      <%= if @run.status in [:failed, :cancelled] do %>
        <button
          phx-click="retry_run"
          class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
        >
          <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
            />
          </svg>
          Retry
        </button>
      <% end %>
    </div>
    """
  end

  defp render_phase_stepper(assigns) do
    ~H"""
    <div class="relative">
      <!-- Progress line -->
      <div class="absolute top-5 left-0 w-full h-0.5 bg-gray-200 dark:bg-gray-700" aria-hidden="true">
        <div
          class="h-full bg-blue-600 transition-all duration-500"
          style={"width: #{calculate_phase_progress(@run)}%"}
        >
        </div>
      </div>
      
    <!-- Steps -->
      <div class="relative flex justify-between">
        <%= for {phase, index} <- Enum.with_index(@phases) do %>
          <% phase_state = get_phase_state(@run, phase, index) %>
          <div class="flex flex-col items-center">
            <div class={"relative flex h-10 w-10 items-center justify-center rounded-full border-2 transition-all duration-300 #{phase_circle_class(phase_state)}"}>
              {render_phase_icon(phase_state, @phase_labels[phase])}
            </div>
            <span class={"mt-2 text-xs font-medium text-center max-w-[80px] #{phase_label_class(phase_state)}"}>
              {@phase_labels[phase]}
            </span>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_phase_icon(phase_state, _label) do
    case phase_state do
      :completed ->
        Phoenix.HTML.raw("""
        <svg class="h-5 w-5 text-white" viewBox="0 0 20 20" fill="currentColor">
          <path fill-rule="evenodd" d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z" clip-rule="evenodd" />
        </svg>
        """)

      :current ->
        Phoenix.HTML.raw("""
        <span class="h-3 w-3 rounded-full bg-blue-600 animate-pulse"></span>
        """)

      :pending ->
        Phoenix.HTML.raw("""
        <span class="h-2.5 w-2.5 rounded-full bg-gray-300 dark:bg-gray-600"></span>
        """)
    end
  end

  defp render_active_agents(assigns) do
    ~H"""
    <div class="space-y-3">
      <%= if active_agents = get_active_agents(@run) do %>
        <%= if length(active_agents) > 0 do %>
          <%= for agent <- active_agents do %>
            <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
              <div class="flex items-center">
                <span class="w-2 h-2 bg-green-500 rounded-full mr-3 animate-pulse"></span>
                <span class="text-sm font-medium text-gray-900 dark:text-white">{agent}</span>
              </div>
              <span class="text-xs text-green-600 dark:text-green-400">Active</span>
            </div>
          <% end %>
        <% else %>
          <p class="text-sm text-gray-500 dark:text-gray-400 text-center py-4">
            No active agents
          </p>
        <% end %>
      <% else %>
        <p class="text-sm text-gray-500 dark:text-gray-400 text-center py-4">
          Waiting for agents to start...
        </p>
      <% end %>
      
    <!-- Completed agents -->
      <%= if completed_agents = get_completed_agents(@run) do %>
        <%= if length(completed_agents) > 0 do %>
          <div class="border-t border-gray-200 dark:border-gray-600 pt-3 mt-3">
            <h4 class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase mb-2">Completed</h4>
            <%= for agent <- completed_agents do %>
              <div class="flex items-center justify-between p-2 bg-green-50 dark:bg-green-900/20 rounded-lg mb-2">
                <div class="flex items-center">
                  <svg class="w-4 h-4 text-green-500 mr-2" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  <span class="text-sm text-gray-700 dark:text-gray-300">{agent}</span>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end

  defp render_artifacts_counter(assigns) do
    ~H"""
    <div class="text-center">
      <div class="inline-flex items-center justify-center w-24 h-24 rounded-full bg-purple-100 dark:bg-purple-900/30 mb-4">
        <span class="text-4xl font-bold text-purple-600 dark:text-purple-400">
          {get_artifacts_count(@run)}
        </span>
      </div>
      <p class="text-sm text-gray-600 dark:text-gray-400">Total Artifacts</p>
      
    <!-- Artifact type breakdown -->
      <div class="mt-4 grid grid-cols-2 gap-2 text-xs">
        <div class="p-2 bg-gray-50 dark:bg-gray-700 rounded">
          <span class="block text-lg font-semibold text-gray-900 dark:text-white">
            {get_artifact_type_count(@run, :osint_data)}
          </span>
          <span class="text-gray-500 dark:text-gray-400">OSINT Data</span>
        </div>
        <div class="p-2 bg-gray-50 dark:bg-gray-700 rounded">
          <span class="block text-lg font-semibold text-gray-900 dark:text-white">
            {get_artifact_type_count(@run, :analysis)}
          </span>
          <span class="text-gray-500 dark:text-gray-400">Analysis</span>
        </div>
        <div class="p-2 bg-gray-50 dark:bg-gray-700 rounded">
          <span class="block text-lg font-semibold text-gray-900 dark:text-white">
            {get_artifact_type_count(@run, :evidence)}
          </span>
          <span class="text-gray-500 dark:text-gray-400">Evidence</span>
        </div>
        <div class="p-2 bg-gray-50 dark:bg-gray-700 rounded">
          <span class="block text-lg font-semibold text-gray-900 dark:text-white">
            {get_artifact_type_count(@run, :metadata)}
          </span>
          <span class="text-gray-500 dark:text-gray-400">Metadata</span>
        </div>
      </div>
    </div>
    """
  end

  defp render_activity_feed(assigns) do
    ~H"""
    <div class="border border-gray-200 dark:border-gray-700 rounded-lg max-h-64 overflow-y-auto">
      <%= if length(@activity_feed) > 0 do %>
        <div class="divide-y divide-gray-200 dark:divide-gray-700">
          <%= for event <- @activity_feed do %>
            <div class="p-3 hover:bg-gray-50 dark:hover:bg-gray-700/50 transition-colors">
              <div class="flex items-start">
                <div class="flex-shrink-0">
                  <span class="inline-flex items-center justify-center h-8 w-8 rounded-full bg-blue-100 dark:bg-blue-900/30">
                    <svg
                      class="h-4 w-4 text-blue-600 dark:text-blue-400"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                      />
                    </svg>
                  </span>
                </div>
                <div class="ml-3 flex-1 min-w-0">
                  <p class="text-sm text-gray-900 dark:text-white">{event.message}</p>
                  <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                    {format_relative_time(event.timestamp)}
                  </p>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      <% else %>
        <div class="p-8 text-center">
          <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
            />
          </svg>
          <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
            No activity yet. Events will appear here as the investigation progresses.
          </p>
        </div>
      <% end %>
    </div>
    """
  end

  # =============================================================================
  # PRIVATE HELPERS
  # =============================================================================

  defp subscribe_to_run(run_id) do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs:#{run_id}")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run_id}")
    Logger.debug("Subscribed to PubSub topics for run: #{run_id}")
  end

  defp load_run_state(socket, run_id) do
    case Investigations.get_run_with_results(run_id) do
      {:ok, run} ->
        socket
        |> assign(:loading, false)
        |> assign(:run, run)
        |> assign(:error, nil)
        |> assign(:page_title, "Investigation Progress - #{String.slice(run_id, 0, 8)}")

      {:error, :not_found} ->
        socket
        |> assign(:loading, false)
        |> assign(:run, %EpistemicRun{id: run_id, status: :pending, progress: %{}})
        |> assign(:error, "Investigation run not found")
        |> assign(:page_title, "Investigation Not Found")
    end
  end

  defp add_activity_event(socket, message) do
    event = %{
      message: message,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    update(socket, :activity_feed, fn feed ->
      Enum.take([event | feed], 50)
    end)
  end

  # Status helpers
  defp status_badge_class(:pending), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp status_badge_class(:initializing), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp status_badge_class(:collecting), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  defp status_badge_class(:analyzing), do: "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-300"

  defp status_badge_class(:validating), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_badge_class(:synthesizing), do: "bg-pink-100 text-pink-800 dark:bg-pink-900 dark:text-pink-300"

  defp status_badge_class(:completed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_badge_class(:failed), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp status_badge_class(:cancelled), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp format_status(:pending), do: "Pending"
  defp format_status(:initializing), do: "Initializing"
  defp format_status(:collecting), do: "Collecting"
  defp format_status(:analyzing), do: "Analyzing"
  defp format_status(:validating), do: "Validating"
  defp format_status(:synthesizing), do: "Synthesizing"
  defp format_status(:completed), do: "Completed"
  defp format_status(:failed), do: "Failed"
  defp format_status(:cancelled), do: "Cancelled"
  defp format_status(status), do: status |> to_string() |> String.capitalize()

  defp format_identifier_type(:email), do: "Email"
  defp format_identifier_type(:ico), do: "ICO"
  defp format_identifier_type(:url), do: "URL"
  defp format_identifier_type(:person), do: "Person"
  defp format_identifier_type(:organization), do: "Organization"
  defp format_identifier_type(:phone), do: "Phone"
  defp format_identifier_type(:domain), do: "Domain"
  defp format_identifier_type(:ip), do: "IP Address"
  defp format_identifier_type(type), do: type |> to_string() |> String.capitalize()

  defp format_phase(phase) when is_atom(phase), do: Map.get(@phase_labels, phase, to_string(phase))
  defp format_phase(phase) when is_binary(phase), do: phase

  # Phase stepper helpers
  defp get_phase_state(run, _phase, phase_index) do
    current_phase = get_current_phase(run)
    current_index = Enum.find_index(@phases, &(&1 == current_phase)) || 0

    cond do
      run.status == :completed -> :completed
      run.status in [:failed, :cancelled] && phase_index <= current_index -> :completed
      phase_index < current_index -> :completed
      phase_index == current_index -> :current
      true -> :pending
    end
  end

  defp get_current_phase(run) do
    cond do
      run.status == :completed ->
        :cleanup

      run.status == :failed || run.status == :cancelled ->
        phase_from_progress(run.progress)

      true ->
        phase_from_progress(run.progress)
    end
  end

  defp phase_from_progress(nil), do: :init
  defp phase_from_progress(%{}), do: :init

  defp phase_from_progress(progress) do
    case Map.get(progress, :current_phase) || Map.get(progress, "current_phase") do
      nil -> :init
      phase when is_atom(phase) -> phase
      phase when is_binary(phase) -> String.to_existing_atom(phase)
    end
  rescue
    _ -> :init
  end

  defp calculate_phase_progress(run) do
    current_phase = get_current_phase(run)
    current_index = Enum.find_index(@phases, &(&1 == current_phase)) || 0
    total_phases = length(@phases)

    if run.status == :completed do
      100
    else
      round(current_index / total_phases * 100)
    end
  end

  defp phase_circle_class(:completed), do: "bg-blue-600 border-blue-600 text-white"

  defp phase_circle_class(:current), do: "bg-white dark:bg-gray-800 border-blue-600"

  defp phase_circle_class(:pending), do: "bg-white dark:bg-gray-800 border-gray-300 dark:border-gray-600"

  defp phase_label_class(:completed), do: "text-blue-600 dark:text-blue-400"
  defp phase_label_class(:current), do: "text-blue-600 dark:text-blue-400 font-semibold"
  defp phase_label_class(:pending), do: "text-gray-500 dark:text-gray-400"

  # Data extraction helpers
  defp get_completion_pct(run) do
    case run.progress do
      nil -> 0
      %{} = progress -> Map.get(progress, :completion_pct) || Map.get(progress, "completion_pct") || 0
    end
  end

  defp get_active_agents(run) do
    case run.progress do
      nil -> []
      %{} = progress -> Map.get(progress, :agents_active) || Map.get(progress, "agents_active") || []
    end
  end

  defp get_completed_agents(run) do
    case run.progress do
      nil ->
        []

      %{} = progress ->
        Map.get(progress, :agents_completed) || Map.get(progress, "agents_completed") || []
    end
  end

  defp get_artifacts_count(run) do
    case run.progress do
      nil ->
        0

      %{} = progress ->
        Map.get(progress, :artifacts_collected) || Map.get(progress, "artifacts_collected") || 0
    end
  end

  defp get_artifact_type_count(run, type) do
    # If we have ir_results preloaded, count by type
    case run do
      %{ir_results: results} when is_list(results) ->
        Enum.count(results, fn r -> r.artifact_type == type end)

      _ ->
        0
    end
  end

  # DateTime formatting
  defp format_datetime(nil), do: "N/A"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end

  defp format_relative_time(datetime) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    diff_seconds = DateTime.diff(now, datetime, :second)

    cond do
      diff_seconds < 60 -> "Just now"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)} min ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)} hours ago"
      true -> format_datetime(datetime)
    end
  end
end
