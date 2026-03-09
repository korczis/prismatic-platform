defmodule PrismaticCrawler.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_crawler,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      # NMND: NO MERCY test coverage enforcement
test_coverage: [
  tool: ExCoveralls,
  minimum_coverage: 100,
  output: "cover",
  html_output: "cover",
  export: "none",
  fail_on_minimum: true
],
    ]
  end

  def application do
    [
      extra_applications: [:logger, :inets, :ssl],
      mod: {PrismaticCrawler.Application, []}
    ]
  end

  defp deps do
    [
      {:prismatic_core, in_umbrella: true},
      # HTTP client with connection pooling
      {:finch, "~> 0.18"},

      # HTML parsing
      {:floki, "~> 0.36"},

      # JSON handling
      {:jason, "~> 1.4"},

      # State management and persistence
      {:ets, "~> 0.9"},

      # Rate limiting
      {:ex_rated, "~> 2.1"},

      # Retry logic
      {:retry, "~> 0.18"},

      # Async processing
      {:broadway, "~> 1.0"},

      # GenStage for backpressure
      {:gen_stage, "~> 1.2"},

      # Flow for parallel processing
      {:flow, "~> 1.2"},

      # Oban for background jobs
      {:oban, "~> 2.17"},

      # Telemetry
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},

      # Storage integration
      {:prismatic_storage, in_umbrella: true},

      # LLM integration for intelligent extraction
      # TEMP DISABLED: Circular dependency with prismatic_web
      # {:prismatic_web, in_umbrella: true},

      # Testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end
end
