defmodule PrismaticInfluence.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/korczis/prismatic-platform"

  def project do
    [
      app: :prismatic_influence,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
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
      docs: docs(),
      name: "PrismaticInfluence",
      description: "Influence Optimization Core - Measurement and Detection (NOT Optimization)",
      package: package()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticInfluence.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Internal dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_bifurcation, in_umbrella: true},
      {:prismatic_dark, in_umbrella: true},
      {:prismatic_narrative, in_umbrella: true},
      {:prismatic_blackboard, in_umbrella: true},
      {:prismatic_deduction, in_umbrella: true},
      {:prismatic_audit, in_umbrella: true},

      # Dev/Test dependencies
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:stream_data, "~> 1.1", only: [:dev, :test]},
      {:excoveralls, "~> 0.18", only: :test}
    ]
  end

  defp aliases do
    [
      # NMND: Coverage enforcement aliases
"test.coverage": ["coveralls.html --warnings-as-errors"],
"test.coverage.detail": ["coveralls.detail --warnings-as-errors"],
"test.enforce": ["test --cover --warnings-as-errors", "coveralls"],

      test: ["test --trace"]
    ]
  end

  defp docs do
    [
      main: "PrismaticInfluence",
      source_url: @source_url,
      extras: ["README.md", "CLAUDE.md"]
    ]
  end

  defp package do
    [
      licenses: ["Proprietary"],
      links: %{"GitHub" => @source_url}
    ]
  end
end
