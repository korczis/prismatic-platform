defmodule PrismaticIrPvm.Application do
  @moduledoc """
  Application supervisor for IR/PVM platform.

  Manages supervision tree for core services including:
  - ETS cache for performance optimization
  - Future: Phoenix endpoint (when LiveView is added)
  - Future: PubSub for real-time updates
  """

  use Application

  @impl true
  def start(_type, _args) do
    children =
      if Mix.env() == :test do
        [
          # In test environment, Repo is started manually in test_helper.exs
          # after configuration is loaded
          PrismaticIrPvm.Cache
        ]
      else
        [
          # Start the Repo (if configured)
          PrismaticIrPvm.Repo,

          # Start the ETS cache
          PrismaticIrPvm.Cache

          # Future additions when LiveView is integrated:
          # PrismaticIrPvm.PubSub,
          # PrismaticIrPvmWeb.Endpoint
        ]
      end

    opts = [strategy: :one_for_one, name: PrismaticIrPvm.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
