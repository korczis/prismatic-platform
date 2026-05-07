defmodule PrismaticHawkeyeWeb.Application do
  @moduledoc false

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    # Check if we should start the endpoint
    prismatic_mode = System.get_env("PRISMATIC_MODE", "full")
    start_endpoint? = prismatic_mode == "hawkeye"

    if start_endpoint? do
      port = System.get_env("PORT", "4001") |> String.to_integer()
      Logger.info("[hawkeye-web] endpoint started port=#{port}")
      Logger.info("[hawkeye-web] static HTML mode - no database dependencies")
    else
      Logger.info("[PrismaticHawkeyeWeb] Starting Hawkeye Web application (placeholder mode)")
    end

    # Build children list conditionally
    children =
      if start_endpoint? do
        [
          # Start the endpoint when in hawkeye mode - static HTML only
          PrismaticHawkeyeWeb.Endpoint
        ]
      else
        [
          # No endpoint in placeholder mode
        ]
      end

    opts = [strategy: :one_for_one, name: PrismaticHawkeyeWeb.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
