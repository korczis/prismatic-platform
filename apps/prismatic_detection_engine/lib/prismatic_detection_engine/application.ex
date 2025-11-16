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
      # Starts a worker by calling: PrismaticDetectionEngine.Worker.start_link(arg)
      # {PrismaticDetectionEngine.Worker, arg}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticDetectionEngine.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
