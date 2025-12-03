defmodule PrismaticPropertyIntelligence.Application do
  @moduledoc """
  Application module for Property Intelligence System.

  Starts supervision tree with:
  - Rate limiter
  - Crawler registry
  - Cache management
  - Background job processors

  """

  use Application

  require Logger

  @impl true
  @spec start(term(), term()) :: term()
  @impl true
  def start(_type, _args) do
    Logger.info("Starting Prismatic Property Intelligence System")

    children = [
      # Rate limiter for API calls
      PrismaticPropertyIntelligence.RateLimiter,

      # Registry for crawler processes
      {Registry, keys: :unique, name: CrawlerRegistry},

      # DynamicSupervisor for crawler workers
      {DynamicSupervisor, strategy: :one_for_one, name: CrawlerSupervisor}
    ]

    opts = [strategy: :one_for_one, name: PrismaticPropertyIntelligence.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
