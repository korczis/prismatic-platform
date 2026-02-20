defmodule PrismaticNarrative.MixProject do
  use Mix.Project

  @version "0.1.0"
  @description "Narrative Execution Layer - Converts epistemic structures into long-term consistent narrative projections"

  def project do
    [
      app: :prismatic_narrative,
      version: @version,
      description: @description,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      docs: docs(),
      dialyzer: dialyzer(),
      test_coverage: [tool: ExCoveralls]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticNarrative.Application, []}
    ]
  end

  defp deps do
    [
      # Core platform dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_bifurcation, in_umbrella: true},
      {:prismatic_dark, in_umbrella: true},
      {:prismatic_evil, in_umbrella: true},
      {:prismatic_blackboard, in_umbrella: true},
      {:prismatic_deduction, in_umbrella: true},
      {:prismatic_traits, in_umbrella: true},

      # Serialization
      {:jason, "~> 1.4"},

      # Telemetry
      {:telemetry, "~> 1.0"},

      # Documentation and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 1.1", only: [:dev, :test]},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end

  defp docs do
    [
      name: "Prismatic Narrative",
      source_url: "https://gitlab.com/korczis/prismatic-platform",
      homepage_url: "https://prismatic-prod.fly.dev",
      main: "readme",
      extras: ["README.md", "CLAUDE.md"]
    ]
  end

  defp dialyzer do
    [
      plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
      flags: [:error_handling, :underspecs]
    ]
  end
end
