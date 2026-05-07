defmodule PrismaticMetaRegistry.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_meta_registry,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      dialyzer: [plt_file: {:no_warn, "priv/plts/dialyzer.plt"}],
      test_coverage: [tool: ExCoveralls, summary: [threshold: 80]]
    ]
  end

  def application do
    [
      mod: {PrismaticMetaRegistry.Application, []},
      extra_applications: [:logger]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_academy, in_umbrella: true},
      {:prismatic_dd, in_umbrella: true},
      {:phoenix_pubsub, "~> 2.1"},
      {:telemetry, "~> 1.2"},
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]}
    ]
  end

  defp aliases do
    [
      "quality.gates": ["compile --warnings-as-errors", "credo --strict"]
    ]
  end
end
