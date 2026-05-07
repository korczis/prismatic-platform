defmodule PrismaticIntelligenceFusion.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_intelligence_fusion,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      dialyzer: dialyzer_opts(),
      test_coverage: [tool: ExCoveralls],
      elixirc_paths: elixirc_paths(Mix.env())
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticIntelligenceFusion.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:prismatic_core, in_umbrella: true},
      {:prismatic, in_umbrella: true},
      {:prismatic_dd, in_umbrella: true},
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_academy, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},
      {:phoenix_pubsub, "~> 2.1"},
      {:ecto_sql, "~> 3.10"},
      {:jason, "~> 1.4"},
      {:uuid, "~> 1.1"},
      {:telemetry, "~> 1.2"},

      # Test dependencies
      {:ex_machina, "~> 2.7", only: :test},
      {:excoveralls, "~> 0.18", only: :test}
    ]
  end

  defp aliases do
    [
      test: "test --no-start --color"
    ]
  end

  defp dialyzer_opts do
    [
      plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
      plt_add_apps: [:mix, :ex_unit],
      flags: [:error_handling, :unknown, :unmatched_returns]
    ]
  end
end
