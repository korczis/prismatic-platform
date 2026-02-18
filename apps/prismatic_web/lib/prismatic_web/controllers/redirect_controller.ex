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

  @doc """
  Redirects legacy /dd/* sub-routes to /hub/dd/*.

  Preserves the full sub-path and query string for backward compatibility
  after the /hub prefix migration.
  """
  @spec dd_sub_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def dd_sub_redirect(conn, %{"path" => path_segments}) do
    sub_path = Enum.join(path_segments, "/")
    query = if conn.query_string != "", do: "?#{conn.query_string}", else: ""
    redirect(conn, to: "/hub/dd/#{sub_path}#{query}")
  end

  @doc """
  Redirects /hub/agents to the main /agents page.

  Users frequently expect agents to be under /hub/ prefix,
  but the main agent registry is at the root level.
  """
  @spec agents_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def agents_redirect(conn, _params) do
    query = if conn.query_string != "", do: "?#{conn.query_string}", else: ""
    redirect(conn, to: "/agents#{query}")
  end

  @doc """
  Redirects /hub/academy to the main /academy page.

  Academy is at the root level, not under /hub prefix.
  """
  @spec academy_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def academy_redirect(conn, _params) do
    query = if conn.query_string != "", do: "?#{conn.query_string}", else: ""
    redirect(conn, to: "/academy#{query}")
  end

  @doc """
  Redirects /hub/academy/* sub-routes to /academy/*.

  Preserves the full sub-path and query string.
  """
  @spec academy_sub_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def academy_sub_redirect(conn, %{"path" => path_segments}) do
    sub_path = Enum.join(path_segments, "/")
    query = if conn.query_string != "", do: "?#{conn.query_string}", else: ""
    redirect(conn, to: "/academy/#{sub_path}#{query}")
  end
end
