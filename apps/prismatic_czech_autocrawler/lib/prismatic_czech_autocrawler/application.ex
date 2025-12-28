defmodule PrismaticCzechAutocrawler.Application do
  @moduledoc """
  Czech Registry Autocrawler Application

  Implements the 3NL (Three-Nested-Loops) architecture for autonomous
  crawling and processing of Czech business registry data.

  ## Supervision Tree

  ```
  PrismaticCzechAutocrawler.Supervisor
  ├── L1Pattern.PatternEngine         - Pattern recognition
  ├── L2Synthesis.EntityResolver      - Entity resolution
  ├── L3Meta.StrategyOptimizer        - Meta-learning optimization
  └── Core.Autocrawler                - Main coordinator (optional)
  ```

  ## Features

  - **L1 Pattern**: Czech IČO/DIČ validation, HTML parsing, quality assessment
  - **L2 Synthesis**: Entity resolution, relationship mapping, deduplication
  - **L3 Meta**: Adaptive strategy optimization, ML-driven performance tuning
  - **Meilisearch**: Real-time searchable entity indexing
  """

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[CzechAutocrawler] Starting 3NL Czech Registry Autocrawler")

    children = build_children()

    opts = [
      strategy: :one_for_one,
      name: PrismaticCzechAutocrawler.Supervisor,
      max_restarts: 10,
      max_seconds: 60
    ]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[CzechAutocrawler] Started successfully with #{length(children)} workers")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[CzechAutocrawler] Failed to start: #{inspect(reason)}")
        error
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("[CzechAutocrawler] Shutting down 3NL Czech Registry Autocrawler")
    :ok
  end

  # Build children based on configuration
  defp build_children do
    base_children = [
      # L1 Pattern Engine - Pattern recognition and validation
      {PrismaticCzechAutocrawler.L1Pattern.PatternEngine, []},

      # L2 Entity Resolver - Entity resolution and deduplication
      {PrismaticCzechAutocrawler.L2Synthesis.EntityResolver, []},

      # L3 Strategy Optimizer - Meta-learning optimization
      {PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer, []}
    ]

    # Conditionally add Meilisearch indexer if configured
    base_children =
      if meilisearch_enabled?() do
        base_children ++ [{PrismaticCzechAutocrawler.MeilisearchIndexer, meilisearch_opts()}]
      else
        base_children
      end

    # Conditionally add main autocrawler if configured
    if autocrawler_enabled?() do
      base_children ++ [{PrismaticCzechAutocrawler.Core.Autocrawler, autocrawler_opts()}]
    else
      base_children
    end
  end

  defp meilisearch_enabled? do
    Application.get_env(:prismatic_czech_autocrawler, :meilisearch_enabled, false)
  end

  defp meilisearch_opts do
    Application.get_env(:prismatic_czech_autocrawler, :meilisearch, [])
  end

  defp autocrawler_enabled? do
    Application.get_env(:prismatic_czech_autocrawler, :autocrawler_enabled, false)
  end

  defp autocrawler_opts do
    Application.get_env(:prismatic_czech_autocrawler, :autocrawler, [])
  end
end
