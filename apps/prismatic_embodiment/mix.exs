defmodule PrismaticEmbodiment.MixProject do
  use Mix.Project

  @version "0.1.0"
  @description "Community Embodiment Layer - Persistent presence, reputation accumulation, and implicit trust building"

  def project do
    [
      app: :prismatic_embodiment,
      version: @version,
      description: @description,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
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
      mod: {PrismaticEmbodiment.Application, []}
    ]
  end

  defp deps do
    [
      # Umbrella dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_dark, in_umbrella: true},
      {:prismatic_blackboard, in_umbrella: true},
      {:prismatic_traits, in_umbrella: true},
      {:prismatic_agents, in_umbrella: true},

      # Core dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.0"},
      {:uuid, "~> 1.1"},

      # Documentation and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:stream_data, "~> 1.1", only: [:test, :dev]}
    ]
  end

  defp docs do
    [
      name: "PrismaticEmbodiment",
      source_url: "https://github.com/korczis/prismatic-platform",
      homepage_url: "https://prismatic-prod.fly.dev",
      main: "readme",
      extras: ["README.md", "CLAUDE.md"]
    ]
  end

  defp dialyzer do
    [
      plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
      flags: [:error_handling, :race_conditions, :underspecs]
    ]
  end
end
