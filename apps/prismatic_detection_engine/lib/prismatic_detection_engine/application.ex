defmodule PrismaticDetectionEngine.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # Setup telemetry handlers for Detection Engine monitoring
    PrismaticDetectionEngine.Telemetry.setup_handlers()

    children = [
      # Add any children here when needed
    ]

    opts = [strategy: :one_for_one, name: PrismaticDetectionEngine.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
