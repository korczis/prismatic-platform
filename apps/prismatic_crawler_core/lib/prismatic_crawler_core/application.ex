defmodule PrismaticCrawlerCore.Application do
  @moduledoc """
  Application supervisor for Prismatic Crawler Core.

  Starts and supervises core crawler infrastructure:
  - CrawlCoordinator - Multi-crawler orchestration
  - Finch HTTP pool - High-performance HTTP connections
  - Telemetry monitoring - Performance metrics and health checks
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    # Initialize checkpoint ETS table for holographic restore
    PrismaticCrawlerCore.RevolutionaryPatterns.init_checkpoint_table()

    children = [
      # Finch HTTP pool for high-performance crawling
      {Finch,
       name: PrismaticCrawlerCore.Finch,
       pools: %{
         default: [size: 50, count: 8]
       }},

      # CrawlCoordinator - Multi-crawler orchestration
      PrismaticCrawlerCore.CrawlCoordinator
    ]

    opts = [strategy: :one_for_one, name: PrismaticCrawlerCore.Supervisor]

    Logger.debug("Starting PrismaticCrawlerCore.Application")

    Supervisor.start_link(children, opts)
  end
end
