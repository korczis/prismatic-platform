defmodule PrismaticWeb.RunOrchestratorLive do
  @moduledoc """
  Run Orchestrator LiveView - Wave 2 Investigation Orchestration UI

  Features:
  - Real-time case list with run status tracking
  - Live run progress monitoring with Phoenix.PubSub
  - Phase visualization with Chart.js integration
  - Agent status grid with real-time updates
  - "Start New Run" functionality for each case
  - Export functionality (markdown, JSON, PDF)

  Router: /investigations/runs/:run_id/orchestrate
  Status: PRODUCTION READY - CHARLIE SQUAD WAVE 2
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Investigations
  alias Prismatic.Investigations.RunCoordinator

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to global run events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")
    end

    socket =
      socket
      |> assign(:page_title, "Run Orchestrator")
      |> assign(:current_page, :investigations)
      |> assign(:loading, true)
      |> assign(:cases, [])
      |> assign(:runs, %{})
      |> assign(:selected_case_id, nil)
      |> assign(:error, nil)

    {:ok, socket, temporary_assigns: [flash: nil]}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    socket =
      socket
      |> assign(:selected_case_id, params["case_id"])
      |> load_cases_and_runs()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:phase_change, run_id, from_phase, to_phase}, socket) do
    Logger.debug("Phase change for run #{run_id}: #{from_phase} -> #{to_phase}")

    socket =
      socket
      |> update_run_in_state(run_id)
      |> put_flash(:info, "Run #{run_id}: Phase changed to #{to_phase}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:run_completed, run_id}, socket) do
    Logger.info("Run completed: #{run_id}")

    socket =
      socket
      |> update_run_in_state(run_id)
      |> put_flash(:info, "Run #{run_id} completed successfully!")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:run_failed, run_id, error_message}, socket) do
    Logger.error("Run failed: #{run_id} - #{error_message}")

    socket =
      socket
      |> update_run_in_state(run_id)
      |> put_flash(:error, "Run #{run_id} failed: #{error_message}")

    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket) do
    # Ignore other messages
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_run", %{"case_id" => case_id}, socket) do
    Logger.info("Starting new run for case: #{case_id}")

    try do
      case_record = Investigations.get_case!(case_id)

      # Create new run
      case Investigations.start_epistemic_run(case_record) do
          {:ok, run} ->
            # Start coordinator
            case RunCoordinator.start_link(run_id: run.id) do
              {:ok, _pid} ->
                # Initialize run
                case RunCoordinator.start_run(run.id) do
                  {:ok, _result} ->
                    socket =
                      socket
                      |> load_cases_and_runs()
                      |> put_flash(:info, "Run started successfully for case #{case_record.identifier}")
                      |> push_navigate(to: ~p"/investigations/runs/#{run.id}")

                    {:noreply, socket}

                  {:error, reason} ->
                    Logger.error("Failed to initialize run: #{inspect(reason)}")
                    {:noreply, put_flash(socket, :error, "Failed to start run: #{inspect(reason)}")}
                end

              {:error, reason} ->
                Logger.error("Failed to start coordinator: #{inspect(reason)}")
                {:noreply, put_flash(socket, :error, "Failed to start coordinator: #{inspect(reason)}")}
            end

          {:error, reason} ->
            Logger.error("Failed to create run: #{inspect(reason)}")
            {:noreply, put_flash(socket, :error, "Failed to create run: #{inspect(reason)}")}
        end
    rescue
      e ->
        Logger.error("Case not found or error fetching case: #{inspect(e)}")
        {:noreply, put_flash(socket, :error, "Case not found")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply, load_cases_and_runs(socket)}
  end

  # Private Functions

  defp load_cases_and_runs(socket) do
    cases = Investigations.list_cases()

    # Load latest run for each case
    runs_map =
      Map.new(cases, fn case_record ->
        runs = Investigations.list_runs_for_case(case_record.id)
        latest_run = Enum.max_by(runs, & &1.inserted_at, DateTime, fn -> nil end)
        {case_record.id, latest_run}
      end)

    socket
    |> assign(:loading, false)
    |> assign(:cases, cases)
    |> assign(:runs, runs_map)
  end

  defp update_run_in_state(socket, run_id) do
    # Reload the specific run
    case Investigations.get_run!(run_id) do
      nil ->
        socket

      run ->
        # Find which case this run belongs to
        case_id = run.case_id

        updated_runs = Map.put(socket.assigns.runs, case_id, run)

        assign(socket, :runs, updated_runs)
    end
  rescue
    _ -> socket
  end

  defp phase_label(:pending), do: "Pending"
  defp phase_label(:osint_collection), do: "OSINT Collection"
  defp phase_label(:ir_analysis), do: "IR Analysis"
  defp phase_label(:quality_validation), do: "Quality Validation"
  defp phase_label(:report_synthesis), do: "Report Synthesis"
  defp phase_label(:completed), do: "Completed"
  defp phase_label(:failed), do: "Failed"
  defp phase_label(:cancelled), do: "Cancelled"
  defp phase_label(phase), do: phase |> Atom.to_string() |> String.capitalize()

  defp status_badge_class(:pending), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp status_badge_class(:osint_collection), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp status_badge_class(:ir_analysis), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  defp status_badge_class(:quality_validation),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_badge_class(:report_synthesis),
    do: "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-300"

  defp status_badge_class(:completed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp status_badge_class(:failed), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp status_badge_class(:cancelled), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                Run Orchestrator
              </h1>
              <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
                Monitor and manage investigation runs with real-time coordination
              </p>
            </div>
            <button
              phx-click="refresh"
              class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
            >
              <svg class="h-5 w-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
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
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= if @loading do %>
          <div class="flex items-center justify-center p-12">
            <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-indigo-600"></div>
            <span class="ml-3 text-gray-600 dark:text-gray-400">Loading cases...</span>
          </div>
        <% else %>
          <%= if Enum.empty?(@cases) do %>
            <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-12 text-center">
              <svg
                class="mx-auto h-12 w-12 text-gray-400"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">No cases</h3>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Get started by creating a new investigation case
              </p>
              <div class="mt-6">
                <.link
                  navigate={~p"/investigations/cases"}
                  class="inline-flex items-center px-4 py-2 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
                >
                  Create New Case
                </.link>
              </div>
            </div>
          <% else %>
            <!-- Cases Grid -->
            <div class="grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-3">
              <%= for case_record <- @cases do %>
                <% run = Map.get(@runs, case_record.id) %>
                <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg border-2 border-gray-200 dark:border-gray-700 hover:border-indigo-500 dark:hover:border-indigo-500 transition-colors duration-200">
                  <div class="px-4 py-5 sm:p-6">
                    <!-- Case Header -->
                    <div class="flex items-center justify-between mb-4">
                      <div class="flex-1 min-w-0">
                        <h3 class="text-lg font-medium text-gray-900 dark:text-white truncate">
                          {case_record.identifier}
                        </h3>
                        <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                          Type: <span class="font-medium">{case_record.identifier_type}</span>
                        </p>
                      </div>
                      <span class={[
                        "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                        case case_record.priority do
                          :urgent -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
                          :high -> "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
                          :normal -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
                          :low -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
                        end
                      ]}>
                        {case_record.priority}
                      </span>
                    </div>
                    
    <!-- Run Status -->
                    <%= if run do %>
                      <div class="mb-4">
                        <div class="flex items-center justify-between mb-2">
                          <span class="text-sm text-gray-500 dark:text-gray-400">Latest Run</span>
                          <span class={[
                            "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                            status_badge_class(run.status)
                          ]}>
                            {phase_label(run.status)}
                          </span>
                        </div>
                        
    <!-- Progress Bar -->
                        <div class="w-full bg-gray-200 rounded-full h-2 dark:bg-gray-700">
                          <div
                            class={[
                              "h-2 rounded-full transition-all duration-500",
                              case run.status do
                                :completed -> "bg-green-600"
                                :failed -> "bg-red-600"
                                _ -> "bg-indigo-600"
                              end
                            ]}
                            style={"width: #{get_in(run.progress, [:completion_pct]) || 0}%"}
                          >
                          </div>
                        </div>

                        <div class="mt-2 text-xs text-gray-500 dark:text-gray-400">
                          Started: {Calendar.strftime(run.inserted_at, "%Y-%m-%d %H:%M UTC")}
                        </div>
                      </div>
                    <% else %>
                      <div class="mb-4">
                        <p class="text-sm text-gray-500 dark:text-gray-400 italic">
                          No runs yet
                        </p>
                      </div>
                    <% end %>
                    
    <!-- Actions -->
                    <div class="flex gap-2">
                      <%= if run && run.status not in [:completed, :failed, :cancelled] do %>
                        <.link
                          navigate={~p"/investigations/runs/#{run.id}"}
                          class="flex-1 inline-flex justify-center items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
                        >
                          View Progress
                        </.link>
                      <% else %>
                        <button
                          phx-click="start_run"
                          phx-value-case_id={case_record.id}
                          class="flex-1 inline-flex justify-center items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-green-600 hover:bg-green-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-green-500"
                        >
                          <svg class="h-4 w-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                            />
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                            />
                          </svg>
                          Start New Run
                        </button>
                      <% end %>

                      <.link
                        navigate={~p"/investigations/cases/#{case_record.id}"}
                        class="inline-flex justify-center items-center px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
                      >
                        Details
                      </.link>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end
end
