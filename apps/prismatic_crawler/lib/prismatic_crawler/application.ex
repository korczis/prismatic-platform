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
    # ARCHER SUPREME HAWKEYE_MODE: Skip crawler system in lightweight mode
    cond do
      System.get_env("PRISMATIC_MODE") == "hawkeye" ->
        Logger.info("HAWKEYE_MODE: Skipping PrismaticCrawler - not needed for Visitor Intelligence")
        # Return minimal supervisor instead of :ignore to keep Mix happy
        Supervisor.start_link([], strategy: :one_for_one, name: PrismaticCrawler.Supervisor)

      not auto_start_enabled?() ->
        Logger.info(
          "[PrismaticCrawler] Skipping auto-start (set START_PRISMATIC_CRAWLER=true or " <>
            "config :prismatic_crawler, :auto_start, true to enable)"
        )

        Supervisor.start_link([], strategy: :one_for_one, name: PrismaticCrawler.Supervisor)

      true ->
        Logger.info("Starting PrismaticCrawler Application")

    # EMERGENCY FIX (2025-11-24): Conditional Req.Finch pool to prevent startup conflicts
    # Multiple umbrella apps try to start Req.Finch causing test suite failures
    # Check if already started (by prismatic app or test_helper) before adding to children
    req_finch_spec =
      case Process.whereis(Req.Finch) do
        nil ->
          Logger.info("PrismaticCrawler starting Req.Finch pool")
          [{Finch, name: Req.Finch, pools: req_finch_pools()}]

        _pid ->
          Logger.info("PrismaticCrawler skipping Req.Finch (already started)")
          []
      end

    children =
      [
        # HTTP client pool for crawler
        {Finch, name: PrismaticCrawler.Finch, pools: finch_pools()}
      ] ++
        req_finch_spec ++
        [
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
  end

  defp auto_start_enabled? do
    System.get_env("START_PRISMATIC_CRAWLER") == "true" or
      Application.get_env(:prismatic_crawler, :auto_start, true) == true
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
