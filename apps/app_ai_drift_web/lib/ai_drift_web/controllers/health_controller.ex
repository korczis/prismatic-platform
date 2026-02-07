defmodule AppAiDriftWeb.HealthController do
  @moduledoc """
  Health check controller
  """

  use AppAiDriftWeb, :controller

  @doc """
  GET /health
  Basic health check endpoint
  """
  def index(conn, _params) do
    json(conn, %{
      status: "healthy",
      service: "ai_drift_web",
      version: "1.0.0",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    })
  end
end
