defmodule PrismaticCer.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_cer,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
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
      name: "Prismatic CER",
      description: """
      Critical Entity Resilience (CER) Compliance Platform for Czech critical infrastructure operators.
      Enables compliance with Law 266/2025 Sb. (critical infrastructure) and Law 264/2025 Sb. (cybersecurity).
      """,
      docs: [
        main: "PrismaticCer",
        extras: ["README.md", "CLAUDE.md"]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {PrismaticCer.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Umbrella dependencies - Czech OSINT sources
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_osint_sources, in_umbrella: true},
      {:prismatic_osint_czech_legal, in_umbrella: true},
      {:prismatic_czech_courts, in_umbrella: true},
      {:prismatic_storage, in_umbrella: true},
      {:prismatic_storage_ets, in_umbrella: true},
      {:prismatic_storage_ecto, in_umbrella: true},

      # HTTP client
      {:req, "~> 0.5"},
      {:floki, "~> 0.36"},

      # JSON processing
      {:jason, "~> 1.4"},

      # Decimal for financial calculations
      {:decimal, "~> 3.1"},

      # Background job processing
      {:oban, "~> 2.17"},

      # Flow for parallel processing
      {:flow, "~> 1.2"},

      # Telemetry for monitoring
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},

      # Date/time handling
      {:timex, "~> 3.7"},

      # UUID generation (using existing uuid library)
      {:uuid, "~> 1.1"},

      # CSV parsing for batch operations
      {:nimble_csv, "~> 1.2"},

      # PDF generation (Chrome-based, supports UTF-8/Czech characters)
      {:chromic_pdf, "~> 1.17"},

      # Testing
      {:ex_machina, "~> 2.7", only: :test},
      {:mox, "~> 1.1", only: :test},

      # Benchmarking
      {:benchee, "~> 1.3", only: [:dev, :test]},
      {:benchee_html, "~> 1.0", only: [:dev, :test]},
      {:benchee_json, "~> 1.0", only: [:dev, :test]}
    ]
  end

  defp aliases do
    [
      # NMND: Coverage enforcement aliases
      "test.coverage": ["coveralls.html --warnings-as-errors"],
      "test.coverage.detail": ["coveralls.detail --warnings-as-errors"],
      "test.enforce": ["test --cover --warnings-as-errors", "coveralls"],
      setup: ["deps.get"],
      test: ["test"]
    ]
  end
end
