defmodule PrismaticWeb.Telemetry.DocsHealth do
  @moduledoc """
  Telemetry events for documentation health monitoring.

  This module provides telemetry event emission for tracking documentation
  health metrics, validation results, and system performance.
  """

  @doc """
  Emit event when health check starts.
  """
  @spec emit_health_check_started(term()) :: term()
  def emit_health_check_started(check_id) do
    :telemetry.execute(
      [:docs_health, :check, :started],
      %{count: 1},
      %{check_id: check_id, timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)}
    )
  end

  @doc """
  Emit event when health check completes.
  """
  @spec emit_health_check_completed(term(), term(), term()) :: term()
  def emit_health_check_completed(check_id, duration_ms, results) do
    :telemetry.execute(
      [:docs_health, :check, :completed],
      %{duration: duration_ms, count: 1},
      Map.merge(results, %{
        check_id: check_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emit event when link validation occurs.
  """
  @spec emit_link_validated(term(), term(), term()) :: term()
  def emit_link_validated(link_type, status, response_time \\ nil) do
    measurements = %{count: 1}
    measurements = if response_time, do: Map.put(measurements, :response_time, response_time), else: measurements

    :telemetry.execute(
      [:docs_health, :link, :validated],
      measurements,
      %{
        link_type: link_type,
        status: status,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    )
  end

  @doc """
  Emit event when orphaned file is detected.
  """
  @spec emit_orphan_detected(term(), term()) :: term()
  def emit_orphan_detected(file_path, file_type) do
    :telemetry.execute(
      [:docs_health, :orphan, :detected],
      %{count: 1},
      %{
        file_path: file_path,
        file_type: file_type,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    )
  end

  @doc """
  Emit event when documentation is scanned.
  """
  @spec emit_documentation_scanned(term(), term()) :: term()
  def emit_documentation_scanned(file_count, scan_duration_ms) do
    :telemetry.execute(
      [:docs_health, :scan, :completed],
      %{
        duration: scan_duration_ms,
        file_count: file_count
      },
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)}
    )
  end

  @doc """
  Emit event when health report is exported.
  """
  @spec emit_report_exported(term(), term(), term()) :: term()
  def emit_report_exported(format, file_size, export_duration_ms) do
    :telemetry.execute(
      [:docs_health, :export, :completed],
      %{
        duration: export_duration_ms,
        file_size: file_size
      },
      %{
        format: format,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    )
  end
end
