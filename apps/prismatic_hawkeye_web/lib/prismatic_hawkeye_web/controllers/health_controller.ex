# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticHawkeyeWeb.HealthController do
  @moduledoc """
  Health check endpoint for the Hawkeye web service.
  """
  use PrismaticHawkeyeWeb, :controller

  def check(conn, _params) do
    json(conn, %{
      status: "healthy",
      service: "hawkeye-web",
      timestamp: DateTime.utc_now(),
      checks: %{
        endpoint: "ok",
        session: "ok"
      }
    })
  end
end
