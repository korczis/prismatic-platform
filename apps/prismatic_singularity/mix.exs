defmodule PrismaticSingularity.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_singularity,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      docs: docs(),
      test_coverage: [tool: ExCoveralls]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.html": :test,
        "coveralls.json": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticSingularity.Application, []}
    ]
  end

  defp deps do
    [
      # Platform dependencies (in umbrella)
      {:prismatic, in_umbrella: true},
      {:prismatic_agents, in_umbrella: true},
      {:app_ai_metacognitive, in_umbrella: true},

      # External dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 1.1", only: [:dev, :test]}
    ]
  end

  defp docs do
    [
      name: "Prismatic Singularity",
      main: "readme",
      extras: ["README.md", "CLAUDE.md"],
      source_url: "https://github.com/korczis/prismatic-platform",
      homepage_url: "https://github.com/korczis/prismatic-platform",
      groups_for_modules: [
        "Core Systems": [
          PrismaticSingularity,
          PrismaticSingularity.AutonomousEvolution,
          PrismaticSingularity.PredictiveIntelligence,
          PrismaticSingularity.ConsciousnessOrchestrator
        ],
        "Supporting Systems": [
          PrismaticSingularity.Application,
          PrismaticSingularity.SingularityMetrics
        ]
      ]
    ]
  end
end