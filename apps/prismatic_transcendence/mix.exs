defmodule PrismaticTranscendence.MixProject do
  use Mix.Project

  @version "2.0.0"
  @description "L4 Transcendence Engine + OMEGA KILO Market Intelligence - COSMIC CLEARANCE Authority"

  def project do
    [
      app: :prismatic_transcendence,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: @description,
      package: package(),
      docs: docs(),
      aliases: aliases(),
      cli: cli(),
      test_coverage: test_coverage(),

      # Compilation
      elixirc_paths: elixirc_paths(Mix.env()),
      compilers: Mix.compilers(),

      # Quality & Analysis
      dialyzer: dialyzer(),
      test_coverage: [tool: ExCoveralls]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {PrismaticTranscendence.Application, []}
    ]
  end

  defp deps do
    [
      # Core dependencies
      {:phoenix_pubsub, "~> 2.1"},
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},

      # Platform integration
      {:prismatic_storage_core, in_umbrella: true},

      # Development & Testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.18", only: :test},

      # Property-based testing for L4 transcendence
      {:stream_data, "~> 1.2", only: [:dev, :test]}
    ]
  end

  defp package do
    [
      name: "prismatic_transcendence",
      description: @description,
      licenses: ["PROPRIETARY"],
      maintainers: ["ARCHER SUPREME"],
      links: %{
        "Platform" => "https://github.com/korczis/prismatic-platform",
        "Documentation" => "https://korczis.github.io/prismatic-platform/prismatic_transcendence"
      },
      files: ~w[lib .formatter.exs mix.exs README* CHANGELOG*]
    ]
  end

  defp docs do
    [
      name: "PrismaticTranscendence",
      source_ref: "v#{@version}",
      main: "PrismaticTranscendence",
      logo: "assets/logo.png",
      extra_section: "GUIDES",
      extras: [
        "guides/l4-transcendence-guide.md",
        "guides/quality-paradigm-evolution.md",
        "guides/temporal-coherence-analysis.md",
        "guides/semantic-entropy-calculation.md",
        "guides/anticipation-engine.md"
      ],
      groups_for_extras: [
        "L4 Transcendence": ~r/guides\/l4-.*/,
        "Quality Evolution": ~r/guides\/quality-.*/,
        "Analysis Engines": ~r/guides\/(temporal|semantic|anticipation).*/
      ],
      groups_for_modules: [
        "Core Engine": [
          PrismaticTranscendence,
          PrismaticTranscendence.QualityParadigmEvolver,
          PrismaticTranscendence.Application
        ],
        "Analysis Engines": [
          PrismaticTranscendence.TemporalCoherenceAnalyzer,
          PrismaticTranscendence.SemanticEntropyCalculator,
          PrismaticTranscendence.AnticipationEngine
        ],
        "OMEGA KILO Market Intelligence": [
          PrismaticTranscendence.MarketIntelligenceTranscendence
        ],
        "Support Modules": [
          PrismaticTranscendence.QualityDimensionDiscovery,
          PrismaticTranscendence.TelemetrySupervisor
        ]
      ]
    ]
  end

  defp aliases do
    [
      # Development
      "dev.setup": ["deps.get", "compile"],
      "dev.reset": ["deps.clean --all", "clean", "dev.setup"],

      # Quality & Testing
      "quality.check": ["format --check-formatted", "credo --strict", "dialyzer"],
      "quality.fix": ["format", "credo suggest"],
      "test.full": ["test", "quality.check", "docs"],
      "test.coverage": ["coveralls.html"],

      # L4 Transcendence specific
      "transcendence.start": ["run -e PrismaticTranscendence.QualityParadigmEvolver.start_link()"],
      "transcendence.status": [
        "run -e PrismaticTranscendence.get_comprehensive_transcendence_status() |> IO.inspect()"
      ],
      "transcendence.evolve": [
        "run -e PrismaticTranscendence.QualityParadigmEvolver.discover_dimensions() |> IO.inspect()"
      ],

      # OMEGA KILO Market Intelligence
      "transcendence.market": ["transcendence.market"],
      "market.deploy": ["transcendence.market deploy"],
      "market.forecast": ["transcendence.market forecast"],
      "market.supremacy": ["transcendence.market supremacy"],
      "market.status": ["transcendence.market status"]
    ]
  end

  defp cli do
    [
      preferred_envs: [
        "quality.check": :test,
        "quality.fix": :dev,
        "test.full": :test,
        "test.coverage": :test,
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test,
        "coveralls.lcov": :test
      ]
    ]
  end

  defp test_coverage do
    [
      tool: ExCoveralls,
      minimum_coverage: 85,
      refuse: [:test],
      ignore_modules: [
        ~r/\.Application$/,
        ~r/\.TelemetrySupervisor$/
      ]
    ]
  end

  defp dialyzer do
    [
      plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
      plt_add_deps: :app_tree,
      flags: [:error_handling, :race_conditions, :underspecs, :unknown, :unmatched_returns]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]
end
