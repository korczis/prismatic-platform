defmodule PrismaticDd.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_dd,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [
        ignore_modules: [PrismaticDd.TestGenerators],
        threshold: 90
      ],
      docs: [
        main: "PrismaticDd",
        extras: ["README.md"]
      ]
    ]
  end

  def application do
    [
      mod: {PrismaticDd.Application, []},
      extra_applications: [:logger]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:jason, "~> 1.4"},
      {:ecto, "~> 3.11"},
      {:phoenix_pubsub, "~> 2.1"},
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_osint_sources, in_umbrella: true},
      {:prismatic_power_graph, in_umbrella: true},
      {:stream_data, "~> 1.1", only: [:test, :dev]}
    ]
  end
end
