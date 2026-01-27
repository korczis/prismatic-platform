defmodule PrismaticOsintMonitoring.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_osint_monitoring,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      test_coverage: [tool: ExCoveralls],
      docs: [
        main: "PrismaticOsintMonitoring",
        extras: ["README.md", "CLAUDE.md"]
      ]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {PrismaticOsintMonitoring.Application, []}
    ]
  end

  defp deps do
    [
      # Umbrella dependencies
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_telemetry, in_umbrella: true},

      # Telemetry and Metrics
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.1"},
      {:telemetry_metrics_prometheus_core, "~> 1.2"},

      # OpenTelemetry for distributed tracing
      {:opentelemetry, "~> 1.4"},
      {:opentelemetry_api, "~> 1.3"},
      {:opentelemetry_exporter, "~> 1.7"},
      {:opentelemetry_telemetry, "~> 1.1"},

      # PagerDuty integration
      {:req, "~> 0.5"},
      {:jason, "~> 1.4"},

      # Web server for metrics endpoint
      {:plug, "~> 1.16"},
      {:plug_cowboy, "~> 2.7"},

      # Health checks
      {:phoenix_pubsub, "~> 2.1"},

      # Development and testing
      {:ex_doc, "~> 0.35", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:mox, "~> 1.2", only: :test}
    ]
  end

  defp aliases do
    [
      test: ["test --trace"],
      "quality.check": [
        "compile --warnings-as-errors",
        "format --check-formatted",
        "credo --strict",
        "dialyzer"
      ]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.html": :test
      ]
    ]
  end
end
