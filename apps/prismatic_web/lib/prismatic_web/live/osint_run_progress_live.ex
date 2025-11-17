defmodule PrismaticWeb.OsintRunProgressLive do
  @moduledoc """
  Investigation Run Progress Page - Real-time monitoring of running investigations.

  Provides:
  - Live progress updates (0-100%)
  - Phase timeline visualization
  - Active agents monitoring
  - Real-time findings stream
  - Cancel run functionality
  - Auto-redirect to results on completion
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Investigations

  @impl true
  def mount(%{"id" => run_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to run-specific updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")
    end

    case Investigations.get_run!(run_id) do
      nil ->
        socket =
          socket
          |> put_flash(:error, "Run not found")
          |> redirect(to: ~p"/osint/cases")

        {:ok, socket}

      run ->
        case_record = Investigations.get_case!(run.case_id)

        socket =
          socket
          |> assign(:page_title, "Run Progress")
          |> assign(:run, run)
          |> assign(:case, case_record)
          |> assign(:phases, build_phases_timeline(run))
          |> assign(:findings, [])
          |> load_findings()

        {:ok, socket}
    end
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("cancel_run", _params, socket) do
    run = socket.assigns.run

    case Investigations.cancel_run(run) do
      {:ok, updated_run} ->
        socket =
          socket
          |> assign(:run, updated_run)
          |> put_flash(:info, "Run cancelled successfully")
          |> push_navigate(to: ~p"/osint/cases/#{run.case_id}")

        {:noreply, socket}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to cancel run")}
    end
  end

  @impl true
  def handle_info({:progress_update, progress_data}, socket) do
    if progress_data.run_id == socket.assigns.run.id do
      run = Investigations.get_run!(socket.assigns.run.id)

      socket =
        socket
        |> assign(:run, run)
        |> assign(:phases, build_phases_timeline(run))

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:phase_change, phase_data}, socket) do
    if phase_data.run_id == socket.assigns.run.id do
      run = Investigations.get_run!(socket.assigns.run.id)

      socket =
        socket
        |> assign(:run, run)
        |> assign(:phases, build_phases_timeline(run))

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:artifact_received, artifact_data}, socket) do
    if artifact_data.run_id == socket.assigns.run.id do
      socket = load_findings(socket)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:run_completed, run_id}, socket) do
    if run_id == socket.assigns.run.id do
      socket =
        socket
        |> put_flash(:info, "Investigation completed successfully!")
        |> push_navigate(to: ~p"/osint/runs/#{run_id}/results")

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:run_failed, %{run_id: run_id, error: error}}, socket) do
    if run_id == socket.assigns.run.id do
      run = Investigations.get_run!(run_id)

      socket =
        socket
        |> assign(:run, run)
        |> put_flash(:error, "Investigation failed: #{error}")

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # Private Functions

  defp load_findings(socket) do
    findings = Investigations.list_ir_results(socket.assigns.run.id)
    assign(socket, :findings, findings)
  end

  defp build_phases_timeline(run) do
    all_phases = [
      :init,
      :osint_collection,
      :ir_analysis,
      :quality_validation,
      :report_synthesis,
      :complete
    ]

    current_phase = run.current_phase || :init

    Enum.map(all_phases, fn phase ->
      %{
        name: phase,
        label: phase_label(phase),
        status: phase_status(phase, current_phase, all_phases),
        progress: run.completion_pct || 0
      }
    end)
  end

  defp phase_label(:init), do: "Initialize"
  defp phase_label(:osint_collection), do: "OSINT Collection"
  defp phase_label(:ir_analysis), do: "IR Analysis"
  defp phase_label(:quality_validation), do: "Quality Validation"
  defp phase_label(:report_synthesis), do: "Report Synthesis"
  defp phase_label(:complete), do: "Complete"

  defp phase_status(phase, current_phase, all_phases) do
    current_index = Enum.find_index(all_phases, &(&1 == current_phase)) || 0
    phase_index = Enum.find_index(all_phases, &(&1 == phase)) || 0

    cond do
      phase_index < current_index -> :completed
      phase_index == current_index -> :active
      true -> :pending
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <!-- Header -->
      <div class="mb-6">
        <div class="flex items-center justify-between">
          <div>
            <.link
              navigate={~p"/osint/cases/#{@case.id}"}
              class="text-sm text-blue-600 hover:text-blue-700 dark:text-blue-500 mb-2 inline-block"
            >
              ← Back to Case
            </.link>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Investigation Progress</h1>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Target: {@case.identifier} • Run ID: {String.slice(@run.id, 0..7)}...
            </p>
          </div>
          <%= if @run.status in [:running, :pending, :initializing] do %>
            <button
              phx-click="cancel_run"
              data-confirm="Are you sure you want to cancel this investigation?"
              class="text-white bg-red-700 hover:bg-red-800 focus:ring-4 focus:outline-none focus:ring-red-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center dark:bg-red-600 dark:hover:bg-red-700 dark:focus:ring-red-800"
            >
              Cancel Run
            </button>
          <% end %>
        </div>
      </div>
      
    <!-- Overall Progress -->
      <div class="mb-6 bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <div class="flex items-center justify-between mb-2">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Overall Progress</h2>
          <span class="text-2xl font-bold text-gray-900 dark:text-white">{@run.completion_pct || 0}%</span>
        </div>
        <div class="w-full bg-gray-200 rounded-full h-4 dark:bg-gray-700">
          <div
            class="bg-blue-600 h-4 rounded-full transition-all duration-500"
            style={"width: #{@run.completion_pct || 0}%"}
          >
          </div>
        </div>
        <div class="mt-4 grid grid-cols-3 gap-4 text-sm">
          <div>
            <p class="text-gray-500 dark:text-gray-400">Status</p>
            <p class="mt-1 font-medium text-gray-900 dark:text-white capitalize">{@run.status}</p>
          </div>
          <div>
            <p class="text-gray-500 dark:text-gray-400">Current Phase</p>
            <p class="mt-1 font-medium text-gray-900 dark:text-white capitalize">{@run.current_phase || "pending"}</p>
          </div>
          <div>
            <p class="text-gray-500 dark:text-gray-400">Artifacts Collected</p>
            <p class="mt-1 font-medium text-gray-900 dark:text-white">{length(@findings)}</p>
          </div>
        </div>
      </div>
      
    <!-- Phase Timeline -->
      <div class="mb-6 bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Investigation Phases</h2>
        <div class="relative">
          <!-- Timeline Line -->
          <div class="absolute left-0 top-6 w-full h-0.5 bg-gray-200 dark:bg-gray-700"></div>
          
    <!-- Phase Steps -->
          <div class="relative grid grid-cols-6 gap-2">
            <%= for phase <- @phases do %>
              <div class="flex flex-col items-center">
                <div class={"w-12 h-12 rounded-full flex items-center justify-center #{phase_circle_class(phase.status)}"}>
                  {phase_icon(phase.status)}
                </div>
                <p class="mt-2 text-xs text-center text-gray-700 dark:text-gray-300">{phase.label}</p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Findings Stream -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
            Findings ({length(@findings)})
          </h2>
        </div>
        <div class="divide-y divide-gray-200 dark:divide-gray-700 max-h-96 overflow-y-auto">
          <%= if Enum.empty?(@findings) do %>
            <div class="px-6 py-8 text-center text-gray-500 dark:text-gray-400">
              <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                />
              </svg>
              <p class="mt-2">Waiting for findings...</p>
            </div>
          <% else %>
            <%= for finding <- Enum.reverse(@findings) do %>
              <div class="px-6 py-4 hover:bg-gray-50 dark:hover:bg-gray-700">
                <div class="flex items-start justify-between">
                  <div class="flex-1">
                    <div class="flex items-center">
                      <span class="text-sm font-medium text-gray-900 dark:text-white">
                        {finding.agent_id}
                      </span>
                      <span class={"ml-2 inline-flex items-center px-2 py-0.5 rounded text-xs font-medium #{confidence_badge_class(finding.confidence)}"}>
                        {Float.round(finding.confidence * 100, 0)}% confidence
                      </span>
                      <span class="ml-2 text-xs text-gray-500 dark:text-gray-400 capitalize">
                        {finding.artifact_type}
                      </span>
                    </div>
                    <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                      {finding.source || "No source"}
                    </p>
                  </div>
                  <span class="text-xs text-gray-400">
                    {if finding.inserted_at, do: Calendar.strftime(finding.inserted_at, "%H:%M:%S"), else: "now"}
                  </span>
                </div>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp phase_circle_class(:completed), do: "bg-green-500 text-white"
  defp phase_circle_class(:active), do: "bg-blue-500 text-white animate-pulse"
  defp phase_circle_class(:pending), do: "bg-gray-200 dark:bg-gray-700 text-gray-400"

  defp phase_icon(:completed) do
    assigns = %{}

    ~H"""
    <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
      <path
        fill-rule="evenodd"
        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
        clip-rule="evenodd"
      />
    </svg>
    """
  end

  defp phase_icon(:active) do
    assigns = %{}

    ~H"""
    <svg class="w-6 h-6 animate-spin" fill="none" viewBox="0 0 24 24">
      <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
      <path
        class="opacity-75"
        fill="currentColor"
        d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
      >
      </path>
    </svg>
    """
  end

  defp phase_icon(:pending) do
    assigns = %{}

    ~H"""
    <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
      <circle cx="10" cy="10" r="3" />
    </svg>
    """
  end

  defp confidence_badge_class(confidence) when confidence >= 0.8,
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp confidence_badge_class(confidence) when confidence >= 0.5,
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp confidence_badge_class(_confidence), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
end
