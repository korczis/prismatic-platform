# TACH:PROPERTY_OK - LiveView UI module, not a pure function
defmodule PrismaticWeb.Docs.HealthLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Docs.HealthChecker

  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "docs_health_updates")
      :timer.send_interval(30_000, self(), :refresh_health_check)
    end

    health_report =
      try do
        HealthChecker.get_latest_report()
      rescue
        e ->
          require Logger

          Logger.warning("HealthLive mount data load failed: #{inspect(e)}")
          nil
      end

    socket =
      assign(socket,
        health_report: health_report,
        filter: "all",
        sort_by: "path",
        sort_order: "asc",
        loading: false
      )

    {:ok, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_docs", %{"filter" => filter}, socket) do
    {:noreply, assign(socket, filter: filter)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("sort_docs", %{"sort_by" => sort_by}, socket) do
    current_order = socket.assigns.sort_order
    new_order = if socket.assigns.sort_by == sort_by && current_order == "asc", do: "desc", else: "asc"

    {:noreply, assign(socket, sort_by: sort_by, sort_order: new_order)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_report", %{"format" => format}, socket) when format != "" do
    case socket.assigns.health_report do
      nil ->
        {:noreply, put_flash(socket, :error, "No health report available to export")}

      report ->
        case HealthChecker.export_report(report, format) do
          {:ok, file_path} ->
            {:noreply, put_flash(socket, :info, "Report exported to #{file_path}")}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Export failed: #{reason}")}
        end
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_report", _params, socket) do
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_health_check", _params, socket) do
    case HealthChecker.run_health_check_async() do
      {:ok, check_id} ->
        socket =
          socket
          |> assign(loading: true)
          |> put_flash(:info, "Health check initiated (#{check_id})...")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start health check: #{reason}")}
    end
  end

  def handle_info(:refresh_health_check, socket) do
    {:noreply, assign(socket, health_report: HealthChecker.get_latest_report())}
  end

  def handle_info({:health_check_completed, report}, socket) do
    socket =
      socket
      |> assign(health_report: report, loading: false)
      |> put_flash(:info, "Health check completed successfully")

    {:noreply, socket}
  end

  defp filtered_docs(health_report, filter) do
    case health_report do
      nil ->
        []

      report ->
        case filter do
          "valid" -> Enum.filter(report.documents, &(&1.status == :valid))
          "broken" -> Enum.filter(report.documents, &(&1.status == :broken))
          "orphan" -> Enum.filter(report.documents, &(&1.status == :orphan))
          "all" -> report.documents
        end
    end
  end

  defp sorted_docs(docs, sort_by, sort_order) do
    docs
    |> Enum.sort_by(fn doc ->
      case sort_by do
        "path" -> doc.path
        "type" -> to_string(doc.type)
        "status" -> to_string(doc.status)
        "last_modified" -> doc.last_modified
        "issues" -> length(doc.issues)
        _ -> doc.path
      end
    end)
    |> then(fn docs -> if sort_order == "desc", do: Enum.reverse(docs), else: docs end)
  end

  defp status_badge_class(status) do
    case status do
      :valid -> "bg-green-500/10 text-green-300"
      :broken -> "bg-red-500/10 text-red-300"
      :orphan -> "bg-yellow-500/10 text-yellow-300"
      _ -> "bg-gray-500/10 text-gray-300"
    end
  end

  defp status_icon(status) do
    case status do
      :valid -> "hero-check-circle"
      :broken -> "hero-x-circle"
      :orphan -> "hero-exclamation-triangle"
      _ -> "hero-question-mark-circle"
    end
  end
end
