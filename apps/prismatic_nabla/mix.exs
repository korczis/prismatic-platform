defmodule PrismaticNabla.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_nabla,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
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
      ],
      docs: docs(),
      description: description()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticNabla.Application, []}
    ]
  end

  defp deps do
    [
      {:jason, "~> 1.4"},
      {:uuid, "~> 1.1"},
      {:phoenix_pubsub, "~> 2.1"},
      {:prismatic_storage_core, in_umbrella: true}
    ]
  end

  defp docs do
    [
      main: "PrismaticNabla",
      extras: ["README.md"]
    ]
  end

  defp description do
    """
    NABLA Epistemic Engine - Execution-Bound Epistemic System for Prismatic Platform.

    Implements the 3-Level Deep Prompt architecture:
    - Level 0: Absolute Identity & Authority
    - Level 1: Epistemic Engine (Signals, Hypotheses, Evidence, Contradictions)
    - Level 2: Trinity Gate (3-layer resistance system)
    - Level 3: Execution Output & Discipline
    """
  end
end
