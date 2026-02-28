defmodule AppIdeWeb.HealthController do
  @moduledoc """
  Health check endpoint for AppIde.

  Returns the current health status of the IDE application,
  including session count, job registry status, and uptime.
  """

  use AppIdeWeb, :controller

  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    health = %{
      status: "ok",
      application: "app_ide",
      version: "0.1.0",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      sessions: %{
        active: AppIde.Session.Registry.active_count()
      },
      config: %{
        max_sessions: Application.get_env(:app_ide, :max_sessions, 10),
        workspace_count: length(Application.get_env(:app_ide, :workspace_allowlist, []))
      }
    }

    json(conn, health)
  end
end
