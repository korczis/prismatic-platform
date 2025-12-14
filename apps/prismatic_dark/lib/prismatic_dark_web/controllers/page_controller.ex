defmodule PrismaticDarkWeb.PageController do
  @moduledoc """
  Basic page controller for PrismaticDark educational interface.

  **EDUCATIONAL PURPOSE ONLY - ALL CONTENT IS EDUCATIONAL**
  """
  use PrismaticDarkWeb, :controller

  alias PrismaticDark.{Ethics, Sandbox}

  def home(conn, _params) do
    # Home page with educational disclaimer and navigation
    render(conn, :home, page_title: "PrismaticDark Educational Platform")
  end

  def status(conn, _params) do
    status_data = %{
      ethics_status: Ethics.validate_all_constraints(),
      isolation_status: Sandbox.get_isolation_status(),
      system_status: :operational,
      educational_mode: true,
      synthetic_marker: "[SYNTHETIC-EDUCATIONAL-DATA]",
      timestamp: DateTime.utc_now()
    }

    json(conn, status_data)
  end

  def health(conn, _params) do
    case Ethics.validate_all_constraints() do
      :ok ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: "healthy",
          ethics: "compliant",
          educational_mode: true,
          timestamp: DateTime.utc_now()
        })

      {:error, :ethical_violation, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          status: "unhealthy",
          ethics: "violation",
          reason: reason,
          timestamp: DateTime.utc_now()
        })
    end
  end
end
