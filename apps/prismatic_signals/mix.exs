defmodule PrismaticSignals.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_signals,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      elixirc_paths: elixirc_paths(Mix.env()),
      test_coverage: [tool: ExCoveralls]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticSignals.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:phoenix_pubsub, "~> 2.1"},
      {:telemetry, "~> 1.0"},
      {:telemetry_metrics, "~> 1.0"},
      {:jason, "~> 1.4"},
      {:circular_buffer, "~> 1.0"},
      {:statistics, "~> 0.6"},
      # Platform dependencies
      {:prismatic_bifurcation, in_umbrella: true},
      {:prismatic_blackboard, in_umbrella: true},
      {:prismatic_telemetry, in_umbrella: true},
      # Test dependencies
      {:ex_machina, "~> 2.8", only: [:test]},
      {:excoveralls, "~> 0.18", only: [:test]},
      {:stream_data, "~> 1.2", only: [:test, :dev]}
    ]
  end
end
