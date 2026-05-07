# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.ErrorController do
  @moduledoc """
  Handles unmatched routes and renders user-friendly error pages with telemetry.
  """
  use PrismaticWeb, :controller

  require Logger

  @doc """
  Handles all unmatched routes and returns a user-friendly 404 page.
  Logs request path, method, and user/session info for observability.
  Emits telemetry for 404 errors.
  """
  @spec not_found(term(), term()) :: term()
  def not_found(conn, _params) do
    # Safely get user_id from session if available
    user_id =
      try do
        get_session(conn, :user_id)
      rescue
        ArgumentError -> nil
      end

    # Demote known-noisy probes (Chrome DevTools, robots, favicon) to debug.
    # Real 404s in app routes still surface as warning.
    log_level =
      cond do
        String.starts_with?(conn.request_path, "/.well-known/") -> :debug
        conn.request_path == "/robots.txt" -> :debug
        conn.request_path == "/favicon.ico" -> :debug
        conn.request_path == "/apple-touch-icon.png" -> :debug
        true -> :warning
      end

    Logger.log(log_level, "[404] Route not found",
      method: conn.method,
      path: conn.request_path,
      user_id: user_id,
      remote_ip: to_string(:inet_parse.ntoa(conn.remote_ip))
    )

    :telemetry.execute(
      [:prismatic_web, :router, :not_found],
      %{count: 1},
      %{
        method: conn.method,
        path: conn.request_path,
        user_id: user_id,
        remote_ip: to_string(:inet_parse.ntoa(conn.remote_ip))
      }
    )

    accepts = conn |> get_req_header("accept") |> List.first() || ""

    if String.contains?(accepts, "application/json") do
      conn
      |> put_status(:not_found)
      |> put_view(PrismaticWeb.ErrorJSON)
      |> render("404.json")
    else
      conn
      |> put_status(:not_found)
      |> put_view(PrismaticWeb.ErrorHTML)
      |> render("404.html")
    end
  end
end
