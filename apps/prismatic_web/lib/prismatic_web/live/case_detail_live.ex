defmodule PrismaticWeb.CaseDetailLive do
  @moduledoc """
  LiveView for displaying investigation case details, run history, and management.

  Features:
  - Case information display (identifier, type, status, priority, tags)
  - Run history table with status indicators and progress
  - "Start Epistemic Run" functionality with RunCoordinator integration
  - Real-time updates via Phoenix.PubSub
  - Flowbite UI components for consistent design
  - Mobile-responsive layout

  ## Navigation

  Route: /investigations/cases/:case_id
  Breadcrumbs: Investigations > Cases > [Case Identifier]

  ## Real-time Updates

  Subscribes to Phoenix.PubSub events:
  - `:epistemic_runs` topic for run status updates
  - `{:run_completed, %{run_id, report_id}}` - Run completion
  - `{:run_failed, %{run_id, reason}}` - Run failure
  - `{:phase_changed, %{run_id, old_phase, new_phase}}` - Phase transitions

  ## Example Usage

      # Navigate to case detail
      <.link navigate={~p"/investigations/cases/\#{case.id}"}>
        View Details
      </.link>

      # Start new run
      <button phx-click="start_run" class="bg-blue-700 hover:bg-blue-800 ...">
        Start Epistemic Run
      </button>
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Investigations
  alias Prismatic.Investigations.OsintEnrichment

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"case_id" => case_id}, _session, socket) do
    case Investigations.get_case_with_runs(case_id) do
      {:error, :not_found} ->
        {:ok,
         socket
         |> put_flash(:error, "Investigation case not found")
         |> redirect(to: ~p"/investigations")}

      {:ok, case_with_runs} ->
        # Subscribe to real-time updates
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")

        # Load ARES data if case is Czech business investigation (IČO)
        ares_status =
          if case_with_runs.identifier_type == :ico do
            case OsintEnrichment.get_ares_status(case_id) do
              {:ok, status} -> status
              {:error, _} -> %{has_ares_data: false}
            end
          else
            %{has_ares_data: false}
          end

        {:ok,
         socket
         |> assign(:case, case_with_runs)
         |> assign(:runs, case_with_runs.epistemic_runs)
         |> assign(:ares_status, ares_status)
         |> assign(:loading, false)
         |> assign(:page_title, "Case: #{case_with_runs.identifier}")
         |> assign(:breadcrumbs, [
           %{label: "Investigations", path: "/investigations"},
           %{label: "Cases", path: "/investigations"},
           %{label: case_with_runs.identifier, path: nil}
         ])}
    end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_run", _params, socket) do
    case_obj = socket.assigns.case

    # Use Investigations context to properly create EpistemicRun
    case Investigations.start_epistemic_run(case_obj) do
      {:ok, run} ->
        Logger.info("Started epistemic run #{run.id} for case #{case_obj.id}")

        # Update runs list
        updated_runs = [run | socket.assigns.runs]

        {:noreply,
         socket
         |> assign(:runs, updated_runs)
         |> put_flash(:info, "Epistemic run started successfully. Run ID: #{String.slice(run.id, 0, 8)}...")}

      {:error, reason} ->
        Logger.error("Failed to start epistemic run for case #{case_obj.id}: #{inspect(reason)}")

        {:noreply, put_flash(socket, :error, "Failed to start epistemic run: #{format_error(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    case_id = socket.assigns.case.id

    case Investigations.get_case_with_runs(case_id) do
      {:error, :not_found} ->
        {:noreply,
         socket
         |> put_flash(:error, "Case no longer exists")
         |> redirect(to: ~p"/investigations")}

      {:ok, updated_case} ->
        # Refresh ARES data if applicable
        ares_status =
          if updated_case.identifier_type == :ico do
            case OsintEnrichment.get_ares_status(case_id) do
              {:ok, status} -> status
              {:error, _} -> %{has_ares_data: false}
            end
          else
            %{has_ares_data: false}
          end

        {:noreply,
         socket
         |> assign(:case, updated_case)
         |> assign(:runs, updated_case.epistemic_runs)
         |> assign(:ares_status, ares_status)}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("fetch_ares_data", _params, socket) do
    case_obj = socket.assigns.case

    if case_obj.identifier_type == :ico do
      case OsintEnrichment.enrich_with_ares(case_obj.id, case_obj.identifier) do
        {:ok, result} ->
          Logger.info("Fetched ARES data for case #{case_obj.id}: #{inspect(result.entity.name)}")

          # Reload ARES status
          {:ok, updated_status} = OsintEnrichment.get_ares_status(case_obj.id)

          {:noreply,
           socket
           |> assign(:ares_status, updated_status)
           |> put_flash(:info, "ARES data fetched successfully for #{result.entity.name}")}

        {:error, reason} ->
          Logger.error("Failed to fetch ARES data for case #{case_obj.id}: #{inspect(reason)}")

          {:noreply, put_flash(socket, :error, "Failed to fetch ARES data: #{format_error(reason)}")}
      end
    else
      {:noreply, put_flash(socket, :error, "ARES data is only available for Czech business IDs (IČO)")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_run", %{"run_id" => run_id}, socket) do
    case Investigations.get_run!(run_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Run not found")}

      run ->
        if run.status in [:pending, :initializing, :osint_collection, :ir_analysis] do
          case Investigations.update_run_progress(run, :cancelled, 100, %{
                 cancelled_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
                 cancelled_by: "user_request"
               }) do
            {:ok, updated_run} ->
              Logger.info("Cancelled epistemic run #{run_id}")

              # Update runs list
              updated_runs =
                Enum.map(socket.assigns.runs, fn r ->
                  if r.id == updated_run.id, do: updated_run, else: r
                end)

              {:noreply,
               socket
               |> assign(:runs, updated_runs)
               |> put_flash(:info, "Run cancelled successfully")}

            {:error, reason} ->
              {:noreply, put_flash(socket, :error, "Failed to cancel run: #{format_error(reason)}")}
          end
        else
          {:noreply, put_flash(socket, :error, "Cannot cancel run in #{run.status} status")}
        end
    end
  end

  # Phoenix.PubSub event handlers for real-time updates
  @impl true
  def handle_info({:phase_changed, %{run_id: run_id, old_phase: _old, new_phase: new_phase}}, socket) do
    # Update specific run in the list
    updated_runs =
      Enum.map(socket.assigns.runs, fn run ->
        if run.id == run_id do
          %{run | status: new_phase}
        else
          run
        end
      end)

    {:noreply, assign(socket, :runs, updated_runs)}
  end

  def handle_info({:run_completed, %{run_id: run_id, report_id: _report_id}}, socket) do
    # Update run status to completed
    updated_runs =
      Enum.map(socket.assigns.runs, fn run ->
        if run.id == run_id do
          %{
            run
            | status: :completed,
              completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          }
        else
          run
        end
      end)

    {:noreply,
     socket
     |> assign(:runs, updated_runs)
     |> put_flash(:info, "Epistemic run completed successfully")}
  end

  def handle_info({:run_failed, %{run_id: run_id, reason: reason}}, socket) do
    # Update run status to failed
    updated_runs =
      Enum.map(socket.assigns.runs, fn run ->
        if run.id == run_id do
          %{run | status: :failed, error_message: format_error(reason)}
        else
          run
        end
      end)

    {:noreply,
     socket
     |> assign(:runs, updated_runs)
     |> put_flash(:error, "Epistemic run failed: #{format_error(reason)}")}
  end

  def handle_info({:agent_responded, %{run_id: run_id, agent_id: agent_id, ir_result_id: _ir_result_id}}, socket) do
    Logger.debug("Agent #{agent_id} responded for run #{run_id}")

    # Optional: Update progress indicators
    {:noreply, socket}
  end

  def handle_info(_message, socket) do
    # Ignore unknown messages
    {:noreply, socket}
  end

  ## Helper Functions

  @spec format_error(term()) :: String.t()
  defp format_error(reason) when is_atom(reason), do: to_string(reason)
  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason), do: inspect(reason)

  @spec format_identifier_type(atom()) :: String.t()
  defp format_identifier_type(:email), do: "Email Address"
  defp format_identifier_type(:ico), do: "Czech Business ID"
  defp format_identifier_type(:phone), do: "Phone Number"
  defp format_identifier_type(:url), do: "URL"
  defp format_identifier_type(:domain), do: "Domain"
  defp format_identifier_type(:ip), do: "IP Address"
  defp format_identifier_type(:person), do: "Person Name"
  defp format_identifier_type(type), do: type |> to_string() |> String.upcase()

  @spec format_status(atom()) :: String.t()
  defp format_status(:pending), do: "Pending"
  defp format_status(:active), do: "Active"
  defp format_status(:completed), do: "Completed"
  defp format_status(:archived), do: "Archived"
  defp format_status(:failed), do: "Failed"
  defp format_status(:cancelled), do: "Cancelled"
  defp format_status(status), do: status |> to_string() |> String.capitalize()

  @spec format_priority(atom()) :: String.t()
  defp format_priority(:low), do: "Low"
  defp format_priority(:normal), do: "Normal"
  defp format_priority(:high), do: "High"
  defp format_priority(:urgent), do: "Urgent"
  defp format_priority(priority), do: priority |> to_string() |> String.capitalize()

  @spec status_badge_class(atom()) :: String.t()
  defp status_badge_class(:pending), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp status_badge_class(:active), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp status_badge_class(:completed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp status_badge_class(:failed), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp status_badge_class(:cancelled), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  @spec priority_badge_class(atom()) :: String.t()
  defp priority_badge_class(:low), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp priority_badge_class(:normal), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp priority_badge_class(:high), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp priority_badge_class(:urgent), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp priority_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  @spec run_status_badge_class(atom()) :: String.t()
  defp run_status_badge_class(:pending), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp run_status_badge_class(:initializing), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp run_status_badge_class(:osint_collection),
    do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  defp run_status_badge_class(:ir_analysis), do: "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-300"
  defp run_status_badge_class(:quality_validation), do: "bg-cyan-100 text-cyan-800 dark:bg-cyan-900 dark:text-cyan-300"
  defp run_status_badge_class(:report_synthesis), do: "bg-teal-100 text-teal-800 dark:bg-teal-900 dark:text-teal-300"
  defp run_status_badge_class(:completed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp run_status_badge_class(:failed), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp run_status_badge_class(:cancelled), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp run_status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  @spec format_duration(integer() | nil) :: String.t()
  defp format_duration(nil), do: "—"
  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms) when ms < 3_600_000, do: "#{Float.round(ms / 60_000, 1)}m"
  defp format_duration(ms), do: "#{Float.round(ms / 3_600_000, 1)}h"

  @spec format_agents_list(list(String.t()) | nil) :: String.t()
  defp format_agents_list(nil), do: "—"
  defp format_agents_list([]), do: "None"

  defp format_agents_list(agents) when length(agents) <= 3 do
    Enum.join(agents, ", ")
  end

  defp format_agents_list(agents) do
    first_three = agents |> Enum.take(3) |> Enum.join(", ")
    remaining = length(agents) - 3
    "#{first_three}, +#{remaining} more"
  end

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
end
