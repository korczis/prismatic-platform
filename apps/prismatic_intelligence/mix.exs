defmodule PrismaticIntelligence.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_intelligence,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      docs: docs(),
      description: description()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticIntelligence.Application, []}
    ]
  end

  defp deps do
    [
      {:jason, "~> 1.4"},
      {:uuid, "~> 1.1"},
      {:phoenix_pubsub, "~> 2.1"},
      {:telemetry, "~> 1.0"},

      # Testing
      {:stream_data, "~> 1.0", only: [:dev, :test]},
      {:excoveralls, "~> 0.18", only: :test}
    ]
  end

  defp docs do
    [
      main: "PrismaticIntelligence",
      extras: ["README.md"]
    ]
  end

  defp description do
    """
    Intelligence Engine for Prismatic Platform.

    Unified decision-making, evaluation, and learning loop that transforms
    isolated orchestration components into an adaptive intelligence system.
    Integrates NABLA epistemic reasoning, Monte Carlo simulation, and
    agent performance tracking into a coherent decision pipeline.
    """
  end
end
