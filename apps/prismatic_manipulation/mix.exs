defmodule PrismaticManipulation.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_manipulation,
      version: "0.1.0",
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
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticManipulation.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Umbrella dependencies
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_bifurcation, in_umbrella: true},
      {:prismatic_safety, in_umbrella: true},
      {:prismatic_agents, in_umbrella: true},

      # JSON handling
      {:jason, "~> 1.4"},

      # Telemetry
      {:telemetry, "~> 1.2"},

      # Testing
      {:stream_data, "~> 1.0", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test},

      # Documentation
      {:ex_doc, "~> 0.31", only: :dev, runtime: false}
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
      main: "PrismaticManipulation",
      extras: ["README.md", "CLAUDE.md"]
    ]
  end
end
