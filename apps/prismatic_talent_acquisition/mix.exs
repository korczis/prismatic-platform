defmodule PrismaticTalentAcquisition.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_talent_acquisition,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      elixirc_paths: elixirc_paths(Mix.env()),
      compilers: Mix.compilers(),
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ],
      dialyzer: [
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix, :ex_unit]
      ],
      docs: [
        main: "PrismaticTalentAcquisition",
        extras: ["README.md", "CLAUDE.md"],
        groups_for_modules: [
          "Core": [
            PrismaticTalentAcquisition,
            PrismaticTalentAcquisition.TalentIntelligence,
            PrismaticTalentAcquisition.CandidateDiscovery,
            PrismaticTalentAcquisition.AssessmentEngine
          ],
          "Pipeline Management": [
            PrismaticTalentAcquisition.PipelineManager,
            PrismaticTalentAcquisition.RetentionPredictor
          ],
          "Compliance & Monitoring": [
            PrismaticTalentAcquisition.BiasMonitor,
            PrismaticTalentAcquisition.ComplianceEngine
          ]
        ]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {PrismaticTalentAcquisition.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Umbrella dependencies
      {:prismatic_competitive_intelligence, in_umbrella: true},
      {:ai_drift, in_umbrella: true},
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_storage_ecto, in_umbrella: true},
      {:prismatic_storage_ets, in_umbrella: true},

      # Core dependencies
      {:jason, "~> 1.4"},
      {:tesla, "~> 1.12"},
      {:hackney, "~> 1.20"},
      {:timex, "~> 3.7"},

      # Data processing
      {:nx, "~> 0.7"},
      {:scholar, "~> 0.3"},
      {:explorer, "~> 0.8"},

      # Validation and schemas
      {:ecto, "~> 3.11"},
      {:ecto_sql, "~> 3.11"},
      {:postgrex, "~> 0.17"},

      # HTTP and APIs
      {:req, "~> 0.4"},
      {:finch, "~> 0.18"},

      # Caching and performance
      {:cachex, "~> 3.6"},
      {:nebulex, "~> 2.5"},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 1.0", only: :test},
      {:mox, "~> 1.1", only: :test},
      {:benchee, "~> 1.3", only: :dev},

      # Telemetry and monitoring
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},
      {:phoenix_pubsub, "~> 2.1"}
    ]
  end

  defp aliases do
    [
      # Standard aliases
      setup: ["deps.get", "ecto.setup"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],

      # Quality aliases
      quality: [
        "format --check-formatted",
        "compile --warnings-as-errors",
        "credo --strict",
        "dialyzer",
        "test --cover"
      ],

      # Talent acquisition specific aliases
      "talent.discover": ["run -e 'PrismaticTalentAcquisition.CLI.discover()'"],
      "talent.assess": ["run -e 'PrismaticTalentAcquisition.CLI.assess()'"],
      "talent.forecast": ["run -e 'PrismaticTalentAcquisition.CLI.forecast()'"],
      "talent.retention": ["run -e 'PrismaticTalentAcquisition.CLI.retention_analysis()'"],
      "talent.dashboard": ["run -e 'PrismaticTalentAcquisition.CLI.dashboard()'"],

      # Intelligence aliases
      "intel.market": ["run -e 'PrismaticTalentAcquisition.TalentIntelligence.CLI.market_analysis()'"],
      "intel.competitive": ["run -e 'PrismaticTalentAcquisition.TalentIntelligence.CLI.competitive_analysis()'"],
      "intel.trends": ["run -e 'PrismaticTalentAcquisition.TalentIntelligence.CLI.trend_analysis()'"],

      # Bias monitoring aliases
      "bias.check": ["run -e 'PrismaticTalentAcquisition.BiasMonitor.CLI.check_bias()'"],
      "bias.report": ["run -e 'PrismaticTalentAcquisition.BiasMonitor.CLI.generate_report()'"],
      "bias.audit": ["run -e 'PrismaticTalentAcquisition.BiasMonitor.CLI.audit_system()'"]
    ]
  end
end