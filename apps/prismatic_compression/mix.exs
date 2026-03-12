defmodule PrismaticCompression.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_compression,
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
      ]
    ]
  end

  def application do
    [
      mod: {PrismaticCompression.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core utilities
      {:prismatic_core, in_umbrella: true},

      # JSON handling
      {:jason, "~> 1.2"},

      # Documentation and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test},
      {:benchee, "~> 1.3", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      # NMND: Coverage enforcement aliases
      "test.coverage": ["coveralls.html --warnings-as-errors"],
      "test.coverage.detail": ["coveralls.detail --warnings-as-errors"],
      "test.enforce": ["test --cover --warnings-as-errors", "coveralls"],
      setup: ["deps.get"],
      test: ["test"]
    ]
  end
end
