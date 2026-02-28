defmodule PrismaticPerimeterWeb.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_perimeter_web,
      version: "1.0.0",
      # Standalone non-umbrella paths
      config_path: "config/config.exs",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      description: "External Attack Surface Management Web Interface for Prismatic Platform (Standalone)",
      docs: [
        main: "PrismaticPerimeterWeb",
        extras: ["README.md", "CLAUDE.md"]
      ]
    ]
  end

  def application do
    # Full functionality mode with real database
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {PerimeterStandalone.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Umbrella dependencies (compile-time only, NOT started at runtime)
      # These are needed for compilation but ApplicationStandalone won't start them
      {:prismatic, path: "../apps/prismatic", runtime: false},
      {:prismatic_perimeter_core, path: "../apps/prismatic_perimeter_core", runtime: false},
      {:prismatic_compliance, path: "../apps/prismatic_compliance", runtime: false},
      {:prismatic_osint_sources, path: "../apps/prismatic_osint_sources", runtime: false},
      {:prismatic_osint_network, path: "../apps/prismatic_osint_network", runtime: false},
      {:prismatic_storage_core, path: "../apps/prismatic_storage_core", runtime: false},

      # Phoenix for standalone web server
      {:phoenix, "~> 1.8.3"},
      {:bandit, "~> 1.5"},

      # OpenAPI Documentation
      {:open_api_spex, "~> 3.12"},

      # CORS Support
      {:cors_plug, "~> 3.0"},

      # Telemetry
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},

      # JSON encoding
      {:jason, "~> 1.4"},

      # Database (Ecto)
      {:ecto_sql, "~> 3.12"},
      {:postgrex, "~> 0.19"},

      # HTTP client
      {:req, "~> 0.5"},

      # PDF generation
      {:chromic_pdf, "~> 1.15"},

      # Archive/compression
      {:zstream, "~> 0.6"},

      # Authentication/Security
      {:joken, "~> 2.6"},

      # Testing
      {:stream_data, "~> 1.0", only: [:test, :dev]},
      {:mox, "~> 1.0", only: :test},

      # Benchmarking
      {:benchee, "~> 1.0", only: [:dev, :test], runtime: false},
      {:benchee_html, "~> 1.0", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test"]
    ]
  end
end
