defmodule PrismaticWeb.RunProgressLive do
  @moduledoc """
  LiveView for monitoring epistemic run progress with real-time updates.

  Features:
  - Real-time run status and phase tracking
  - Live progress indicators with completion percentage
  - Agent activity monitoring with individual agent status
  - IR result collection display with confidence scores
  - Phase transition visualization
  - Error handling and failure notifications
  - Report preview on completion
  - Flowbite UI components with Chart.js integration

  ## Navigation

  Route: /investigations/runs/:run_id
  Breadcrumbs: Investigations > Cases > [Case] > Run Progress

  ## Real-time Updates

  Subscribes to Phoenix.PubSub events:
  - `:epistemic_runs` topic for run-level updates
  - `{:phase_changed, %{run_id, old_phase, new_phase}}`
  - `{:agent_responded, %{run_id, agent_id, ir_result_id}}`
  - `{:run_completed, %{run_id, report_id}}`
  - `{:run_failed, %{run_id, reason}}`

  ## Example Usage

      # Navigate to run progress
      <.link navigate={~p"/investigations/runs/\#{run.id}"}>
        Monitor Progress
      </.link>
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Investigations

  require Logger

  @impl true
  def mount(%{"run_id" => run_id}, _session, socket) do
    case Investigations.get_run_with_results(run_id) do
      {:error, :not_found} ->
        {:ok,
         socket
         |> put_flash(:error, "Epistemic run not found")
         |> redirect(to: ~p"/investigations")}

      {:ok, run} ->
        # Subscribe to real-time updates
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")

        # Get associated case
        case_data = Investigations.get_case!(run.case_id)

        {:ok,
         socket
         |> assign(:run, run)
         |> assign(:case, case_data)
         |> assign(:ir_results, run.ir_results || [])
         |> assign(:report, nil)
         |> assign(:loading, false)
         |> assign(:page_title, "Run Progress: #{String.slice(run.id, 0, 8)}...")
         |> assign(:breadcrumbs, [
           %{label: "Investigations", path: "/investigations"},
           %{label: "Cases", path: "/investigations"},
           %{label: case_data.identifier, path: "/investigations/cases/#{case_data.id}"},
           %{label: "Run Progress", path: nil}
         ])
         |> maybe_load_report(run)}
    end
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    run_id = socket.assigns.run.id

    case Investigations.get_run_with_results(run_id) do
      {:error, :not_found} ->
        {:noreply,
         socket
         |> put_flash(:error, "Run no longer exists")
         |> redirect(to: ~p"/investigations")}

      {:ok, updated_run} ->
        {:noreply,
         socket
         |> assign(:run, updated_run)
         |> assign(:ir_results, updated_run.ir_results || [])
         |> maybe_load_report(updated_run)}
    end
  end

  @impl true
  def handle_event("cancel_run", _params, socket) do
    run = socket.assigns.run

    if run.status in [:pending, :initializing, :osint_collection, :ir_analysis] do
      case Investigations.update_run_progress(run, :cancelled, 100, %{
             cancelled_at: DateTime.truncate(DateTime.utc_now(), :second),
             cancelled_by: "user_request"
           }) do
        {:ok, updated_run} ->
          Logger.info("Cancelled epistemic run #{run.id}")

          {:noreply,
           socket
           |> assign(:run, updated_run)
           |> put_flash(:info, "Run cancelled successfully")}

        {:error, reason} ->
          {:noreply, put_flash(socket, :error, "Failed to cancel run: #{format_error(reason)}")}
      end
    else
      {:noreply, put_flash(socket, :error, "Cannot cancel run in #{run.status} status")}
    end
  end

  @impl true
  def handle_event("export_report", %{"format" => format}, socket) do
    run = socket.assigns.run
    report = socket.assigns.report

    if report do
      case format do
        "markdown" ->
          markdown = Investigations.EpistemicReport.to_markdown(report)
          filename = "epistemic_report_#{String.slice(run.id, 0, 8)}.md"

          {:noreply,
           push_event(socket, "download", %{content: markdown, filename: filename, mime_type: "text/markdown"})}

        "json" ->
          json = Jason.encode!(report, pretty: true)
          filename = "epistemic_report_#{String.slice(run.id, 0, 8)}.json"

          {:noreply,
           push_event(socket, "download", %{content: json, filename: filename, mime_type: "application/json"})}

        _ ->
          {:noreply, put_flash(socket, :error, "Unsupported export format")}
      end
    else
      {:noreply, put_flash(socket, :error, "No report available for export")}
    end
  end

  # Phoenix.PubSub event handlers for real-time updates
  @impl true
  def handle_info({:phase_changed, %{run_id: run_id, old_phase: old_phase, new_phase: new_phase}}, socket) do
    if run_id == socket.assigns.run.id do
      Logger.info("Phase transition: #{old_phase} → #{new_phase} for run #{run_id}")

      updated_run = %{socket.assigns.run | status: new_phase}

      {:noreply,
       socket
       |> assign(:run, updated_run)
       |> put_flash(:info, "Phase changed: #{format_status(new_phase)}")}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:agent_responded, %{run_id: run_id, agent_id: agent_id, ir_result_id: ir_result_id}}, socket) do
    if run_id == socket.assigns.run.id do
      Logger.debug("Agent #{agent_id} responded with IR result #{ir_result_id}")

      # Fetch updated IR results
      case Investigations.get_run_with_results(run_id) do
        {:ok, updated_run} ->
          {:noreply,
           socket
           |> assign(:run, updated_run)
           |> assign(:ir_results, updated_run.ir_results || [])}

        {:error, _reason} ->
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_info({:run_completed, %{run_id: run_id, report_id: _report_id}}, socket) do
    if run_id == socket.assigns.run.id do
      Logger.info("Run completed: #{run_id}")

      case Investigations.get_run_with_results(run_id) do
        {:ok, updated_run} ->
          {:noreply,
           socket
           |> assign(:run, updated_run)
           |> maybe_load_report(updated_run)
           |> put_flash(:info, "Epistemic run completed successfully!")}

        {:error, _reason} ->
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_info({:run_failed, %{run_id: run_id, reason: reason}}, socket) do
    if run_id == socket.assigns.run.id do
      Logger.error("Run failed: #{run_id}, reason: #{inspect(reason)}")

      updated_run = %{socket.assigns.run | status: :failed, error_message: format_error(reason)}

      {:noreply,
       socket
       |> assign(:run, updated_run)
       |> put_flash(:error, "Run failed: #{format_error(reason)}")}
    else
      {:noreply, socket}
    end
  end

  def handle_info(_message, socket) do
    {:noreply, socket}
  end

  ## Helper Functions

  @spec maybe_load_report(Socket.t(), map()) :: Socket.t()
  defp maybe_load_report(socket, run) do
    if run.status == :completed do
      case Investigations.get_report_for_run(run.id) do
        {:ok, report} ->
          assign(socket, :report, report)

        {:error, :not_found} ->
          Logger.warning("Report not found for completed run #{run.id}")
          socket

        {:error, reason} ->
          Logger.error("Failed to load report for run #{run.id}: #{inspect(reason)}")
          socket
      end
    else
      socket
    end
  end

  @spec format_error(term()) :: String.t()
  defp format_error(reason) when is_atom(reason), do: to_string(reason)
  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason), do: inspect(reason)

  @spec format_status(atom()) :: String.t()
  defp format_status(:pending), do: "Pending"
  defp format_status(:initializing), do: "Initializing"
  defp format_status(:osint_collection), do: "OSINT Collection"
  defp format_status(:ir_analysis), do: "IR Analysis"
  defp format_status(:quality_validation), do: "Quality Validation"
  defp format_status(:report_synthesis), do: "Report Synthesis"
  defp format_status(:completed), do: "Completed"
  defp format_status(:failed), do: "Failed"
  defp format_status(:cancelled), do: "Cancelled"
  defp format_status(status), do: status |> to_string() |> String.capitalize()

  @spec status_badge_class(atom()) :: String.t()
  defp status_badge_class(:pending), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp status_badge_class(:initializing), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp status_badge_class(:osint_collection),
    do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  defp status_badge_class(:ir_analysis), do: "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-300"
  defp status_badge_class(:quality_validation), do: "bg-cyan-100 text-cyan-800 dark:bg-cyan-900 dark:text-cyan-300"
  defp status_badge_class(:report_synthesis), do: "bg-teal-100 text-teal-800 dark:bg-teal-900 dark:text-teal-300"
  defp status_badge_class(:completed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp status_badge_class(:failed), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp status_badge_class(:cancelled), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  @spec calculate_progress_percentage(map() | nil) :: integer()
  defp calculate_progress_percentage(nil), do: 0

  defp calculate_progress_percentage(progress) do
    progress |> Map.get(:completion_pct, 0) |> round()
  end

  @spec format_timestamp(DateTime.t() | nil) :: String.t()
  defp format_timestamp(nil), do: "—"

  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end

  @spec format_duration(integer() | nil) :: String.t()
  defp format_duration(nil), do: "—"
  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms) when ms < 3_600_000, do: "#{Float.round(ms / 60_000, 1)}m"
  defp format_duration(ms), do: "#{Float.round(ms / 3_600_000, 1)}h"

  @spec format_confidence(float() | nil) :: String.t()
  defp format_confidence(nil), do: "—"

  defp format_confidence(score) when is_float(score) do
    "#{Float.round(score * 100, 1)}%"
  end

  defp format_confidence(_), do: "—"

  @spec confidence_color(float() | nil) :: String.t()
  defp confidence_color(nil), do: "text-gray-500"
  defp confidence_color(score) when score >= 0.8, do: "text-green-600 dark:text-green-400"
  defp confidence_color(score) when score >= 0.6, do: "text-yellow-600 dark:text-yellow-400"
  defp confidence_color(_), do: "text-red-600 dark:text-red-400"

  @spec result_type_badge_class(atom()) :: String.t()
  defp result_type_badge_class(:osint_data), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp result_type_badge_class(:analysis), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
  defp result_type_badge_class(:evidence), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp result_type_badge_class(:metadata), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp result_type_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  @spec format_agent_id(String.t()) :: String.t()
  defp format_agent_id(agent_id) do
    agent_id
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  @spec get_phase_steps() :: list(map())
  defp get_phase_steps do
    [
      %{phase: :pending, label: "Pending", icon: "⏳"},
      %{phase: :initializing, label: "Initializing", icon: "🔄"},
      %{phase: :osint_collection, label: "OSINT Collection", icon: "🔍"},
      %{phase: :ir_analysis, label: "IR Analysis", icon: "🧠"},
      %{phase: :quality_validation, label: "Quality Check", icon: "✓"},
      %{phase: :report_synthesis, label: "Report Synthesis", icon: "📊"},
      %{phase: :completed, label: "Completed", icon: "✅"}
    ]
  end

  @spec is_phase_active?(atom(), atom()) :: boolean()
  defp is_phase_active?(current_phase, step_phase) do
    phase_order = [
      :pending,
      :initializing,
      :osint_collection,
      :ir_analysis,
      :quality_validation,
      :report_synthesis,
      :completed
    ]

    current_index = Enum.find_index(phase_order, &(&1 == current_phase)) || 0
    step_index = Enum.find_index(phase_order, &(&1 == step_phase)) || 0

    current_index >= step_index
  end
end
