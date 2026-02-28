defmodule PrismaticOllama.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Performance optimization services
      {PrismaticOllama.PerformanceOptimizer, []},
      {PrismaticOllama.IntelligentSelector, []},
      {PrismaticOllama.FailoverManager, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticOllama.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
