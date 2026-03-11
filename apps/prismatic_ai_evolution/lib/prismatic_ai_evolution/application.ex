defmodule PrismaticAiEvolution.Application do
  @moduledoc """
  OTP Application for AI-Enhanced Platform Evolution.

  Supervises the AI infrastructure components including language models,
  pattern analyzers, type inference engines, and configuration management.
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("Starting AI-Enhanced Platform Evolution System")

    children = [
      # Core AI infrastructure
      {PrismaticAiEvolution.Core.Supervisor, name: PrismaticAiEvolution.Core.Supervisor}
    ]

    opts = [
      strategy: :one_for_one,
      name: PrismaticAiEvolution.Supervisor,
      max_restarts: 5,
      max_seconds: 60
    ]

    Supervisor.start_link(children, opts)
  end
end
