defmodule PrismaticCrawler.Application do
  @moduledoc """
  The PrismaticCrawler Application.

  Manages the supervision tree for the web crawler system with state persistence,
  rate limiting, and robust error handling.
  """

  use Application
  require Logger

  @impl true
  @spec start(term(), term()) :: term()
  def start(_type, _args) do
    Logger.info("Starting PrismaticCrawler Application")

    children = [
      # HTTP client pool
      {Finch, name: PrismaticCrawler.Finch, pools: finch_pools()},

      # Rate limiter registry
      {Registry, keys: :unique, name: PrismaticCrawler.RateLimiterRegistry},

      # State manager
      PrismaticCrawler.StateManager

      # Note: Rate limiters are started dynamically as needed per registry
    ]

    opts = [strategy: :one_for_one, name: PrismaticCrawler.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp finch_pools do
    %{
      :default => [
        # Connection pooling configuration
        size: 50,
        count: 10,
        # Respect rate limits
        conn_opts: [
          # Conservative connection settings
          timeout: 30_000,
          receive_timeout: 30_000
        ]
      ]
    }
  end
end
