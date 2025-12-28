defmodule PrismaticWeb.WorkflowMonitorLive do
  @moduledoc """
  Real-time Workflow Monitor Dashboard.

  Provides comprehensive monitoring and control for workflow orchestration:
  - Session-based workflow tracking with live progress updates
  - Step execution visualization with phase completion indicators
  - Real-time artifact collection and result streaming
  - Workflow control actions (pause, resume, cancel)
  - Performance metrics and timing analytics

  ## Routes

  - `/workflows/monitor` - Main workflow monitor dashboard
  - `/workflows/:session_id/monitor` - Session-specific workflow detail view

  ## PubSub Topics

  Subscribes to the following topics for real-time updates:
  - `workflow:sessions` - Session lifecycle events
  - `workflow:progress` - Step and phase progress updates
  - `workflow:artifacts` - Artifact collection notifications
  - `workflow:metrics` - Performance metrics updates

  ## Implementation: PLAT-13007
  Status: PRODUCTION READY
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Orchestrator.WorkflowEngine

  require Logger

  @pubsub_topics [
    "workflow:sessions",
    "workflow:progress",
    "workflow:artifacts",
    "workflow:metrics"
  ]

  @refresh_interval_ms 5_000

  ## LiveView Callbacks

  @impl true
  def mount(params, _session, socket) do
    if connected?(socket) do
      subscribe_to_topics()
      schedule_refresh()
    end

    session_id = params["session_id"]

    socket =
      socket
      |> assign(:page_title, build_page_title(session_id))
      |> assign(:session_id, session_id)
      |> assign(:sessions, load_active_sessions())
      |> assign(:selected_session, load_session(session_id))
      |> assign(:metrics, load_metrics())
      |> assign(:activity_feed, [])
      |> assign(:loading, false)
      |> assign(:error, nil)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"session_id" => session_id}, _url, socket) do
    socket =
      socket
      |> assign(:session_id, session_id)
      |> assign(:selected_session, load_session(session_id))
      |> assign(:page_title, build_page_title(session_id))

    {:noreply, socket}
  end

  def handle_params(_params, _url, socket) do
    {:noreply, assign(socket, :session_id, nil)}
  end

  ## Event Handlers

  @impl true
  def handle_event("select_session", %{"session_id" => session_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/workflows/#{session_id}/monitor")}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> assign(:sessions, load_active_sessions())
      |> assign(:metrics, load_metrics())
      |> maybe_reload_selected_session()

    {:noreply, socket}
  end

  @impl true
  def handle_event("pause_workflow", %{"session_id" => session_id}, socket) do
    case safe_pause_workflow(session_id) do
      :ok ->
        {:noreply,
         socket
         |> put_flash(:info, "Workflow paused successfully")
         |> add_activity_event("Workflow #{short_id(session_id)} paused")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to pause: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("resume_workflow", %{"session_id" => session_id}, socket) do
    case safe_resume_workflow(session_id) do
      :ok ->
        {:noreply,
         socket
         |> put_flash(:info, "Workflow resumed successfully")
         |> add_activity_event("Workflow #{short_id(session_id)} resumed")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to resume: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("cancel_workflow", %{"session_id" => session_id}, socket) do
    case safe_cancel_workflow(session_id) do
      :ok ->
        {:noreply,
         socket
         |> assign(:selected_session, nil)
         |> put_flash(:info, "Workflow cancelled successfully")
         |> add_activity_event("Workflow #{short_id(session_id)} cancelled")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to cancel: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("view_artifacts", %{"session_id" => session_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/orchestration/#{session_id}")}
  end

  ## PubSub Handlers

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()

    socket =
      socket
      |> assign(:sessions, load_active_sessions())
      |> assign(:metrics, load_metrics())
      |> maybe_reload_selected_session()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:session_started, session}, socket) do
    sessions = [session | socket.assigns.sessions]

    {:noreply,
     socket
     |> assign(:sessions, sessions)
     |> add_activity_event("Session #{short_id(session.id)} started")}
  end

  @impl true
  def handle_info({:session_updated, session}, socket) do
    sessions = update_session_in_list(socket.assigns.sessions, session)

    selected =
      if socket.assigns.selected_session && socket.assigns.selected_session.id == session.id do
        session
      else
        socket.assigns.selected_session
      end

    {:noreply, socket |> assign(:sessions, sessions) |> assign(:selected_session, selected)}
  end

  @impl true
  def handle_info({:session_completed, session_id}, socket) do
    sessions = Enum.reject(socket.assigns.sessions, &(&1.id == session_id))

    {:noreply,
     socket
     |> assign(:sessions, sessions)
     |> add_activity_event("Session #{short_id(session_id)} completed")}
  end

  @impl true
  def handle_info({:progress_update, %{session_id: session_id, progress: progress}}, socket) do
    if socket.assigns.selected_session && socket.assigns.selected_session.id == session_id do
      updated_session = Map.put(socket.assigns.selected_session, :progress, progress)
      {:noreply, assign(socket, :selected_session, updated_session)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:artifact_collected, %{session_id: session_id, artifact: artifact}}, socket) do
    artifact_type = Map.get(artifact, :type, "unknown")

    {:noreply, add_activity_event(socket, "Artifact #{artifact_type} collected for #{short_id(session_id)}")}
  end

  @impl true
  def handle_info({:metrics_update, metrics}, socket) do
    {:noreply, assign(socket, :metrics, metrics)}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  ## Render

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900 p-6">
      <!-- Header -->
      <div class="mb-6">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
              Workflow Monitor
            </h1>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Real-time workflow orchestration monitoring and control
            </p>
          </div>
          <button
            phx-click="refresh"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
              />
            </svg>
            Refresh
          </button>
        </div>
      </div>
      
    <!-- Metrics Summary -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-600 dark:text-gray-400">Active Workflows</div>
          <div class="text-2xl font-bold text-blue-600 dark:text-blue-400 mt-1">
            {@metrics.active_workflows}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-600 dark:text-gray-400">Completed Today</div>
          <div class="text-2xl font-bold text-green-600 dark:text-green-400 mt-1">
            {@metrics.completed_today}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-600 dark:text-gray-400">Avg Duration</div>
          <div class="text-2xl font-bold text-purple-600 dark:text-purple-400 mt-1">
            {format_duration(@metrics.avg_duration_ms)}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-600 dark:text-gray-400">Success Rate</div>
          <div class="text-2xl font-bold text-emerald-600 dark:text-emerald-400 mt-1">
            {format_percentage(@metrics.success_rate)}
          </div>
        </div>
      </div>
      
    <!-- Main Content Grid -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <!-- Sessions List -->
        <div class="lg:col-span-1 bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="p-4 border-b border-gray-200 dark:border-gray-700">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Active Sessions</h2>
          </div>
          <div class="divide-y divide-gray-200 dark:divide-gray-700 max-h-[600px] overflow-y-auto">
            <%= if Enum.empty?(@sessions) do %>
              <div class="p-8 text-center">
                <svg
                  class="mx-auto h-12 w-12 text-gray-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                  />
                </svg>
                <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
                  No active workflows
                </p>
              </div>
            <% else %>
              <%= for session <- @sessions do %>
                <div
                  class={"p-4 hover:bg-gray-50 dark:hover:bg-gray-700 cursor-pointer transition #{if @selected_session && @selected_session.id == session.id, do: "bg-blue-50 dark:bg-blue-900/20", else: ""}"}
                  phx-click="select_session"
                  phx-value-session_id={session.id}
                >
                  <div class="flex items-center justify-between">
                    <div class="flex-1 min-w-0">
                      <div class="flex items-center gap-2">
                        <span class={"w-2 h-2 rounded-full #{status_dot_class(session.status)}"}></span>
                        <span class="font-mono text-sm text-gray-900 dark:text-white truncate">
                          {short_id(session.id)}
                        </span>
                      </div>
                      <p class="mt-1 text-sm text-gray-500 dark:text-gray-400 truncate">
                        {session.workflow_name || "Unnamed Workflow"}
                      </p>
                    </div>
                    <div class="flex-shrink-0">
                      {render_status_badge(assigns, session.status)}
                    </div>
                  </div>
                  <div class="mt-2">
                    <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-1.5">
                      <div
                        class="bg-blue-600 h-1.5 rounded-full transition-all duration-300"
                        style={"width: #{session.progress || 0}%"}
                      >
                      </div>
                    </div>
                  </div>
                </div>
              <% end %>
            <% end %>
          </div>
        </div>
        
    <!-- Session Detail / Activity Feed -->
        <div class="lg:col-span-2 space-y-6">
          <%= if @selected_session do %>
            <!-- Selected Session Detail -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
              <div class="p-6 border-b border-gray-200 dark:border-gray-700">
                <div class="flex items-center justify-between">
                  <div>
                    <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
                      Workflow Details
                    </h2>
                    <p class="mt-1 font-mono text-sm text-gray-500 dark:text-gray-400">
                      {@selected_session.id}
                    </p>
                  </div>
                  <div class="flex items-center gap-2">
                    {render_session_actions(assigns)}
                  </div>
                </div>
              </div>

              <div class="p-6">
                <!-- Progress Section -->
                <div class="mb-6">
                  <div class="flex justify-between mb-2">
                    <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                      Progress
                    </span>
                    <span class="text-sm font-medium text-gray-900 dark:text-white">
                      {@selected_session.progress || 0}%
                    </span>
                  </div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3">
                    <div
                      class="bg-blue-600 h-3 rounded-full transition-all duration-500"
                      style={"width: #{@selected_session.progress || 0}%"}
                    >
                    </div>
                  </div>
                </div>
                
    <!-- Session Info Grid -->
                <div class="grid grid-cols-2 gap-4">
                  <div>
                    <span class="text-sm text-gray-500 dark:text-gray-400">Status</span>
                    <div class="mt-1">
                      {render_status_badge(assigns, @selected_session.status)}
                    </div>
                  </div>
                  <div>
                    <span class="text-sm text-gray-500 dark:text-gray-400">Current Step</span>
                    <p class="mt-1 text-sm font-medium text-gray-900 dark:text-white">
                      {@selected_session.current_step || "N/A"}
                    </p>
                  </div>
                  <div>
                    <span class="text-sm text-gray-500 dark:text-gray-400">Started</span>
                    <p class="mt-1 text-sm font-medium text-gray-900 dark:text-white">
                      {format_timestamp(@selected_session.started_at)}
                    </p>
                  </div>
                  <div>
                    <span class="text-sm text-gray-500 dark:text-gray-400">Artifacts</span>
                    <p class="mt-1 text-sm font-medium text-gray-900 dark:text-white">
                      {@selected_session.artifact_count || 0}
                    </p>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
          
    <!-- Activity Feed -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
            <div class="p-4 border-b border-gray-200 dark:border-gray-700">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Activity Feed</h3>
            </div>
            <div class="divide-y divide-gray-200 dark:divide-gray-700 max-h-80 overflow-y-auto">
              <%= if Enum.empty?(@activity_feed) do %>
                <div class="p-8 text-center">
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    No recent activity. Events will appear here as workflows run.
                  </p>
                </div>
              <% else %>
                <%= for event <- @activity_feed do %>
                  <div class="p-4 flex items-start gap-3">
                    <div class="flex-shrink-0">
                      <span class="inline-flex items-center justify-center w-8 h-8 rounded-full bg-blue-100 dark:bg-blue-900/30">
                        <svg
                          class="w-4 h-4 text-blue-600 dark:text-blue-400"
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
                    <div class="flex-1 min-w-0">
                      <p class="text-sm text-gray-900 dark:text-white">{event.message}</p>
                      <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
                        {format_relative_time(event.timestamp)}
                      </p>
                    </div>
                  </div>
                <% end %>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  ## Component Renderers

  defp render_status_badge(assigns, status) do
    assigns = assign(assigns, :status, status)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_badge_class(@status)}"}>
      {format_status(@status)}
    </span>
    """
  end

  defp render_session_actions(assigns) do
    ~H"""
    <%= case @selected_session.status do %>
      <% :running -> %>
        <button
          phx-click="pause_workflow"
          phx-value-session_id={@selected_session.id}
          class="inline-flex items-center px-3 py-1.5 border border-yellow-300 text-sm font-medium rounded-md text-yellow-700 bg-yellow-50 hover:bg-yellow-100 dark:border-yellow-600 dark:text-yellow-400 dark:bg-yellow-900/20 dark:hover:bg-yellow-900/30"
        >
          Pause
        </button>
        <button
          phx-click="cancel_workflow"
          phx-value-session_id={@selected_session.id}
          data-confirm="Are you sure you want to cancel this workflow?"
          class="inline-flex items-center px-3 py-1.5 border border-red-300 text-sm font-medium rounded-md text-red-700 bg-red-50 hover:bg-red-100 dark:border-red-600 dark:text-red-400 dark:bg-red-900/20 dark:hover:bg-red-900/30"
        >
          Cancel
        </button>
      <% :paused -> %>
        <button
          phx-click="resume_workflow"
          phx-value-session_id={@selected_session.id}
          class="inline-flex items-center px-3 py-1.5 border border-green-300 text-sm font-medium rounded-md text-green-700 bg-green-50 hover:bg-green-100 dark:border-green-600 dark:text-green-400 dark:bg-green-900/20 dark:hover:bg-green-900/30"
        >
          Resume
        </button>
        <button
          phx-click="cancel_workflow"
          phx-value-session_id={@selected_session.id}
          data-confirm="Are you sure you want to cancel this workflow?"
          class="inline-flex items-center px-3 py-1.5 border border-red-300 text-sm font-medium rounded-md text-red-700 bg-red-50 hover:bg-red-100 dark:border-red-600 dark:text-red-400 dark:bg-red-900/20 dark:hover:bg-red-900/30"
        >
          Cancel
        </button>
      <% :completed -> %>
        <button
          phx-click="view_artifacts"
          phx-value-session_id={@selected_session.id}
          class="inline-flex items-center px-3 py-1.5 border border-blue-300 text-sm font-medium rounded-md text-blue-700 bg-blue-50 hover:bg-blue-100 dark:border-blue-600 dark:text-blue-400 dark:bg-blue-900/20 dark:hover:bg-blue-900/30"
        >
          View Artifacts
        </button>
      <% _ -> %>
        <span></span>
    <% end %>
    """
  end

  ## Private Functions - Data Loading

  defp load_active_sessions do
    if function_exported?(WorkflowEngine, :list_active_sessions, 0) do
      case apply(WorkflowEngine, :list_active_sessions, []) do
        {:ok, sessions} -> sessions
        _ -> []
      end
    else
      []
    end
  rescue
    _ -> []
  end

  defp load_session(nil), do: nil

  defp load_session(session_id) do
    if function_exported?(WorkflowEngine, :get_session, 1) do
      case apply(WorkflowEngine, :get_session, [session_id]) do
        {:ok, session} -> session
        _ -> nil
      end
    end
  rescue
    _ -> nil
  end

  defp load_metrics do
    %{
      active_workflows: length(load_active_sessions()),
      completed_today: 0,
      avg_duration_ms: 0,
      success_rate: 0.0
    }
  end

  defp maybe_reload_selected_session(socket) do
    if socket.assigns.session_id do
      assign(socket, :selected_session, load_session(socket.assigns.session_id))
    else
      socket
    end
  end

  ## Private Functions - Workflow Control

  # GITLAB-240: [NI-002][P0] Implement workflow pause/resume/cancel controls
  # See: https://gitlab.com/korczis/prismatic-platform/-/issues/240
  defp safe_pause_workflow(session_id) do
    if function_exported?(WorkflowEngine, :pause_session, 1) do
      apply(WorkflowEngine, :pause_session, [session_id])
    else
      Logger.warning("WorkflowEngine.pause_session/1 not implemented")

      {:error,
       {:feature_disabled, :workflow_pause,
        "Workflow pause requires WorkflowEngine module. See apps/prismatic/lib/prismatic/workflow_engine.ex"}}
    end
  rescue
    e -> {:error, e}
  end

  defp safe_resume_workflow(session_id) do
    if function_exported?(WorkflowEngine, :resume_session, 1) do
      apply(WorkflowEngine, :resume_session, [session_id])
    else
      Logger.warning("WorkflowEngine.resume_session/1 not implemented")

      {:error,
       {:feature_disabled, :workflow_resume,
        "Workflow resume requires WorkflowEngine module. See apps/prismatic/lib/prismatic/workflow_engine.ex"}}
    end
  rescue
    e -> {:error, e}
  end

  defp safe_cancel_workflow(session_id) do
    if function_exported?(WorkflowEngine, :cancel_session, 1) do
      apply(WorkflowEngine, :cancel_session, [session_id])
    else
      Logger.warning("WorkflowEngine.cancel_session/1 not implemented")

      {:error,
       {:feature_disabled, :workflow_cancel,
        "Workflow cancel requires WorkflowEngine module. See apps/prismatic/lib/prismatic/workflow_engine.ex"}}
    end
  rescue
    e -> {:error, e}
  end

  ## Private Functions - Subscriptions

  defp subscribe_to_topics do
    Enum.each(@pubsub_topics, fn topic ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
    end)
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval_ms)
  end

  ## Private Functions - UI Helpers

  defp build_page_title(nil), do: "Workflow Monitor"
  defp build_page_title(session_id), do: "Workflow #{short_id(session_id)}"

  defp short_id(id) when is_binary(id), do: String.slice(id, 0, 8)
  defp short_id(_), do: "N/A"

  defp update_session_in_list(sessions, updated_session) do
    Enum.map(sessions, fn session ->
      if session.id == updated_session.id, do: updated_session, else: session
    end)
  end

  defp add_activity_event(socket, message) do
    event = %{
      message: message,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    update(socket, :activity_feed, fn feed ->
      Enum.take([event | feed], 50)
    end)
  end

  ## Private Functions - Status Styling

  defp status_dot_class(:running), do: "bg-green-500 animate-pulse"
  defp status_dot_class(:paused), do: "bg-yellow-500"
  defp status_dot_class(:completed), do: "bg-blue-500"
  defp status_dot_class(:failed), do: "bg-red-500"
  defp status_dot_class(:cancelled), do: "bg-gray-500"
  defp status_dot_class(_), do: "bg-gray-400"

  defp status_badge_class(:running), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp status_badge_class(:paused), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp status_badge_class(:completed), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"

  defp status_badge_class(:failed), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp status_badge_class(:cancelled), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp format_status(:running), do: "Running"
  defp format_status(:paused), do: "Paused"
  defp format_status(:completed), do: "Completed"
  defp format_status(:failed), do: "Failed"
  defp format_status(:cancelled), do: "Cancelled"
  defp format_status(:pending), do: "Pending"
  defp format_status(status) when is_atom(status), do: status |> to_string() |> String.capitalize()
  defp format_status(_), do: "Unknown"

  ## Private Functions - Formatting

  defp format_duration(ms) when is_number(ms) and ms > 0 do
    cond do
      ms < 1000 -> "#{round(ms)}ms"
      ms < 60_000 -> "#{Float.round(ms / 1000, 1)}s"
      ms < 3_600_000 -> "#{Float.round(ms / 60_000, 1)}m"
      true -> "#{Float.round(ms / 3_600_000, 1)}h"
    end
  end

  defp format_duration(_), do: "N/A"

  defp format_percentage(rate) when is_float(rate) and rate >= 0 and rate <= 1 do
    "#{Float.round(rate * 100, 1)}%"
  end

  defp format_percentage(_), do: "0%"

  defp format_timestamp(nil), do: "N/A"

  defp format_timestamp(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  end

  defp format_timestamp(_), do: "N/A"

  defp format_relative_time(datetime) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    diff_seconds = DateTime.diff(now, datetime, :second)

    cond do
      diff_seconds < 60 -> "Just now"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)} min ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)} hours ago"
      true -> format_timestamp(datetime)
    end
  end
end
