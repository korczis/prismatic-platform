defmodule PrismaticMonteCarlo.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_monte_carlo,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.html": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticMonteCarlo.Application, []}
    ]
  end

  defp deps do
    [
      # Core dependencies
      {:flow, "~> 1.2"},
      {:gen_stage, "~> 1.2"},
      {:phoenix_pubsub, "~> 2.1"},
      {:jason, "~> 1.4"},

      # Tensor/GPU acceleration (optional)
      {:nx, "~> 0.7", optional: true},
      {:exla, "~> 0.7", optional: true},
      {:axon, "~> 0.6", optional: true},

      # Testing
      {:stream_data, "~> 1.0", only: [:dev, :test]},
      {:excoveralls, "~> 0.18", only: :test},

      # Benchmarking
      {:benchee, "~> 1.0", only: [:dev, :test]},
      {:benchee_html, "~> 1.0", only: [:dev, :test]}
    ]
  end
end
