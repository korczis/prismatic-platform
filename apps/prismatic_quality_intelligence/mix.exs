defmodule PrismaticQualityIntelligence.MixProject do
  @moduledoc """
  Mix project configuration for Prismatic Quality Intelligence.

  Self-evolving, self-healing quality system with 3NL integration.
  """

  use Mix.Project

  def project do
    [
      app: :prismatic_quality_intelligence,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      docs: docs(),
      package: package(),
      aliases: aliases(),
      test_coverage: [tool: ExCoveralls]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto, :public_key, :ssl],
      mod: {PrismaticQualityIntelligence.Application, []}
    ]
  end

  defp deps do
    [
      # Core dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.0"},
      {:req, "~> 0.5", optional: true},

      # Quality and analysis
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},

      # Prismatic platform dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_3nl, in_umbrella: true},
      {:prismatic_safety, in_umbrella: true},

      # Test dependencies
      {:excoveralls, "~> 0.18", only: :test},
      {:mox, "~> 1.1", only: :test}
    ]
  end

  defp docs do
    [
      name: "Prismatic Quality Intelligence",
      source_url: "https://gitlab.com/korczis/prismatic-platform",
      homepage_url: "https://gitlab.com/korczis/prismatic-platform",
      main: "readme",
      extras: ["README.md", "CHANGELOG.md"],
      groups_for_modules: [
        "Core System": [
          PrismaticQualityIntelligence,
          PrismaticQualityIntelligence.Application
        ],
        "3NL Intelligence": [
          PrismaticQualityIntelligence.ThreeNLCore,
          PrismaticQualityIntelligence.L1Logic,
          PrismaticQualityIntelligence.L2Neural,
          PrismaticQualityIntelligence.L3Linguistic
        ],
        "Evolution & Healing": [
          PrismaticQualityIntelligence.EvolutionEngine,
          PrismaticQualityIntelligence.HealingEngine,
          PrismaticQualityIntelligence.GeneticAlgorithm
        ],
        "GitLab Integration": [
          PrismaticQualityIntelligence.GitLabSync,
          PrismaticQualityIntelligence.IssueManager,
          PrismaticQualityIntelligence.MRMonitor
        ],
        "Predictive Analysis": [
          PrismaticQualityIntelligence.PredictiveAnalyzer,
          PrismaticQualityIntelligence.PatternRecognizer,
          PrismaticQualityIntelligence.TrendAnalyzer
        ]
      ]
    ]
  end

  defp package do
    [
      description: "Self-evolving quality intelligence system with 3NL integration",
      licenses: ["MIT"],
      links: %{"GitLab" => "https://gitlab.com/korczis/prismatic-platform"}
    ]
  end

  defp aliases do
    [
      test: ["test --color"],
      "test.watch": ["test.watch --color"],
      quality: ["format", "credo --strict", "dialyzer"],
      "quality.ci": ["format --check-formatted", "credo --strict", "dialyzer", "test --cover"]
    ]
  end
end
