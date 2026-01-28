defmodule PrismaticBlackboard.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_blackboard,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      docs: docs(),
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test,
        "test.watch": :test
      ],
      dialyzer: dialyzer()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticBlackboard.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core dependencies
      {:telemetry, "~> 1.0"},
      {:jason, "~> 1.4"},
      {:phoenix_pubsub, "~> 2.1"},

      # Development and testing
      {:mix_test_watch, "~> 1.0", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.27", only: :dev, runtime: false},
      {:dialyxir, "~> 1.0", only: [:dev], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.10", only: :test},

      # In-umbrella dependencies
      {:prismatic_storage_core, in_umbrella: true}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test"],
      "test.watch": ["test.watch"],
      credo: ["credo --strict"],
      docs: ["docs"],
      dialyzer: ["dialyzer"]
    ]
  end

  defp docs do
    [
      main: "PrismaticBlackboard",
      source_ref: "v#{System.version()}",
      extra_section: "GUIDES",
      extras: extras(),
      groups_for_extras: groups_for_extras(),
      groups_for_modules: groups_for_modules()
    ]
  end

  defp extras do
    [
      "guides/overview.md",
      "guides/biological_memory.md",
      "guides/query_language.md",
      "guides/production_deployment.md",
      "docs/query_tutorial.md"
    ]
  end

  defp groups_for_extras do
    [
      "Getting Started": ~r/guides\/(overview|biological_memory)/,
      Features: ~r/guides\/(query_language)/,
      Deployment: ~r/guides\/(production_deployment)/
    ]
  end

  defp groups_for_modules do
    [
      "Core API": [
        PrismaticBlackboard,
        PrismaticBlackboard.Memory,
        PrismaticBlackboard.Query
      ],
      "Query System": [
        PrismaticBlackboard.Query.Language,
        PrismaticBlackboard.Query.Builder,
        PrismaticBlackboard.Query.Optimizer,
        PrismaticBlackboard.Query.Executor
      ],
      "Distributed": [
        PrismaticBlackboard.Distributed,
        PrismaticBlackboard.Coordination,
        PrismaticBlackboard.Persistence
      ],
      "Production Features": [
        PrismaticBlackboard.ProductionErrorHandling,
        PrismaticBlackboard.Telemetry,
        PrismaticBlackboard.HealthCheck,
        PrismaticBlackboard.Monitoring
      ],
      "Storage Layer": [
        PrismaticBlackboard.Storage.Memory,
        PrismaticBlackboard.Storage.Coordination,
        PrismaticBlackboard.Storage.Lifecycle
      ]
    ]
  end

  defp dialyzer do
    [
      plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
      plt_add_apps: [:mix, :ex_unit]
    ]
  end
end
