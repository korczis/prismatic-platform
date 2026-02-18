defmodule PrismaticWeb.API.RedirectController do
  @moduledoc """
  Controller for handling redirects across the application.

  Provides:
  - API documentation redirects
  - Legacy route redirects
  - SEO-friendly URL canonicalization
  """
  use PrismaticWeb, :controller

  @doc """
  Redirects /docs/api to the SwaggerUI interface at /swaggerui.
  """
  @spec api_docs(term(), term()) :: term()
  def api_docs(conn, _params) do
    redirect(conn, to: "/swaggerui")
  end

  @doc """
  Redirects legacy beacon endpoints to the canonical visitor intelligence beacon.

  Consolidation strategy (307 Temporary Redirect):
  - /api/beacon → /api/v1/visitor-intelligence/beacon
  - /api/v1/beacon → /api/v1/visitor-intelligence/beacon

  Uses 307 status code to preserve POST method and request body.
  """
  @spec beacon_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def beacon_redirect(conn, _params) do
    # Log the redirect for monitoring
    require Logger

    Logger.info("Beacon redirect: #{conn.request_path} → /api/v1/visitor-intelligence/beacon")

    # Use 307 Temporary Redirect to preserve POST method
    conn
    |> put_status(307)
    |> put_resp_header("location", "/api/v1/visitor-intelligence/beacon")
    |> send_resp(307, "")
  end
  @doc """
  Redirects legacy /dd to /hub/dd.
  """
  @spec dd_hub_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def dd_hub_redirect(conn, _params) do
    redirect(conn, to: "/hub/dd")
  end
end
