defmodule PrismaticDetectionEngine.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_detection_engine,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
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
      ]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticDetectionEngine.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Internal umbrella dependencies
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_osint_sources, in_umbrella: true},
      {:prismatic_osint_czech_legal, in_umbrella: true},
      {:prismatic_osint_eu_institutions, in_umbrella: true},
      {:prismatic_osint_business_financial, in_umbrella: true},
      {:prismatic_osint_social_media, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},

      # External dependencies
      {:decimal, "~> 2.1"},
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},
      # Machine learning for pattern detection
      {:nx, "~> 0.6"},
      # ML algorithms
      {:scholar, "~> 0.3"},
      # Data analysis
      {:explorer, "~> 0.10 or ~> 0.11"},
      # Parallel processing
      {:flow, "~> 1.2"},

      # Test and benchmark dependencies
      {:ex_machina, "~> 2.7", only: :test},
      {:benchee, "~> 1.0", only: [:dev, :test]},
      {:benchee_html, "~> 1.0", only: [:dev, :test]}
    ]
  end
end
