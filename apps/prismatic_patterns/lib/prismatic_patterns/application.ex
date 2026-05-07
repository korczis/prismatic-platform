defmodule PrismaticPatterns.Application do
  @moduledoc """
  Application for Prismatic Patterns - Reusable fool-proof operation patterns.
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("Starting PrismaticPatterns.Application")

    children = [
      # Circuit breakers for external services
      PrismaticPatterns.CircuitBreakers.Supervisor
    ]

    opts = [strategy: :one_for_one, name: PrismaticPatterns.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
