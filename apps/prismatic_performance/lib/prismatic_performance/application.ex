defmodule PrismaticPerformance.Application do
  @moduledoc """
  The PrismaticPerformance Application.

  Manages performance monitoring and optimization services.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Performance monitor GenServer
      PrismaticPerformance.Monitor,
      # Resource cleanup GenServer
      PrismaticPerformance.ResourceCleaner,
      # Memory pressure monitor
      PrismaticPerformance.MemoryMonitor
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticPerformance.Supervisor]
    Supervisor.start_link(children, opts)
  end
end