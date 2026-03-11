defmodule PrismaticAiEvolution.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_ai_evolution,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.15",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ],

      # Documentation
      name: "Prismatic AI Evolution",
      docs: [
        main: "PrismaticAiEvolution",
        extras: ["README.md", "CHANGELOG.md"],
        groups_for_modules: [
          "Core AI System": [
            PrismaticAiEvolution.Core.LanguageModel,
            PrismaticAiEvolution.Core.PatternAnalyzer,
            PrismaticAiEvolution.Core.TypeInferenceEngine,
            PrismaticAiEvolution.Core.QualityPredictor
          ],
          "Code Generation": [
            PrismaticAiEvolution.CodeGeneration.TemplateEngine,
            PrismaticAiEvolution.CodeGeneration.NaturalLanguageProcessor,
            PrismaticAiEvolution.CodeGeneration.RefactoringEngine
          ],
          "Testing Framework": [
            PrismaticAiEvolution.Testing.TestGenerator,
            PrismaticAiEvolution.Testing.PropertyTester,
            PrismaticAiEvolution.Testing.CoverageOptimizer
          ],
          "Optimization Engine": [
            PrismaticAiEvolution.Optimization.PerformanceAnalyzer,
            PrismaticAiEvolution.Optimization.ArchitectureOptimizer,
            PrismaticAiEvolution.Optimization.ResourceOptimizer
          ]
        ]
      ],

      # Package information
      description: "AI-Enhanced Platform Evolution for Prismatic Platform",
      package: [
        licenses: ["GHL"],
        links: %{"GitHub" => "https://github.com/korczis/prismatic-platform"}
      ],

      # Dialyzer configuration
      dialyzer: [
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix, :ex_unit],
        flags: [:unmatched_returns, :error_handling, :race_conditions, :no_opaque]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto, :ssl, :inets],
      mod: {PrismaticAiEvolution.Application, []}
    ]
  end

  defp deps do
    [
      # Core dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},
      {:finch, "~> 0.16"},

      # AI and ML libraries
      {:bumblebee, "~> 0.4", optional: true},
      {:nx, "~> 0.6", optional: true},
      {:exla, "~> 0.6", optional: true},

      # Code analysis and manipulation
      {:sourceror, "~> 0.14"},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:makeup_elixir, "~> 1.0", only: :dev, runtime: false},

      # Testing and development
      {:stream_data, "~> 0.6", only: [:test, :dev]},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:excoveralls, "~> 0.18", only: :test},

      # Umbrella dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_telemetry, in_umbrella: true}
    ]
  end

  defp aliases do
    [
      # Quality and testing
      quality: ["format --check-formatted", "credo", "dialyzer", "test"],
      "quality.fix": ["format", "credo --strict"],
      test: ["test --trace"],
      "test.watch": ["test.watch --trace"],
      "test.coverage": ["coveralls"],
      "test.coverage.html": ["coveralls.html"],

      # AI specific tasks
      "ai.analyze": ["run -e \"PrismaticAiEvolution.analyze_platform_enhancement('.')\""],
      "ai.infer_types": ["run -e \"PrismaticAiEvolution.run_type_inference_analysis()\""],
      "ai.generate_tests": ["run -e \"PrismaticAiEvolution.run_autonomous_testing()\""],
      "ai.optimize": ["run -e \"PrismaticAiEvolution.run_optimization_analysis()\""],

      # Development helpers
      "ai.health": ["run -e \"PrismaticAiEvolution.Core.LanguageModel.health_check()\""],
      "ai.config": ["run -e \"PrismaticAiEvolution.Config.Manager.get_ai_config()\""],
      "ai.stats": ["run -e \"PrismaticAiEvolution.Telemetry.Server.get_stats()\""]
    ]
  end
end