defmodule PrismaticFinancialTranscendence.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_financial_transcendence,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      cli: cli(),
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix, :ex_unit],
        flags: [:error_handling, :race_conditions, :underspecs, :unknown]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticFinancialTranscendence.Application, []}
    ]
  end

  defp deps do
    [
      # Testing
      {:excoveralls, "~> 0.18", only: [:test]},
      {:ex_doc, "~> 0.34", only: [:dev], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},

      # Data processing
      {:jason, "~> 1.4"},
      {:decimal, "~> 2.1"},

      # Telemetry and monitoring
      {:telemetry, "~> 1.3"},
      {:telemetry_metrics, "~> 1.0"},

      # Prismatic platform dependencies
      {:prismatic_safety, in_umbrella: true},
      {:prismatic_quality_intelligence, in_umbrella: true}
    ]
  end

  defp aliases do
    [
      # Quality gates
      quality: [
        "format --check-formatted",
        "deps.unlock --check-unused",
        "compile --warnings-as-errors --force",
        "credo --strict",
        "dialyzer",
        "test --cover"
      ],

      # Testing
      test: ["test --cover --export-coverage default"],
      "test.watch": ["test.watch --cover"],

      # Analysis
      analyze: ["dialyzer", "credo --strict"]
    ]
  end

  defp cli do
    [
      preferred_envs: [
        test: :test,
        "test.watch": :test,
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test,
        dialyzer: :test
      ]
    ]
  end
end