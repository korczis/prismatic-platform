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
      # HTTP client pool for crawler
      {Finch, name: PrismaticCrawler.Finch, pools: finch_pools()},

      # HTTP client pool for Req library (used by Meilisearch adapter)
      {Finch, name: Req.Finch, pools: req_finch_pools()},

      # Session registry for modern crawler
      {Registry, keys: :unique, name: PrismaticCrawler.SessionRegistry},

      # Rate limiter registry
      {Registry, keys: :unique, name: PrismaticCrawler.RateLimiterRegistry},

      # State manager (legacy support)
      PrismaticCrawler.StateManager,

      # Dynamic supervisor for crawler sessions
      {DynamicSupervisor,
        name: PrismaticCrawler.SessionSupervisor,
        strategy: :one_for_one,
        max_restarts: 10,
        max_seconds: 60}

      # Note: Rate limiters are started dynamically as needed per registry
      # Note: Broadway pipelines and Oban workers are started per session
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

  defp req_finch_pools do
    %{
      :default => [
        size: 32,
        count: 8,
        conn_opts: [
          timeout: 30_000,
          receive_timeout: 30_000
        ]
      ]
    }
  end
end
