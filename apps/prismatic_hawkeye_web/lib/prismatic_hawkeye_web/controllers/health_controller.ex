defmodule PrismaticHawkeyeWeb.HealthController do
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
