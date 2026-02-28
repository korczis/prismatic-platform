defmodule PrismaticWeb.HawkeyeLandingController do
  @moduledoc """
  HAWKEYE API-Only Response Controller

  Hawkeye is now a headless backend service with no UI components.
  This controller returns API information for any attempts to access UI routes.

  See HAWKEYE_HEADLESS_ARCHITECTURE.md for complete architecture details.
  """
  use PrismaticWeb, :controller

  @doc "Return API-only mode information"
  def index(conn, _params) do
    conn
    |> put_status(:ok)
    |> json(%{
      service: "Hawkeye Visitor Intelligence",
      mode: "headless",
      api_only: true,
      message: "Hawkeye is a backend-only API service. No UI components available.",
      api_documentation: "/api/v1/visitor-intelligence",
      endpoints: %{
        tracker: "GET /api/v1/visitor-intelligence/tracker.js",
        beacon: "POST /api/v1/visitor-intelligence/beacon",
        events: "POST /api/v1/visitor-intelligence/events",
        session: "GET /api/v1/visitor-intelligence/session/:visitor_id",
        health: "GET /api/v1/visitor-intelligence/health"
      }
    })
  end
end
