defmodule PrismaticInnovationPipeline.MixProject do
  use Mix.Project

  @version "1.0.0"

  def project do
    [
      app: :prismatic_innovation_pipeline,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),

      # Documentation
      name: "Prismatic Innovation Pipeline",
      source_url: "https://github.com/korczis/prismatic-platform",
      homepage_url: "https://korczis.github.io/prismatic-promo",
      description: description(),
      package: package(),
      docs: docs(),

      # Testing
      test_coverage: [tool: ExCoveralls],

      # Dialyzer
      dialyzer: [
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix, :ex_unit],
        flags: [:error_handling, :race_conditions, :underspecs]
      ],

      # Compilation
      elixirc_options: [warnings_as_errors: true]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test,
        "test.watch": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticInnovationPipeline.Application, []}
    ]
  end

  defp description do
    """
    OMEGA JULIET SQUAD - Innovation Pipeline Singularity

    Autonomous research and development framework exceeding human research capacity.
    Provides continuous breakthrough innovation pipeline with self-improving capabilities
    that transcend traditional R&D limitations.

    Core capabilities:
    - Autonomous Research Engine with self-direction
    - Breakthrough Detection System for industry-defining opportunities
    - Predictive Technology Trends with 12+ month forecasting
    - Self-Improving Innovation Acceleration with recursive enhancement
    - Continuous Pipeline Management for breakthrough development
    """
  end

  defp package do
    [
      name: "prismatic_innovation_pipeline",
      files: ~w(lib .formatter.exs mix.exs README* LICENSE* CHANGELOG*),
      licenses: ["GHL"],
      links: %{
        "GitHub" => "https://github.com/korczis/prismatic-platform",
        "GitLab" => "https://gitlab.com/korczis/prismatic-platform"
      },
      maintainers: ["Tomáš Korcak <korczis@gmail.com>"]
    ]
  end

  defp docs do
    [
      main: "PrismaticInnovationPipeline",
      logo: "assets/logo.png",
      extras: extras(),
      groups_for_modules: groups_for_modules(),
      groups_for_extras: groups_for_extras(),
      source_ref: "main",
      source_url_pattern: "https://github.com/korczis/prismatic-platform/blob/main/apps/prismatic_innovation_pipeline/%{path}#L%{line}"
    ]
  end

  defp extras do
    [
      "README.md",
      "CLAUDE.md",
      "CHANGELOG.md"
    ]
  end

  defp groups_for_modules do
    [
      "Core Pipeline": [
        PrismaticInnovationPipeline,
        PrismaticInnovationPipeline.Application
      ],
      "Research Engine": [
        PrismaticInnovationPipeline.ResearchEngine,
        PrismaticInnovationPipeline.ResearchEngine.HypothesisGenerator,
        PrismaticInnovationPipeline.ResearchEngine.ExperimentalDesigner,
        PrismaticInnovationPipeline.ResearchEngine.BreakthroughAnalyzer,
        PrismaticInnovationPipeline.ResearchEngine.CrossDomainSynthesizer,
        PrismaticInnovationPipeline.ResearchEngine.AutonomousDirector
      ],
      "Breakthrough Detection": [
        PrismaticInnovationPipeline.BreakthroughDetector,
        PrismaticInnovationPipeline.BreakthroughDetector.ConvergenceAnalyzer,
        PrismaticInnovationPipeline.BreakthroughDetector.ParadigmShiftDetector,
        PrismaticInnovationPipeline.BreakthroughDetector.MarketDisruptionForecaster,
        PrismaticInnovationPipeline.BreakthroughDetector.PatternMatcher,
        PrismaticInnovationPipeline.BreakthroughDetector.TranscendenceMapper
      ],
      "Trend Prediction": [
        PrismaticInnovationPipeline.TrendPredictor,
        PrismaticInnovationPipeline.TrendPredictor.TimeSeriesAnalyzer,
        PrismaticInnovationPipeline.TrendPredictor.MarketSignalProcessor,
        PrismaticInnovationPipeline.TrendPredictor.PatentTrajectoryAnalyzer,
        PrismaticInnovationPipeline.TrendPredictor.InvestmentFlowTracker,
        PrismaticInnovationPipeline.TrendPredictor.ConsumerSentimentModeler,
        PrismaticInnovationPipeline.TrendPredictor.TrendSynthesizer
      ],
      "Acceleration Core": [
        PrismaticInnovationPipeline.AccelerationCore,
        PrismaticInnovationPipeline.AccelerationCore.RecursiveImprover,
        PrismaticInnovationPipeline.AccelerationCore.VelocityAmplifier,
        PrismaticInnovationPipeline.AccelerationCore.TranscendenceAccelerator,
        PrismaticInnovationPipeline.AccelerationCore.BreakthroughSynthesizer,
        PrismaticInnovationPipeline.AccelerationCore.AutonomousOptimizer
      ],
      "Pipeline Management": [
        PrismaticInnovationPipeline.PipelineManager,
        PrismaticInnovationPipeline.SynthesisEngine,
        PrismaticInnovationPipeline.DeploymentOrchestrator
      ]
    ]
  end

  defp groups_for_extras do
    [
      "Overview": ~r/README/,
      "Development": ~r/CLAUDE/,
      "History": ~r/CHANGELOG/
    ]
  end

  defp deps do
    [
      # Internal umbrella dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_competitive_intelligence, in_umbrella: true},
      {:prismatic_detection_engine, in_umbrella: true},
      {:prismatic_safety, in_umbrella: true},

      # Core dependencies
      {:jason, "~> 1.4"},
      {:decimal, "~> 2.1"},
      {:telemetry, "~> 1.2"},

      # HTTP and external integrations
      {:tesla, "~> 1.8"},
      {:hackney, "~> 1.20"},

      # Machine learning and data processing
      {:nx, "~> 0.6"},
      {:scholar, "~> 0.3"},
      {:explorer, "~> 0.8"},
      {:flow, "~> 1.2"},

      # Time handling
      {:timex, "~> 3.7"},

      # Caching and performance
      {:cachex, "~> 3.6"},
      {:con_cache, "~> 1.0"},

      # Development dependencies
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},

      # Testing dependencies
      {:ex_machina, "~> 2.7", only: :test},
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:mix_test_watch, "~> 1.0", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      # Quality checks
      quality: [
        "format --check-formatted",
        "deps.audit",
        "compile --warnings-as-errors --force",
        "credo --strict",
        "dialyzer",
        "test --cover"
      ],

      # Innovation pipeline commands
      "innovation.init": ["run -e 'PrismaticInnovationPipeline.initialize_pipeline()'"],
      "innovation.research": ["run -e 'PrismaticInnovationPipeline.execute_research_cycle()'"],
      "innovation.breakthrough": ["run -e 'PrismaticInnovationPipeline.identify_breakthroughs()'"],
      "innovation.trends": ["run -e 'PrismaticInnovationPipeline.predict_technology_trends()'"],
      "innovation.accelerate": ["run -e 'PrismaticInnovationPipeline.accelerate_innovation()'"],
      "innovation.status": ["run -e 'PrismaticInnovationPipeline.pipeline_status() |> IO.inspect()'"],

      # Development helpers
      "dev.reset": ["deps.get", "compile", "test"],
      "dev.check": ["quality"],
      "test.watch": ["test.watch --stale"]
    ]
  end
end