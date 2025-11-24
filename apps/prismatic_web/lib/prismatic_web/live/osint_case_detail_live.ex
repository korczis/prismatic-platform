defmodule PrismaticWeb.OsintCaseDetailLive do
  @moduledoc """
  Investigation Case Detail Page - View and manage a specific investigation case.

  Provides:
  - Case details display (identifier, type, status, priority)
  - List of all runs for this case
  - Start new investigation run
  - Real-time run status updates via PubSub
  - Navigate to run progress/results pages
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Investigations
  alias Prismatic.Investigations.RunCoordinator

  @impl true
  def mount(%{"id" => case_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to case and run updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cases")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")
    end

    case Investigations.get_case_with_runs(case_id) do
      {:ok, case_record} ->
        runs = Investigations.list_runs_for_case(case_id)

        socket =
          socket
          |> assign(:page_title, "Case: #{case_record.identifier}")
          |> assign(:case, case_record)
          |> assign(:runs, runs)
          |> assign(:starting_run, false)

        {:ok, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> put_flash(:error, "Case not found")
          |> redirect(to: ~p"/osint/cases")

        {:ok, socket}
    end
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("start_run", _params, socket) do
    case_record = socket.assigns.case

    socket = assign(socket, :starting_run, true)

    # Create new epistemic run
    case Investigations.start_epistemic_run(case_record) do
      {:ok, run} ->
        # Start RunCoordinator
        case RunCoordinator.start_link(run_id: run.id) do
          {:ok, _pid} ->
            # Trigger the run
            case RunCoordinator.start_run(run.id) do
              {:ok, _result} ->
                socket =
                  socket
                  |> assign(:starting_run, false)
                  |> put_flash(:info, "Investigation run started successfully")
                  |> push_navigate(to: ~p"/osint/runs/#{run.id}/progress")

                {:noreply, socket}

              {:error, reason} ->
                socket =
                  socket
                  |> assign(:starting_run, false)
                  |> put_flash(:error, "Failed to start run: #{inspect(reason)}")

                {:noreply, socket}
            end

          {:error, {:already_started, _pid}} ->
            # RunCoordinator already exists, just start it
            case RunCoordinator.start_run(run.id) do
              {:ok, _result} ->
                socket =
                  socket
                  |> assign(:starting_run, false)
                  |> push_navigate(to: ~p"/osint/runs/#{run.id}/progress")

                {:noreply, socket}

              {:error, reason} ->
                socket =
                  socket
                  |> assign(:starting_run, false)
                  |> put_flash(:error, "Failed to start run: #{inspect(reason)}")

                {:noreply, socket}
            end

          {:error, reason} ->
            socket =
              socket
              |> assign(:starting_run, false)
              |> put_flash(:error, "Failed to initialize run coordinator: #{inspect(reason)}")

            {:noreply, socket}
        end

      {:error, changeset} ->
        errors = Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)

        socket =
          socket
          |> assign(:starting_run, false)
          |> put_flash(:error, "Failed to create run: #{inspect(errors)}")

        {:noreply, socket}
    end
  end

  def handle_event("cancel_run", %{"id" => run_id}, socket) do
    run = Investigations.get_run!(run_id)

    case Investigations.cancel_run(run) do
      {:ok, _updated_run} ->
        runs = Investigations.list_runs_for_case(socket.assigns.case.id)

        socket =
          socket
          |> assign(:runs, runs)
          |> put_flash(:info, "Run cancelled successfully")

        {:noreply, socket}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to cancel run")}
    end
  end

  @impl true
  def handle_info({:case_updated, updated_case}, socket) do
    if updated_case.id == socket.assigns.case.id do
      {:noreply, assign(socket, :case, updated_case)}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:run_completed, _run_id}, socket) do
    runs = Investigations.list_runs_for_case(socket.assigns.case.id)
    {:noreply, assign(socket, :runs, runs)}
  end

  def handle_info({:phase_change, %{_run_id: _run_id}}, socket) do
    # Reload runs to show updated status
    runs = Investigations.list_runs_for_case(socket.assigns.case.id)
    {:noreply, assign(socket, :runs, runs)}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <!-- Case Header -->
      <div class="mb-6">
        <div class="flex items-center justify-between mb-4">
          <div>
            <.link
              navigate={~p"/osint/cases"}
              class="text-sm text-blue-600 hover:text-blue-700 dark:text-blue-500 mb-2 inline-block"
            >
              ← Back to Cases
            </.link>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
              {@case.identifier}
            </h1>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Case ID: {@case.id}
            </p>
          </div>
          <button
            phx-click="start_run"
            disabled={@starting_run}
            class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:outline-none focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center disabled:bg-gray-400 disabled:cursor-not-allowed dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
          >
            <%= if @starting_run do %>
              <span class="flex items-center">
                <svg class="animate-spin -ml-1 mr-2 h-4 w-4 text-white" fill="none" viewBox="0 0 24 24">
                  <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                  <path
                    class="opacity-75"
                    fill="currentColor"
                    d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                  >
                  </path>
                </svg>
                Starting...
              </span>
            <% else %>
              Start New Run
            <% end %>
          </button>
        </div>
        
    <!-- Case Details Grid -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <p class="text-sm text-gray-500 dark:text-gray-400">Type</p>
            <p class="mt-1 text-lg font-semibold text-gray-900 dark:text-white capitalize">
              {@case.identifier_type}
            </p>
          </div>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <p class="text-sm text-gray-500 dark:text-gray-400">Status</p>
            <p class="mt-1">
              {render_status_badge(@case.status)}
            </p>
          </div>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <p class="text-sm text-gray-500 dark:text-gray-400">Priority</p>
            <p class="mt-1">
              {render_priority_badge(@case.priority)}
            </p>
          </div>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <p class="text-sm text-gray-500 dark:text-gray-400">Total Runs</p>
            <p class="mt-1 text-lg font-semibold text-gray-900 dark:text-white">
              {length(@runs)}
            </p>
          </div>
        </div>
      </div>
      
    <!-- Runs Section -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Investigation Runs</h2>
        </div>

        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
              <tr>
                <th scope="col" class="px-6 py-3">Run ID</th>
                <th scope="col" class="px-6 py-3">Status</th>
                <th scope="col" class="px-6 py-3">Phase</th>
                <th scope="col" class="px-6 py-3">Progress</th>
                <th scope="col" class="px-6 py-3">Started At</th>
                <th scope="col" class="px-6 py-3 text-right">Actions</th>
              </tr>
            </thead>
            <tbody>
              <%= if Enum.empty?(@runs) do %>
                <tr>
                  <td colspan="6" class="px-6 py-8 text-center text-gray-500 dark:text-gray-400">
                    No investigation runs yet. Start your first run!
                  </td>
                </tr>
              <% else %>
                <%= for run <- @runs do %>
                  <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                    <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                      {String.slice(run.id, 0..7)}...
                    </td>
                    <td class="px-6 py-4">
                      {render_run_status_badge(run.status)}
                    </td>
                    <td class="px-6 py-4 capitalize text-gray-900 dark:text-white">
                      {run.current_phase || "pending"}
                    </td>
                    <td class="px-6 py-4">
                      <div class="flex items-center">
                        <div class="w-full bg-gray-200 rounded-full h-2 dark:bg-gray-700 mr-2">
                          <div class="bg-blue-600 h-2 rounded-full" style={"width: #{run.completion_pct || 0}%"}></div>
                        </div>
                        <span class="text-xs text-gray-900 dark:text-white">{run.completion_pct || 0}%</span>
                      </div>
                    </td>
                    <td class="px-6 py-4 text-gray-900 dark:text-white">
                      {if run.started_at, do: Calendar.strftime(run.started_at, "%Y-%m-%d %H:%M"), else: "-"}
                    </td>
                    <td class="px-6 py-4 text-right">
                      <%= if run.status in [:running, :pending, :initializing] do %>
                        <.link
                          navigate={~p"/osint/runs/#{run.id}/progress"}
                          class="font-medium text-blue-600 dark:text-blue-500 hover:underline mr-3"
                        >
                          View Progress
                        </.link>
                        <button
                          phx-click="cancel_run"
                          phx-value-id={run.id}
                          data-confirm="Are you sure you want to cancel this run?"
                          class="font-medium text-red-600 dark:text-red-500 hover:underline"
                        >
                          Cancel
                        </button>
                      <% else %>
                        <.link
                          navigate={~p"/osint/runs/#{run.id}/results"}
                          class="font-medium text-blue-600 dark:text-blue-500 hover:underline"
                        >
                          View Results
                        </.link>
                      <% end %>
                    </td>
                  </tr>
                <% end %>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions for rendering badges (reused from OsintCasesLive)

  defp render_status_badge(:initialized), do: badge("Initialized", "gray")
  defp render_status_badge(:running), do: badge("Running", "yellow")
  defp render_status_badge(:completed), do: badge("Completed", "green")
  defp render_status_badge(:failed), do: badge("Failed", "red")

  defp render_priority_badge(:low), do: badge("Low", "gray")
  defp render_priority_badge(:normal), do: badge("Normal", "blue")
  defp render_priority_badge(:high), do: badge("High", "orange")
  defp render_priority_badge(:critical), do: badge("Critical", "red")

  defp render_run_status_badge(:pending), do: badge("Pending", "gray")
  defp render_run_status_badge(:initializing), do: badge("Initializing", "blue")
  defp render_run_status_badge(:running), do: badge("Running", "yellow")
  defp render_run_status_badge(:completed), do: badge("Completed", "green")
  defp render_run_status_badge(:failed), do: badge("Failed", "red")
  defp render_run_status_badge(:cancelled), do: badge("Cancelled", "gray")

  defp badge(text, color) do
    assigns = %{text: text, color: color}

    color_classes = %{
      "gray" => "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300",
      "blue" => "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300",
      "yellow" => "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300",
      "green" => "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300",
      "orange" => "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300",
      "red" => "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
    }

    assigns = Map.put(assigns, :classes, Map.get(color_classes, color, color_classes["gray"]))

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@classes}"}>
      {@text}
    </span>
    """
  end
end
