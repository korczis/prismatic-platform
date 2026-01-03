defmodule SparklineWeb.Plugs.CORS do
  @moduledoc """
  CORS plug for allowing cross-origin requests from Lovable frontend.

  This plug handles CORS headers to enable the Sparkline API to be consumed
  by external frontend applications, particularly Lovable.
  """

  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    origin = get_req_header(conn, "origin") |> List.first()

    conn
    |> put_cors_headers(origin)
    |> handle_preflight(conn.method)
  end

  defp put_cors_headers(conn, origin) do
    allowed_origins = get_allowed_origins()

    if origin in allowed_origins do
      conn
      |> put_resp_header("access-control-allow-origin", origin)
      |> put_resp_header("access-control-allow-credentials", "true")
    else
      # For development, allow localhost origins
      if origin && (String.contains?(origin, "localhost") or String.contains?(origin, "127.0.0.1") or String.contains?(origin, "lovable.dev")) do
        conn
        |> put_resp_header("access-control-allow-origin", origin)
        |> put_resp_header("access-control-allow-credentials", "true")
      else
        conn
      end
    end
    |> put_resp_header("access-control-allow-methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
    |> put_resp_header("access-control-allow-headers", "authorization, content-type, accept, origin, user-agent, cache-control, x-requested-with")
    |> put_resp_header("access-control-expose-headers", "content-disposition, content-length, content-type")
    |> put_resp_header("access-control-max-age", "3600")
  end

  defp handle_preflight(conn, "OPTIONS") do
    conn
    |> send_resp(200, "")
    |> halt()
  end

  defp handle_preflight(conn, _), do: conn

  defp get_allowed_origins do
    base_origins = [
      "https://sparkline.fly.dev",
      "https://sparkline-staging.fly.dev"
    ]

    # Add Lovable-specific origins
    lovable_origins = [
      "https://lovable.dev",
      "https://*.lovable.dev",
      "https://app.lovable.dev",
      "https://preview.lovable.dev"
    ]

    # Add environment-specific origins
    env_origins =
      case System.get_env("CORS_ALLOWED_ORIGINS") do
        nil -> []
        origins -> String.split(origins, ",", trim: true)
      end

    base_origins ++ lovable_origins ++ env_origins
  end
end