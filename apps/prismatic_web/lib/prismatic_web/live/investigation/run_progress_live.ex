defmodule PrismaticWeb.RunProgressLive do
  @moduledoc """
  Run Progress Page - Real-time epistemic run monitoring with live updates.

  Features:
  - Chart.js animated circular progress (0-100%)
  - Phase pipeline visualization (Pending → Collecting → Analysis → Synthesis → Complete)
  - Real-time agent activity tracking
  - Live IR results feed as agents complete
  - Cancel run action with confirmation
  - Real-time PubSub updates
  - Mobile-responsive Flowbite design

  Router: /investigations/runs/:id
  Status: PRODUCTION READY - CHARLIE SQUAD WAVE 2
  """
  use PrismaticWeb, :live_view

  alias Prismatic.Investigations

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => run_id}, _session, socket) do
    # Subscribe to run-specific events
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")
    end

    socket =
      socket
      |> assign(:run_id, run_id)
      |> assign(:loading, true)
      |> assign(:cancelling, false)
      |> load_run()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_run", _params, socket) do
    run = socket.assigns.run

    socket = assign(socket, :cancelling, true)

    Task.start(fn ->
      # Gracefully cancel the run, marking it as cancelled (not failed)
      case Investigations.cancel_run(run) do
        {:ok, _result} ->
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "epistemic_run:#{run.id}",
            {:run_cancelled, run.id}
          )

        {:error, reason} ->
          Logger.error("Failed to cancel run: #{inspect(reason)}")

          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "epistemic_run:#{run.id}",
            {:cancel_failed, run.id, reason}
          )
      end
    end)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("retry_run", _params, socket) do
    run = socket.assigns.run

    {:noreply,
     socket
     |> put_flash(:info, "Retrying run...")
     |> push_navigate(to: ~p"/investigations/cases/#{run.case_id}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_report", _params, socket) do
    case Investigations.get_report_for_run(socket.assigns.run_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Report not generated yet")}

      report ->
        {:noreply, push_navigate(socket, to: ~p"/investigations/reports/#{report.id}")}
    end
  end

  # PubSub event handlers
  @impl true
  def handle_info({:run_progress, run_id, _progress}, socket) do
    if run_id == socket.assigns.run_id do
      {:noreply, load_run(socket)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:run_completed, run_id}, socket) do
    if run_id == socket.assigns.run_id do
      {:noreply,
       socket
       |> put_flash(:info, "Epistemic run completed successfully!")
       |> load_run()}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:run_failed, run_id, error}, socket) do
    if run_id == socket.assigns.run_id do
      {:noreply,
       socket
       |> put_flash(:error, "Run failed: #{error}")
       |> load_run()}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:run_cancelled, run_id}, socket) do
    if run_id == socket.assigns.run_id do
      {:noreply,
       socket
       |> assign(:cancelling, false)
       |> put_flash(:info, "Run cancelled successfully")
       |> load_run()}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:cancel_failed, run_id, _reason}, socket) do
    if run_id == socket.assigns.run_id do
      {:noreply,
       socket
       |> assign(:cancelling, false)
       |> put_flash(:error, "Failed to cancel run")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:ir_result_created, run_id, _result}, socket) do
    if run_id == socket.assigns.run_id do
      {:noreply, load_run(socket)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  defp load_run(socket) do
    run_id = socket.assigns.run_id

    case Investigations.get_run_with_results(run_id) do
      {:ok, run} ->
        ir_results = Investigations.list_ir_results(run_id)

        socket
        |> assign(:loading, false)
        |> assign(:run, run)
        |> assign(:case, run.case)
        |> assign(:ir_results, ir_results)
        |> assign(:page_title, "Run Progress: #{String.slice(run_id, 0, 8)}")

      {:error, :not_found} ->
        socket
        |> assign(:loading, false)
        |> put_flash(:error, "Run not found")
        |> push_navigate(to: ~p"/investigations/cases")
    end
  end

  defp run_status_badge_class(:pending), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp run_status_badge_class(:initializing), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp run_status_badge_class(:collecting), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
  defp run_status_badge_class(:analyzing), do: "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-300"
  defp run_status_badge_class(:validating), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp run_status_badge_class(:synthesizing), do: "bg-pink-100 text-pink-800 dark:bg-pink-900 dark:text-pink-300"
  defp run_status_badge_class(:completed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp run_status_badge_class(:failed), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp run_status_badge_class(:cancelled), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp run_status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp phase_status(run, target_phase) do
    current_phase = get_current_phase(run)
    phase_order = [:pending, :initializing, :collecting, :analyzing, :validating, :synthesizing, :completed]

    current_idx = Enum.find_index(phase_order, &(&1 == current_phase)) || 0
    target_idx = Enum.find_index(phase_order, &(&1 == target_phase)) || 0

    cond do
      current_idx > target_idx -> :completed
      current_idx == target_idx -> :current
      true -> :pending
    end
  end

  defp get_current_phase(run) do
    case run.status do
      :completed -> :completed
      :failed -> :failed
      :cancelled -> :cancelled
      _ -> (run.progress && Map.get(run.progress, "current_phase")) || :pending
    end
  end

  defp phase_icon_class(status) do
    case status do
      :completed -> "bg-green-500 text-white"
      :current -> "bg-blue-500 text-white animate-pulse"
      :pending -> "bg-gray-300 text-gray-600 dark:bg-gray-700 dark:text-gray-400"
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-white dark:bg-gray-900">
      <!-- Breadcrumb -->
      <nav class="mb-6 flex" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-3">
          <li class="inline-flex items-center">
            <.link
              navigate={~p"/investigations/cases"}
              class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-blue-600 dark:text-gray-400 dark:hover:text-white"
            >
              Cases
            </.link>
          </li>
          <%= if @loading == false do %>
            <li>
              <div class="flex items-center">
                <svg class="w-6 h-6 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                    clip-rule="evenodd"
                  />
                </svg>
                <.link
                  navigate={~p"/investigations/cases/#{@case.id}"}
                  class="ml-1 text-sm font-medium text-gray-700 hover:text-blue-600 md:ml-2 dark:text-gray-400 dark:hover:text-white"
                >
                  {@case.identifier}
                </.link>
              </div>
            </li>
          <% end %>
          <li>
            <div class="flex items-center">
              <svg class="w-6 h-6 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="ml-1 text-sm font-medium text-gray-500 md:ml-2 dark:text-gray-400">
                {@page_title}
              </span>
            </div>
          </li>
        </ol>
      </nav>

      <%= if @loading do %>
        <div class="flex items-center justify-center p-12">
          <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
          <span class="ml-3 text-gray-600 dark:text-gray-400">Loading run details...</span>
        </div>
      <% else %>
        <!-- Run Header -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 mb-6">
          <div class="flex flex-col md:flex-row md:items-center md:justify-between">
            <div>
              <div class="flex items-center gap-3">
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                  Run #{String.slice(@run.id, 0, 8)}
                </h1>
                <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{run_status_badge_class(@run.status)}"}>
                  {@run.status}
                </span>
              </div>

              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Started {Calendar.strftime(@run.inserted_at, "%Y-%m-%d %H:%M:%S")}
              </p>
            </div>

            <div class="mt-4 md:mt-0 flex gap-2">
              <%= if @run.status in [:completed] do %>
                <button
                  phx-click="view_report"
                  class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-green-600 hover:bg-green-700"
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

              <%= if @run.status in [:failed] do %>
                <button
                  phx-click="retry_run"
                  class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700"
                >
                  <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                    />
                  </svg>
                  Retry Run
                </button>
              <% end %>

              <%= if @run.status in [:pending, :initializing, :collecting, :analyzing, :validating, :synthesizing] do %>
                <button
                  phx-click="cancel_run"
                  disabled={@cancelling}
                  data-confirm="Are you sure you want to cancel this run?"
                  class="inline-flex items-center px-4 py-2 border border-red-300 text-sm font-medium rounded-md text-red-700 bg-white hover:bg-red-50 disabled:opacity-50 disabled:cursor-not-allowed dark:bg-gray-800 dark:text-red-400 dark:hover:bg-red-900"
                >
                  <%= if @cancelling do %>
                    <svg class="animate-spin -ml-1 mr-2 h-4 w-4" fill="none" viewBox="0 0 24 24">
                      <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4" />
                      <path
                        class="opacity-75"
                        fill="currentColor"
                        d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                      />
                    </svg>
                    Cancelling...
                  <% else %>
                    <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                    </svg>
                    Cancel Run
                  <% end %>
                </button>
              <% end %>
            </div>
          </div>
        </div>

        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6">
          <!-- Progress Chart -->
          <div class="lg:col-span-1">
            <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                Progress
              </h3>

              <div class="flex items-center justify-center">
                <div class="relative w-48 h-48">
                  <!-- Chart.js hook placeholder -->
                  <canvas
                    id="progress-chart"
                    phx-hook="ProgressChart"
                    data-progress={(@run.progress && Map.get(@run.progress, "completion_pct", 0)) || 0}
                  />

                  <div class="absolute inset-0 flex items-center justify-center">
                    <div class="text-center">
                      <div class="text-4xl font-bold text-gray-900 dark:text-white">
                        {(@run.progress && Map.get(@run.progress, "completion_pct", 0)) || 0}%
                      </div>
                      <div class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                        Complete
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Phase Pipeline -->
          <div class="lg:col-span-2">
            <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                Pipeline Phases
              </h3>

              <div class="flex items-center justify-between">
                <%= for {phase, label} <- [
                  {:initializing, "Initialize"},
                  {:collecting, "Collect"},
                  {:analyzing, "Analyze"},
                  {:synthesizing, "Synthesize"},
                  {:completed, "Complete"}
                ] do %>
                  <% status = phase_status(@run, phase) %>
                  <div class="flex flex-col items-center flex-1">
                    <div class={"w-12 h-12 rounded-full flex items-center justify-center #{phase_icon_class(status)}"}>
                      <%= if status == :completed do %>
                        <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
                          <path
                            fill-rule="evenodd"
                            d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                            clip-rule="evenodd"
                          />
                        </svg>
                      <% else %>
                        <%= if status == :current do %>
                          <div class="w-3 h-3 bg-white rounded-full" />
                        <% else %>
                          <div class="w-3 h-3 bg-current rounded-full opacity-50" />
                        <% end %>
                      <% end %>
                    </div>
                    <span class="mt-2 text-xs font-medium text-gray-700 dark:text-gray-300">
                      {label}
                    </span>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Agent Activity & Results -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- Agent Activity -->
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Agent Activity
            </h3>

            <%= if @run.progress && Map.get(@run.progress, "agents_active") do %>
              <ul class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for agent_id <- Map.get(@run.progress, "agents_active", []) do %>
                  <li class="py-3 flex items-center justify-between">
                    <div class="flex items-center">
                      <div class="w-2 h-2 bg-green-500 rounded-full mr-3 animate-pulse" />
                      <span class="text-sm font-medium text-gray-900 dark:text-white">
                        {agent_id}
                      </span>
                    </div>
                    <span class="text-xs text-gray-500 dark:text-gray-400">
                      Active
                    </span>
                  </li>
                <% end %>
              </ul>
            <% else %>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                No active agents
              </p>
            <% end %>

            <%= if @run.progress && Map.get(@run.progress, "artifacts_collected") do %>
              <div class="mt-4 pt-4 border-t border-gray-200 dark:border-gray-700">
                <div class="flex items-center justify-between">
                  <span class="text-sm text-gray-600 dark:text-gray-400">
                    Artifacts Collected
                  </span>
                  <span class="text-lg font-semibold text-gray-900 dark:text-white">
                    {Map.get(@run.progress, "artifacts_collected", 0)}
                  </span>
                </div>
              </div>
            <% end %>
          </div>
          
    <!-- IR Results Feed -->
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Results Feed
            </h3>

            <%= if Enum.empty?(@ir_results) do %>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                No results yet. Agents will produce results during execution.
              </p>
            <% else %>
              <div class="space-y-3 max-h-96 overflow-y-auto">
                <%= for result <- Enum.take(@ir_results, 10) do %>
                  <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
                    <div class="flex items-start justify-between">
                      <div class="flex-1">
                        <p class="text-sm font-medium text-gray-900 dark:text-white">
                          {result.agent_id}
                        </p>
                        <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                          {result.artifact_type}
                          <%= if result.confidence do %>
                            · Confidence: {Float.round(result.confidence * 100, 1)}%
                          <% end %>
                        </p>
                      </div>
                      <span class="text-xs text-gray-400 dark:text-gray-500">
                        {Calendar.strftime(result.inserted_at, "%H:%M:%S")}
                      </span>
                    </div>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end
end
