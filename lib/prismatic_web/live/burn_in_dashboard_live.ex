defmodule PrismaticWeb.BurnInDashboardLive do
  @moduledoc """
  Real-time 48-hour burn-in monitoring dashboard.

  Displays:
  - Current phase and progress
  - Active scenarios and their status
  - SLO/SLI compliance metrics
  - Real-time health gates
  - Go/No-Go decision criteria
  - Historical performance data

  ## Features

  - Live updates every 5 seconds
  - Chart.js integration for trends
  - Scenario control (start/stop/emergency)
  - Detailed metrics drill-down
  - Export reports to JSON/PDF
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Chaos.BurnIn
  alias Prismatic.Chaos.SLO
  alias Prismatic.Chaos.Scenarios
  alias Prismatic.HealthMonitor

  @update_interval 5_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to burn-in updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "burn_in:updates")

      # Schedule periodic updates
      Process.send_after(self(), :update_metrics, @update_interval)
    end

    socket =
      socket
      |> assign(:page_title, "48-Hour Burn-In Dashboard")
      |> assign(:burn_in_status, nil)
      |> assign(:phase_metrics, [])
      |> assign(:running_scenarios, [])
      |> assign(:slo_violations, [])
      |> assign(:health_gates, %{})
      |> assign(:error_message, nil)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("start_burn_in", _params, socket) do
    case BurnIn.start_link(environment: :staging) do
      {:ok, _pid} ->
        socket =
          socket
          |> put_flash(:info, "Burn-in protocol started successfully")
          |> load_burn_in_status()

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> put_flash(:error, "Failed to start burn-in: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("emergency_stop", _params, socket) do
    BurnIn.emergency_stop("User-initiated emergency stop")

    socket =
      socket
      |> put_flash(:warning, "Emergency stop triggered - all scenarios stopped")
      |> load_burn_in_status()

    {:noreply, socket}
  end

  @impl true
  def handle_event("advance_phase", _params, socket) do
    BurnIn.advance_phase()

    socket =
      socket
      |> put_flash(:info, "Advanced to next phase")
      |> load_burn_in_status()

    {:noreply, socket}
  end

  @impl true
  def handle_event("export_report", %{"format" => format}, socket) do
    case generate_report(socket.assigns.burn_in_status, format) do
      {:ok, file_path} ->
        socket =
          socket
          |> put_flash(:info, "Report exported successfully to #{file_path}")

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> put_flash(:error, "Failed to export report: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    # Schedule next update
    Process.send_after(self(), :update_metrics, @update_interval)

    socket =
      socket
      |> load_burn_in_status()
      |> load_phase_metrics()
      |> load_running_scenarios()
      |> load_health_gates()
      |> push_event("update-charts", %{
        metrics: socket.assigns.phase_metrics
      })

    {:noreply, socket}
  end

  @impl true
  def handle_info({:burn_in_update, update}, socket) do
    # Handle PubSub updates
    {:noreply, assign(socket, :burn_in_status, update)}
  end

  # Private Functions

  defp load_initial_data(socket) do
    socket
    |> load_burn_in_status()
    |> load_phase_metrics()
    |> load_running_scenarios()
    |> load_health_gates()
  end

  defp load_burn_in_status(socket) do
    status =
      case BurnIn.get_status() do
        {:ok, status} -> status
        {:error, _} -> nil
      end

    assign(socket, :burn_in_status, status)
  end

  defp load_phase_metrics(socket) do
    metrics =
      case BurnIn.get_phase_metrics() do
        {:ok, metrics} -> metrics
        {:error, _} -> []
      end

    assign(socket, :phase_metrics, metrics)
  end

  defp load_running_scenarios(socket) do
    scenarios =
      case Scenarios.get_running_scenarios() do
        {:ok, scenarios} -> scenarios
        {:error, _} -> []
      end

    assign(socket, :running_scenarios, scenarios)
  end

  defp load_health_gates(socket) do
    # Get real SLO checks from Prismatic.Chaos.SLO module
    gates =
      case SLO.check_all_slos() do
        {:ok, slo_results} ->
          %{
            mcp_latency: slo_results.mcp_latency,
            handoff_success: slo_results.handoff_success,
            cache_hit_rate: slo_results.cache_hit_rate,
            billing_idempotency: slo_results.billing_idempotency,
            system_availability: slo_results.system_availability
          }

        {:error, reason} ->
          Logger.error("[BurnInDashboard] Failed to load SLO checks: #{inspect(reason)}")

          # Fallback to empty gates
          %{
            mcp_latency: %{value: nil, threshold: 250.0, status: :unknown},
            handoff_success: %{value: nil, threshold: 99.0, status: :unknown},
            cache_hit_rate: %{value: nil, threshold: 95.0, status: :unknown},
            billing_idempotency: %{value: nil, threshold: 100.0, status: :unknown},
            system_availability: %{value: nil, threshold: 99.9, status: :unknown}
          }
      end

    assign(socket, :health_gates, gates)
  end

  defp phase_color(phase) do
    case phase do
      :infrastructure_validation -> "bg-blue-100 text-blue-800"
      :load_testing -> "bg-yellow-100 text-yellow-800"
      :chaos_engineering -> "bg-red-100 text-red-800"
      :validation -> "bg-green-100 text-green-800"
      _ -> "bg-gray-100 text-gray-800"
    end
  end

  defp go_no_go_color(decision) do
    case decision do
      :go -> "text-green-600"
      :no_go -> "text-red-600"
      :in_progress -> "text-yellow-600"
      _ -> "text-gray-600"
    end
  end

  defp slo_status_color(status) do
    case status do
      :pass -> "text-green-600"
      :warn -> "text-yellow-600"
      :fail -> "text-red-600"
      _ -> "text-gray-600"
    end
  end

  defp format_elapsed_hours(hours) when is_float(hours) do
    "#{Float.round(hours, 1)}h"
  end

  defp format_elapsed_hours(_), do: "N/A"

  # Report Generation

  defp generate_report(burn_in_status, format) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    filename = "burn_in_report_#{timestamp}.#{format}"
    file_path = Path.join("tmp", filename)

    report_data = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      status: burn_in_status,
      format: format
    }

    case format do
      "json" ->
        generate_json_report(file_path, report_data)

      "markdown" ->
        generate_markdown_report(file_path, report_data)

      _ ->
        {:error, :unsupported_format}
    end
  end

  defp generate_json_report(file_path, report_data) do
    try do
      json_content = Jason.encode!(report_data, pretty: true)
      File.write!(file_path, json_content)
      {:ok, file_path}
    rescue
      e ->
        Logger.error("[BurnInDashboard] Failed to generate JSON report: #{inspect(e)}")
        {:error, e}
    end
  end

  defp generate_markdown_report(file_path, report_data) do
    try do
      markdown_content = """
      # Burn-In Report

      **Generated**: #{report_data.timestamp}

      ## Status

      #{inspect(report_data.status, pretty: true)}
      """

      File.write!(file_path, markdown_content)
      {:ok, file_path}
    rescue
      e ->
        Logger.error("[BurnInDashboard] Failed to generate Markdown report: #{inspect(e)}")
        {:error, e}
    end
  end
end
