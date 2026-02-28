defmodule PrismaticGlobal.MixProject do
  use Mix.Project

  @version "1.0.0"
  @description "OMEGA ECHO SQUAD - Global Market Expansion Platform"

  def project do
    [
      app: :prismatic_global,
      version: @version,
      description: @description,
      elixir: "~> 1.19",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),

      # Testing
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix, :ex_unit],
        flags: [:error_handling, :race_conditions, :underspecs, :unknown]
      ],

      # Documentation
      name: "Prismatic Global",
      source_url: "https://github.com/korczis/prismatic-platform",
      homepage_url: "https://prismatic.app",
      docs: [
        main: "PrismaticGlobal",
        extras: ["README.md", "CLAUDE.md"],
        groups_for_modules: [
          "Core Platform": [
            PrismaticGlobal,
            PrismaticGlobal.Application
          ],
          "Deployment Orchestration": [
            PrismaticGlobal.DeploymentOrchestrator,
            PrismaticGlobal.DeploymentOrchestrator.InfrastructureProvisioner,
            PrismaticGlobal.DeploymentOrchestrator.ComplianceConfigurator,
            PrismaticGlobal.DeploymentOrchestrator.CulturalLocalizer,
            PrismaticGlobal.DeploymentOrchestrator.PartnershipIntegrator,
            PrismaticGlobal.DeploymentOrchestrator.HealthValidator
          ],
          "Partnership Management": [
            PrismaticGlobal.PartnershipsManager,
            PrismaticGlobal.PartnershipsManager.EvaluationEngine,
            PrismaticGlobal.PartnershipsManager.OnboardingPipeline,
            PrismaticGlobal.PartnershipsManager.IntegrationManager,
            PrismaticGlobal.PartnershipsManager.PerformanceMonitor
          ],
          "Global Support": [
            PrismaticGlobal.SupportInfrastructure,
            PrismaticGlobal.SupportInfrastructure.ZoneManager,
            PrismaticGlobal.SupportInfrastructure.SingularityAssistant,
            PrismaticGlobal.SupportInfrastructure.HandoffOrchestrator,
            PrismaticGlobal.SupportInfrastructure.PerformanceMonitor,
            PrismaticGlobal.SupportInfrastructure.KnowledgeBase,
            PrismaticGlobal.SupportInfrastructure.EscalationEngine
          ],
          "Compliance Orchestration": [
            PrismaticGlobal.ComplianceOrchestrator,
            PrismaticGlobal.ComplianceOrchestrator.GDPR,
            PrismaticGlobal.ComplianceOrchestrator.NIS2,
            PrismaticGlobal.ComplianceOrchestrator.CCPA,
            PrismaticGlobal.ComplianceOrchestrator.PDPA,
            PrismaticGlobal.ComplianceOrchestrator.AdaptiveEngine
          ],
          "Market Intelligence": [
            PrismaticGlobal.MarketIntelligence,
            PrismaticGlobal.MarketIntelligence.CompetitiveAnalysis,
            PrismaticGlobal.MarketIntelligence.OpportunityScanner,
            PrismaticGlobal.MarketIntelligence.TrendAnalyzer
          ],
          "Cultural Adaptation": [
            PrismaticGlobal.CulturalAdapter,
            PrismaticGlobal.CulturalAdapter.Localization,
            PrismaticGlobal.CulturalAdapter.CommunicationStyler,
            PrismaticGlobal.CulturalAdapter.BusinessProtocols
          ],
          "Revenue Optimization": [
            PrismaticGlobal.RevenueOptimizer,
            PrismaticGlobal.RevenueOptimizer.ForecastEngine,
            PrismaticGlobal.RevenueOptimizer.PricingStrategy,
            PrismaticGlobal.RevenueOptimizer.PerformanceAnalyzer
          ]
        ]
      ]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test,
        "coveralls.cobertura": :test
      ]
    ]
  end

  def application do
    [
      mod: {PrismaticGlobal.Application, []},
      extra_applications: [
        :logger,
        :runtime_tools,
        :ssl,
        :inets,
        :crypto,
        :public_key
      ],
      registered: [
        PrismaticGlobal.DeploymentOrchestrator,
        PrismaticGlobal.PartnershipsManager,
        PrismaticGlobal.SupportInfrastructure,
        PrismaticGlobal.ComplianceOrchestrator,
        PrismaticGlobal.MarketIntelligence,
        PrismaticGlobal.CulturalAdapter,
        PrismaticGlobal.RevenueOptimizer
      ]
    ]
  end

  defp deps do
    [
      # Core dependencies
      {:jason, "~> 1.4"},
      {:tesla, "~> 1.11"},
      {:finch, "~> 0.18"},

      # Date/time handling
      {:timex, "~> 3.7"},
      {:tzdata, "~> 1.1"},

      # Caching and performance
      {:cachex, "~> 3.6"},
      {:nebulex, "~> 2.6"},

      # Metrics and monitoring
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.1"},

      # Testing
      {:ex_machina, "~> 2.8", only: [:test]},
      {:mox, "~> 1.1", only: [:test]},
      {:bypass, "~> 2.1", only: [:test]},
      {:excoveralls, "~> 0.18", only: [:test]},
      {:stream_data, "~> 1.1", only: [:test, :dev]},

      # Development
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.34", only: [:dev], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},

      # Platform dependencies
      {:prismatic, in_umbrella: true},
      {:prismatic_web, in_umbrella: true},
      {:prismatic_perimeter, in_umbrella: true},
      {:prismatic_academy, in_umbrella: true},
      {:prismatic_api, in_umbrella: true},
      {:prismatic_osint_core, in_umbrella: true}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      quality: [
        "compile --warnings-as-errors",
        "format --check-formatted",
        "deps.unlock --check-unused",
        "credo --strict",
        "dialyzer"
      ],
      test: ["test"],
      "test.coverage": ["coveralls.html"],
      docs: ["docs"]
    ]
  end
end