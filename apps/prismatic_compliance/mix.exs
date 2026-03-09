defmodule PrismaticCompliance.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_compliance,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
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
      aliases: aliases(),
      docs: docs(),
      name: "PrismaticCompliance",
      description: "Compliance framework mapping for IR/PVM investigation results"
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticCompliance.Application, []}
    ]
  end

  defp deps do
    [
      # Umbrella dependencies (read-only integration)
      {:prismatic_ir_pvm, in_umbrella: true},
      {:prismatic, in_umbrella: true},

      # Required dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},

      # Testing dependencies
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test},
      {:mox, "~> 1.1", only: :test},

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
      main: "PrismaticCompliance",
      extras: ["README.md", "CLAUDE.md"]
    ]
  end
end
