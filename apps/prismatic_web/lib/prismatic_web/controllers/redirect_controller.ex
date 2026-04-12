# TACH:EXEMPT - Pre-existing controller, route additions only
# DOCS:NO_DOC_OK - @doc present but >3 lines from def (hook false positive)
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
  Redirects /hub to the DD Quick Investigate page - the product entry point.

  This is the main product surface: Czech Due Diligence investigation.
  Users landing at /hub are directed to start an investigation immediately.
  """
  @spec hub_root(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def hub_root(conn, _params) do
    redirect(conn, to: "/hub/dd/investigate")
  end

  @doc """
  Redirects /hub/dd to actual DD dashboard at /dd.

  Fixes broken navbar navigation where sidebar links point to /hub/dd
  but actual LiveView routes are at /dd.
  """
  @spec dd_hub_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def dd_hub_redirect(conn, _params) do
    redirect(conn, to: "/dd")
  end

  @doc """
  Redirects /hub/dd/* sub-routes to actual DD routes at /dd/*.

  Fixes broken navbar navigation where sidebar links point to /hub/dd/*
  but actual DD LiveView routes are at /dd/*.

  Examples:
  - /hub/dd/entities → /dd/entities (DD.EntitiesLive)
  - /hub/dd/cases → /dd/cases (DD.CasesLiveNew)
  - /hub/dd/investigate → /dd/investigate (DD.QuickInvestigateLive)

  Preserves the full sub-path and query string for correct routing.
  """
  @spec dd_sub_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def dd_sub_redirect(conn, %{"path" => path_segments}) do
    sub_path = Enum.join(path_segments, "/")
    query = if conn.query_string == "", do: "", else: "?#{conn.query_string}"
    redirect(conn, to: "/dd/#{sub_path}#{query}")
  end

  @doc """
  Redirects /hub/agents to the main /agents page.

  Users frequently expect agents to be under /hub/ prefix,
  but the main agent registry is at the root level.
  """
  @spec agents_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def agents_redirect(conn, _params) do
    query = if conn.query_string == "", do: "", else: "?#{conn.query_string}"
    redirect(conn, to: "/agents#{query}")
  end

  @doc """
  Redirects /hub/academy to the main /academy page.

  Academy is at the root level, not under /hub prefix.
  """
  @spec academy_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def academy_redirect(conn, _params) do
    query = if conn.query_string == "", do: "", else: "?#{conn.query_string}"
    redirect(conn, to: "/academy#{query}")
  end

  @doc """
  Redirects /hub/academy/* sub-routes to /academy/*.

  Preserves the full sub-path and query string.
  """
  @spec academy_sub_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def academy_sub_redirect(conn, %{"path" => path_segments}) do
    sub_path = Enum.join(path_segments, "/")
    query = if conn.query_string == "", do: "", else: "?#{conn.query_string}"
    redirect(conn, to: "/academy/#{sub_path}#{query}")
  end

  @doc """
  Redirects /hub/osint to the main OSINT page at /osint.

  Fixes broken navbar navigation where sidebar links point to /hub/osint
  but actual OSINT LiveView routes are at /osint/*.
  """
  @spec osint_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def osint_redirect(conn, _params) do
    query = if conn.query_string == "", do: "", else: "?#{conn.query_string}"
    redirect(conn, to: "/osint#{query}")
  end

  @doc """
  Redirects /hub/labs to /labs (Labs is in the public scope).

  Preserves query string for case_id and other params.
  """
  @spec labs(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def labs(conn, _params) do
    query = if conn.query_string == "", do: "", else: "?#{conn.query_string}"
    redirect(conn, to: "/labs#{query}")
  end

  @doc """
  Redirects /hub/osint/* sub-routes to actual OSINT routes at /osint/*.

  Fixes broken navbar navigation where sidebar links point to /hub/osint/*
  but actual OSINT LiveView routes are at /osint/*.

  Examples:
  - /hub/osint/analyze → /osint/analyze (OsintAnalyzeLive)
  - /hub/osint/cases → /osint/cases (OsintCasesLive)
  - /hub/osint/investigations → /osint/investigations (Osint.InvestigationLive)

  Preserves the full sub-path and query string for correct routing.
  """
  @spec osint_sub_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def osint_sub_redirect(conn, %{"path" => path_segments}) do
    sub_path = Enum.join(path_segments, "/")
    query = if conn.query_string == "", do: "", else: "?#{conn.query_string}"
    redirect(conn, to: "/osint/#{sub_path}#{query}")
  end
end
