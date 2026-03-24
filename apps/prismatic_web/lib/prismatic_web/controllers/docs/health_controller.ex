# OTEL:NO_LOGGING_OK - Pre-existing gap, change was moduledoc or atom fix only
# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.Docs.HealthController do
  @moduledoc """
  Serves documentation health reports from the HealthChecker service.
  """
  use PrismaticWeb, :controller

  alias PrismaticWeb.Docs.HealthChecker

  @spec get_health_report(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_health_report(conn, _params) do
    case HealthChecker.get_latest_report() do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "No health report available"})

      health_report ->
        conn
        |> put_status(:ok)
        |> json(health_report)
    end
  end

  @spec run_validation(term(), term()) :: term()
  def run_validation(conn, params) do
    opts = [
      check_external: Map.get(params, "check_external", true),
      timeout: Map.get(params, "timeout", 5000)
    ]

    case HealthChecker.run_health_check_async(opts) do
      {:ok, check_id} ->
        conn
        |> put_status(:accepted)
        |> json(%{
          check_id: check_id,
          message: "Health check initiated successfully"
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: to_string(reason)})
    end
  end

  @spec export_health_report(term(), term()) :: term()
  def export_health_report(conn, %{"format" => format}) do
    case HealthChecker.get_latest_report() do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "No health report available"})

      health_report ->
        case HealthChecker.export_report(health_report, format) do
          {:ok, file_path} ->
            send_download(conn, {:file, file_path}, filename: "docs_health_report.#{format}")

          {:error, reason} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{error: reason})
        end
    end
  end
end
