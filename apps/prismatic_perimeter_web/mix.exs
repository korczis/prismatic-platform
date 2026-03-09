defmodule PrismaticPerimeterWeb.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_perimeter_web,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "config/config.exs",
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
      description: "External Attack Surface Management Web Interface for Prismatic Platform",
      docs: [
        main: "PrismaticPerimeterWeb",
        extras: ["README.md", "CLAUDE.md"]
      ]
    ]
  end

  def application do
    mod =
      if System.get_env("STANDALONE") == "true" do
        {PrismaticPerimeterWeb.ApplicationStandalone, []}
      else
        {PrismaticPerimeterWeb.Application, []}
      end

    [
      extra_applications: [:logger, :runtime_tools],
      mod: mod
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Umbrella dependencies
      {:prismatic, in_umbrella: true, runtime: System.get_env("STANDALONE") != "true"},
      {:prismatic_perimeter_core, in_umbrella: true, runtime: System.get_env("STANDALONE") != "true"},
      {:prismatic_compliance, in_umbrella: true, runtime: System.get_env("STANDALONE") != "true"},
      {:prismatic_osint_sources, in_umbrella: true, runtime: System.get_env("STANDALONE") != "true"},
      {:prismatic_osint_network, in_umbrella: true, runtime: System.get_env("STANDALONE") != "true"},
      {:prismatic_storage_core, in_umbrella: true, runtime: System.get_env("STANDALONE") != "true"},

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
      {:excoveralls, "~> 0.18", only: :test},
      {:mox, "~> 1.0", only: :test},

      # Benchmarking
      {:benchee, "~> 1.0", only: [:dev, :test]},
      {:benchee_html, "~> 1.0", only: [:dev, :test]}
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
